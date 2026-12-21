extends Node2D
## 手电筒：拿在手里，固定朝人物面向的方向、略偏下打出一束锥形光
## 光用加色混合画成两层锥形 + 灯头光晕，叠在场景上像照在雨里

const RANGE := 500.0
const HALF_ANGLE := 22.0    # 光锥半角（度）
const TILT := 0.04          # 固定朝前、略偏下（弧度）

var facing := 1.0:
	set(v):
		if v != facing:
			facing = v
			queue_redraw()
var on := true:
	set(v):
		if v != on:
			on = v
			queue_redraw()
var beam_range := RANGE
var beam_half := deg_to_rad(HALF_ANGLE)

func _ready() -> void:
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = mat

## 灯头（世界坐标）：手电筒最前端
func beam_origin() -> Vector2:
	return global_position + Vector2(facing * 22.0, -33.0)

# 方向只取决于 facing（±1），缓存两个方向，避免每条留言/每帧重复 cos/sin/normalize
var _dir_right := Vector2(cos(TILT), sin(TILT)).normalized()
var _dir_left := Vector2(-cos(TILT), sin(TILT)).normalized()

func beam_dir() -> Vector2:
	if facing == 1.0:
		return _dir_right
	if facing == -1.0:
		return _dir_left
	return Vector2(cos(TILT) * facing, sin(TILT)).normalized()

func _draw() -> void:
	if not on:
		return
	var o := beam_origin() - global_position
	var base := beam_dir().angle()
	var steps := 20

	# 外层锥形
	var pts := PackedVector2Array([o])
	var cols := PackedColorArray([Color(1.0, 0.96, 0.82, 0.075)])
	for i in steps + 1:
		var a := base - beam_half + 2.0 * beam_half * float(i) / float(steps)
		pts.append(o + Vector2(cos(a), sin(a)) * beam_range)
		cols.append(Color(1.0, 0.96, 0.82, 0.0))
	draw_polygon(pts, cols)

	# 内层更亮的核心
	var half2 := beam_half * 0.42
	var pts2 := PackedVector2Array([o])
	var cols2 := PackedColorArray([Color(1.0, 0.97, 0.86, 0.10)])
	for i in steps + 1:
		var a2 := base - half2 + 2.0 * half2 * float(i) / float(steps)
		pts2.append(o + Vector2(cos(a2), sin(a2)) * beam_range * 0.92)
		cols2.append(Color(1.0, 0.97, 0.86, 0.0))
	draw_polygon(pts2, cols2)

	# 灯头附近的光晕
	draw_circle(o, 30.0, Color(1.0, 0.95, 0.80, 0.05))
	draw_circle(o, 15.0, Color(1.0, 0.95, 0.80, 0.08))