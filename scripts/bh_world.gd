extends Node2D
## 夜晚的公路 + 星空 + 那只盯着你的巨眼（全部代码绘制，不依赖图片）
## depth（0~1，越往前走越深）由 bh_main.gd 每帧写入
## cam_x 让眼睛一直待在画面的天上；player_pos 让眼珠一直看着人

const WORLD_W := 3600.0
const LEFT := -320.0
const GROUND_Y := 560.0
const EYE_Y := 176.0

var depth := 0.0
var cam_x := 640.0
var player_pos := Vector2(220.0, 560.0)
var t := 0.0

var _stars: Array = []
var _trees: Array = []
var _poles: Array = []
var _grass: Array = []

var _blink_cd := 4.0
var _blink_t := 10.0      # 0~0.3 之间表示正在眨眼，>=0.3 表示睁着

func _ready() -> void:
	randomize()
	for i in 170:
		_stars.append({
			"x": randf_range(LEFT, WORLD_W), "y": randf_range(8.0, 330.0),
			"r": randf_range(0.8, 1.9), "ph": randf() * TAU, "sp": randf_range(0.6, 2.2),
		})
	var x := LEFT + 60.0
	while x < WORLD_W:
		if randf() < 0.5:
			_trees.append({"x": x, "h": randf_range(150.0, 300.0), "w": randf_range(42.0, 74.0)})
		x += randf_range(140.0, 300.0)
	x = LEFT + 140.0
	while x < WORLD_W:
		_poles.append({"x": x, "h": randf_range(185.0, 205.0)})
		x += 620.0
	x = LEFT + 20.0
	while x < WORLD_W - 20.0:
		_grass.append({"x": x, "h": randf_range(8.0, 20.0), "s": randf() * 6.28})
		x += randf_range(16.0, 34.0)

func _process(dt: float) -> void:
	t += dt
	# 眨眼：每隔几秒快速眨一下；越深眨得越勤
	if _blink_t < 0.3:
		_blink_t += dt
		if _blink_t >= 0.3:
			_blink_t = 10.0
			_blink_cd = randf_range(3.0, 7.0) * (1.0 - 0.45 * depth)
	else:
		_blink_cd -= dt
		if _blink_cd <= 0.0:
			_blink_t = 0.0
	queue_redraw()

func _draw() -> void:
	_sky()
	_stars_draw()
	_eye_glow()
	_hills()
	_road()
	_grass_draw()
	_trees_draw()
	_poles_draw()
	_eye()

## 夜空：夜里是深蓝，越往深处走越被染成暗红
func _sky() -> void:
	var top := Color(0.014, 0.020, 0.044).lerp(Color(0.034, 0.006, 0.010), depth)
	var mid := Color(0.040, 0.052, 0.092).lerp(Color(0.085, 0.022, 0.024), depth)
	var low := Color(0.095, 0.105, 0.150).lerp(Color(0.185, 0.055, 0.048), depth)
	var bands := 24
	for i in bands:
		var f := float(i) / float(bands - 1)
		var col: Color
		if f < 0.55:
			col = top.lerp(mid, f / 0.55)
		else:
			col = mid.lerp(low, (f - 0.55) / 0.45)
		draw_rect(Rect2(LEFT, f * GROUND_Y, WORLD_W - LEFT, GROUND_Y / float(bands) + 1.0), col)

func _stars_draw() -> void:
	var dim := 1.0 - 0.6 * depth
	for s in _stars:
		var sx: float = s["x"]
		var sy: float = s["y"]
		var tw: float = absf(sin(t * float(s["sp"]) + float(s["ph"])))
		var a: float = (0.25 + 0.75 * tw) * dim
		draw_circle(Vector2(sx, sy), float(s["r"]), Color(0.82, 0.88, 1.0, a))

