extends Control
## 弹幕互动模块：玩家在底部输入弹幕，本地组件模型（Qwen3-0.6B，LlmService）生成回复并以弹幕飘出
## 挂在公共 control_bar.gd 上，125 个场景自动生效；弹幕层不挡触摸，输入框区域让给键盘/按钮
## 两种模型走两条路：
##   - prompt_format = "qwen3"（能读中文的对话模型）：中文弹幕直连模型，不翻译，
##     回复语言跟随玩家（说中文就回中文），不用英文校验，兜底话术也用中文
##   - 其它（如旧的 MobileLLM 基座模型）：保留原英文链路，中文先经有道翻译，
##     回复必须通过纯英文校验，不合格用英文话术兜底

const MenuScript := preload("res://scripts/menu.gd")
const NW_INDEX := "res://data/nw_index.json"
const YOUDAO_RESULT_URL := "https://dict.youdao.com/result?word=%s&lang=en"
const YOUDAO_JSON_URL := "https://dict.youdao.com/jsonapi?q=%s"
const TRANSLATE_TIMEOUT := 8.0

const LANE_TOP := 352.0
const LANE_STEP := 34.0
const LANE_BOTTOM_PAD := 196.0
const SPEED_NORMAL := 138.0
const SPEED_AI := 120.0
const MAX_DANMAKU := 8
const BTN_H := 34.0
const MARGIN_X := 24.0
const MARGIN_BOTTOM := 16.0
const MAX_TOKENS := 32

## 少样本示例里的助手回复；模型复读示例时判为无效
const EXAMPLE_REPLIES := [
	"Hi there, welcome to the white noise world.",
	"Take a slow breath and rest for a while.",
	"It really is. Stay a little longer and enjoy it.",
]

const FALLBACKS_EN := {
	"tired": [
		"You have walked far. Take a slow breath and rest a while.",
		"Let the sound carry you for a moment. You can slow down.",
	],
	"sleep": [
		"Let the gentle noise rock you to sleep. Sweet dreams.",
		"Close your eyes and let your thoughts drift away.",
	],
	"comfort": [
		"I am right here with you. Take your time.",
		"It is okay to feel this way. Be kind to yourself tonight.",
	],
	"hello": [
		"Hi there, welcome to this quiet world.",
		"Hello, I am here with you. Want to listen for a while?",
	],
	"thanks": [
		"You are welcome. I am glad to keep you company.",
		"No need to thank me. I am happy you are here.",
	],
	"pretty": [
		"It is beautiful here, isn't it? Stay a little longer.",
		"You found its loveliest side. Keep this moment.",
	],
	"encourage": [
		"Keep going. You are stronger than you think.",
		"One step at a time. You are doing great.",
	],
	"sound": [
		"Set the volume to where it feels most comfortable.",
		"Every path sounds a little different. Listen slowly.",
	],
	"generic": [
		"Walk slowly. The sound will stay with you.",
		"The night wind is soft. Let your mind rest here.",
		"I am listening. Say a little more if you like.",
		"Step by step, the noise inside grows quieter.",
		"May this quiet sound treat you gently tonight.",
	],
}

## 中文兜底话术：仅"能读中文"的模型（prompt_format=qwen3）+ 玩家说中文时使用
const FALLBACKS_ZH := {
	"tired": [
		"走了这么远，慢一点呼吸，歇一会儿吧。",
		"让声音托着你，今天可以放松一点。",
	],
	"sleep": [
		"让这点声音轻轻摇着你，好好睡一觉。",
		"闭上眼睛，让念头慢慢飘走。",
	],
	"comfort": [
		"我就在这儿陪着你，不用急。",
		"这样难受也没关系，对自己温柔一点。",
	],
	"hello": [
		"你好呀，欢迎来到这个安静的世界。",
		"在的，我陪你听一会儿，好吗？",
	],
	"thanks": [
		"不用谢，能陪着你就好。",
		"不客气，你愿意来我就很高兴。",
	],
	"pretty": [
		"这里确实很美，再多待一会儿吧。",
		"你发现了它最好看的一面，记住这一刻。",
	],
	"encourage": [
		"继续走吧，你比自己以为的更强。",
		"一步一步来，你已经做得很好了。",
	],
	"sound": [
		"把音量调到你觉得最舒服的位置。",
		"每条路的声音都不太一样，慢慢听。",
	],
	"generic": [
		"慢慢走，声音会一直陪着你。",
		"夜里的风很轻，让心在这儿歇一歇。",
		"我在听，想说什么都可以。",
		"一步一步，心里的噪音会安静下来。",
		"愿这点声音今晚对你温柔一点。",
	],
}

var font: SystemFont
var _edit: LineEdit
var _btn: Button
var _input_row: HBoxContainer
var _status: Label

var _items: Array[Dictionary] = []
var _lanes := 12
var _lane_last: Array[float] = []
var _clock := 0.0
var _seq := 0

var _enabled := false
var _greeted := false
var _user_text := ""
var _model_text := ""  # 实际喂给模型的英文输入（中文弹幕为翻译后的英文）
var _ai_active := false
var _ai_elapsed := 0.0
var _ai_label: Label = null
var _ai_item: Dictionary = {}
var _ai_buf := ""
var _ai_token := 0
var _status_hold := 0.0

# 有道词典翻译请求（中文弹幕 -> 英文）
var _translate_req: HTTPRequest = null
var _tr_text := ""
var _tr_token := -1
var _tr_phase := 0  # 0=词典结果页整句翻译，1=jsonapi 词语翻译
var _tr_retry_json := false

