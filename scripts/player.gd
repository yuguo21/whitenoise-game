extends Node2D
## 玩家：左右走动，站在地面上；图形全部代码绘制

signal auto_stopped

const SPEED := 210.0

var min_x := 60.0
var max_x := 2940.0
var phase := 0.0
var walking := false
var facing := 1.0
var lamp_on := true
var hide_shadow := false    # 无声路段里影子化成人形，椭圆影子让位
var touch_dir := 0.0      # 手机端移动组件的方向（-1 左 / +1 右），由 touch_pad.gd 每帧写入

# 自动走路：走到 max_x（路的尽头）掉头走到 min_x，来回循环；玩家一按方向键就停掉
var auto_walk := false
var auto_dir := 1.0

func _process(dt: float) -> void:
	var dir := 0.0
	if not LlmService.typing and (Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A)):
		dir -= 1.0
	if not LlmService.typing and (Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D)):
		dir += 1.0
	# 手机端按钮按住也算按方向键
	if absf(touch_dir) > 0.01:
		dir += touch_dir
	dir = clampf(dir, -1.0, 1.0)
	# 手动按方向键 → 自动走路让位
	if absf(dir) > 0.01 and auto_walk:
		auto_walk = false
		auto_stopped.emit()
	# 没按方向键时自动走
	if absf(dir) < 0.01 and auto_walk:
		var goal := max_x if auto_dir > 0.0 else min_x
		if absf(goal - position.x) < 1.5:
			auto_dir = -auto_dir
			goal = max_x if auto_dir > 0.0 else min_x
		dir = signf(goal - position.x)
	walking = absf(dir) > 0.01
	if walking:
		facing = signf(dir)
		position.x = clampf(position.x + dir * SPEED * dt, min_x, max_x)
		phase += dt * 9.0
	else:
		phase = lerpf(phase, 0.0, 1.0 - exp(-dt * 6.0))
	queue_redraw()

func _draw() -> void:
	var body := Color(0.86, 0.88, 0.92)
	var dark := Color(0.55, 0.60, 0.70)
	var swing := sin(phase) * 9.0 * (1.0 if walking else 0.0)

	# 影子（无声路段里由 companion.gd 的人形影子接替）
	if not hide_shadow:
		draw_circle(Vector2(0, 2), 16.0, Color(0, 0, 0, 0.28))
	# 腿
	draw_line(Vector2(-2, -18), Vector2(-2 + swing, 0), dark, 4.0)
	draw_line(Vector2(2, -18), Vector2(2 - swing, 0), dark, 4.0)
	# 身体（连帽斗篷）
	var pts := PackedVector2Array([
		Vector2(-9, -18), Vector2(9, -18), Vector2(8, -40), Vector2(-8, -40),
	])
	draw_colored_polygon(pts, body)
	# 头 + 兜帽
	draw_circle(Vector2(0, -46), 9.0, body)
	draw_circle(Vector2(0, -46), 9.0, Color(0.75, 0.79, 0.86, 0.9))
	draw_circle(Vector2(facing * 2.0, -45), 6.0, Color(0.12, 0.13, 0.16))
	# 手臂
	draw_line(Vector2(0, -36), Vector2(facing * 8.0, -22 - swing * 0.3), dark, 3.5)

	# 手电筒：握在手里的一截小圆筒，灯头朝面向方向
	var tube_a := Vector2(facing * 2.0, -31.0)
	var tube_b := Vector2(facing * 20.0, -33.0)
	draw_line(tube_a, tube_b, Color(0.26, 0.27, 0.30), 6.0)
	draw_line(tube_a, tube_b, Color(0.44, 0.46, 0.50), 1.6)
	draw_circle(tube_b, 4.0, Color(1.0, 0.95, 0.80) if lamp_on else Color(0.24, 0.24, 0.24))