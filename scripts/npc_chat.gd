extends Control
## 弹幕互动模块：玩家在底部输入弹幕，MobileLLM-125M（LlmService）生成回复并以弹幕飘出
## 挂在公共 control_bar.gd 上，125 个场景自动生效；弹幕层不挡触摸，输入框区域让给键盘/按钮
## 质量兜底：MobileLLM-125M 是英文预训练小模型，中文生成偶尔复读/乱码；先校验，不合格就换预置中文话术，
## 保证玩家每次都能收到一句通顺的鼓励（接入 Qwen2.5-0.5B 等中文 GGUF 后校验通过率会自然提高，无需改代码）

const MenuScript := preload("res://scripts/menu.gd")
const NW_INDEX := "res://data/nw_index.json"

const LANE_TOP := 352.0
const LANE_STEP := 34.0
const LANE_BOTTOM_PAD := 196.0
const SPEED_NORMAL := 138.0
const SPEED_AI := 120.0
const MAX_DANMAKU := 8
const BTN_H := 34.0
const MARGIN_X := 24.0
const MARGIN_BOTTOM := 16.0
const MAX_TOKENS := 28

## 少样本示例里的助手回复；模型复读示例时判为无效
const EXAMPLE_REPLIES := [
	"你好呀，欢迎来到这片声音世界。",
	"辛苦了，坐下来听会儿声音吧。",
	"Hi there, welcome to the white noise world.",
	"Take a slow breath and rest for a while.",
]

const FALLBACKS := {
	"tired": [
		"累了就放慢脚步，让声音替你扛一会儿。",
		"辛苦啦，深呼吸，听一听周围的声音。",
		"走了这么久，先歇一歇吧，我陪着你。",
		"肩膀松一松，今晚不用那么用力。",
	],
	"sleep": [
		"睡不着也没关系，让白噪音轻轻哄你。",
		"夜深了，把心事交给声音，慢慢闭上眼睛。",
		"今晚先好好休息，明天的事明天再想。",
		"别着急，呼吸跟着声音慢下来就好。",
	],
	"comfort": [
		"别怕，我就在弹幕这头陪着你。",
		"难过的时候慢慢走，路会接住你的。",
		"一切都来得及，先照顾好现在的自己。",
		"你愿意说出来，已经很勇敢了。",
	],
	"hello": [
		"你好呀，欢迎来到这片声音世界。",
		"嗨，我在呢，发条弹幕和我聊聊吧。",
		"见到你真好，今晚想听点什么？",
		"你好，慢慢逛，我一直在。",
	],
	"thanks": [
		"不客气，能陪到你就好。",
		"该说谢谢的是我，谢谢你来这里。",
		"不用谢，愿你今晚心里暖暖的。",
	],
	"pretty": [
		"这里很美吧，多待一会儿再走。",
		"你发现了它最动人的一面。",
		"喜欢的话，就把这一刻记在心里。",
	],
	"encourage": [
		"加油，你比自己想的更厉害。",
		"一步一步来，你已经做得很好了。",
		"别急，慢一点也能到达想去的地方。",
		"相信自己，我一直在为你加油。",
	],
	"sound": [
		"把音量调到最舒服的位置，让声音包住你。",
		"每个路段的声音都不一样，慢慢听。",
		"闭上眼听一会儿，会有不一样的感觉。",
	],
	"generic": [
		"慢慢走，声音会陪你到下个路口。",
		"今晚的风很轻，适合放空一会儿。",
		"我在听呢，再多说一点也可以。",
		"走着走着，心里的杂音就小了。",
		"愿你被这片声音温柔以待。",
		"抬起手电照照看，前方还有惊喜。",
	],
}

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
var _ai_active := false
var _ai_elapsed := 0.0
var _ai_label: Label = null
var _ai_item: Dictionary = {}
var _ai_buf := ""
var _ai_token := 0
var _status_hold := 0.0

var _last_fallback := ""
var _title_cache := ""
var _title_scene := ""

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	font = SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei", "Noto Sans CJK SC", "SimHei", "Arial"])

	_build_input_row()
	_recompute_lanes()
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
	_spawn("我：" + text, false)
	# 正在生成上一轮就先停掉，按最新一条弹幕回复
	if LlmService.is_busy():
		LlmService.cancel()
	_drop_ai_label()
	_ai_token += 1
	_ai_active = true
	_ai_elapsed = 0.0
	_ai_buf = ""
	_set_status("AI 正在想…", 30.0)
	var prompt := _build_prompt(text)
	if "--debug-llm" in OS.get_cmdline_user_args():
		print("[chat] 发送：%s" % text)
	var ok := LlmService.start(prompt, MAX_TOKENS, 0.7, 0.9, 40, 1.25)
	if not ok:
		_finish_with_fallback(text, "启动失败")

func _build_prompt(user_text: String) -> String:
	var title := _scene_title()
	var short_title := title.split("·")[0].strip_edges()
	if short_title == "":
		short_title = "White Noise"
	# 中英双语少样本：玩家说中文就回中文，说英文就回英文，一条不超过 20 字/16 词
	return (
		"You are a gentle guide in a white noise game, walking with the player. "
		+ "Reply with ONE short warm sentence in the same language as the player's message. "
		+ "Chinese: at most 20 characters. English: at most 16 words.\n"
		+ "Scene: " + short_title + "\n"
		+ "Player: hello\nGuide: Hi there, welcome to the white noise world.\n"
		+ "Player: I am tired\nGuide: Take a slow breath and rest for a while.\n"
		+ "Player: 你好\nGuide: 你好呀，欢迎来到这片声音世界。\n"
		+ "Player: 今天好累\nGuide: 辛苦了，坐下来听会儿声音吧。\n"
		+ "Player: " + user_text + "\nGuide:"
	)