var _last_fallback := ""
var _title_cache := ""
var _title_scene := ""

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	font = SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei", "Noto Sans CJK SC", "SimHei", "Arial"])

	_build_input_row()
	_recompute_lanes()
	# 有道词典翻译请求节点（复用，避免每次发弹幕新建）
	_translate_req = HTTPRequest.new()
	_translate_req.timeout = TRANSLATE_TIMEOUT
	_translate_req.body_size_limit = 2 * 1024 * 1024
	add_child(_translate_req)
	_translate_req.request_completed.connect(_on_translate_completed)
	LlmService.chunk.connect(_on_chunk)
	LlmService.finished.connect(_on_finished)
	LlmService.failed.connect(_on_failed)

	# 组件模式：没下载 AI 弹幕组件时整个弹幕层隐藏，不影响正常游戏
	_enabled = LlmService.is_component_ready()
	visible = _enabled
	# 调试：--chat:你好 自动发一条弹幕并走完整回复流程
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--chat:") and _enabled:
			_debug_auto_send(a.substr("--chat:".length()))
	# 进场景后向导先打个招呼
	call_deferred("_greet")

func is_enabled() -> bool:
	return _enabled

func set_enabled(on: bool) -> void:
	if _enabled == on:
		return
	_enabled = on
	visible = on
	if not on:
		if _edit != null and _edit.has_focus():
			_edit.release_focus()
		LlmService.typing = false
		DisplayServer.virtual_keyboard_hide()
		_ai_token += 1
		if _translate_req != null:
			_translate_req.cancel_request()
		_tr_text = ""
		if _ai_active:
			_ai_active = false
			LlmService.cancel()
		_clear_items()
		_set_status("")
	else:
		_recompute_lanes()
		if not _greeted:
			_greet()

func _clear_items() -> void:
	for i in range(_items.size() - 1, -1, -1):
		_remove_item(i)
	_ai_label = null
	_ai_item = {}

func _exit_tree() -> void:
	LlmService.typing = false
	if _ai_active:
		_ai_active = false
		LlmService.cancel()

func _build_input_row() -> void:
	_input_row = HBoxContainer.new()
	_input_row.add_theme_constant_override("separation", 8)
	_input_row.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_input_row)

	_edit = LineEdit.new()
	_edit.placeholder_text = "发弹幕，和白噪音向导聊聊…"
	_edit.max_length = 60
	_edit.custom_minimum_size = Vector2(0.0, BTN_H)
	_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_edit.focus_mode = Control.FOCUS_ALL
	_edit.mouse_default_cursor_shape = Control.CURSOR_IBEAM
	_edit.add_theme_font_override("font", font)
	_edit.add_theme_font_size_override("font_size", 14)
	_edit.add_theme_color_override("font_color", Color(0.92, 0.95, 1.0))
	_edit.add_theme_color_override("font_placeholder_color", Color(0.55, 0.63, 0.74, 0.95))
	_edit.add_theme_color_override("caret_color", Color(0.62, 0.84, 1.0))
	_edit.add_theme_stylebox_override("normal", _sb(Color(0.06, 0.075, 0.10, 0.84), Color(0.24, 0.30, 0.38, 0.90), 10.0, 4.0))
	_edit.add_theme_stylebox_override("focus", _sb(Color(0.07, 0.09, 0.125, 0.92), Color(0.42, 0.72, 0.96, 0.95), 10.0, 4.0))
	_edit.text_submitted.connect(_on_text_submitted)
	_edit.focus_entered.connect(_on_edit_focus)
	_edit.focus_exited.connect(_on_edit_blur)
	_input_row.add_child(_edit)

	_btn = Button.new()
	_btn.text = "发送"
	_btn.focus_mode = Control.FOCUS_NONE
	_btn.custom_minimum_size = Vector2(68.0, BTN_H)
	_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_btn.add_theme_font_override("font", font)
	_btn.add_theme_font_size_override("font_size", 14)
	_btn.add_theme_stylebox_override("normal", _sb(Color(0.10, 0.20, 0.30, 0.86), Color(0.35, 0.62, 0.90, 0.92), 12.0, 4.0))
	_btn.add_theme_stylebox_override("hover", _sb(Color(0.13, 0.26, 0.38, 0.94), Color(0.52, 0.78, 1.0, 0.95), 12.0, 4.0))
	_btn.add_theme_stylebox_override("pressed", _sb(Color(0.16, 0.32, 0.46, 0.96), Color(0.62, 0.86, 1.0), 12.0, 4.0))
	_btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_btn.add_theme_color_override("font_color", Color(0.90, 0.96, 1.0))
	_btn.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	_btn.pressed.connect(_on_send_pressed)
	_input_row.add_child(_btn)

