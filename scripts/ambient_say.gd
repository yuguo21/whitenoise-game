extends Node
## 环境低语：让本地模型按「当前时间 + 当前场景 + 触发类型」说一句话
## 触发类型：
##   shadow            —— 玩家走进无声路段，影子化成人形跟在身后说话
##   dog/cat/pig/deer  —— 宠物模块的定时提醒：每只宠物按各自间隔对玩家说一句
## 组件未下载 / 模型不可用 / 超时 → 用本地话术兜底，保证场景里一定"有声音"

signal said(text: String, kind: String)

const PetData := preload("res://scripts/pet_service.gd")
const TIMEOUT := 12.0
const MAX_TOKENS := 48

## 兜底话术：按触发类型 × 时段（深夜 23-5 / 清晨 5-9 / 白天 9-18 / 夜里 18-23）
const POOL := {
	"shadow": {
		"night": ["我一直跟在你后面，别回头。", "这一段没有声音，你听见我了吗？", "影子也想歇一会儿，陪我走走。"],
		"dawn": ["天快亮了，影子还没走。", "安静的地方，影子反而更清楚。"],
		"day": ["这一段没有声音，只有我们。", "你走慢一点，我跟得上。"],
		"dusk": ["天黑下来，我的影子变长了。", "这段路太静了，我替声音陪你。"],
	},
	"dog": {
		"night": ["这么晚了，我陪你守着。", "夜里别走太远，我跟着你。"],
		"dawn": ["天亮了，该起来走走了。", "早晨的风，我替你闻过了。"],
		"day": ["歇一会儿吧，我帮你看着周围。", "走了这么久，喝口水吧。"],
		"dusk": ["天快黑了，我警觉着呢。", "傍晚了，慢点走，我跟着。"],
	},
	"cat": {
		"night": ["夜深了，我趴在旁边看着你。", "别熬夜了，我陪你安静一会儿。"],
		"dawn": ["天边亮了，我一直在暗处看你。", "清晨了，伸个懒腰吧。"],
		"day": ["你看你的，我在这儿趴着。", "走了半小时了，歇一歇吧。"],
		"dusk": ["黄昏了，我躲在这儿看着你呢。", "天暗下来，该歇歇了。"],
	},
	"pig": {
		"night": ["这么晚了，你饿不饿呀？", "我还在找吃的，你也吃点夜宵吧。"],
		"dawn": ["早上好，找到吃的了吗？", "天亮了，该吃早饭啦。"],
		"day": ["走了好久，你吃饭了吗？", "我闻到吃的了，你也去吃点吧。"],
		"dusk": ["晚饭时间到，你吃了吗？", "天黑了，别再饿着肚子走啦。"],
	},
	"deer": {
		"night": ["月亮升起来了，我还没跑累呢。", "一个小时了，夜里的风真舒服。"],
		"dawn": ["天亮了，林子里真好看。", "早晨好，我又跑了一圈。"],
		"day": ["一个小时过去了，你还在散步呀？", "我刚刚跑过整个山坡，真开心。"],
		"dusk": ["夕阳真美，给你鞠个躬。", "天快黑了，再走一会儿吧。"],
	},
}

var _busy := false
var _kind := ""
var _fallback := ""
var _elapsed := 0.0

func _ready() -> void:
	add_to_group("ambient_say")
	LlmService.finished.connect(_on_finished)
	LlmService.failed.connect(_on_failed)

func _process(dt: float) -> void:
	if _busy:
		_elapsed += dt
		if _elapsed > TIMEOUT:
			_finish_fallback()

## 请求一句话；ctx 需要 time（HH:MM）/ scene（场景名）/ seg（路段名）
## 正在生成别的话时返回 false（调用方自行决定要不要稍后重试）
func ask(kind: String, ctx: Dictionary) -> bool:
	if _busy:
		return false
	_busy = true
	_elapsed = 0.0
	_kind = kind
	_fallback = _pick_fallback(kind, str(ctx.get("time", "")))
	if LlmService.is_busy() or not LlmService.is_component_ready() or LlmService.prompt_format() != "qwen3":
		_finish_fallback()
		return true
	if not LlmService.start(build_prompt(kind, ctx), MAX_TOKENS, 0.75, 0.9, 40, 1.1):
		# start 失败时 LlmService 会同步发 failed 信号走兜底；没走到再补一次
		if _busy:
			_finish_fallback()
	return true