func _on_chunk(text: String) -> void:
	if not _enabled or not _ai_active or text == "":
		return
	_ai_buf += text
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
	var final_text := text.strip_edges()
	_ai_active = false
	_set_status("")
	if _is_valid_reply(final_text, _user_text):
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

## 回复质量校验：中英文都允许；过滤复读、乱码、照抄提示词、残缺标点等 MobileLLM 常见翻车
func _is_valid_reply(s: String, user_text: String) -> bool:
	if s.length() < 2 or s.length() > 96:
		return false
	var lower := s.to_lower().strip_edges()
	var u_lower := user_text.to_lower().strip_edges()
	if lower == u_lower:
		return false
	# 模型把提示词标签照抄出来
	for label in ["user:", "user：", "player:", "player：", "guide:", "guide：", "assistant:", "assistant：",
			"用户：", "用户:", "向导：", "向导:", "助手：", "助手:"]:
		if lower.begins_with(label):
			return false
	if s.ends_with("：") or s.ends_with(":") or s.ends_with("，") or s.ends_with(","):
		return false
	for ex in EXAMPLE_REPLIES:
		var ex_lower := str(ex).to_lower()
		if lower == ex_lower or lower.begins_with(ex_lower):
			return false
	var cjk := 0
	var ascii_letter := 0
	var word_count := 0
	var in_word := false
	var weird := 0
	var max_run := 1
	var run := 1
	var prev := -1
	var prev_alnum := false
	for i in s.length():
		var c := s.unicode_at(i)
		if c < 32 or c == 0x7f:
			return false
		var is_cjk := c >= 0x4e00 and c <= 0x9fff
		var is_letter := (c >= 65 and c <= 90) or (c >= 97 and c <= 122)
		var is_digit := c >= 48 and c <= 57
		var is_alnum := is_cjk or is_letter or is_digit
		if is_cjk:
			cjk += 1
		elif is_letter:
			ascii_letter += 1
		if (is_letter or is_digit) and not in_word:
			word_count += 1
		in_word = is_letter or is_digit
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
		if c == 0xfffd or (c >= 0x25a0 and c <= 0x25ff) or (c >= 0x3000 and c <= 0x303f and c != 0x3001 and c != 0x3002):
			weird += 1
	# 要么是中文（至少 2 个汉字），要么是英文（至少 2 个字母）
	if cjk < 2 and ascii_letter < 2:
		return false
	if max_run >= 3:
		return false
	if weird > 1:
		return false
	# 一大串没有空格的英文基本是乱码
	if cjk < 2 and ascii_letter > 18 and word_count < 2:
		return false
	return true

func _is_english(text: String) -> bool:
	var cjk := 0
	var letters := 0
	for i in text.length():
		var c := text.unicode_at(i)
		if c >= 0x4e00 and c <= 0x9fff:
			cjk += 1
		elif (c >= 65 and c <= 90) or (c >= 97 and c <= 122):
			letters += 1
	return letters > cjk

func _drop_ai_label() -> void:
	if _ai_label != null and is_instance_valid(_ai_label):
		_ai_label.queue_free()
	for i in range(_items.size() - 1, -1, -1):
		if _items[i].get("sticky", false) or _items[i].get("node", null) == _ai_label:
			_items.remove_at(i)
	_ai_label = null
	_ai_item = {}

## 本地兜底话术：玩家说中文回中文，说英文回英文；按关键词选类别，避免连续重复
func _pick_fallback(user_text: String) -> String:
	var english := _is_english(user_text)
	var key := "generic"
	var t := user_text.to_lower()
	if english:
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
	else:
		if _has_any(t, ["累", "困", "疲", "辛苦", "乏"]):
			key = "tired"
		elif _has_any(t, ["睡", "失眠", "晚安", "夜", "梦"]):
			key = "sleep"
		elif _has_any(t, ["难过", "伤心", "害怕", "怕", "焦虑", "烦", "压力", "哭", "孤单", "孤独"]):
			key = "comfort"
		elif _has_any(t, ["你好", "嗨", "hi", "hello", "在吗", "哈喽"]):
			key = "hello"
		elif _has_any(t, ["谢谢", "感谢", "多谢"]):
			key = "thanks"
		elif _has_any(t, ["好看", "漂亮", "美", "喜欢", "好听"]):
			key = "pretty"
		elif _has_any(t, ["加油", "考试", "工作", "努力", "坚持", "打气"]):
			key = "encourage"
		elif _has_any(t, ["声音", "音乐", "听", "预设", "调音", "音量", "白噪音"]):
			key = "sound"
	var table: Dictionary = FALLBACKS_EN if english else FALLBACKS
	var pool: Array = table.get(key, table["generic"])
	var line := ""
	for attempt in 4:
		var cand: String = str(pool[randi() % pool.size()])
		if cand != _last_fallback:
			line = cand
			break
	if line == "":
		line = str(pool[0])
	# 中文通用池偶尔带上当前场景名，更有代入感
	if not english and key == "generic" and randf() < 0.45:
		var full := _scene_title()
		if full != "" and not line.contains("「"):
			line = "「" + full + "」里，" + line
	_last_fallback = line
	return line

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
	var msg := "欢迎来到「%s」，发条弹幕和我聊聊吧。" % title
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