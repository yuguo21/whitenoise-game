extends Control
## 宠物对话模块（原 AI 弹幕模块，与宠物模块整合为一个功能）
## 玩家在底部输入框发消息，本地组件模型（Qwen3-0.6B，LlmService）生成回复，
## 由场景里的宠物用头顶对话框回复玩家（淡入淡出，见 pet.gd / pet_bubble.gd），不再是弹幕飘过
## 挂在公共 control_bar.gd 上，125 个场景自动生效；输入框区域让给键盘/按钮，其余不挡触摸
## 模型能力：prompt_format = "qwen3"，能读中文，中文直连模型不翻译，
## 回复语言跟随玩家（说中文回中文、说英文回英文）；不等时、不设超时、没有本地保底话术，一直等到模型回答完

const PetData := preload("res://scripts/pet_service.gd")
const BTN_H := 34.0
const MARGIN_X := 24.0
const MARGIN_BOTTOM := 16.0
## 还原千问3-0.6B 原始用法：不带提示词后回复可能更长（讲故事等），输出上限 1024 token，避免半句截断
const MAX_TOKENS := 1024
## 等模型回复不设时长上限：一直等到模型生成结束（LlmService 的 finished / failed 信号）
## 原始回复长度上限（字符）：不再限定 10~16 字一句话，模型说多长就原样显示（2048 与 1024 token 上限匹配）
const MAX_REPLY_CHARS := 2048
const PLACEHOLDER := "和宠物说点什么…"
## 聊天记录持久化：存在手机应用私有目录，重启不丢；最多保留最近 LOG_MAX_ROUNDS 轮
const LOG_PATH := "user://chat_history.json"
const LOG_MAX_ROUNDS := 300
const LOG_SCROLL_H := 220.0
## 聊天记录字号：小（默认，即原来的字号）/ 中 / 大；选择结果存在本地
const LOG_FS_PATH := "user://chat_prefs.json"
const LOG_FS_SMALL := 13
const LOG_FS_MEDIUM := 16
const LOG_FS_LARGE := 20
const LOG_FS_LABELS := {"small": "小", "medium": "中", "large": "大"}
## 玩家自定义人设：四种宠物各一份，存在本地 JSON；聊天时作为 system 消息发给模型，留空则退回裸聊天
const PERSONA_PATH := "user://persona.json"
const PERSONA_MAX_CHARS := 300
const PERSONA_PLACEHOLDER := "例如：你是豆豆，一只陪玩家夜里散步的小狗。说话短、口语，句尾常带「汪！」，不讲大道理，玩家累了先安慰。"
const PERSONA_HINT_DEFAULT := "写给这只宠物的人设，聊天时会作为系统设定发给模型；留空则按原始方式聊天。"

var font: SystemFont
var _edit: LineEdit
var _btn: Button
var _input_row: HBoxContainer

# 聊天记录面板
var _log: Array = []          # [{"t": unix, "pet": "dog", "u": 玩家原话, "a": 宠物回复}]
var _log_btn: Button
var _log_panel: PanelContainer
var _log_scroll: ScrollContainer
var _log_list: VBoxContainer
var _log_open := false
var _log_clear_btn: Button
var _log_clear_armed := 0.0
var _log_wrap_w := 0.0
var _log_fs_key := "small"
var _log_size_btns: Dictionary = {}
var _pending_idx := -1       # 当前正在生成的那一轮在 _log 里的下标（-1 表示没有）
var _last_stream_save_ms := 0
var _last_stream_scroll_ms := 0

# 人设面板
var _personas: Dictionary = {}   # {"dog": "...", "cat": "...", "pig": "...", "deer": "..."}
var _persona_btn: Button
var _persona_panel: PanelContainer
var _persona_title: Label
var _persona_edit: TextEdit
var _persona_hint: Label
var _persona_open := false

var _enabled := false
var _greeted := false
var _user_text := ""
var _model_text := ""  # 实际喂给模型的文本（qwen3 下就是玩家原文）
var _ai_active := false
var _ai_buf := ""
var _ai_token := 0
var _status_hold := 0.0

var _cry_emitted := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	font = SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei", "Noto Sans CJK SC", "SimHei", "Arial"])

	_load_log()
	_load_log_prefs()
	_load_personas()
	_build_input_row()
	LlmService.chunk.connect(_on_chunk)
	LlmService.finished.connect(_on_finished)
	LlmService.failed.connect(_on_failed)
	PetService.changed.connect(_on_pet_changed)

	# 宠物模块模式：没下载模型组件（或宠物被关闭）时整个输入行隐藏，不影响正常游戏
	_enabled = _want_enabled()
	visible = _enabled
	# 调试：--chat:你好 自动发一条消息并走完整回复流程
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--chat:") and _enabled:
			_debug_auto_send(a.substr("--chat:".length()))
	# 进场景后宠物先打个招呼
	call_deferred("_greet")

func _want_enabled() -> bool:
	if str(PetService.pet_id) == "":
		return false
	return LlmService.is_component_ready() or bool(PetService.force_show)

func is_enabled() -> bool:
	return _enabled

func set_enabled(on: bool) -> void:
	if _enabled == on:
		return
	_enabled = on
	visible = on
	if not on:
		_close_log_panel()
		_close_persona_panel()
		if _edit != null and _edit.has_focus():
			_edit.release_focus()
		LlmService.typing = false
		DisplayServer.virtual_keyboard_hide()
		_ai_token += 1
		_abort_pending_round()
		if _ai_active:
			_ai_active = false
			LlmService.cancel()
		var pet := _pet()
		if pet != null and pet.has_method("cancel_speech"):
			pet.cancel_speech()
		_set_status("")
	else:
		if not _greeted:
			_greet()

func _on_pet_changed() -> void:
	_close_log_panel()
	_close_persona_panel()
	var on := _want_enabled()
	set_enabled(on)
	if on:
		_announce()