func _chatml(sys: String, user: String) -> String:
	return (
		"<|im_start|>system\n" + sys + "<|im_end|>\n"
		+ "<|im_start|>user\n" + user + "<|im_end|>\n"
		+ "<|im_start|>assistant\n<think>\n\n</think>\n\n"
	)

## 提示词：中文 system + 时间/场景/路段，ChatML，空 think 块关掉思考模式
func build_prompt(kind: String, ctx: Dictionary) -> String:
	var t := str(ctx.get("time", ""))
	var scene := str(ctx.get("scene", ""))
	var seg := str(ctx.get("seg", ""))
	if kind == "shadow":
		var sys := (
			"你是白噪音小游戏里陪着玩家的那点声音。"
			+ "只用一句中文说话，最多 20 个字，安静、具体、带一点画面感。"
			+ "别加引号，别自称名字，别用表情符号，别提问超过一次。"
		)
		var user := "现在 %s。玩家走进了没有声音的一段路，场景：%s，路段：%s。你以他的影子的口吻说一句。" % [t, scene, seg]
		return _chatml(sys, user)
	# 宠物定时提醒
	var info: Dictionary = PetData.PETS.get(kind, PetData.PETS["dog"])
	var pname := str(info.get("name", "宠物"))
	var traits := str(info.get("traits", ""))
	var sys2 := (
		"你是白噪音小游戏里陪着玩家的" + pname + "，" + traits + "。"
		+ "只用一句中文对玩家说话，最多 20 个字，符合你的性格，温暖具体。"
		+ "别加引号，别自称名字，别用表情符号。"
	)
	var user2 := "现在 %s，场景：%s。你是玩家的%s，到了该提醒他的时候，用你的口吻对他说一句。" % [t, scene, pname]
	return _chatml(sys2, user2)

func _on_finished(text: String) -> void:
	if not _busy:
		return
	var line := _clean(text)
	if _valid(line):
		_emit(line)
	else:
		_finish_fallback()

func _on_failed(_reason: String) -> void:
	if _busy:
		_finish_fallback()

func _finish_fallback() -> void:
	_emit(_fallback)

func _emit(text: String) -> void:
	_busy = false
	if text.strip_edges() != "":
		said.emit(text.strip_edges(), _kind)

func _clean(s: String) -> String:
	var out := ""
	for i in s.length():
		var c := s.unicode_at(i)
		if c < 32:
			if c == 9 or c == 10 or c == 13:
				out += " "
			continue
		out += char(c)
	out = out.replace("<|im_start|>", "").replace("<|im_end|>", "")
	out = out.replace("<think>", "").replace("</think>", "")
	return out.strip_edges().replace("\"", "").replace("“", "").replace("”", "")

func _valid(s: String) -> bool:
	if s.length() < 2 or s.length() > 48:
		return false
	var han := 0
	var letters := 0
	var run := 1
	var prev := -1
	for i in s.length():
		var c := s.unicode_at(i)
		if c >= 0x4e00 and c <= 0x9fff:
			han += 1
		elif (c >= 65 and c <= 90) or (c >= 97 and c <= 122):
			letters += 1
		if c == prev:
			run += 1
			if run >= 4:
				return false
		else:
			run = 1
		prev = c
	return han >= 2 or letters >= 3

func _pick_fallback(kind: String, time_text: String) -> String:
	var hour := 12
	var parts := time_text.split(":")
	if parts.size() >= 1 and parts[0].is_valid_int():
		hour = int(parts[0])
	var bucket := "day"
	if hour >= 23 or hour < 5:
		bucket = "night"
	elif hour < 9:
		bucket = "dawn"
	elif hour < 18:
		bucket = "day"
	else:
		bucket = "dusk"
	var table: Dictionary = POOL.get(kind, POOL["shadow"])
	var pool: Array = table.get(bucket, table["day"])
	return str(pool[randi() % pool.size()])