func _sb(bg: Color, border: Color, mlr: float, radius: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(radius)
	s.content_margin_left = mlr
	s.content_margin_right = mlr
	s.content_margin_top = 4.0
	s.content_margin_bottom = 4.0
	return s

func _recompute_lanes() -> void:
	var avail := maxf(1.0, size.y - LANE_BOTTOM_PAD - LANE_TOP)
	_lanes = clampi(int(avail / LANE_STEP), 4, 14)
	if _lane_last.size() != _lanes:
		_lane_last.resize(_lanes)
		for i in _lanes:
			_lane_last[i] = -100.0

func _process(dt: float) -> void:
	if not _enabled:
		return
	_clock += dt
	_recompute_lanes()
	_layout_row()
	_move_items(dt)
	# 生成超时兜底：模型/线程异常卡住时不让玩家一直等，超时后改用本地中文话术
	if _ai_active:
		_ai_elapsed += dt
		if _ai_elapsed > 12.0:
			_ai_active = false
			LlmService.cancel()
			LlmService._log("生成超时（>12s），改用本地话术")
			_finish_with_fallback(_user_text, "超时")
	if _status_hold > 0.0:
		_status_hold -= dt
		if _status_hold <= 0.0 and not _ai_active:
			_set_status("")

func _layout_row() -> void:
	var w := clampf(size.x * 0.40, 320.0, 520.0)
	# 窄屏时别压住左边那排功能按钮
	w = minf(w, maxf(260.0, size.x - 700.0))
	# 手机端软键盘弹出后把输入框顶到键盘上方，避免输入时看不见自己打的字
	var kb := 0.0
	if LlmService.typing:
		kb = float(DisplayServer.virtual_keyboard_get_height())
		# 键盘高度是屏幕物理像素，换算成 Control 所在画布坐标
		var screen_h := float(DisplayServer.window_get_size().y)
		if screen_h > 0.0 and size.y > 0.0 and absf(screen_h - size.y) > 1.0:
			kb *= size.y / screen_h
	var y := maxf(8.0, size.y - MARGIN_BOTTOM - BTN_H - kb)
	# 键盘上方右侧被调音面板占着，输入行临时挪到左侧空白处，避免被面板挡住
	var x := MARGIN_X if kb > 0.0 else size.x - MARGIN_X - w
	_input_row.size = Vector2(w, BTN_H)
	_input_row.position = Vector2(x, y)

## 给 touch_pad / control_bar 判断触点是否落在输入框/发送按钮上
func blocks(pos: Vector2) -> bool:
	if not _enabled or _input_row == null:
		return false
	return _input_row.get_global_rect().grow(4.0).has_point(pos)

func _on_edit_focus() -> void:
	if _enabled:
		LlmService.typing = true

func _on_edit_blur() -> void:
	LlmService.typing = false

func _input(event: InputEvent) -> void:
	# 手机端：点输入框以外的地方收起键盘并释放焦点（这一次触摸继续交给摇杆/按钮）
	if not _enabled or not LlmService.typing:
		return
	if event is InputEventScreenTouch and event.pressed:
		if _input_row != null and not _input_row.get_global_rect().grow(6.0).has_point(event.position):
			if _edit != null:
				_edit.release_focus()
			LlmService.typing = false
			DisplayServer.virtual_keyboard_hide()
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		if _edit != null:
			_edit.release_focus()
		LlmService.typing = false
		DisplayServer.virtual_keyboard_hide()
		get_viewport().set_input_as_handled()

func _on_send_pressed() -> void:
	_submit()

func _on_text_submitted(_t: String) -> void:
	_submit()

func _submit() -> void:
	if _edit == null:
		return
	var text := _edit.text.strip_edges()
	if text == "":
		return
	_edit.clear()
	_edit.release_focus()
	LlmService.typing = false
	DisplayServer.virtual_keyboard_hide()
	_send_text(text)

func _send_text(text: String) -> void:
	_user_text = text
	_model_text = ""
	_spawn("我：" + text, false)
	# 正在生成或翻译上一轮就先停掉，按最新一条弹幕回复
	if LlmService.is_busy():
		LlmService.cancel()
	_ai_token += 1
	_ai_active = false
	_ai_elapsed = 0.0
	_ai_buf = ""
	_drop_ai_label()
	if _translate_req != null:
		_translate_req.cancel_request()
	_tr_text = ""
	# 能读中文的模型（Qwen3）：不翻译，原文直连模型，回复语言跟随玩家
	if _multilingual():
		var raw := _clean_input(text)
		if raw == "":
			_set_status("")
			return
		_start_generation(raw, text)
		return
	# 旧的英文模型：英文直接进模型（先把中文标点转成英文标点）；含汉字则先经有道翻译
	var cleaned_input := _normalize_punct(text)
	if not _has_chinese(cleaned_input):
		_start_generation(_to_ascii_english(text), text)
		return
	_tr_text = text
	_tr_token = _ai_token
	_tr_phase = 0
	_set_status("正在翻译…", 20.0)
	if "--debug-llm" in OS.get_cmdline_user_args():
		print("[chat] 有道翻译请求：%s" % text)
	var url := YOUDAO_RESULT_URL % text.uri_encode()
	var err := _translate_req.request(url)
	if err != OK:
		LlmService._log("有道翻译请求发起失败(%d)" % err)
		_translate_failed()

func _start_generation(model_input: String, original_text: String) -> void:
	_user_text = original_text
	_model_text = model_input
	_ai_active = true
	_ai_elapsed = 0.0
	_ai_buf = ""
	_set_status("AI 正在想…", 30.0)
	var prompt := _build_prompt(model_input)
	if "--debug-llm" in OS.get_cmdline_user_args():
		print("[chat] 发送给模型：%s" % model_input)
	var ok := LlmService.start(prompt, MAX_TOKENS, 0.6, 0.9, 40, 1.1)
	# start 失败时 LlmService 已同步发出 failed 信号并走过 _on_failed 兜底，这里不要重复弹幕
	if not ok and _ai_active:
		_finish_with_fallback(original_text, "启动失败")

# ---------- 有道词典翻译（中文弹幕 -> 英文） ----------

func _on_translate_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if not _enabled or _tr_token != _ai_token or _tr_text == "":
		return
	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
		LlmService._log("有道翻译请求失败(result=%d http=%d)" % [result, response_code])
		_translate_failed()
		return
	var raw := body.get_string_from_utf8()
	if _tr_phase == 0:
		var translated := _parse_youdao_page(raw)
		if translated != "":
			_on_translated(translated)
			return
		# 整句翻译节点没取到（单词、短词查询）：改用词典 jsonapi
		_tr_phase = 1
		var url := YOUDAO_JSON_URL % _tr_text.uri_encode()
		if _translate_req.request(url) != OK:
			_translate_failed()
		return
	var word_en := _parse_youdao_json(raw)
	if word_en != "":
		_on_translated(word_en)
	else:
		_translate_failed()

func _parse_youdao_page(html: String) -> String:
	var re := RegEx.new()
	if re.compile('<p[^>]*class="trans-content"[^>]*>(.*?)</p>') != OK:
		return ""
	var m := re.search(html)
	if m == null:
		return ""
	return _clean_html_text(m.get_string(1))

func _parse_youdao_json(raw: String) -> String:
	var data = JSON.parse_string(raw)
	if typeof(data) != TYPE_DICTIONARY:
		return ""
	var wt = data.get("web_trans", null)
	if typeof(wt) != TYPE_DICTIONARY:
		return ""
	var arr = wt.get("web-translation", null)
	if typeof(arr) != TYPE_ARRAY:
		return ""
	var q := _tr_text.strip_edges().to_lower()
	var fallback := ""
	for entry in arr:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var trans = entry.get("trans", null)
		if typeof(trans) != TYPE_ARRAY:
			continue
		var matched := str(entry.get("key", "")).strip_edges().to_lower() == q
		for tr in trans:
			if typeof(tr) != TYPE_DICTIONARY:
				continue
			var val := _to_ascii_english(_clean_html_text(str(tr.get("value", ""))))
			if val == "" or not _has_ascii_letter(val):
				continue
			if matched:
				return val
			if fallback == "":
				fallback = val
		if matched and fallback != "":
			return fallback
	return fallback

func _clean_html_text(raw: String) -> String:
	var s := raw
	s = s.replace("&amp;", "&")
	s = s.replace("&quot;", "\"")
	s = s.replace("&#39;", "'")
	s = s.replace("&#x27;", "'")
	s = s.replace("&lt;", "<")
	s = s.replace("&gt;", ">")
	s = s.replace("&nbsp;", " ")
	var re := RegEx.new()
	if re.compile("<[^>]+>") == OK:
		s = re.sub(s, "", true)
	return s.strip_edges()

func _on_translated(english: String) -> void:
	# 有道有时会把中文标点原样带回来（如 "OK，，，... Hahaha"），统一转成英文标点并清掉残余非 ASCII
	var en := _to_ascii_english(english)
	if en == "" or not _has_ascii_letter(en):
		_translate_failed()
		return
	if en.length() > 300:
		en = en.substr(0, 300)
	var log_line := "有道翻译：%s -> %s" % [_tr_text, en]
	LlmService._log(log_line)
	if "--debug-llm" in OS.get_cmdline_user_args():
		print("[chat] 有道翻译：%s -> %s" % [_tr_text, en])
	_start_generation(en, _tr_text)

func _translate_failed() -> void:
	var t := _tr_text
	_tr_text = ""
	LlmService._log("有道翻译失败或未取到结果：%s" % t)
	if _has_chinese(t):
		# 翻译不了的中文弹幕不喂给模型，直接给一句英文兜底，避免模型吐中文
		_ai_active = false
		_finish_with_fallback(t, "翻译失败")
	else:
		_start_generation(_to_ascii_english(t), t)

func _build_prompt(user_text: String) -> String:
	var short_title := _scene_title().split("·")[0].strip_edges()
	# Qwen3 能读中文：不做翻译，场景标题、玩家原话都原样喂进去
	if _multilingual():
		if short_title == "":
			short_title = "白噪音"
		# 0.6B 小模型的回复语言主要跟着 system 提示词的语言走，不跟着玩家输入走：
		# 英文 system + 中文提问 会回英文，所以按输入语种切换 system，语言才对得上
		var sys_prompt := ""
		var user_part := ""
		if _has_chinese(user_text):
			sys_prompt = (
				"你是白噪音小游戏里的向导，陪着玩家散步。"
				+ "用中文回一句话，最多 20 个字，温暖具体，别复述玩家原话，别加引号，别自称名字，别用表情符号。"
			)
			user_part = "场景：" + short_title + "\n玩家：" + user_text
		else:
			sys_prompt = (
				"You are a gentle guide in a white noise game, walking with the player. "
				+ "Reply with one short warm English sentence, at most 14 words. "
				+ "No quotes, no name, no emoji. Do not repeat the player's words."
			)
			user_part = "Scene: " + short_title + "\nPlayer: " + user_text
		# Qwen3 官方 ChatML 模板；空 think 块用于关闭思考模式（enable_thinking=false）
		return (
			"<|im_start|>system\n" + sys_prompt + "<|im_end|>\n"
			+ "<|im_start|>user\n" + user_part + "<|im_end|>\n"
			+ "<|im_start|>assistant\n<think>\n\n</think>\n\n"
		)
	# 场景标题多为中文，旧英文模型下直接省略，避免中文提示词诱导模型说中文
	if short_title == "" or _has_chinese(short_title):
		short_title = "White Noise"
	var safe_input := _to_ascii_english(user_text)
	if safe_input == "":
		safe_input = "hello"
	var system_prompt := (
		"You are a gentle guide in a white noise game, walking with the player. "
		+ "Always reply in natural English only. Never use Chinese characters or any other language. "
		+ "Reply with ONE short warm sentence, at most 14 words, no quotes, no name prefix."
	)
	# 兼容基座/续写式模型（如 MobileLLM）：纯英文提示，只允许输出英文
	return (
		system_prompt + "\n"
		+ "Scene: " + short_title + "\n"
		+ "Player: hello\nGuide: Hi there, welcome to the white noise world.\n"
		+ "Player: I am tired\nGuide: Take a slow breath and rest for a while.\n"
		+ "Player: this place is beautiful\nGuide: It really is. Stay a little longer and enjoy it.\n"
		+ "Player: " + safe_input + "\nGuide:"
	)

func _on_chunk(text: String) -> void:
	if not _enabled or not _ai_active or text == "":
		return
	_ai_buf += text
	# 流式片段里只允许可打印字符；旧英文模型遇到中文/全角/乱码先不显示，等结束时用英文兜底替换
	# 能读中文的模型（Qwen3）不限制语种，只挡控制符和对话模板标记
	var allow_non_ascii := _multilingual()
	for i in _ai_buf.length():
		var c := _ai_buf.unicode_at(i)
		if c < 32:
			return
		if c > 126 and not allow_non_ascii:
			return
	if allow_non_ascii and (_ai_buf.contains("<|") or _ai_buf.contains("<think") or _ai_buf.contains("im_start")):
		return
	if _ai_label == null:
		_create_ai_label()
	if _ai_label != null:
		_ai_label.text = _ai_buf.strip_edges()
		if not _ai_item.is_empty():
			_ai_item["w"] = _measure(_ai_label.text, int(_ai_item["fs"]))

func _create_ai_label() -> void:
	_ai_item = _spawn(_ai_buf.strip_edges(), true)
	if _ai_item.is_empty():
		return
	_ai_label = _ai_item["node"]
	_ai_item["sticky"] = true  # 正在流式更新，清理时特殊处理

func _on_finished(text: String) -> void:
	if not _enabled or not _ai_active or text == "":
		return
	var final_text := _normalize_reply(text.strip_edges())
	_ai_active = false
	_set_status("")
	if _is_valid_reply(final_text, _model_text):
		LlmService._log("模型回复通过校验：%s" % final_text)
		if "--debug-llm" in OS.get_cmdline_user_args():
			print("[chat] 模型回复：%s" % final_text)
		if _ai_label == null:
			_spawn(final_text, true)
		else:
			_ai_label.text = final_text
			if not _ai_item.is_empty():
				_ai_item.erase("sticky")
				_ai_item["w"] = _measure(_ai_label.text, int(_ai_item["fs"]))
		_ai_label = null
		_ai_item = {}
	else:
		LlmService._log("模型回复未通过校验：%s（改用本地话术）" % final_text)
		if "--debug-llm" in OS.get_cmdline_user_args():
			print("[chat] 模型回复未通过校验（%s），使用本地话术兜底" % final_text)
		_finish_with_fallback(_user_text, "校验未通过")

func _on_failed(reason: String) -> void:
	if not _enabled or not _ai_active:
		return
	_ai_active = false
	LlmService._log("模型调用失败：%s（改用本地话术）" % reason)
	if "--debug-llm" in OS.get_cmdline_user_args():
		print("[chat] 模型失败：%s" % reason)
	_finish_with_fallback(_user_text, reason)

func _finish_with_fallback(text: String, _reason: String) -> void:
	_drop_ai_label()
	_ai_active = false
	var reply := _pick_fallback(text)
	_spawn(reply, true)
	_set_status("")

## 回复质量校验：能读中文的模型不限语种，走多语言校验；旧英文模型只接受纯英文
func _is_valid_reply(s: String, user_text: String) -> bool:
	if _multilingual():
		return _is_valid_reply_any(s, user_text)
	if s.length() < 2 or s.length() > 96:
		return false
	var lower := s.to_lower().strip_edges()
	var u_lower := user_text.to_lower().strip_edges()
	if u_lower != "" and lower == u_lower:
		return false
	# 模型把 ChatML / 思考模式标记吐出来时判废，交给英文兜底
	if lower.contains("<|") or lower.contains("<think") or lower.contains("</think") or lower.contains("im_start") or lower.contains("im_end"):
		return false
	# 模型把提示词标签照抄出来
	for label in ["user:", "user：", "player:", "player：", "guide:", "guide：", "assistant:", "assistant：",
			"用户：", "用户:", "向导：", "向导:", "助手：", "助手:"]:
		if lower.begins_with(label):
			return false
	if s.ends_with("：") or s.ends_with(":") or s.ends_with("，") or s.ends_with(","):
		return false
	if LlmService.prompt_format() != "qwen3":
		for ex in EXAMPLE_REPLIES:
			var ex_lower := str(ex).to_lower()
			if lower == ex_lower or lower.begins_with(ex_lower):
				return false
	var ascii_letter := 0
	var word_count := 0
	var in_word := false
	var max_run := 1
	var run := 1
	var prev := -1
	var prev_alnum := false
	for i in s.length():
		var c := s.unicode_at(i)
		# 只接受可打印 ASCII（32~126），拒绝中文、全角标点、重音乱码、表情等
		if c < 32 or c > 126:
			return false
		var is_letter := (c >= 65 and c <= 90) or (c >= 97 and c <= 122)
		var is_digit := c >= 48 and c <= 57
		var is_alnum := is_letter or is_digit
		if is_letter:
			ascii_letter += 1
		if is_alnum and not in_word:
			word_count += 1
		in_word = is_alnum
		if is_alnum:
			if prev_alnum and c == prev:
				run += 1
				if run > max_run:
					max_run = run
			else:
				run = 1
			prev = c
			prev_alnum = true
		else:
			prev_alnum = false
			run = 1
	# 只接受英文：至少 2 个字母、至少 2 个单词
	if ascii_letter < 2 or word_count < 2:
		return false
	if max_run >= 3:
		return false
	# 一大串没有空格的英文基本是乱码
	if ascii_letter > 18 and word_count < 2:
		return false
	return true

## 当前模型是否能直接读中文：清单里 prompt_format=qwen3 的对话模型可以，
## 旧英文基座模型（MobileLLM）不行，仍需有道翻译 + 纯英文校验
func _multilingual() -> bool:
	return LlmService.prompt_format() == "qwen3"

## 多语言直通输入：去掉换行/控制符，合并连续重复标点，限制长度（模型上下文只有 512）
func _clean_input(text: String) -> String:
	var s := ""
	for i in text.length():
		var c := text.unicode_at(i)
		if c == 9 or c == 10 or c == 13:
			s += " "
		elif c >= 32:
			s += char(c)
	s = _collapse_same_punct(s)
	if s.length() > 120:
		s = s.substr(0, 120)
	return s.strip_edges()

## 连续同一个标点（「，，，，」「。。。」「????」）只留一个，避免异常符号把模型带偏
func _collapse_same_punct(s: String) -> String:
	var out := ""
	var prev := -1
	var run := 0
	for i in s.length():
		var c := s.unicode_at(i)
		var is_p := _is_punct_char(c)
		if is_p and c == prev:
			run += 1
			if run > 1:
				continue
		else:
			run = 1 if is_p else 0
		out += char(c)
		prev = c
	return out

## 中英文标点判定
func _is_punct_char(c: int) -> bool:
	if c >= 33 and c <= 126:
		return not ((c >= 48 and c <= 57) or (c >= 65 and c <= 90) or (c >= 97 and c <= 122))
	return c in [0x3002, 0xff0c, 0x3001, 0xff1b, 0xff1a, 0xff01, 0xff1f, 0x2026, 0x2014, 0xff5e, 0x00b7,
		0x300c, 0x300d, 0x300e, 0x300f, 0x201c, 0x201d, 0x2018, 0x2019]

## 多语言回复校验：不限语种，只挡复读、模板标记、照抄提示词、连字乱码、残缺标点
func _is_valid_reply_any(s: String, user_text: String) -> bool:
	if s.length() < 2 or s.length() > 96:
		return false
	var lower := s.to_lower().strip_edges()
	var u_lower := user_text.to_lower().strip_edges()
	if u_lower != "" and lower == u_lower:
		return false
	if lower.contains("<|") or lower.contains("<think") or lower.contains("im_start") or lower.contains("im_end"):
		return false
	for label in ["user:", "user：", "player:", "player：", "guide:", "guide：", "assistant:", "assistant：",
			"用户：", "用户:", "玩家：", "玩家:", "向导：", "向导:", "助手：", "助手:", "场景：", "场景:"]:
		if lower.begins_with(str(label).to_lower()):
			return false
	if s.ends_with("：") or s.ends_with(":") or s.ends_with("，") or s.ends_with(","):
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
				return false  # 同一个字/符号连刷 4 次以上，基本是退化输出
		else:
			run = 1
		prev = c
	# 至少要有 2 个汉字或 2 个英文字母，纯标点/纯符号判废
	if han < 2 and letters < 2:
		return false
	return true

## 多语言回复规范化：保留中文，去掉控制符与模板标记，合并重复标点
func _normalize_reply_any(s: String) -> String:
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
	return _collapse_same_punct(out).strip_edges()

func _has_chinese(text: String) -> bool:
	for i in text.length():
		var c := text.unicode_at(i)
		if (c >= 0x4e00 and c <= 0x9fff) or (c >= 0x3400 and c <= 0x4dbf):
			return true
	return false

func _has_ascii_letter(text: String) -> bool:
	for i in text.length():
		var c := text.unicode_at(i)
		if (c >= 65 and c <= 90) or (c >= 97 and c <= 122):
			return true
	return false

## 把中文/全角标点统一转成英文标点，避免全角符号喂给模型后输出乱码或污染回复
func _normalize_punct(text: String) -> String:
	var out := ""
	for i in text.length():
		var c := text.unicode_at(i)
		if c >= 0xff01 and c <= 0xff5e:
			out += char(c - 0xfee0)  # 全角 ASCII 区 → 半角
		else:
			out += char(c)
	var s := out
	s = s.replace("……", "...")
	s = s.replace("——", "-")
	s = s.replace("。", ".")
	s = s.replace("、", ",")
	s = s.replace("…", "...")
	s = s.replace("—", "-")
	s = s.replace("–", "-")
	s = s.replace("“", "\"")
	s = s.replace("”", "\"")
	s = s.replace("‘", "'")
	s = s.replace("’", "'")
	s = s.replace("【", "[")
	s = s.replace("】", "]")
	s = s.replace("《", "\"")
	s = s.replace("》", "\"")
	s = s.replace("「", "\"")
	s = s.replace("」", "\"")
	s = s.replace("『", "\"")
	s = s.replace("』", "\"")
	s = s.replace("～", "~")
	s = s.replace("·", " ")
	s = s.replace("　", " ")
	return s

## 合并连续标点（如 "OK，，，，，，，..." → "OK, ..."），避免模型被异常符号带偏
func _collapse_punct(s: String) -> String:
	var out := ""
	var prev_p := false
	for i in s.length():
		var c := s.unicode_at(i)
		var is_p := c == 44 or c == 46 or c == 59 or c == 58 or c == 33 or c == 63  # , . ; : ! ?
		if is_p and prev_p:
			continue
		out += char(c)
		prev_p = is_p
	return out.strip_edges()

## 转成可安全喂给模型的纯英文文本：标点转半角 + 丢弃残余非 ASCII；仍含汉字返回空串
func _to_ascii_english(text: String) -> String:
	var s := _normalize_punct(text)
	if _has_chinese(s):
		return ""
	var out := ""
	for i in s.length():
		var c := s.unicode_at(i)
		if c >= 32 and c <= 126:
			out += char(c)
		elif c == 9 or c == 10 or c == 13:
			out += " "
	return _collapse_punct(out.strip_edges())

## 模型回复规范化：能读中文的模型保留中文；旧英文模型只留 ASCII，出现汉字/乱码直接判废
func _normalize_reply(s: String) -> String:
	if _multilingual():
		return _normalize_reply_any(s)
	if _has_chinese(s):
		return ""
	var out := ""
	for i in s.length():
		var c := s.unicode_at(i)
		if c >= 32 and c <= 126:
			out += char(c)
		elif c == 0x2018 or c == 0x2019:
			out += "'"
		elif c == 0x201c or c == 0x201d:
			out += "\""
		elif c == 0x2013 or c == 0x2014:
			out += "-"
		elif c == 0x2026:
			out += "..."
		elif c == 9 or c == 10 or c == 13:
			out += " "
		else:
			return ""
	return _collapse_punct(out.strip_edges())

func _drop_ai_label() -> void:
	if _ai_label != null and is_instance_valid(_ai_label):
		_ai_label.queue_free()
	for i in range(_items.size() - 1, -1, -1):
		if _items[i].get("sticky", false) or _items[i].get("node", null) == _ai_label:
			_items.remove_at(i)
	_ai_label = null
	_ai_item = {}

## 本地兜底话术：能读中文的模型 + 玩家说中文时用中文话术，其余情况用英文
func _pick_fallback(user_text: String) -> String:
	var key := _fallback_key(user_text)
	if key == "generic" and _model_text != "" and _model_text != user_text:
		key = _fallback_key(_model_text)
	var src: Dictionary = FALLBACKS_EN
	if _multilingual() and _has_chinese(user_text):
		src = FALLBACKS_ZH
	var pool: Array = src.get(key, src["generic"])
	var line := ""
	for attempt in 4:
		var cand: String = str(pool[randi() % pool.size()])
		if cand != _last_fallback:
			line = cand
			break
	if line == "":
		line = str(pool[0])
	_last_fallback = line
	return line

func _fallback_key(user_text: String) -> String:
	var key := "generic"
	var t := user_text.to_lower()
	if _has_word(t, ["tired", "sleepy", "exhausted", "weary", "rest", "tiring"]):
		key = "tired"
	elif _has_word(t, ["sleep", "insomnia", "night", "dream", "bed", "awake"]):
		key = "sleep"
	elif _has_word(t, ["sad", "worry", "worried", "anxious", "anxiety", "stress", "stressed", "afraid", "scared", "lonely", "cry", "upset", "lost"]):
		key = "comfort"
	elif _has_word(t, ["hello", "hi", "hey", "morning", "evening", "there"]):
		key = "hello"
	elif _has_word(t, ["thank", "thanks", "thx"]):
		key = "thanks"
	elif _has_word(t, ["beautiful", "pretty", "nice", "love", "like", "amazing", "lovely", "cool"]):
		key = "pretty"
	elif _has_word(t, ["exam", "work", "try", "hard", "cheer", "encourage", "fighting"]) or t.contains("keep going"):
		key = "encourage"
	elif _has_word(t, ["sound", "music", "audio", "listen", "volume", "preset", "noise", "song"]):
		key = "sound"
	elif _has_any(t, ["累", "困", "疲", "辛苦", "乏"]):
		key = "tired"
	elif _has_any(t, ["睡", "失眠", "晚安", "夜", "梦"]):
		key = "sleep"
	elif _has_any(t, ["难过", "伤心", "害怕", "怕", "焦虑", "烦", "压力", "哭", "孤单", "孤独"]):
		key = "comfort"
	elif _has_any(t, ["你好", "嗨", "在吗", "哈喽"]):
		key = "hello"
	elif _has_any(t, ["谢谢", "感谢", "多谢"]):
		key = "thanks"
	elif _has_any(t, ["好看", "漂亮", "美", "喜欢", "好听"]):
		key = "pretty"
	elif _has_any(t, ["加油", "考试", "工作", "努力", "坚持", "打气"]):
		key = "encourage"
	elif _has_any(t, ["声音", "音乐", "听", "预设", "调音", "音量", "白噪音"]):
		key = "sound"
	return key

func _has_any(text: String, words: Array) -> bool:
	var lower := text.to_lower()
	for w in words:
		if lower.contains(str(w)):
			return true
	return false

## 英文按整词匹配，避免 hi 命中 this / which 之类
func _has_word(text_lower: String, words: Array) -> bool:
	var cleaned := ""
	for i in text_lower.length():
		var c := text_lower.unicode_at(i)
		if (c >= 97 and c <= 122) or (c >= 48 and c <= 57) or c == 39:
			cleaned += char(c)
		else:
			cleaned += " "
	var tokens := cleaned.split(" ", false)
	for w in words:
		if tokens.has(str(w).to_lower()):
			return true
	return false

func _greet() -> void:
	if not _enabled or _greeted:
		return
	_greeted = true
	await get_tree().create_timer(0.7).timeout
	if not is_inside_tree() or not _enabled:
		return
	var title := _scene_title()
	var msg := "你好呀，发条弹幕聊聊吧。" if _multilingual() else "Welcome. Send a message and let's chat."
	if "--debug-llm" in OS.get_cmdline_user_args():
		print("[chat] 场景标题：%s" % title)
	_spawn(msg, true)

func _debug_auto_send(text: String) -> void:
	await get_tree().create_timer(1.0).timeout
	if not is_inside_tree() or not _enabled:
		return
	if _edit != null:
		_edit.text = text
	_submit()

func _scene_title() -> String:
	var sc := get_tree().current_scene
	var path := ""
	if sc != null:
		path = sc.scene_file_path
	if path == _title_scene and _title_cache != "":
		return _title_cache
	var found := ""
	for it in MenuScript.ITEMS:
		if str(it.get("scene", "")) == path:
			found = str(it.get("title", ""))
			break
	if found == "" and FileAccess.file_exists(NW_INDEX):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(NW_INDEX))
		if typeof(parsed) == TYPE_ARRAY:
			for it in parsed:
				if typeof(it) == TYPE_DICTIONARY and str(it.get("scene", "")) == path:
					found = str(it.get("title", ""))
					break
	if found == "":
		found = path.get_file().get_basename().replace("_", " ")
	_title_scene = path
	_title_cache = found
	return found

