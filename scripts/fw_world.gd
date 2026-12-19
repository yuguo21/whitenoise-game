extends Node2D
## Fireworks · 夜晚的烟花 的世界（全部代码绘制）
## 深夜天空 + 远山 + 地面 + 10 段（每段一个 myNoise 预设，段头一根路灯，走进去才亮）
## 天上不断有烟花升空炸开：每个段落用自己色系（色相 = 段号/10），三种花型（环+内芯 / 柳枝 / 双色）
## 段号 seg 和相机中心 cam_x 由 fw_main.gd 每帧写入

const LEFT := -320.0
const GROUND_Y := 560.0
const START_X := 120.0
const SEG_W := 560.0
const SEG_N := 10
const WORLD_W := START_X + SEG_W * SEG_N

var seg := 0
var cam_x := 640.0
var t := 0.0
var _bg: Array = []
var _rockets: Array = []
var _parts: Array = []
var _flashes: Array = []
var _spawn_t := 0.4

func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20260704
	for i in 190:
		_bg.append({
			"x": rng.randf_range(LEFT, WORLD_W), "y": rng.randf_range(6.0, 440.0),
			"r": rng.randf_range(0.6, 1.5), "ph": rng.randf() * TAU, "sp": rng.randf_range(0.5, 1.8),
		})

func _process(dt: float) -> void:
	t += dt
	# 升空
	_spawn_t -= dt
	if _spawn_t <= 0.0:
		_spawn_t = randf_range(0.40, 0.82)
		_launch()
	# 火箭
	var i := _rockets.size() - 1
	while i >= 0:
		var r: Dictionary = _rockets[i]
		r["y"] = float(r["y"]) + float(r["vy"]) * dt
		r["vy"] = float(r["vy"]) + 230.0 * dt
		if float(r["y"]) <= float(r["ty"]) or float(r["vy"]) >= -60.0:
			_explode(r)
			_rockets.remove_at(i)
		i -= 1
	# 火花
	i = _parts.size() - 1
	while i >= 0:
		var p: Dictionary = _parts[i]
		var v: Vector2 = p["vel"]
		v *= maxf(0.0, 1.0 - float(p["drag"]) * dt)
		v.y += float(p["grav"]) * dt
		p["vel"] = v
		p["pos"] = p["pos"] + v * dt
		p["life"] = float(p["life"]) - dt
		if float(p["life"]) <= 0.0:
			_parts.remove_at(i)
		i -= 1
	# 爆闪光环
	i = _flashes.size() - 1
	while i >= 0:
		if t - float(_flashes[i]["t0"]) > 0.4:
			_flashes.remove_at(i)
		i -= 1
	queue_redraw()

func _launch() -> void:
	var hue := fmod(float(seg) / float(SEG_N) + 0.02, 1.0)
	var h := fmod(hue + randf_range(-0.04, 0.04) + 1.0, 1.0)
	var x := clampf(cam_x + randf_range(-560.0, 560.0), LEFT + 40.0, WORLD_W - 40.0)
	_rockets.append({
		"x": x, "y": GROUND_Y - 6.0,
		"vy": randf_range(-700.0, -560.0),
		"ty": randf_range(110.0, 320.0),
		"col": Color.from_hsv(h, 0.72, 1.0),
		"hue": h,
	})

func _explode(r: Dictionary) -> void:
	var pos := Vector2(float(r["x"]), float(r["y"]))
	var col: Color = r["col"]
	var hue: float = r["hue"]
	var kind := randi() % 3
	var n := 64
	for i in n:
		var ang := TAU * float(i) / float(n) + randf_range(-0.05, 0.05)
		var speed := randf_range(150.0, 300.0)
		var drag := 1.9
		var grav := 170.0
		if kind == 1:
			# 柳枝：速度小、下坠慢、尾巴长
			speed = randf_range(70.0, 190.0)
			drag = 1.25
			grav = 115.0
		elif kind == 0 and i % 3 == 0:
			# 环 + 内芯
			speed *= 0.45
		var c := col
		if kind == 2 and i % 2 == 0:
			c = Color.from_hsv(fmod(hue + 0.45, 1.0), 0.70, 1.0)
		var life := randf_range(0.9, 1.5)
		_parts.append({
			"pos": pos, "vel": Vector2(cos(ang), sin(ang)) * speed + Vector2(0.0, -12.0),
			"life": life, "maxlife": life, "col": c, "drag": drag, "grav": grav,
		})
	_flashes.append({"pos": pos, "t0": t, "col": col})
	# 保险：同屏最多 1800 个火花
	while _parts.size() > 1800:
		_parts.pop_front()

func _draw() -> void:
	_sky()
	_bg_stars()
	_hills()
	_ground()
	_posts()
	_fx()

func _sky() -> void:
	var top := Color(0.010, 0.012, 0.036)
	var mid := Color(0.026, 0.034, 0.080)
	var low := Color(0.058, 0.066, 0.130)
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
		draw_circle(Vector2(float(s["x"]), float(s["y"])), float(s["r"]), Color(0.82, 0.88, 1.0, 0.18 + 0.45 * tw))

