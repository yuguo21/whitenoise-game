extends Node2D
## 全部图形用代码绘制：天空、远山、岩棚、树、草、地面、水洼
## 雨强 rain / 风力 wind 由 main.gd 每帧写入，植物的摆幅直接跟着 wind 走

const WORLD_W := 3000.0
const LEFT := -320.0        # 世界左边留一段空白，x 很小的坐标（比如 30）也能整个露在画面里
const GROUND_Y := 560.0

var rain := 0.0
var wind := 0.0
var t := 0.0

var _trees: Array = []
var _grass: Array = []

func _ready() -> void:
	randomize()
	var xs := [180.0, 420.0, 700.0, 900.0, 1180.0, 1360.0, 1580.0, 1820.0, 2050.0, 2280.0, 2520.0, 2760.0, 2950.0]
	for i in xs.size():
		_trees.append({"x": xs[i], "h": randf_range(120.0, 190.0), "w": randf_range(46.0, 70.0), "seed": randf() * 10.0})
	var x := LEFT + 40.0
	while x < WORLD_W - 20.0:
		_grass.append({"x": x, "h": randf_range(10.0, 22.0), "seed": randf() * 6.28})
		x += randf_range(14.0, 26.0)

func _process(dt: float) -> void:
	t += dt
	queue_redraw()

func _draw() -> void:
	_sky()
	_hills()
	_ground()
	_puddles()
	_grass_all()
	_trees_all()
	_cliff()

func _sky() -> void:
	var top := Color(0.06, 0.07, 0.10).lerp(Color(0.03, 0.035, 0.05), rain)
	var mid := Color(0.16, 0.19, 0.25).lerp(Color(0.10, 0.12, 0.15), rain)
	var low := Color(0.35, 0.38, 0.42).lerp(Color(0.16, 0.18, 0.20), rain)
	var bands := 24
	for i in bands:
		var f := float(i) / float(bands - 1)
		var col: Color
		if f < 0.55:
			col = top.lerp(mid, f / 0.55)
		else:
			col = mid.lerp(low, (f - 0.55) / 0.45)
		var y := f * GROUND_Y
		draw_rect(Rect2(LEFT, y, WORLD_W - LEFT, GROUND_Y / float(bands) + 1.0), col)

	# 云层：用波纹下沿的暗色区块叠出层次，比画圆更干净
	for c in 3:
		var base_y := 90.0 + c * 58.0
		var col := Color(0.13, 0.15, 0.18, 0.30 + 0.10 * c).lerp(Color(0.06, 0.07, 0.09, 0.45 + 0.10 * c), rain)
		var pts := PackedVector2Array([Vector2(LEFT - 120.0, -60)])
		var cx := LEFT - 120.0
		while cx <= WORLD_W + 120.0:
			pts.append(Vector2(cx, base_y + sin(cx * 0.0042 + c) * 20.0 + sin(cx * 0.0113 + c * 2.0) * 10.0))
			cx += 70.0
		pts.append(Vector2(WORLD_W + 120, -60))
		draw_colored_polygon(pts, col)

	# 地平线雨雾：用渐变的细条叠出来，避免出现硬边
	var mist_a := 0.04 + 0.14 * rain
	var slices := 16
	for i in slices:
		var f := float(i) / float(slices - 1)
		var a := mist_a * (1.0 - absf(f * 2.0 - 1.0))
		draw_rect(Rect2(LEFT, 360.0 + i * 8.0, WORLD_W - LEFT, 8.0), Color(0.55, 0.62, 0.70, a))

func _hills() -> void:
	var far := Color(0.10, 0.13, 0.16).lerp(Color(0.07, 0.08, 0.10), rain)
	var near := Color(0.07, 0.10, 0.11).lerp(Color(0.04, 0.05, 0.06), rain)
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

func _ground() -> void:
	var g := Color(0.16, 0.20, 0.14).lerp(Color(0.09, 0.11, 0.09), rain)
	draw_rect(Rect2(LEFT, GROUND_Y, WORLD_W - LEFT, 720.0 - GROUND_Y), g)
	var edge := Color(0.22, 0.27, 0.19).lerp(Color(0.13, 0.16, 0.12), rain)
	draw_rect(Rect2(LEFT, GROUND_Y, WORLD_W - LEFT, 3.0), edge)

