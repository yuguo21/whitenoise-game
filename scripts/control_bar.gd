extends Control
## 底部功能按钮条（两个游戏共用）：退出 / 打开手电 / 定时退出 / 自动走路
## 按键只认鼠标点击（focus_mode 关掉），不会抢走 空格 暂停、方向键 走路

signal lamp_toggled(on: bool)
signal auto_toggled(on: bool)

const TIMER_STEPS := [0, 5, 15, 30, 60]   # 分钟；0 = 关
const BTN_H := 34.0
const MARGIN_X := 24.0
const MARGIN_BOTTOM := 16.0

var font: SystemFont
var box: HBoxContainer
var btn_quit: Button
var btn_lamp: Button
var btn_timer: Button
var btn_auto: Button
var btn_tune: Button
var tune_panel: Control

var lamp_on := true
var auto_on := false
var timer_idx := 0
var remain := 0.0
var _shown_sec := -1

func _ready() -> void:
	font = SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei", "Noto Sans CJK SC", "SimHei", "Arial"])
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	box = HBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)

	# 手机端移动组件（左下 ◀ / 右下 ▶）：所有游戏共用，挂在这里自动生效
	var pad := Control.new()
	pad.set_script(load("res://scripts/touch_pad.gd"))
	pad.size = size
	add_child(pad)

	btn_quit = _make_btn("返回开始")
	btn_quit.pressed.connect(_on_back)
	btn_lamp = _make_btn("手电：开")
	btn_lamp.pressed.connect(_on_lamp)
	btn_timer = _make_btn("定时退出：关")
	btn_timer.pressed.connect(_on_timer)
	btn_auto = _make_btn("自动走路：关")
	btn_auto.pressed.connect(_on_auto)
	btn_tune = _make_btn("调音：开")
	btn_tune.pressed.connect(_on_tune)
	for b in [btn_quit, btn_lamp, btn_timer, btn_auto, btn_tune]:
		box.add_child(b)
	_refresh_lamp()
	_refresh_auto()
	_refresh_timer()

	# 公共调音面板（音频一 ~ 音频十）：默认展开，点「调音」按钮收起/展开
	tune_panel = Control.new()
	tune_panel.set_script(load("res://scripts/audio_panel.gd"))
	tune_panel.size = size
	add_child(tune_panel)
	_refresh_tune()

func _make_btn(txt: String) -> Button:
	var b := Button.new()
	b.text = txt
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.custom_minimum_size = Vector2(0, BTN_H)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.add_theme_font_override("font", font)
	b.add_theme_font_size_override("font_size", 14)
	b.add_theme_stylebox_override("normal", _sb(Color(0.06, 0.075, 0.10, 0.82), Color(0.24, 0.30, 0.38, 0.9)))
	b.add_theme_stylebox_override("hover", _sb(Color(0.10, 0.13, 0.17, 0.92), Color(0.42, 0.68, 0.92, 0.95)))
	b.add_theme_stylebox_override("pressed", _sb(Color(0.12, 0.16, 0.21, 0.95), Color(0.42, 0.72, 0.95)))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_color_override("font_color", Color(0.86, 0.90, 0.96))
	b.add_theme_color_override("font_hover_color", Color(0.96, 0.98, 1.0))
	b.add_theme_color_override("font_pressed_color", Color(1.0, 1.0, 1.0))
	return b

func _sb(bg: Color, border: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(4)
	s.content_margin_left = 14.0
	s.content_margin_right = 14.0
	s.content_margin_top = 4.0
	s.content_margin_bottom = 4.0
	return s

func _process(dt: float) -> void:
	# 跟着窗口底部走（按钮文字变长变短时也重新对齐）
	box.position = Vector2(MARGIN_X, size.y - MARGIN_BOTTOM - box.size.y)
	if tune_panel != null:
		tune_panel.size = size
		# 面板放右上角：右边距 20，上边距 20
		tune_panel.place(Vector2(size.x - 20.0, 20.0 + tune_panel.panel_size().y))

	# 定时退出倒计时
	if timer_idx > 0:
		remain -= dt
		if remain <= 0.0:
			remain = 0.0
			get_tree().quit()
			return
		var sec := int(ceil(remain))
		if sec != _shown_sec:
			_shown_sec = sec
			_refresh_timer()

## 返回开始场景（开始菜单 menu.tscn）
func _on_back() -> void:
	get_tree().change_scene_to_file("res://menu.tscn")

func _on_lamp() -> void:
	lamp_on = not lamp_on
	_refresh_lamp()
	lamp_toggled.emit(lamp_on)

func _on_auto() -> void:
	auto_on = not auto_on
	_refresh_auto()
	auto_toggled.emit(auto_on)

func _on_timer() -> void:
	timer_idx = (timer_idx + 1) % TIMER_STEPS.size()
	var m: int = TIMER_STEPS[timer_idx]
	remain = float(m) * 60.0
	_shown_sec = -1
	_refresh_timer()

func _on_tune() -> void:
	if tune_panel == null:
		return
	tune_panel.visible = not tune_panel.visible
	_refresh_tune()

func _refresh_tune() -> void:
	var on := tune_panel != null and tune_panel.visible
	btn_tune.text = "调音：开" if on else "调音：关"
	btn_tune.add_theme_color_override("font_color", Color(0.92, 0.88, 0.60) if on else Color(0.62, 0.68, 0.76))

## 给 touch_pad 用：触点落在调音面板上时不触发摇杆
func blocks_touch(pos: Vector2) -> bool:
	return tune_panel != null and tune_panel.visible and tune_panel.contains_point(pos)

# ---------- 调试：--press:auto / lamp / timer（等同于用鼠标点一下按钮） ----------

func debug_press(which: String) -> void:
	match which:
		"lamp": _on_lamp()
		"auto": _on_auto()
		"timer": _on_timer()
		"tune": _on_tune()
		"back": _on_back()

# ---------- 外部同步（快捷键改了状态时调用） ----------

func set_lamp(on: bool) -> void:
	if lamp_on == on:
		return
	lamp_on = on
	_refresh_lamp()

func set_auto(on: bool) -> void:
	if auto_on == on:
		return
	auto_on = on
	_refresh_auto()

func _refresh_lamp() -> void:
	btn_lamp.text = "手电：开" if lamp_on else "手电：关"
	btn_lamp.add_theme_color_override("font_color", Color(0.92, 0.88, 0.60) if lamp_on else Color(0.62, 0.68, 0.76))

func _refresh_auto() -> void:
	btn_auto.text = "自动走路：开" if auto_on else "自动走路：关"
	btn_auto.add_theme_color_override("font_color", Color(0.60, 0.86, 1.0) if auto_on else Color(0.62, 0.68, 0.76))

func _refresh_timer() -> void:
	if timer_idx <= 0:
		btn_timer.text = "定时退出：关"
		btn_timer.add_theme_color_override("font_color", Color(0.62, 0.68, 0.76))
		return
	var sec := int(ceil(remain))
	btn_timer.text = "定时退出 %02d:%02d" % [sec / 60, sec % 60]
	btn_timer.add_theme_color_override("font_color", Color(1.0, 0.66, 0.50))