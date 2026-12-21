extends Node
## 环境低语：让本地模型按「当前时间 + 当前场景 + 触发类型」说一句话
## 两种触发：
##   shadow —— 玩家走进无声路段，影子化成人形跟在身后说话
##   bell   —— 全局整点铃响过之后说话
## 组件未下载 / 模型不可用 / 超时 → 用本地话术兜底，保证场景里一定"有声音"

signal said(text: String)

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
	"bell": {
		"night": ["整点了，该把声音调小了。", "又过了一个钟头，夜深了。"],
		"dawn": ["整点了，天边开始泛白。", "清晨的钟声，比夜里轻。"],
		"day": ["整点了，起来走两步吧。", "一个小时又过去了。"],
		"dusk": ["整点了，灯该亮起来了。", "钟声响过，夜开始了。"],
	},
}

var _busy := false
var _token := 0
var _kind := ""
var _fallback := ""
var _elapsed := 0.0

func _ready() -> void:
	LlmService.finished.connect(_on_finished)
	LlmService.failed.connect(_on_failed)

func _process(dt: float) -> void:
	if _busy:
		_elapsed += dt
		if _elapsed > TIMEOUT:
			_finish_fallback()

## 请求一句话；ctx 需要 time（HH:MM）/ scene（场景名）/ seg（路段名）
func ask(kind: String, ctx: Dictionary) -> void:
	if _busy:
		return
	_busy = true
	_token += 1
	_elapsed = 0.0
	_kind = kind
	_fallback = _pick_fallback(kind, str(ctx.get("time", "")))
	if not LlmService.is_component_ready() or LlmService.prompt_format() != "qwen3":
		_finish_fallback()
		return
	if not LlmService.start(build_prompt(kind, ctx), MAX_TOKENS, 0.75, 0.9, 40, 1.1):
		_finish_fallback()

## 提示词：中文 system + 时间/场景/路段，ChatML，空 think 块关掉思考模式
func build_prompt(kind: String, ctx: Dictionary) -> String:
	var t := str(ctx.get("time", ""))
	var scene := str(ctx.get("scene", ""))
	var seg := str(ctx.get("seg", ""))
	var sys := (
		"你是白噪音小游戏里陪着玩家的那点声音。"
		+ "只用一句中文说话，最多 20 个字，安静、具体、带一点画面感。"
		+ "别加引号，别自称名字，别用表情符号，别提问超过一次。"
	)
	var user := ""
	if kind == "bell":
		user = "现在 %s，整点的钟声刚响过。场景：%s，路段：%s。你对玩家说一句。" % [t, scene, seg]
	else:
		user = "现在 %s。玩家走进了没有声音的一段路，场景：%s，路段：%s。你以他的影子的口吻说一句。" % [t, scene, seg]
	return (
		"<|im_start|>system\n" + sys + "<|im_end|>\n"
		+ "<|im_start|>user\n" + user + "<|im_end|>\n"
		+ "<|im_start|>assistant\n<think>\n\n</think>\n\n"
	)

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
		said.emit(text.strip_edges())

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