func _puddles() -> void:
	if rain < 0.15:
		return
	var alpha := clampf((rain - 0.15) / 0.85, 0.0, 1.0) * 0.30
	var xs := [260.0, 520.0, 830.0, 1150.0, 1420.0, 1700.0, 1960.0, 2240.0, 2560.0, 2860.0]
	for i in xs.size():
		var w := 70.0 + fmod(i * 31.0, 60.0)
		var center := Vector2(xs[i], GROUND_Y + 20.0 + fmod(i * 17.0, 18.0))
		# 扁椭圆水洼
		var pts := PackedVector2Array()
		for k in 16:
			var a := TAU * float(k) / 16.0
			pts.append(center + Vector2(cos(a) * w * 0.5, sin(a) * w * 0.11))
		draw_colored_polygon(pts, Color(0.24, 0.32, 0.40, alpha))
		# 涟漪
		var rr := fmod(t * 12.0 + i * 9.0, 22.0)
		var arc := PackedVector2Array()
		for k in 13:
			var a2 := PI + PI * float(k) / 12.0
			arc.append(center + Vector2(cos(a2) * rr, sin(a2) * rr * 0.24))
		draw_polyline(arc, Color(0.60, 0.72, 0.82, alpha * 1.6), 1.0)

func _grass_all() -> void:
	var base := Color(0.20, 0.26, 0.16).lerp(Color(0.12, 0.16, 0.11), rain)
	for g in _grass:
		var gx: float = g["x"]
		var gh: float = g["h"]
		var sway := sin(t * 2.0 + g["seed"]) * wind * 7.0
		for b in 3:
			var bx := gx + (b - 1) * 3.5
			var tip := Vector2(bx + sway * (0.6 + 0.2 * b), GROUND_Y - gh * (0.8 + 0.15 * b))
			var ctrl := Vector2(bx + sway * 0.35, GROUND_Y - gh * 0.5)
			draw_polyline(PackedVector2Array([Vector2(bx, GROUND_Y), ctrl, tip]), base, 1.6)

func _trees_all() -> void:
	for tr in _trees:
		var tx: float = tr["x"]
		var th: float = tr["h"]
		var tw: float = tr["w"]
		var s: float = tr["seed"]
		var sway := sin(t * 1.1 + s) * wind * 9.0
		var trunk_col := Color(0.18, 0.15, 0.12).lerp(Color(0.10, 0.09, 0.08), rain)
		var crown_col := Color(0.13, 0.22, 0.14).lerp(Color(0.07, 0.12, 0.09), rain)
		var crown_hi := Color(0.17, 0.28, 0.17).lerp(Color(0.09, 0.15, 0.11), rain)
		# 树干
		draw_rect(Rect2(tx - 4.0, GROUND_Y - th * 0.55, 8.0, th * 0.55), trunk_col)
		# 树冠（三层错落，越上越摆）
		var cy := GROUND_Y - th * 0.72
		draw_circle(Vector2(tx + sway * 0.5, cy), tw * 0.75, crown_col)
		draw_circle(Vector2(tx - tw * 0.42 + sway * 0.35, cy + tw * 0.28), tw * 0.52, crown_col)
		draw_circle(Vector2(tx + tw * 0.44 + sway * 0.6, cy + tw * 0.24), tw * 0.5, crown_col)
		draw_circle(Vector2(tx + sway * 0.8, cy - tw * 0.45), tw * 0.45, crown_hi)

func _cliff() -> void:
	# 岩檐：贴着画面顶端的一条石檐，向右收窄消失，玩家在它下面就是「躲雨」
	var rock := Color(0.14, 0.14, 0.16).lerp(Color(0.09, 0.09, 0.11), rain)
	var rock_hi := Color(0.24, 0.24, 0.27).lerp(Color(0.15, 0.15, 0.18), rain)

	var shelf := PackedVector2Array([
		Vector2(LEFT, -60), Vector2(720, -60), Vector2(720, 34), Vector2(600, 84),
		Vector2(430, 112), Vector2(250, 128), Vector2(80, 136), Vector2(LEFT, 140),
	])
	draw_colored_polygon(shelf, rock)
	var lower := PackedVector2Array([
		Vector2(720, 34), Vector2(600, 84), Vector2(430, 112), Vector2(250, 128), Vector2(80, 136), Vector2(LEFT, 140),
	])
	draw_polyline(lower, rock_hi, 2.0)

	# 最左侧的石柱，顺便挡住边界
	var pillar := PackedVector2Array([
		Vector2(LEFT, 100), Vector2(96, 120), Vector2(110, 300), Vector2(84, 470),
		Vector2(40, 540), Vector2(LEFT, 548),
	])
	draw_colored_polygon(pillar, rock)
	draw_line(Vector2(96, 120), Vector2(40, 540), rock_hi, 2.0)

	# 岩檐下的柔和阴影（左侧最暗，向右渐隐）
	for i in 10:
		var a := 0.16 * (1.0 - float(i) / 10.0)
		draw_rect(Rect2(i * 70.0, GROUND_Y, 70.0, 720.0 - GROUND_Y), Color(0.0, 0.0, 0.0, a))