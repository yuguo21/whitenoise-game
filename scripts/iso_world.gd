extends Node2D
## Isochronic Tones · 星空 的世界（全部代码绘制）
## 夜空 + 10 颗不同颜色的星星 + 13 段路（每段一个 myNoise 预设）
## 每走进一个新段落，10 颗彩星就平滑地飘到一组新位置（新的星座图案）
## 段落编号 seg 由 iso_main.gd 每帧写入

const LEFT := -320.0
const GROUND_Y := 560.0
const START_X := 120.0
const SEG_W := 560.0
const SEG_N := 13
const WORLD_W := START_X + SEG_W * SEG_N
const SKY_BOTTOM := 470.0
const STAR_N := 10

const PRESET_CN := ["冥想室", "白色", "粉色", "棕色", "专注状态", "深度睡眠", "深度冥想", "放松", "充满灵感的", "专注", "学习", "清醒", "脑力"]

## 10 颗彩星的颜色（红、橙、黄、绿、青、蓝、紫、粉、白、金）
const STAR_COLORS := [
	Color(1.00, 0.36, 0.36), Color(1.00, 0.62, 0.25), Color(1.00, 0.92, 0.36), Color(0.48, 0.95, 0.45), Color(0.30, 0.92, 0.85),
	Color(0.40, 0.65, 1.00), Color(0.66, 0.48, 1.00), Color(1.00, 0.48, 0.86), Color(0.96, 0.96, 1.00), Color(0.96, 0.76, 0.55),
]

var seg := 0
var t := 0.0
var _bg: Array = []
var _stars: Array = []

func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261218
	for i in 220:
		_bg.append({
			"x": rng.randf_range(LEFT, WORLD_W), "y": rng.randf_range(6.0, SKY_BOTTOM - 60.0),
			"r": rng.randf_range(0.6, 1.5), "ph": rng.randf() * TAU, "sp": rng.randf_range(0.5, 1.8),
		})

	var pts := _pattern(0)
	for i in STAR_N:
		_stars.append({
			"pos": pts[i], "target": pts[i],
			"delay": 0.0,
			"ph": rng.randf() * TAU, "sp": rng.randf_range(1.4, 3.2),
		})
	seg = 0

