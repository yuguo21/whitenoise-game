extends Control
## 公共半透明调音面板（全部 125 个场景共用，由 control_bar.gd 自动挂载）
## 10 条滑块：音频一 ~ 音频十，对应 myNoise 的 10 个图层；默认展开，底部「调音」按钮可收起/展开
## 拖动滑块 → noise.set_user_level(i, v/100) 手动覆盖该层音量；走段/换天气状态时自动清空覆盖，以新预设为准
## 每帧从 noise.levels 回读（预设切段后滑块自动回到新预设的值）

const NAMES := ["音频一", "音频二", "音频三", "音频四", "音频五", "音频六", "音频七", "音频八", "音频九", "音频十"]
const LAYERS := 10
const PANEL_W := 364.0
const ROW_H := 28.0
const PAD := 14.0
const HEAD_H := 30.0
const PAD_BOTTOM := 10.0

var font: SystemFont
var panel: Panel
var sliders: Array = []
var value_labels: Array = []

var _syncing := false
var _dragging := -1
var _noise: Node = null
var _last_key := "__init__"
var _debug_cmds: Array = []

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	font = SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei", "Noto Sans CJK SC", "SimHei", "Arial"])
	_build()

func panel_size() -> Vector2:
	return Vector2(PANEL_W, HEAD_H + ROW_H * float(LAYERS) + PAD_BOTTOM)

## 放到指定右下角锚点（anchor = 面板右下角坐标）
func place(anchor_rb: Vector2) -> void:
	if panel != null:
		panel.position = anchor_rb - panel_size()

## 触摸是否落在面板上（touch_pad 用它让出摇杆区域）
func contains_point(p: Vector2) -> bool:
	return visible and panel != null and panel.get_global_rect().has_point(p)

func _build() -> void:
	panel = Panel.new()
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.size = panel_size()
	add_child(panel)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.06, 0.10, 0.58)
	sb.border_color = Color(0.60, 0.78, 1.0, 0.30)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(12)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.32)
	sb.shadow_size = 8
	panel.add_theme_stylebox_override("panel", sb)

	var title := Label.new()
	title.text = "调音面板"
	title.add_theme_font_override("font", font)
	title.add_theme_font_size_override("font_size", 14)
	title.add_theme_color_override("font_color", Color(0.82, 0.90, 1.0, 0.92))
	title.position = Vector2(PAD, 6.0)
	title.size = Vector2(PANEL_W - PAD * 2.0, 22.0)
	panel.add_child(title)

	var hint := Label.new()
	hint.text = "0–100"
	hint.add_theme_font_override("font", font)
	hint.add_theme_font_size_override("font_size", 11)
	hint.add_theme_color_override("font_color", Color(0.72, 0.80, 0.92, 0.55))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint.position = Vector2(PANEL_W - PAD - 80.0, 8.0)
	hint.size = Vector2(80.0, 18.0)
	panel.add_child(hint)

	var grabber := _circle_tex(18, 7.5, Color(0.90, 0.95, 1.0, 0.96), Color(0.45, 0.68, 0.95, 0.95))
	var grabber_hi := _circle_tex(18, 8.0, Color(1.0, 1.0, 1.0, 1.0), Color(0.55, 0.80, 1.0, 1.0))

	for i in LAYERS:
		var y := HEAD_H + float(i) * ROW_H
		var lbl := Label.new()
		lbl.text = str(NAMES[i])
		lbl.add_theme_font_override("font", font)
		lbl.add_theme_font_size_override("font_size", 13)
		lbl.add_theme_color_override("font_color", Color(0.88, 0.93, 1.0, 0.92))
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.position = Vector2(PAD, y)
		lbl.size = Vector2(54.0, ROW_H)
		panel.add_child(lbl)

		var sl := HSlider.new()
		sl.min_value = 0.0
		sl.max_value = 100.0
		sl.step = 1.0
		sl.value = 0.0
		sl.focus_mode = Control.FOCUS_NONE
		sl.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		sl.position = Vector2(PAD + 58.0, y + 2.0)
		sl.size = Vector2(PANEL_W - PAD * 2.0 - 58.0 - 40.0, ROW_H - 4.0)
		_style_slider(sl, grabber, grabber_hi)
		sl.value_changed.connect(_on_slider_changed.bind(i))
		sl.drag_started.connect(_on_drag_started.bind(i))
		sl.drag_ended.connect(_on_drag_ended.bind(i))
		panel.add_child(sl)
		sliders.append(sl)

		var v := Label.new()
		v.text = "0"
		v.add_theme_font_override("font", font)
		v.add_theme_font_size_override("font_size", 12)
		v.add_theme_color_override("font_color", Color(0.78, 0.88, 1.0, 0.88))
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		v.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		v.position = Vector2(PANEL_W - PAD - 34.0, y)
		v.size = Vector2(34.0, ROW_H)
		panel.add_child(v)
		value_labels.append(v)

	# 调试参数：--tune:0 隐藏面板；--tune:set:<层>:<0~100> 模拟拖滑块（可配 --tune:at:<秒> 延迟）
	for a in OS.get_cmdline_user_args():
		if a == "--tune:0":
			visible = false
		elif a.begins_with("--tune:set:"):
			var parts := a.split(":")
			if parts.size() >= 4:
				_debug_cmds.append([int(parts[2]), float(parts[3])])
	if not _debug_cmds.is_empty():
		_debug_run.call_deferred()