func _hills() -> void:
	var far := Color(0.050, 0.060, 0.090).lerp(Color(0.040, 0.016, 0.020), depth)
	var near := Color(0.030, 0.038, 0.056).lerp(Color(0.026, 0.010, 0.012), depth)
	var p1 := PackedVector2Array([Vector2(LEFT, 470)])
	var x := LEFT
	while x <= WORLD_W:
		p1.append(Vector2(x, 470.0 - 70.0 * sin(x * 0.0021) - 40.0 * sin(x * 0.0007 + 1.0)))
		x += 60.0
	p1.append(Vector2(WORLD_W, GROUND_Y + 20.0))
	p1.append(Vector2(LEFT, GROUND_Y + 20.0))
	draw_colored_polygon(p1, far)

	var p2 := PackedVector2Array([Vector2(LEFT, 500)])
	x = LEFT
	while x <= WORLD_W:
		p2.append(Vector2(x, 500.0 - 40.0 * sin(x * 0.0031 + 2.0) - 20.0 * sin(x * 0.0012)))
		x += 50.0
	p2.append(Vector2(WORLD_W, GROUND_Y + 20.0))
	p2.append(Vector2(LEFT, GROUND_Y + 20.0))
	draw_colored_polygon(p2, near)

## 公路：柏油路面 + 路肩线 + 中间虚线
func _road() -> void:
	var asphalt := Color(0.085, 0.090, 0.105).lerp(Color(0.050, 0.038, 0.044), depth)
	draw_rect(Rect2(LEFT, GROUND_Y, WORLD_W - LEFT, 720.0 - GROUND_Y), asphalt)
	var edge := Color(0.30, 0.32, 0.36).lerp(Color(0.24, 0.14, 0.14), depth)
	draw_rect(Rect2(LEFT, GROUND_Y, WORLD_W - LEFT, 3.0), edge)
	var dash := Color(0.62, 0.56, 0.32, 0.55).lerp(Color(0.50, 0.26, 0.20, 0.38), depth)
	var x := LEFT + 40.0
	while x < WORLD_W:
		draw_rect(Rect2(x, 648.0, 74.0, 5.0), dash)
		x += 160.0
	draw_rect(Rect2(LEFT, 700.0, WORLD_W - LEFT, 2.0), Color(0.24, 0.25, 0.28, 0.55))

func _grass_draw() -> void:
	var gc := Color(0.045, 0.062, 0.052).lerp(Color(0.052, 0.022, 0.024), depth)
	for g in _grass:
		var gx: float = g["x"]
		var gh: float = g["h"]
		var bend := sin(t * 0.8 + float(g["s"])) * 1.6
		draw_line(Vector2(gx, GROUND_Y), Vector2(gx + bend, GROUND_Y - gh), gc, 1.6)

func _trees_draw() -> void:
	for tr in _trees:
		var tx: float = tr["x"]
		var th: float = tr["h"]
		var tw: float = tr["w"]
		var trunk := Color(0.028, 0.030, 0.042).lerp(Color(0.036, 0.014, 0.016), depth)
		var leaf := Color(0.024, 0.034, 0.040).lerp(Color(0.030, 0.012, 0.014), depth)
		draw_rect(Rect2(tx - 4.0, GROUND_Y - th * 0.55, 8.0, th * 0.55), trunk)
		var cy := GROUND_Y - th * 0.70
		draw_circle(Vector2(tx, cy), tw * 0.75, leaf)
		draw_circle(Vector2(tx - tw * 0.42, cy + tw * 0.22), tw * 0.52, leaf)
		draw_circle(Vector2(tx + tw * 0.44, cy + tw * 0.20), tw * 0.50, leaf)

## 路边的电线杆 + 杆间的电线（微微下垂）
func _poles_draw() -> void:
	var pc := Color(0.060, 0.066, 0.084).lerp(Color(0.044, 0.022, 0.024), depth)
	for i in _poles.size():
		var px: float = _poles[i]["x"]
		var ph: float = _poles[i]["h"]
		var top_y := GROUND_Y - ph
		draw_line(Vector2(px, GROUND_Y), Vector2(px, top_y), pc, 5.0)
		# 横担
		draw_line(Vector2(px - 24.0, top_y + 20.0), Vector2(px + 24.0, top_y + 20.0), pc, 4.0)
		# 电线：连到下一根杆
		if i + 1 < _poles.size():
			var nx: float = _poles[i + 1]["x"]
			var ny: float = GROUND_Y - float(_poles[i + 1]["h"]) + 20.0
			var y0 := top_y + 20.0
			for k in 2:
				var off := -18.0 + 36.0 * float(k)
				var pts := PackedVector2Array()
				for j in 13:
					var u := float(j) / 12.0
					var sag := 24.0 * (1.0 - pow(2.0 * u - 1.0, 2.0))
					pts.append(Vector2(lerpf(px + off, nx + off, u), lerpf(y0, ny, u) + sag))
				draw_polyline(pts, Color(pc.r, pc.g, pc.b, 0.85), 1.3)

