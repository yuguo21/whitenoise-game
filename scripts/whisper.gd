extends Node2D
## 场景里的耳语文字：在世界坐标上方浮出一句话，缓缓上浮并淡出
## 供影子同伴说话使用（不依赖宠物模块，组件没下载也能显示）
## 竖屏：相机放大 1.78 倍，这里按世界单位画（自动折行，宽度 360 世界单位 ≈ 640 竖屏像素）

const MAX_W := 360.0
const FS := 12

var font: SystemFont
var text := ""
var life := 0.0
var max_life := 6.5
var anchor := Vector2.ZERO

func show_at(pos: Vector2, s: String) -> void:
	anchor = pos
	text = s
	life = 0.0
	modulate.a = 1.0
	visible = true
	position = pos
	queue_redraw()

func _process(dt: float) -> void:
	if not visible or text == "":
		return
	life += dt
	var k := clampf(life / max_life, 0.0, 1.0)
	position.y = anchor.y - 26.0 * k
	modulate.a = 1.0 - pow(k, 2.2)
	if k >= 1.0:
		visible = false

func _draw() -> void:
	if font == null or text == "":
		return
	var sz := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, MAX_W, FS)
	var ox := -MAX_W * 0.5
	var oy := -sz.y
	draw_multiline_string(font, Vector2(ox + 1.0, oy + 2.0), text, HORIZONTAL_ALIGNMENT_CENTER, MAX_W, FS, -1, Color(0, 0, 0, 0.85))
	draw_multiline_string(font, Vector2(ox, oy), text, HORIZONTAL_ALIGNMENT_CENTER, MAX_W, FS, -1, Color(0.92, 0.94, 1.0))