func _exit_tree() -> void:
	LlmService.typing = false
	_abort_pending_round()
	if _ai_active:
		_ai_active = false
		LlmService.cancel()

func _build_input_row() -> void:
	_input_row = HBoxContainer.new()
	_input_row.add_theme_constant_override("separation", 8)
	_input_row.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_input_row)

	_edit = LineEdit.new()
	_edit.placeholder_text = PLACEHOLDER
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

	_persona_btn = Button.new()
	_persona_btn.text = "人设"
	_persona_btn.tooltip_text = "给这只宠物写一份属于你的人设"
	_persona_btn.focus_mode = Control.FOCUS_NONE
	_persona_btn.custom_minimum_size = Vector2(46.0, BTN_H)
	_persona_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_persona_btn.add_theme_font_override("font", font)
	_persona_btn.add_theme_font_size_override("font_size", 14)
	_persona_btn.add_theme_stylebox_override("normal", _sb(Color(0.08, 0.12, 0.17, 0.84), Color(0.28, 0.38, 0.50, 0.90), 8.0, 4.0))
	_persona_btn.add_theme_stylebox_override("hover", _sb(Color(0.12, 0.20, 0.28, 0.94), Color(0.45, 0.68, 0.92, 0.95), 8.0, 4.0))
	_persona_btn.add_theme_stylebox_override("pressed", _sb(Color(0.16, 0.30, 0.44, 0.96), Color(0.62, 0.86, 1.0), 8.0, 4.0))
	_persona_btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_persona_btn.add_theme_color_override("font_color", Color(0.90, 0.96, 1.0))
	_persona_btn.pressed.connect(_on_persona_pressed)
	_input_row.add_child(_persona_btn)

	_log_btn = Button.new()
	_log_btn.text = "记录"
	_log_btn.tooltip_text = "看看你和宠物都说了什么"
	_log_btn.focus_mode = Control.FOCUS_NONE
	_log_btn.custom_minimum_size = Vector2(46.0, BTN_H)
	_log_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_log_btn.add_theme_font_override("font", font)
	_log_btn.add_theme_font_size_override("font_size", 14)
	_log_btn.add_theme_stylebox_override("normal", _sb(Color(0.08, 0.12, 0.17, 0.84), Color(0.28, 0.38, 0.50, 0.90), 8.0, 4.0))
	_log_btn.add_theme_stylebox_override("hover", _sb(Color(0.12, 0.20, 0.28, 0.94), Color(0.45, 0.68, 0.92, 0.95), 8.0, 4.0))
	_log_btn.add_theme_stylebox_override("pressed", _sb(Color(0.16, 0.30, 0.44, 0.96), Color(0.62, 0.86, 1.0), 8.0, 4.0))
	_log_btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_log_btn.add_theme_color_override("font_color", Color(0.90, 0.96, 1.0))
	_log_btn.pressed.connect(_on_log_pressed)
	_input_row.add_child(_log_btn)

	_btn = Button.new()
	_btn.text = "发送"
	_btn.focus_mode = Control.FOCUS_NONE
	_btn.custom_minimum_size = Vector2(60.0, BTN_H)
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

	_build_log_panel()
	_build_persona_panel()