## 眼睛的光晕：一个带顶点色的圆盘，中心亮、边缘透明（平滑渐变，没有一圈圈的边）
## 画在天空层（山和路之前），只染天空，不盖住地面
func _eye_glow() -> void:
	var cx := cam_x
	var cy := EYE_Y
	var s := 0.86 + 0.36 * depth
	var r := 215.0 * s * 2.05
	var seg := 56
	var pts := PackedVector2Array([Vector2(cx, cy)])
	var cols := PackedColorArray([Color(1.0, 0.58, 0.38, 0.17 + 0.10 * depth)])
	for i in seg:
		var ang := TAU * float(i) / float(seg)
		pts.append(Vector2(cx + cos(ang) * r, cy + sin(ang) * r))
		cols.append(Color(1.0, 0.58, 0.38, 0.0))
	for i in seg:
		var a := 1 + i
		var b := 1 + (i + 1) % seg
		draw_polygon(PackedVector2Array([pts[0], pts[a], pts[b]]),
			PackedColorArray([cols[0], cols[1], cols[1]]))

## 天上那只巨眼：一直待在画面上方，眼珠跟着人转，偶尔眨一下，越深越大越红
func _eye() -> void:
	var cx := cam_x
	var cy := EYE_Y
	var s := 0.86 + 0.36 * depth
	var ex := 215.0 * s
	var ey := 108.0 * s
	var open := 1.0
	if _blink_t < 0.3:
		var k := _blink_t / 0.3
		open = clampf(absf(k * 2.0 - 1.0), 0.05, 1.0)

	# 眼白：杏仁形（上下两条弧围出来的透镜形）
	var N := 28
	var top := PackedVector2Array()
	var bot := PackedVector2Array()
	for i in N + 1:
		var u := -1.0 + 2.0 * float(i) / float(N)
		var h := 1.0 - u * u
		top.append(Vector2(cx + u * ex, cy - h * ey * open))
		bot.append(Vector2(cx + u * ex, cy + h * ey * 0.82 * open))
	var lens := PackedVector2Array()
	for p in top:
		lens.append(p)
	for i in range(bot.size() - 1, -1, -1):
		lens.append(bot[i])
	var sclera := Color(0.86, 0.83, 0.72).lerp(Color(0.90, 0.60, 0.48), depth)
	draw_colored_polygon(lens, sclera)

	# 眼珠：朝着人的脑袋看
	var target := player_pos + Vector2(0.0, -92.0)
	var to := target - Vector2(cx, cy)
	var ox := clampf(to.x * 0.10, -ex * 0.44, ex * 0.44)
	var oy := clampf(to.y * 0.055, -ey * 0.18, ey * 0.26)
	var ip := Vector2(cx + ox, cy + oy)
	var ir := 76.0 * s

	# 瞳孔、虹膜按睁眼程度纵向压扁（眨眼时一起合上）
	draw_set_transform(ip, 0.0, Vector2(1.0, maxf(open, 0.03)))
	draw_circle(Vector2.ZERO, ir, Color(0.30, 0.10, 0.07).lerp(Color(0.52, 0.10, 0.06), depth))
	draw_circle(Vector2.ZERO, ir * 0.86, Color(0.44, 0.15, 0.10).lerp(Color(0.72, 0.15, 0.08), depth))
	draw_circle(Vector2.ZERO, ir * 0.66, Color(0.19, 0.06, 0.05).lerp(Color(0.36, 0.05, 0.03), depth))
	draw_circle(Vector2.ZERO, ir * (0.40 + 0.16 * depth), Color(0.012, 0.010, 0.014))
	draw_circle(Vector2(-ir * 0.32, -ir * 0.34), ir * 0.13, Color(1.0, 1.0, 1.0, 0.70))
	draw_circle(Vector2(ir * 0.26, ir * 0.24), ir * 0.06, Color(1.0, 1.0, 1.0, 0.35))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 眼眶描边
	var outline := lens.duplicate()
	outline.append(lens[0])
	draw_polyline(outline, Color(0.13, 0.11, 0.11, 0.92), 5.0, true)