## 第 s 段的 10 颗星位置：以该段中点为圆心的天空里，用固定种子生成（每次进去都是同一个图案）
func _pattern(s: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 90210 + s * 7919
	var cx := START_X + (float(s) + 0.5) * SEG_W
	var pts: Array = []
	for i in STAR_N:
		var p := Vector2(cx, 190.0)
		for attempt in 60:
			var cand := Vector2(cx + rng.randf_range(-500.0, 500.0), rng.randf_range(54.0, 336.0))
			var ok := true
			for q in pts:
				if cand.distance_to(q) < 72.0:
					ok = false
					break
			p = cand
			if ok:
				break
		pts.append(p)
	return pts

## 进入新段落：给 10 颗星安排新位置（陆续出发，平滑飘过去）
func set_segment(s: int) -> void:
	s = clampi(s, 0, SEG_N - 1)
	if s == seg:
		return
	seg = s
	var pts := _pattern(s)
	for i in _stars.size():
		_stars[i]["target"] = pts[i]
		_stars[i]["delay"] = float(i) * 0.05

func _process(dt: float) -> void:
	t += dt
	for st in _stars:
		var d: float = st["delay"]
		if d > 0.0:
			st["delay"] = d - dt
		else:
			var pos: Vector2 = st["pos"]
			var tgt: Vector2 = st["target"]
			st["pos"] = pos.lerp(tgt, 1.0 - exp(-dt * 3.2))
	queue_redraw()

func _draw() -> void:
	_sky()
	_bg_stars()
	_constellation()
	_colored_stars()
	_hills()
	_ground()
	_posts()

func _sky() -> void:
	var top := Color(0.012, 0.016, 0.046)
	var mid := Color(0.036, 0.046, 0.112)
	var low := Color(0.082, 0.082, 0.160)
	var bands := 26
	for i in bands:
		var f := float(i) / float(bands - 1)
		var col: Color
		if f < 0.55:
			col = top.lerp(mid, f / 0.55)
		else:
			col = mid.lerp(low, (f - 0.55) / 0.45)
		draw_rect(Rect2(LEFT, f * GROUND_Y, WORLD_W - LEFT, GROUND_Y / float(bands) + 1.0), col)

func _bg_stars() -> void:
	for s in _bg:
		var tw := absf(sin(t * float(s["sp"]) + float(s["ph"])))
		draw_circle(Vector2(float(s["x"]), float(s["y"])), float(s["r"]), Color(0.80, 0.86, 1.0, 0.18 + 0.45 * tw))

## 10 颗彩星之间用很淡的线连成一个星座
func _constellation() -> void:
	for i in _stars.size() - 1:
		var a: Vector2 = _stars[i]["pos"]
		var b: Vector2 = _stars[i + 1]["pos"]
		draw_line(a, b, Color(0.75, 0.82, 1.0, 0.10), 1.2, true)

func _colored_stars() -> void:
	for i in _stars.size():
		var p: Vector2 = _stars[i]["pos"]
		var c: Color = STAR_COLORS[i % STAR_COLORS.size()]
		var tw := 0.72 + 0.28 * absf(sin(t * float(_stars[i]["sp"]) + float(_stars[i]["ph"])))
		# 光晕
		draw_circle(p, 16.0, Color(c.r, c.g, c.b, 0.10 * tw))
		draw_circle(p, 9.0, Color(c.r, c.g, c.b, 0.16 * tw))
		# 十字星芒
		var arm := 13.0 * tw
		draw_line(p + Vector2(-arm, 0), p + Vector2(arm, 0), Color(c.r, c.g, c.b, 0.55 * tw), 1.4, true)
		draw_line(p + Vector2(0, -arm), p + Vector2(0, arm), Color(c.r, c.g, c.b, 0.55 * tw), 1.4, true)
		# 星核
		draw_circle(p, 5.6, Color(c.r, c.g, c.b, 0.96))
		draw_circle(p, 2.4, Color(1.0, 1.0, 1.0, 0.95 * tw))

func _hills() -> void:
	var far := Color(0.050, 0.058, 0.110)
	var near := Color(0.028, 0.034, 0.064)
	var p1 := PackedVector2Array([Vector2(LEFT, 486)])
	var x := LEFT
	while x <= WORLD_W:
		p1.append(Vector2(x, 486.0 - 44.0 * sin(x * 0.0019) - 24.0 * sin(x * 0.0007 + 1.3)))
		x += 70.0
	p1.append(Vector2(WORLD_W, GROUND_Y + 20.0))
	p1.append(Vector2(LEFT, GROUND_Y + 20.0))
	draw_colored_polygon(p1, far)

	var p2 := PackedVector2Array([Vector2(LEFT, 512)])
	x = LEFT
	while x <= WORLD_W:
		p2.append(Vector2(x, 512.0 - 26.0 * sin(x * 0.0028 + 2.2) - 14.0 * sin(x * 0.0011)))
		x += 60.0
	p2.append(Vector2(WORLD_W, GROUND_Y + 20.0))
	p2.append(Vector2(LEFT, GROUND_Y + 20.0))
	draw_colored_polygon(p2, near)

func _ground() -> void:
	draw_rect(Rect2(LEFT, GROUND_Y, WORLD_W - LEFT, 720.0 - GROUND_Y), Color(0.034, 0.044, 0.068))
	draw_rect(Rect2(LEFT, GROUND_Y, WORLD_W - LEFT, 2.0), Color(0.22, 0.28, 0.38, 0.85))
	# 当前段落的地面底部亮一条，表示「你正站在这段」
	var gx := START_X + float(seg) * SEG_W
	var gc: Color = Color.from_hsv(float(seg) / float(SEG_N), 0.55, 1.0)
	draw_rect(Rect2(gx + 8.0, 690.0, SEG_W - 16.0, 4.0), Color(gc.r, gc.g, gc.b, 0.55))

## 每段开头的路灯柱（柱旁不写字）：玩家走进该段时，该段的路灯点亮并在地上打出一片光，其它路灯是暗的
func _posts() -> void:
	for i in SEG_N + 1:
		var x := START_X + float(i) * SEG_W
		var lit := (i == seg) and i < SEG_N
		var pole_col := Color(0.50, 0.58, 0.74) if lit else Color(0.17, 0.21, 0.29)
		draw_line(Vector2(x, GROUND_Y), Vector2(x, GROUND_Y - 82.0), pole_col, 3.0)
		if i >= SEG_N:
			# 路的尽头那一根：没有所属段落，永远不亮
			draw_circle(Vector2(x, GROUND_Y - 86.0), 4.2, Color(0.16, 0.19, 0.26))
			continue
		var c: Color = Color.from_hsv(float(i) / float(SEG_N), 0.55, 1.0)
		var lp := Vector2(x, GROUND_Y - 86.0)
		if lit:
			# 点亮：地面光池 + 多层光晕 + 亮灯芯
			draw_set_transform(Vector2(x, GROUND_Y), 0.0, Vector2(1.0, 0.22))
			draw_circle(Vector2.ZERO, 120.0, Color(c.r, c.g, c.b, 0.05))
			draw_circle(Vector2.ZERO, 80.0, Color(c.r, c.g, c.b, 0.08))
			draw_circle(Vector2.ZERO, 46.0, Color(c.r, c.g, c.b, 0.13))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			draw_circle(lp, 30.0, Color(c.r, c.g, c.b, 0.10))
			draw_circle(lp, 16.0, Color(c.r, c.g, c.b, 0.22))
			draw_circle(lp, 9.0, Color(c.r, c.g, c.b, 0.42))
			draw_circle(lp, 5.2, Color(c.r, c.g, c.b, 1.0))
			draw_circle(lp, 2.4, Color(1.0, 1.0, 1.0, 0.95))
		else:
			# 没亮：灯头是暗的灯珠
			draw_circle(lp, 5.0, Color(0.22, 0.26, 0.34))
			draw_circle(lp, 3.0, Color(0.14, 0.17, 0.23))