func _build_persona_panel() -> void:
	_persona_panel = PanelContainer.new()
	_persona_panel.visible = false
	_persona_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.07, 0.10, 0.95)
	sb.border_color = Color(0.30, 0.44, 0.60, 0.90)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 12.0
	sb.content_margin_right = 12.0
	sb.content_margin_top = 10.0
	sb.content_margin_bottom = 10.0
	_persona_panel.add_theme_stylebox_override("panel", sb)
	add_child(_persona_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	_persona_panel.add_child(vb)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	vb.add_child(head)
	_persona_title = Label.new()
	_persona_title.text = "宠物人设"
	_persona_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_persona_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_persona_title.add_theme_font_override("font", font)
	_persona_title.add_theme_font_size_override("font_size", 15)
	_persona_title.add_theme_color_override("font_color", Color(0.62, 0.84, 1.0))
	head.add_child(_persona_title)
	var close_btn := _make_small_btn("关闭", "", 56.0)
	close_btn.pressed.connect(_on_persona_close_pressed)
	head.add_child(close_btn)

	_persona_hint = Label.new()
	_persona_hint.text = PERSONA_HINT_DEFAULT
	_persona_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_persona_hint.add_theme_font_override("font", font)
	_persona_hint.add_theme_font_size_override("font_size", 12)
	_persona_hint.add_theme_color_override("font_color", Color(0.62, 0.70, 0.80))
	vb.add_child(_persona_hint)

	_persona_edit = TextEdit.new()
	_persona_edit.placeholder_text = PERSONA_PLACEHOLDER
	_persona_edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_persona_edit.custom_minimum_size = Vector2(240.0, 120.0)
	_persona_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_persona_edit.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_persona_edit.focus_mode = Control.FOCUS_ALL
	_persona_edit.mouse_default_cursor_shape = Control.CURSOR_IBEAM
	_persona_edit.add_theme_font_override("font", font)
	_persona_edit.add_theme_font_size_override("font_size", 14)
	_persona_edit.add_theme_color_override("font_color", Color(0.92, 0.95, 1.0))
	_persona_edit.add_theme_color_override("font_placeholder_color", Color(0.55, 0.63, 0.74, 0.95))
	_persona_edit.add_theme_color_override("caret_color", Color(0.62, 0.84, 1.0))
	_persona_edit.add_theme_stylebox_override("normal", _sb(Color(0.06, 0.075, 0.10, 0.90), Color(0.24, 0.30, 0.38, 0.90), 10.0, 6.0))
	_persona_edit.add_theme_stylebox_override("focus", _sb(Color(0.07, 0.09, 0.125, 0.95), Color(0.42, 0.72, 0.96, 0.95), 10.0, 6.0))
	_persona_edit.focus_entered.connect(_on_persona_focus)
	_persona_edit.focus_exited.connect(_on_persona_blur)
	_persona_edit.text_changed.connect(_on_persona_text_changed)
	vb.add_child(_persona_edit)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	vb.add_child(row)
	var clear_btn := _make_small_btn("清空", "清掉输入框里的内容，再点保存才会生效", 56.0)
	clear_btn.pressed.connect(_on_persona_clear_pressed)
	row.add_child(clear_btn)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(spacer)
	var save_btn := _make_small_btn("保存", "保存这只宠物的人设", 68.0)
	save_btn.pressed.connect(_on_persona_save_pressed)
	row.add_child(save_btn)

func _build_log_panel() -> void:
	_log_panel = PanelContainer.new()
	_log_panel.visible = false
	_log_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.07, 0.10, 0.95)
	sb.border_color = Color(0.30, 0.44, 0.60, 0.90)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 12.0
	sb.content_margin_right = 12.0
	sb.content_margin_top = 10.0
	sb.content_margin_bottom = 10.0
	_log_panel.add_theme_stylebox_override("panel", sb)
	add_child(_log_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	_log_panel.add_child(vb)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	vb.add_child(head)
	var title := Label.new()
	title.text = "聊天记录"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", font)
	title.add_theme_font_size_override("font_size", 15)
	title.add_theme_color_override("font_color", Color(0.62, 0.84, 1.0))
	head.add_child(title)
	# 字号切换：小 / 中 / 大（当前选中的按钮高亮）
	for key in ["small", "medium", "large"]:
		var sb_btn := _make_small_btn(str(LOG_FS_LABELS[key]), "聊天记录字号：" + str(LOG_FS_LABELS[key]), 34.0)
		sb_btn.pressed.connect(_on_log_size_pressed.bind(key))
		head.add_child(sb_btn)
		_log_size_btns[key] = sb_btn
	_style_log_size_btns()
	_log_clear_btn = _make_small_btn("清空", "点两次清空全部聊天记录", 60.0)
	_log_clear_btn.pressed.connect(_on_log_clear_pressed)
	head.add_child(_log_clear_btn)
	var close_btn := _make_small_btn("关闭", "", 48.0)
	close_btn.pressed.connect(_on_log_close_pressed)
	head.add_child(close_btn)

	_log_scroll = ScrollContainer.new()
	_log_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_log_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_log_scroll.custom_minimum_size = Vector2(240.0, LOG_SCROLL_H)
	vb.add_child(_log_scroll)

	_log_list = VBoxContainer.new()
	_log_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_log_list.add_theme_constant_override("separation", 3)
	_log_scroll.add_child(_log_list)

func _make_small_btn(label: String, tip: String, min_w: float) -> Button:
	var b := Button.new()
	b.text = label
	b.tooltip_text = tip
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(min_w, BTN_H)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", font)
	b.add_theme_font_size_override("font_size", 13)
	b.add_theme_stylebox_override("normal", _sb(Color(0.08, 0.12, 0.17, 0.84), Color(0.28, 0.38, 0.50, 0.90), 6.0, 6.0))
	b.add_theme_stylebox_override("hover", _sb(Color(0.12, 0.20, 0.28, 0.94), Color(0.45, 0.68, 0.92, 0.95), 6.0, 6.0))
	b.add_theme_stylebox_override("pressed", _sb(Color(0.16, 0.30, 0.44, 0.96), Color(0.62, 0.86, 1.0), 8.0, 6.0))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_color_override("font_color", Color(0.90, 0.96, 1.0))
	return b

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

func _process(dt: float) -> void:
	if not _enabled:
		return
	_layout_row()
	# 生成过程中每 0.4 秒把正在流出来的半句落一次盘，应用被系统杀掉也不丢
	if _pending_idx >= 0 and _pending_idx < _log.size():
		var item: Dictionary = _log[_pending_idx]
		var now_ms := Time.get_ticks_msec()
		if bool(item.get("pending", false)) and str(item.get("a", "")) != "" and now_ms - _last_stream_save_ms >= 400:
			_last_stream_save_ms = now_ms
			_save_log()
	if _status_hold > 0.0:
		_status_hold -= dt
		if _status_hold <= 0.0 and not _ai_active:
			_set_status("")
	if _log_clear_armed > 0.0:
		_log_clear_armed -= dt
		if _log_clear_armed <= 0.0 and _log_clear_btn != null:
			_log_clear_btn.text = "清空"

func _layout_row() -> void:
	# 竖屏 720x1280：输入行横跨大部分屏宽，放在底部按钮条（功能按钮那一排）上面一行，避免和它重叠
	var w := clampf(size.x - MARGIN_X * 2.0, 320.0, 660.0)
	# 手机端软键盘弹出后把输入框顶到键盘上方，避免输入时看不见自己打的字
	var kb := 0.0
	if LlmService.typing:
		kb = float(DisplayServer.virtual_keyboard_get_height())
		# 键盘高度是屏幕物理像素，换算成 Control 所在画布坐标
		var screen_h := float(DisplayServer.window_get_size().y)
		if screen_h > 0.0 and size.y > 0.0 and absf(screen_h - size.y) > 1.0:
			kb *= size.y / screen_h
	var base_y := size.y - MARGIN_BOTTOM - BTN_H - 8.0 - BTN_H
	var y := maxf(8.0, base_y - kb)
	var x := MARGIN_X if kb > 0.0 else (size.x - w) * 0.5
	_input_row.size = Vector2(w, BTN_H)
	_input_row.position = Vector2(x, y)
	# 聊天记录面板贴着输入行上方，和输入行同宽，最大高度不超过屏幕的 60%
	if _log_panel != null and _log_open:
		var pw := w
		var avail := maxf(120.0, y - 16.0)
		var ph := minf(avail, maxf(LOG_SCROLL_H + 62.0, size.y * 0.6))
		_log_scroll.custom_minimum_size = Vector2(maxf(200.0, pw - 24.0), maxf(80.0, ph - 62.0))
		_log_panel.custom_minimum_size = Vector2(pw, 0.0)
		_log_panel.size = Vector2(pw, ph)
		_log_panel.position = Vector2(x, maxf(8.0, y - ph - 8.0))
		var wrap_w := maxf(180.0, pw - 44.0)
		if absf(wrap_w - _log_wrap_w) > 1.0:
			_log_wrap_w = wrap_w
			_apply_log_wrap()
	# 人设面板和聊天记录面板占同一个位置：贴着输入行上方、同宽
	if _persona_panel != null and _persona_open:
		var pw := w
		var avail := maxf(150.0, y - 16.0)
		# 先按输入框最小高度量出面板自身（标题/提示/按钮）占多高，再把剩余高度都给输入框，
		# 这样面板底边始终贴在输入行上方，不会盖住输入行
		var ew := maxf(200.0, pw - 24.0)
		_persona_edit.custom_minimum_size = Vector2(ew, 64.0)
		var min_h := _persona_panel.get_combined_minimum_size().y
		var ph := clampf(320.0, min_h, maxf(min_h, avail))
		_persona_edit.custom_minimum_size = Vector2(ew, 64.0 + maxf(0.0, ph - min_h))
		_persona_panel.custom_minimum_size = Vector2(pw, 0.0)
		_persona_panel.size = Vector2(pw, ph)
		_persona_panel.position = Vector2(x, maxf(8.0, y - ph - 8.0))

## 给 touch_pad / control_bar 判断触点是否落在输入框/发送按钮/聊天记录面板上
func blocks(pos: Vector2) -> bool:
	if not _enabled or _input_row == null:
		return false
	if _log_panel != null and _log_open and _log_panel.get_global_rect().has_point(pos):
		return true
	if _persona_panel != null and _persona_open and _persona_panel.get_global_rect().has_point(pos):
		return true
	return _input_row.get_global_rect().grow(4.0).has_point(pos)

func _on_edit_focus() -> void:
	if _enabled:
		LlmService.typing = true

func _on_edit_blur() -> void:
	LlmService.typing = false

func _input(event: InputEvent) -> void:
	if _enabled and event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		if _log_open:
			_close_log_panel()
			get_viewport().set_input_as_handled()
			return
		if _persona_open:
			_close_persona_panel()
			get_viewport().set_input_as_handled()
			return
	# 手机端：点输入框以外的地方收起键盘并释放焦点（这一次触摸继续交给摇杆/按钮）
	if not _enabled or not LlmService.typing:
		return
	if event is InputEventScreenTouch and event.pressed:
		var in_ui := _input_row != null and _input_row.get_global_rect().grow(6.0).has_point(event.position)
		if not in_ui and _persona_panel != null and _persona_open and _persona_panel.get_global_rect().has_point(event.position):
			in_ui = true
		if not in_ui:
			if _edit != null:
				_edit.release_focus()
			if _persona_edit != null:
				_persona_edit.release_focus()
			LlmService.typing = false
			DisplayServer.virtual_keyboard_hide()
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		if _edit != null:
			_edit.release_focus()
		if _persona_edit != null:
			_persona_edit.release_focus()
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
	# 上一轮还在生成：先把玩家原话和已生成的半句存进聊天记录，再按最新一条消息回复
	_abort_pending_round()
	_user_text = text
	_model_text = ""
	_cry_emitted = false
	# 上一轮还在生成就先停掉，按最新一条消息回复
	if LlmService.is_busy():
		LlmService.cancel()
	_ai_token += 1
	_ai_active = false
	_ai_buf = ""
	# 中文消息原样直连模型，不做翻译
	var raw := _clean_input(text)
	if raw == "":
		_set_status("")
		return
	_start_generation(raw, text)

func _start_generation(model_input: String, original_text: String) -> void:
	_user_text = original_text
	_model_text = model_input
	_ai_active = true
	_ai_buf = ""
	# 先把玩家这一句立刻记进聊天记录并落盘，再开始生成；回复完成后原地补上
	_begin_log_round()
	# 不设倒计时：状态一直显示到模型回答完，或者启动/推理失败为止
	_set_status("宠物正在想…")
	var pet := _pet()
	if pet != null and pet.has_method("chat_reset"):
		pet.chat_reset()
	var prompt := _build_prompt(model_input)
	if "--debug-llm" in OS.get_cmdline_user_args():
		print("[chat] 发送给模型：%s" % model_input)
	# start 失败时 LlmService 会同步发出 failed 信号，由 _on_failed 结束等待；不做本地兜底回复
	LlmService.start(prompt, MAX_TOKENS)

## 千问3-0.6B 官方 ChatML：玩家给这只宠物写了人设就作为 system 消息带上（每轮都带，模型本身无跨轮状态），
## 没写人设则是裸聊天（只发玩家原话）；assistant 后空 think 块保持关闭思考模式，直接出正文
func _build_prompt(user_text: String) -> String:
	var persona := _persona_for(str(PetService.pet_id))
	var sys := ""
	if persona != "":
		sys = "<|im_start|>system\n" + persona + "<|im_end|>\n"
	return sys + "<|im_start|>user\n" + user_text + "<|im_end|>\n<|im_start|>assistant\n<think>\n\n</think>\n\n"

func _on_chunk(text: String) -> void:
	if not _enabled or not _ai_active or text == "":
		return
	_ai_buf += text
	var shown := _visible_text(_ai_buf)
	_check_ai_cry(shown)
	# 不限语种，只挡对话模板标记；换行/制表等控制符在气泡里显示成空格（长回复可跨段）
	var clean := _stream_clean(shown)
	if clean == "":
		return
	# 边生成边补到聊天记录里，打开记录面板或中途退出也不会丢
	_update_pending_stream(clean)
	var pet := _pet()
	if pet != null and pet.has_method("chat_stream"):
		pet.chat_stream(clean)

func _on_finished(text: String) -> void:
	if not _enabled or not _ai_active:
		return
	if text.strip_edges() == "":
		_ai_active = false
		_end_no_reply("模型返回空回复")
		return
	_check_ai_cry(_visible_text(text))
	var final_text := _normalize_reply(text.strip_edges())
	_ai_active = false
	_set_status("")
	if _is_valid_reply(final_text, _model_text):
		LlmService._log("模型回复通过校验：%s" % final_text)
		if "--debug-llm" in OS.get_cmdline_user_args():
			print("[chat] 模型回复：%s" % final_text)
		# 先把完整回复写进聊天记录并落盘，再让宠物气泡显示，避免界面异常影响记录
		_record_round(final_text)
		var pet := _pet()
		if pet != null and pet.has_method("chat_finish"):
			pet.chat_finish(final_text)
	else:
		_end_no_reply("回复未通过校验：%s" % final_text)

func _on_failed(reason: String) -> void:
	if not _enabled or not _ai_active:
		return
	_ai_active = false
	_end_no_reply("模型调用失败：%s" % reason)

## 模型没给出可用回复时（启动失败 / 推理失败 / 回复未通过校验）：结束等待，不输出本地保底话术；
## 这一轮已经记录的玩家原话和已生成的半句保留在聊天记录里，不会整轮消失
func _end_no_reply(reason: String) -> void:
	_ai_active = false
	_abort_pending_round()
	LlmService._log("本轮无回复：" + reason)
	if "--debug-llm" in OS.get_cmdline_user_args():
		print("[chat] 本轮无回复：%s" % reason)
	var pet := _pet()
	if pet != null and pet.has_method("cancel_speech"):
		pet.cancel_speech()
	_set_status("")

## 回复质量校验：不限语种，只挡复读、模板标记、照抄提示词、连字乱码、残缺标点
func _is_valid_reply(s: String, user_text: String) -> bool:
	return _is_valid_reply_any(s, user_text)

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
	if s.length() < 2 or s.length() > MAX_REPLY_CHARS:
		return false
	var lower := s.to_lower().strip_edges()
	var u_lower := user_text.to_lower().strip_edges()
	if u_lower != "" and lower == u_lower:
		return false
	if lower.contains("<|") or lower.contains("<think") or lower.contains("im_start") or lower.contains("im_end"):
		return false
	for label in ["user:", "user：", "player:", "player：", "guide:", "guide：", "assistant:", "assistant：",
			"用户：", "用户:", "玩家：", "玩家:", "向导：", "向导:", "助手：", "助手:", "场景：", "场景:",
			"小狗：", "小狗:", "小猫：", "小猫:", "小猪：", "小猪:", "小鹿：", "小鹿:"]:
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

func _normalize_reply(s: String) -> String:
	return _normalize_reply_any(s)

## 当前场景里的宠物节点（由 control_bar.gd 创建，加入 "pet" 组）
func _pet() -> Node:
	if not is_inside_tree():
		return null
	var n := get_tree().get_first_node_in_group("pet")
	if n != null and is_instance_valid(n):
		return n
	return null

func _scene_path() -> String:
	var sc := get_tree().current_scene
	if sc != null:
		return sc.scene_file_path
	return ""

## 进场景后宠物打个招呼（头顶气泡，淡入淡出）
func _greet() -> void:
	if not _enabled or _greeted:
		return
	_greeted = true
	await get_tree().create_timer(1.0).timeout
	if not is_inside_tree() or not _enabled:
		return
	_announce()

func _announce() -> void:
	var pet := _pet()
	if pet == null or not pet.has_method("say") or not _enabled:
		return
	if pet.has_method("is_speaking") and bool(pet.is_speaking()):
		return
	var info: Dictionary = PetData.PETS.get(str(PetService.pet_id), {})
	var msg := str(info.get("greet", "你好呀，有什么想说的吗？"))
	if "--debug-llm" in OS.get_cmdline_user_args():
		print("[chat] 场景标题：%s，宠物：%s" % [PetService.scene_title_for(_scene_path()), str(PetService.pet_id)])
	pet.say(msg)

func _debug_auto_send(text: String) -> void:
	await get_tree().create_timer(1.0).timeout
	if not is_inside_tree() or not _enabled:
		return
	if _edit != null:
		_edit.text = text
	_submit()

func _set_status(text: String, hold: float = 0.0) -> void:
	_status_hold = hold
	if _edit != null:
		_edit.placeholder_text = text if text != "" else PLACEHOLDER
	if _btn != null:
		_btn.text = "…" if text != "" else "发送"

# ---------- 玩家自定义人设：按宠物分别保存 + 编辑面板 ----------

func _load_personas() -> void:
	_personas.clear()
	if not FileAccess.file_exists(PERSONA_PATH):
		return
	var f := FileAccess.open(PERSONA_PATH, FileAccess.READ)
	if f == null:
		return
	var txt := f.get_as_text()
	f.close()
	var j := JSON.new()
	if j.parse(txt) != OK or typeof(j.data) != TYPE_DICTIONARY:
		return
	var src = j.data.get("personas", {})
	if typeof(src) != TYPE_DICTIONARY:
		return
	for pid in src.keys():
		var v := str(src[pid]).strip_edges()
		if v != "":
			_personas[str(pid)] = v.substr(0, PERSONA_MAX_CHARS)

func _save_personas() -> void:
	var f := FileAccess.open(PERSONA_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({"version": 1, "personas": _personas}))
	f.close()

## 当前这只宠物的人设文本；没设置返回空串
func _persona_for(pet_id: String) -> String:
	if pet_id == "":
		return ""
	return str(_personas.get(pet_id, "")).strip_edges()

func _persona_pet_name(pet_id: String) -> String:
	var info: Dictionary = PetData.PETS.get(pet_id, {})
	return str(info.get("name", "宠物"))

func _on_persona_pressed() -> void:
	if _persona_open:
		_close_persona_panel()
		return
	_close_log_panel()
	if _edit != null:
		_edit.release_focus()
	LlmService.typing = false
	DisplayServer.virtual_keyboard_hide()
	var pid := str(PetService.pet_id)
	_persona_open = true
	if _persona_title != null:
		_persona_title.text = _persona_pet_name(pid) + "的人设"
	if _persona_edit != null:
		_persona_edit.text = str(_personas.get(pid, ""))
		_persona_edit.release_focus()
	if _persona_hint != null:
		_persona_hint.text = PERSONA_HINT_DEFAULT
	if _persona_panel != null:
		_persona_panel.visible = true

func _close_persona_panel() -> void:
	_persona_open = false
	if _persona_edit != null and _persona_edit.has_focus():
		_persona_edit.release_focus()
	if _persona_panel != null:
		_persona_panel.visible = false

func _on_persona_close_pressed() -> void:
	_close_persona_panel()

func _on_persona_focus() -> void:
	if _enabled:
		LlmService.typing = true

func _on_persona_blur() -> void:
	# 输入框还拿着焦点时不要误关键盘状态
	if _edit == null or not _edit.has_focus():
		LlmService.typing = false

func _on_persona_text_changed() -> void:
	if _persona_hint != null:
		if _persona_edit != null and _persona_edit.text.length() > PERSONA_MAX_CHARS:
			_persona_hint.text = "最多 %d 字，保存时会截掉多余的。" % PERSONA_MAX_CHARS
		else:
			_persona_hint.text = "改好了记得点「保存」才生效。"

func _on_persona_clear_pressed() -> void:
	if _persona_edit != null:
		_persona_edit.text = ""
	if _persona_hint != null:
		_persona_hint.text = "已清空输入框；点「保存」后这只宠物就不再带人设。"

func _on_persona_save_pressed() -> void:
	var pid := str(PetService.pet_id)
	if pid == "" or _persona_edit == null:
		return
	var text := _persona_edit.text.strip_edges()
	if text.length() > PERSONA_MAX_CHARS:
		text = text.substr(0, PERSONA_MAX_CHARS).strip_edges()
		_persona_edit.text = text
	if text == "":
		_personas.erase(pid)
	else:
		_personas[pid] = text
	_save_personas()
	if _persona_hint != null:
		_persona_hint.text = ("已保存「%s」的人设。" % _persona_pet_name(pid)) if text != "" else "已清空人设，这只宠物将按原始方式聊天。"

# ---------- 聊天记录：持久化 + 查看面板 ----------

## 流式文本清洗：控制符转空格，挡对话模板标记
func _stream_clean(shown: String) -> String:
	var clean := ""
	for i in shown.length():
		var c := shown.unicode_at(i)
		if c == 9 or c == 10 or c == 13:
			clean += " "
		elif c >= 32:
			clean += char(c)
	if clean.contains("<|") or clean.contains("im_start"):
		return ""
	return clean.strip_edges()

func _visible_stream_clean() -> String:
	if _ai_buf == "":
		return ""
	return _stream_clean(_visible_text(_ai_buf))

## 玩家发出消息时先建一条记录（pending=true），保证立刻能落盘、能在面板看到
func _begin_log_round() -> void:
	if _pending_idx >= 0:
		_abort_pending_round()
	var u := _user_text.strip_edges()
	if u == "":
		_pending_idx = -1
		return
	_log.append({
		"t": int(Time.get_unix_time_from_system()),
		"pet": str(PetService.pet_id),
		"u": u.substr(0, 120),
		"a": "",
		"pending": true,
	})
	while _log.size() > LOG_MAX_ROUNDS:
		_log.pop_front()
	_pending_idx = _log.size() - 1
	_last_stream_save_ms = Time.get_ticks_msec()
	_last_stream_scroll_ms = _last_stream_save_ms
	_save_log()
	if _log_open:
		_refresh_log_panel(true)

## 生成过程中把已经流出来的文字写进当前这条记录，面板开着时同步刷新最后一行
func _update_pending_stream(clean: String) -> void:
	if _pending_idx < 0 or _pending_idx >= _log.size():
		return
	var item: Dictionary = _log[_pending_idx]
	if not bool(item.get("pending", false)):
		return
	item["a"] = clean.substr(0, MAX_REPLY_CHARS)
	if _log_open:
		_update_pending_log_label()
		var now := Time.get_ticks_msec()
		if now - _last_stream_scroll_ms >= 400:
			_last_stream_scroll_ms = now
			_scroll_log_to_bottom()

## 把内存里正在生成的半句同步进当前记录（打开记录面板 / 取消 / 退出场景时用）
func _sync_pending_from_stream() -> void:
	if _pending_idx < 0 or _pending_idx >= _log.size():
		return
	var item: Dictionary = _log[_pending_idx]
	if not bool(item.get("pending", false)):
		return
	var clean := _visible_stream_clean()
	if clean != "":
		item["a"] = clean.substr(0, MAX_REPLY_CHARS)

## 只改聊天记录面板里最后一条的宠物回复文字，不重建列表
func _update_pending_log_label() -> void:
	if _log_list == null or _pending_idx < 0 or _pending_idx >= _log.size():
		return
	var item: Dictionary = _log[_pending_idx]
	var children := _log_list.get_children()
	for i in range(children.size() - 1, -1, -1):
		var box = children[i]
		if box is VBoxContainer and box.get_child_count() >= 2:
			var lb = box.get_child(1)
			if lb is Label:
				var info: Dictionary = PetData.PETS.get(str(item.get("pet", "dog")), {})
				var pet_name := str(info.get("name", "宠物"))
				var reply := str(item.get("a", "")).strip_edges()
				if reply == "":
					reply = "…"
				lb.text = pet_name + "：" + reply
				break

## 结束当前这条 pending 记录：有完整回复就覆盖，否则保留已生成的半句
func _finalize_pending_round(reply: String) -> void:
	if _pending_idx < 0 or _pending_idx >= _log.size():
		_pending_idx = -1
		return
	var item: Dictionary = _log[_pending_idx]
	var a := reply.strip_edges()
	if a != "":
		item["a"] = a.substr(0, MAX_REPLY_CHARS)
	item.erase("pending")
	_pending_idx = -1
	_save_log()
	if _log_open:
		_refresh_log_panel(true)

## 中断当前生成（切宠物、切场景、退省电、后台、发新消息）时先把这一轮保存下来
func _abort_pending_round() -> void:
	if _pending_idx < 0:
		return
	_sync_pending_from_stream()
	_finalize_pending_round("")

## 把本题玩家原话和宠物回复写进内存与 user://chat_history.json
func _record_round(reply: String) -> void:
	var a := reply.strip_edges()
	if _pending_idx >= 0 and _pending_idx < _log.size():
		_finalize_pending_round(a)
		return
	var u := _user_text.strip_edges()
	if u == "" or a == "":
		return
	_log.append({
		"t": int(Time.get_unix_time_from_system()),
		"pet": str(PetService.pet_id),
		"u": u.substr(0, 120),
		"a": a.substr(0, MAX_REPLY_CHARS),
	})
	while _log.size() > LOG_MAX_ROUNDS:
		_log.pop_front()
	_save_log()
	if _log_open:
		_refresh_log_panel(true)

func _load_log() -> void:
	_log.clear()
	if not FileAccess.file_exists(LOG_PATH):
		return
	var f := FileAccess.open(LOG_PATH, FileAccess.READ)
	if f == null:
		return
	var txt := f.get_as_text()
	f.close()
	var j := JSON.new()
	if j.parse(txt) != OK or typeof(j.data) != TYPE_DICTIONARY:
		return
	var parsed: Dictionary = j.data
	var arr = parsed.get("rounds", [])
	if typeof(arr) != TYPE_ARRAY:
		return
	for it in arr:
		if typeof(it) != TYPE_DICTIONARY:
			continue
		var u := str(it.get("u", "")).strip_edges()
		var a := str(it.get("a", "")).strip_edges()
		# 玩家原话不为空就保留：中途没回复完的记录也还在，不会整条丢
		if u == "":
			continue
		_log.append({
			"t": int(it.get("t", 0)),
			"pet": str(it.get("pet", "dog")),
			"u": u.substr(0, 120),
			"a": a.substr(0, MAX_REPLY_CHARS),
		})
	while _log.size() > LOG_MAX_ROUNDS:
		_log.pop_front()

func _save_log() -> void:
	var f := FileAccess.open(LOG_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({"version": 1, "rounds": _log}))
	f.close()

func _on_log_pressed() -> void:
	if _log_open:
		_close_log_panel()
		return
	# 打开面板时收起键盘，避免挡着列表
	if _edit != null:
		_edit.release_focus()
	LlmService.typing = false
	DisplayServer.virtual_keyboard_hide()
	# 打开面板时把正在生成的半句也同步进来，不等到回答结束才出现
	_sync_pending_from_stream()
	if _pending_idx >= 0:
		_save_log()
	_log_open = true
	_style_log_size_btns()
	_refresh_log_panel(true)
	if _log_panel != null:
		_log_panel.visible = true

func _close_log_panel() -> void:
	_log_open = false
	_log_clear_armed = 0.0
	if _log_clear_btn != null:
		_log_clear_btn.text = "清空"
	if _log_panel != null:
		_log_panel.visible = false

func _on_log_close_pressed() -> void:
	_close_log_panel()

## 重建聊天记录列表；to_bottom=true 时滚到最新一条
func _refresh_log_panel(to_bottom: bool = false) -> void:
	if _log_list == null or _log_panel == null:
		return
	for c in _log_list.get_children():
		c.queue_free()
	_log_clear_armed = 0.0
	if _log_clear_btn != null:
		_log_clear_btn.text = "清空"
	if _log.is_empty():
		var empty := Label.new()
		empty.text = "还没有聊天记录，去和宠物说句话吧。"
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty.add_theme_font_override("font", font)
		empty.add_theme_font_size_override("font_size", 13)
		empty.add_theme_color_override("font_color", Color(0.60, 0.68, 0.78))
		_log_list.add_child(empty)
	else:
		for item in _log:
			_log_list.add_child(_make_log_round(item))
	if to_bottom:
		_scroll_log_to_bottom()

func _scroll_log_to_bottom() -> void:
	if _log_scroll == null or not is_inside_tree():
		return
	await get_tree().process_frame
	if _log_scroll != null and is_instance_valid(_log_scroll):
		var bar := _log_scroll.get_v_scroll_bar()
		if bar != null:
			_log_scroll.scroll_vertical = int(bar.max_value)

## 一轮对话：上面“你：…”，下面“{宠物名}：…”
func _make_log_round(item: Dictionary) -> VBoxContainer:
	var pet_id := str(item.get("pet", "dog"))
	var info: Dictionary = PetData.PETS.get(pet_id, {})
	var pet_name := str(info.get("name", "宠物"))
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 2)
	box.add_child(_make_log_line("你：" + str(item.get("u", "")), Color(0.80, 0.90, 1.0), _log_fit_w()))
	var reply := str(item.get("a", "")).strip_edges()
	if reply == "":
		reply = "…" if bool(item.get("pending", false)) else "（未回复）"
	box.add_child(_make_log_line(pet_name + "：" + reply, Color(0.84, 0.88, 0.94), _log_fit_w()))
	return box