func _style_slider(sl: HSlider, grabber: ImageTexture, grabber_hi: ImageTexture) -> void:
	var track := StyleBoxFlat.new()
	track.bg_color = Color(1.0, 1.0, 1.0, 0.16)
	track.set_corner_radius_all(4)
	track.content_margin_top = 3.5
	track.content_margin_bottom = 3.5
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.52, 0.76, 1.0, 0.82)
	fill.set_corner_radius_all(4)
	fill.content_margin_top = 3.5
	fill.content_margin_bottom = 3.5
	var fill_hi := StyleBoxFlat.new()
	fill_hi.bg_color = Color(0.66, 0.86, 1.0, 0.95)
	fill_hi.set_corner_radius_all(4)
	fill_hi.content_margin_top = 3.5
	fill_hi.content_margin_bottom = 3.5
	sl.add_theme_stylebox_override("slider", track)
	sl.add_theme_stylebox_override("grabber_area", fill)
	sl.add_theme_stylebox_override("grabber_area_highlight", fill_hi)
	sl.add_theme_icon_override("grabber", grabber)
	sl.add_theme_icon_override("grabber_highlight", grabber_hi)
	sl.add_theme_icon_override("grabber_disabled", grabber)

func _circle_tex(d: int, r: float, inner: Color, ring: Color) -> ImageTexture:
	var img := Image.create(d, d, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c := float(d - 1) * 0.5
	for y in d:
		for x in d:
			var dist := Vector2(float(x) - c, float(y) - c).length()
			if dist <= r:
				var t := clampf((r - dist) / 2.0, 0.0, 1.0)
				img.set_pixel(x, y, ring.lerp(inner, t))
	return ImageTexture.create_from_image(img)

func _update_value_label(i: int, v: float) -> void:
	if i >= 0 and i < value_labels.size():
		value_labels[i].text = str(int(roundf(v)))
		if float(sliders[i].value) > 0.5:
			value_labels[i].add_theme_color_override("font_color", Color(0.88, 0.95, 1.0, 0.98))
		else:
			value_labels[i].add_theme_color_override("font_color", Color(0.62, 0.70, 0.82, 0.72))

func _on_slider_changed(v: float, i: int) -> void:
	if _syncing:
		return
	_update_value_label(i, v)
	if _noise != null and _noise.has_method("set_user_level"):
		_noise.set_user_level(i, v / 100.0)

func _on_drag_started(i: int) -> void:
	_dragging = i

func _on_drag_ended(_changed: bool, i: int) -> void:
	if _dragging == i:
		_dragging = -1

func _debug_run() -> void:
	var at := 0.05
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--tune:at:"):
			at = float(a.split(":")[2])
	await get_tree().create_timer(at).timeout
	for c in _debug_cmds:
		_debug_set(int(c[0]), float(c[1]))

func _debug_set(i: int, v: float) -> void:
	if i < 0 or i >= sliders.size():
		return
	if _noise == null:
		_noise = _find_noise()
	_start_key()
	sliders[i].value = v
	_on_slider_changed(v, i)
	var got := -1.0
	if _noise != null:
		var lv = _noise.get("levels")
		if lv != null and i < lv.size():
			got = float(lv[i])
	print("调音面板调试：音频%d 设为 %.0f → noise.levels[%d] = %.3f" % [i + 1, v, i, got])

func _find_noise() -> Node:
	var sc := get_tree().current_scene
	if sc != null:
		var x = sc.get("noise")
		if x != null and x is Node:
			return x
	return null

func _start_key() -> void:
	var sc := get_tree().current_scene
	if sc == null:
		return
	var sn = sc.get("state_name")
	if sn != null and typeof(sn) == TYPE_STRING and str(sn) != "":
		_last_key = "s:" + str(sn)
	else:
		var sg = sc.get("seg")
		if sg != null:
			_last_key = "g:" + str(sg)

func _process(_dt: float) -> void:
	var sc := get_tree().current_scene
	var n: Node = null
	var key := ""
	if sc != null:
		var x = sc.get("noise")
		if x != null and x is Node:
			n = x
		var sn = sc.get("state_name")
		if sn != null and typeof(sn) == TYPE_STRING and str(sn) != "":
			key = "s:" + str(sn)
		else:
			var sg = sc.get("seg")
			if sg != null:
				key = "g:" + str(sg)
	if n != _noise:
		_noise = n
		_last_key = key
		_refresh_from_noise()
		return
	if key != _last_key:
		_last_key = key
		# 走段 / 换天气状态：清空手动覆盖，回到新预设
		if _noise != null and _noise.has_method("clear_overrides"):
			_noise.clear_overrides()
	_refresh_from_noise()

func _refresh_from_noise() -> void:
	if _noise == null:
		return
	var lv = _noise.get("levels")
	if lv == null:
		return
	_syncing = true
	for i in LAYERS:
		if i == _dragging:
			continue
		var v := 0.0
		if i < lv.size():
			v = float(lv[i])
		var pct := clampf(roundf(v * 100.0), 0.0, 100.0)
		if absf(float(sliders[i].value) - pct) > 0.01:
			sliders[i].value = pct
			_update_value_label(i, pct)
	_syncing = false