func _hills() -> void:
	var far := Color(0.048, 0.056, 0.108)
	var near := Color(0.026, 0.032, 0.060)
	var p1 := PackedVector2Array([Vector2(LEFT, 490)])
	var x := LEFT
	while x <= WORLD_W:
		p1.append(Vector2(x, 490.0 - 44.0 * sin(x * 0.0020) - 22.0 * sin(x * 0.0007 + 1.1)))
		x += 70.0
	p1.append(Vector2(WORLD_W, GROUND_Y + 20.0))
	p1.append(Vector2(LEFT, GROUND_Y + 20.0))
	draw_colored_polygon(p1, far)

	var p2 := PackedVector2Array([Vector2(LEFT, 514)])
	x = LEFT
	while x <= WORLD_W:
		p2.append(Vector2(x, 514.0 - 26.0 * sin(x * 0.0027 + 2.0) - 12.0 * sin(x * 0.0010)))
		x += 60.0
	p2.append(Vector2(WORLD_W, GROUND_Y + 20.0))
	p2.append(Vector2(LEFT, GROUND_Y + 20.0))
	draw_colored_polygon(p2, near)

func _ground() -> void:
	draw_rect(Rect2(LEFT, GROUND_Y, WORLD_W - LEFT, 720.0 - GROUND_Y), Color(0.030, 0.036, 0.062))
	draw_rect(Rect2(LEFT, GROUND_Y, WORLD_W - LEFT, 2.0), Color(0.22, 0.27, 0.38, 0.85))
	# 当前段落地面底部亮一条（颜色 = 该段烟花色系）
	var gx := START_X + float(seg) * SEG_W
	var gc: Color = Color.from_hsv(float(seg) / float(SEG_N), 0.65, 1.0)
	draw_rect(Rect2(gx + 8.0, 690.0, SEG_W - 16.0, 4.0), Color(gc.r, gc.g, gc.b, 0.55))

## 每段段头的路灯：走进该段，那段的路灯才亮（柱旁不写字）
func _posts() -> void:
	for i in SEG_N + 1:
		var x := START_X + float(i) * SEG_W
		var lit := (i == seg) and i < SEG_N
		var pole_col := Color(0.50, 0.58, 0.74) if lit else Color(0.17, 0.21, 0.29)
		draw_line(Vector2(x, GROUND_Y), Vector2(x, GROUND_Y - 82.0), pole_col, 3.0)
		if i >= SEG_N:
			draw_circle(Vector2(x, GROUND_Y - 86.0), 4.2, Color(0.16, 0.19, 0.26))
			continue
		var c: Color = Color.from_hsv(float(i) / float(SEG_N), 0.65, 1.0)
		var lp := Vector2(x, GROUND_Y - 86.0)
		if lit:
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
			draw_circle(lp, 5.0, Color(0.22, 0.26, 0.34))
			draw_circle(lp, 3.0, Color(0.14, 0.17, 0.23))

## 烟花：爆闪光环 + 上升的火箭 + 炸开的火花
func _fx() -> void:
	for f in _flashes:
		var age: float = t - float(f["t0"])
		var a := clampf(1.0 - age / 0.4, 0.0, 1.0)
		var c: Color = f["col"]
		var pos: Vector2 = f["pos"]
		draw_circle(pos, 30.0 + age * 120.0, Color(c.r, c.g, c.b, 0.10 * a))
		draw_arc(pos, 14.0 + age * 340.0, 0.0, TAU, 40, Color(c.r, c.g, c.b, 0.45 * a), 2.5, true)

	for r in _rockets:
		var rp := Vector2(float(r["x"]), float(r["y"]))
		var rc: Color = r["col"]
		draw_line(rp + Vector2(0, 4), rp + Vector2(0, 26), Color(rc.r, rc.g, rc.b, 0.35), 3.0, true)
		draw_line(rp + Vector2(0, 2), rp + Vector2(0, 12), Color(rc.r, rc.g, rc.b, 0.75), 2.0, true)
		draw_circle(rp, 3.2, Color(1.0, 0.95, 0.85, 0.95))
		draw_circle(rp, 6.0, Color(rc.r, rc.g, rc.b, 0.35))

	for p in _parts:
		var k := clampf(float(p["life"]) / float(p["maxlife"]), 0.0, 1.0)
		var c2: Color = p["col"]
		var pp: Vector2 = p["pos"]
		var v2: Vector2 = p["vel"]
		# 尾焰
		draw_line(pp, pp - v2 * 0.038, Color(c2.r, c2.g, c2.b, 0.50 * k), 1.8, true)
		# 星火
		draw_circle(pp, 1.4 + 2.4 * k, Color(c2.r, c2.g, c2.b, 0.92 * k))
		if k > 0.55:
			draw_circle(pp, 1.3 * k, Color(1.0, 1.0, 1.0, 0.85 * k))