func _log_fit_w() -> float:
	if _log_wrap_w > 0.0:
		return _log_wrap_w
	return maxf(180.0, _log_scroll.custom_minimum_size.x - 44.0 if _log_scroll != null else 220.0)

## 面板宽度变化时同步每条记录的换行宽度
func _apply_log_wrap() -> void:
	if _log_list == null or _log_wrap_w <= 0.0:
		return
	for box in _log_list.get_children():
		if box is VBoxContainer:
			for lb in box.get_children():
				if lb is Label:
					lb.custom_minimum_size.x = _log_wrap_w

func _make_log_line(text: String, col: Color, wrap_w: float) -> Label:
	var lb := Label.new()
	lb.text = text
	lb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lb.custom_minimum_size = Vector2(wrap_w, 0.0)
	lb.add_theme_font_override("font", font)
	lb.add_theme_font_size_override("font_size", _log_font_size())
	lb.add_theme_color_override("font_color", col)
	return lb

func _log_font_size() -> int:
	match _log_fs_key:
		"medium":
			return LOG_FS_MEDIUM
		"large":
			return LOG_FS_LARGE
	return LOG_FS_SMALL

func _load_log_prefs() -> void:
	_log_fs_key = "small"
	if not FileAccess.file_exists(LOG_FS_PATH):
		return
	var f := FileAccess.open(LOG_FS_PATH, FileAccess.READ)
	if f == null:
		return
	var txt := f.get_as_text()
	f.close()
	var j := JSON.new()
	if j.parse(txt) != OK or typeof(j.data) != TYPE_DICTIONARY:
		return
	var k := str(j.data.get("log_font_size", "small"))
	if LOG_FS_LABELS.has(k):
		_log_fs_key = k

