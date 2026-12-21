extends Node2D
## 场景里的耳语文字：在世界坐标上方浮出一句话，缓缓上浮并淡出
## 供影子同伴、整点铃声使用（不依赖 AI 弹幕层，组件没下载也能显示）

var font: SystemFont
var text := ""
var life := 0.0
var max_life := 6.5
var anchor := Vector2.ZERO

var _label: Label

func show_at(pos: Vector2, s: String) -> void:
	anchor = pos
	text = s
	life = 0.0
	if _label == null:
		_label = Label.new()
		_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_label.autowrap_mode = TextServer.AUTOWRAP_OFF
		if font != null:
			_label.add_theme_font_override("font", font)
		_label.add_theme_font_size_override("font_size", 20)
		_label.add_theme_color_override("font_color", Color(0.92, 0.94, 1.0))
		_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
		_label.add_theme_constant_override("shadow_offset_x", 1)
		_label.add_theme_constant_override("shadow_offset_y", 2)
		add_child(_label)
	_label.text = s
	_label.size = Vector2.ZERO
	_label.reset_size()
	_label.position = Vector2(-_label.size.x * 0.5, -_label.size.y)
	_label.modulate = Color(1, 1, 1, 1)
	visible = true
	position = pos

func _process(dt: float) -> void:
	if _label == null or not visible:
		return
	life += dt
	var k := clampf(life / max_life, 0.0, 1.0)
	position.y = anchor.y - 26.0 * k
	_label.modulate.a = 1.0 - pow(k, 2.2)
	if k >= 1.0:
		visible = false