func _measure(text: String, fs: int) -> float:
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x

func _pick_lane() -> int:
	_recompute_lanes()
	var best_lane := -1
	var best_score := 1e9
	for lane in _lanes:
		var busy_right := -1e9
		for it in _items:
			if int(it.get("lane", -1)) == lane:
				var right: float = float(it.get("x", 0.0)) + float(it.get("w", 0.0))
				if right > busy_right:
					busy_right = right
		# 同轨上一架弹幕还没完全进场（右侧留 46px 间距）就算占用
		if busy_right > size.x - 46.0:
			continue
		var score: float = _lane_last[lane]
		if busy_right > -1e8:
			score += 100.0 + busy_right * 0.001
		if score < best_score:
			best_score = score
			best_lane = lane
	if best_lane < 0:
		# 全忙时退而求其次：选最久没用的轨道（控制并发后几乎不会走到这里）
		best_lane = 0
		var oldest := 1e9
		for lane in _lanes:
			if _lane_last[lane] < oldest:
				oldest = _lane_last[lane]
				best_lane = lane
	_lane_last[best_lane] = _clock
	return best_lane

func _spawn(text: String, is_ai: bool) -> Dictionary:
	if not _enabled:
		return {}
	if _items.size() >= MAX_DANMAKU:
		# 超过并发上限先移除最早的一条
		_remove_item(0)
	var fs := 20 if is_ai else 18
	var lane := _pick_lane()
	var lb := Label.new()
	lb.text = text
	lb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lb.add_theme_font_override("font", font)
	lb.add_theme_font_size_override("font_size", fs)
	lb.add_theme_color_override("font_color", Color(0.68, 0.92, 1.0, 0.98) if is_ai else Color(1.0, 0.90, 0.66, 0.98))
	lb.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.05, 0.92))
	lb.add_theme_constant_override("outline_size", 5)
	lb.z_index = 0
	add_child(lb)
	var w := _measure(text, fs)
	var y := LANE_TOP + lane * LANE_STEP
	lb.position = Vector2(size.x + 12.0, y)
	_seq += 1
	var item := {
		"node": lb,
		"x": size.x + 12.0,
		"y": y,
		"w": w,
		"fs": fs,
		"lane": lane,
		"speed": SPEED_AI if is_ai else SPEED_NORMAL,
		"seq": _seq,
	}
	_items.append(item)
	return item

func _remove_item(idx: int) -> void:
	if idx < 0 or idx >= _items.size():
		return
	var it: Dictionary = _items[idx]
	var nd = it.get("node", null)
	if nd != null and is_instance_valid(nd):
		if nd == _ai_label:
			_ai_label = null
			_ai_item = {}
		nd.queue_free()
	_items.remove_at(idx)

func _move_items(dt: float) -> void:
	for i in range(_items.size() - 1, -1, -1):
		var it: Dictionary = _items[i]
		var nd = it.get("node", null)
		if nd == null or not is_instance_valid(nd):
			_items.remove_at(i)
			continue
		var nx: float = float(it["x"]) - float(it["speed"]) * dt
		it["x"] = nx
		nd.position.x = nx
		if nx + float(it["w"]) < -24.0:
			if nd == _ai_label:
				_ai_label = null
				_ai_item = {}
			nd.queue_free()
			_items.remove_at(i)

func _set_status(text: String, hold: float = 0.0) -> void:
	_status_hold = hold
	if _edit != null:
		_edit.placeholder_text = text if text != "" else "发弹幕，和白噪音向导聊聊…"
	if _btn != null:
		_btn.text = "…" if text != "" else "发送"