func _save_log_prefs() -> void:
	var f := FileAccess.open(LOG_FS_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({"version": 1, "log_font_size": _log_fs_key}))
	f.close()

## 当前选中的字号按钮用亮色描边高亮，其余保持暗色
func _style_log_size_btns() -> void:
	for key in _log_size_btns.keys():
		var b: Button = _log_size_btns[key]
		if b == null:
			continue
		if key == _log_fs_key:
			b.add_theme_stylebox_override("normal", _sb(Color(0.16, 0.30, 0.44, 0.96), Color(0.62, 0.86, 1.0, 0.95), 6.0, 6.0))
			b.add_theme_color_override("font_color", Color(1.0, 0.98, 0.92))
		else:
			b.add_theme_stylebox_override("normal", _sb(Color(0.08, 0.12, 0.17, 0.84), Color(0.28, 0.38, 0.50, 0.90), 6.0, 6.0))
			b.add_theme_color_override("font_color", Color(0.90, 0.96, 1.0))

func _on_log_size_pressed(key: String) -> void:
	if key == _log_fs_key:
		return
	_log_fs_key = key
	_save_log_prefs()
	_style_log_size_btns()
	var fs := _log_font_size()
	# 不重建列表，直接把现有每条记录的字号改掉，保留滚动位置后再滚到底部看效果
	if _log_list != null:
		for box in _log_list.get_children():
			if box is VBoxContainer:
				for lb in box.get_children():
					if lb is Label:
						lb.add_theme_font_size_override("font_size", fs)
			elif box is Label:
				box.add_theme_font_size_override("font_size", fs)
	if _log_open:
		_scroll_log_to_bottom()

func _on_log_clear_pressed() -> void:
	if _log_clear_armed <= 0.0:
		# 第一次点先变成确认态，3 秒内再点一次才真的清空
		_log_clear_armed = 3.0
		if _log_clear_btn != null:
			_log_clear_btn.text = "再点一次清空"
		return
	_log_clear_armed = 0.0
	_log.clear()
	_save_log()
	_refresh_log_panel()
	_set_status("聊天记录已清空", 2.0)

# ---------- 宠物叫声：AI 决定是否叫 + 真实录音回放 ----------

## 去掉模型输出里的思考块，只保留玩家能看到/用于判定的正文
func _visible_text(text: String) -> String:
	var close_tag := "<" + "/think>"
	var pos := text.rfind(close_tag)
	if pos >= 0:
		return text.substr(pos + close_tag.length())
	if text.contains("<" + "think"):
		return ""
	return text

## 模型回复开头是否带了该宠物的叫声词（如 汪！/喵～/哼唧！/呦呦～）
func _starts_with_cry(text: String, info: Dictionary) -> bool:
	var starts = info.get("cry_starts", [])
	if typeof(starts) != TYPE_ARRAY:
		return false
	var s := _trim_lead_deco(text).to_lower()
	if s == "":
		return false
	for w in starts:
		var ws := str(w).to_lower()
		if ws != "" and s.begins_with(ws):
			return true
	return false

func _trim_lead_deco(text: String) -> String:
	var s := text.strip_edges()
	while s.length() > 0:
		var c := s.unicode_at(0)
		var ch := s.substr(0, 1)
		if c <= 32 or c == 0x3000 or ch in ["“", "”", "\"", "'", "‘", "’", "「", "」", "『", "』", "【", "】", "(", ")", "（", "）", "[", "]", "，", "。", "！", "？", ",", ".", "!", "?", ":", "：", ";", "；", "~", "～", "-", "—", "…"]:
			s = s.substr(1)
		else:
			break
	return s

func _check_ai_cry(visible_text: String) -> void:
	if _cry_emitted or not _enabled:
		return
	var info: Dictionary = PetData.PETS.get(str(PetService.pet_id), {})
	if _starts_with_cry(visible_text, info):
		_cry_emitted = true
		if "--debug-pet" in OS.get_cmdline_user_args():
			print("[chat] AI 决定让%s叫一声" % str(info.get("name", "宠物")))
		_emit_cry()

func _emit_cry() -> void:
	var pet := _pet()
	if pet != null and pet.has_method("play_cry"):
		pet.play_cry()
