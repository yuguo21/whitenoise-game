extends Node2D
## Buddhist Ceremony · 天上那张嘴 的世界（全部代码绘制）
## 暮色天空 + 远山 + 石路 + 12 段（每段一个 myNoise 预设，段头一根路灯，走进去才亮）
## 天空正中央有一张巨大的嘴，一直不停地说话（开合、露齿、动舌、两侧声波）
## 段号 seg 和相机中心 cam_x 由 cer_main.gd 每帧写入

const LEFT := -320.0
const GROUND_Y := 560.0
const START_X := 120.0
const SEG_W := 560.0
const SEG_N := 12
const WORLD_W := START_X + SEG_W * SEG_N
const MOUTH_Y := 172.0

var seg := 0
var cam_x := 640.0
var t := 0.0
var _bg: Array = []

func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4122026
	for i in 150:
		_bg.append({
			"x": rng.randf_range(LEFT, WORLD_W), "y": rng.randf_range(8.0, 360.0),
			"r": rng.randf_range(0.6, 1.5), "ph": rng.randf() * TAU, "sp": rng.randf_range(0.5, 1.8),
		})

func _process(dt: float) -> void:
	t += dt
	queue_redraw()

func _draw() -> void:
	_sky()
	_bg_stars()
	_mouth_glow()
	_hills()
	_ground()
	_posts()
	_mouth()

func _sky() -> void:
	# 暮色：顶上深紫蓝，越往地平线越暖（香火/烛光的橙）
	var top := Color(0.030, 0.028, 0.070)
	var mid := Color(0.090, 0.062, 0.110)
	var low := Color(0.230, 0.130, 0.110)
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
		draw_circle(Vector2(float(s["x"]), float(s["y"])), float(s["r"]), Color(1.0, 0.92, 0.82, 0.10 + 0.30 * tw))

## 嘴后面的暖色光晕（带顶点色的圆盘，边缘透明）
func _mouth_glow() -> void:
	var r := 470.0
	var segs := 48
	var pts := PackedVector2Array([Vector2(cam_x, MOUTH_Y)])
	var cols := PackedColorArray([Color(1.0, 0.55, 0.32, 0.15)])
	for i in segs:
		var a := TAU * float(i) / float(segs)
		pts.append(Vector2(cam_x + cos(a) * r, MOUTH_Y + sin(a) * r))
		cols.append(Color(1.0, 0.55, 0.32, 0.0))
	for i in segs:
		var a2 := 1 + i
		var b2 := 1 + (i + 1) % segs
		draw_polygon(PackedVector2Array([pts[0], pts[a2], pts[b2]]), PackedColorArray([cols[0], cols[1], cols[1]]))

func _hills() -> void:
	var far := Color(0.075, 0.052, 0.085)
	var near := Color(0.040, 0.032, 0.056)
	var p1 := PackedVector2Array([Vector2(LEFT, 488)])
	var x := LEFT
	while x <= WORLD_W:
		p1.append(Vector2(x, 488.0 - 46.0 * sin(x * 0.0018) - 22.0 * sin(x * 0.0007 + 0.8)))
		x += 70.0
	p1.append(Vector2(WORLD_W, GROUND_Y + 20.0))
	p1.append(Vector2(LEFT, GROUND_Y + 20.0))
	draw_colored_polygon(p1, far)

	var p2 := PackedVector2Array([Vector2(LEFT, 514)])
	x = LEFT
	while x <= WORLD_W:
		p2.append(Vector2(x, 514.0 - 26.0 * sin(x * 0.0026 + 2.0) - 12.0 * sin(x * 0.0010)))
		x += 60.0
	p2.append(Vector2(WORLD_W, GROUND_Y + 20.0))
	p2.append(Vector2(LEFT, GROUND_Y + 20.0))
	draw_colored_polygon(p2, near)

func _ground() -> void:
	# 石板地面
	draw_rect(Rect2(LEFT, GROUND_Y, WORLD_W - LEFT, 720.0 - GROUND_Y), Color(0.050, 0.042, 0.058))
	draw_rect(Rect2(LEFT, GROUND_Y, WORLD_W - LEFT, 2.0), Color(0.34, 0.27, 0.30, 0.85))
	# 石板缝
	var sx := LEFT + 40.0
	while sx < WORLD_W:
		draw_line(Vector2(sx, GROUND_Y + 6.0), Vector2(sx - 26.0, 720.0), Color(0.10, 0.085, 0.11, 0.7), 1.5)
		sx += 150.0
	# 当前段落地面的暖色亮条
	var gx := START_X + float(seg) * SEG_W
	draw_rect(Rect2(gx + 8.0, 690.0, SEG_W - 16.0, 4.0), Color(1.0, 0.62, 0.30, 0.55))

## 每段段头的路灯：走进该段，那段的路灯才亮（柱旁不写字）
func _posts() -> void:
	for i in SEG_N + 1:
		var x := START_X + float(i) * SEG_W
		var lit := (i == seg) and i < SEG_N
		var pole_col := Color(0.52, 0.44, 0.46) if lit else Color(0.17, 0.14, 0.18)
		draw_line(Vector2(x, GROUND_Y), Vector2(x, GROUND_Y - 82.0), pole_col, 3.0)
		if i >= SEG_N:
			draw_circle(Vector2(x, GROUND_Y - 86.0), 4.2, Color(0.15, 0.12, 0.15))
			continue
		var c: Color = Color.from_hsv(fmod(0.06 + float(i) * 0.083, 1.0), 0.58, 1.0)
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
			draw_circle(lp, 5.0, Color(0.20, 0.17, 0.21))
			draw_circle(lp, 3.0, Color(0.13, 0.10, 0.13))

# ---------- 巨嘴 ----------

## 说话的开合程度 0~1：几组不同节奏的音节叠在一起，说一阵换口气
func _talk_open() -> float:
	var phrase := fmod(t, 6.2)
	var talk := 1.0
	if phrase > 5.3:
		# 换气：短短不到 1 秒把嘴合上
		if phrase < 5.6:
			talk = 1.0 - (phrase - 5.3) / 0.3
		elif phrase < 5.9:
			talk = 0.0
		else:
			talk = (phrase - 5.9) / 0.3
		talk = clampf(talk, 0.0, 1.0)
	var syl := 0.50 * absf(sin(t * 6.6)) + 0.32 * absf(sin(t * 10.7 + 1.3)) + 0.18 * absf(sin(t * 3.3 + 0.4))
	return clampf(syl * 1.08, 0.0, 1.0) * (0.06 + 0.94 * talk)

func _mouth() -> void:
	var cx := cam_x
	var cy := MOUTH_Y
	var W := 250.0
	var N := 32
	var o := _talk_open()
	var h_up := 34.0
	var h_lo := 104.0
	var lip_up := 30.0
	var lip_lo := 38.0

	var inner_up := PackedVector2Array()
	var inner_lo := PackedVector2Array()
	var outer_up := PackedVector2Array()
	var outer_lo := PackedVector2Array()
	for i in N + 1:
		var u := -1.0 + 2.0 * float(i) / float(N)
		var arch := 1.0 - u * u
		var line_y := cy + 10.0 * arch
		var x := cx + u * W
		var iu := line_y - (3.0 + o * h_up) * arch
		var il := line_y + (3.0 + o * h_lo) * arch
		var taper := pow(maxf(arch, 0.0), 0.6)
		inner_up.append(Vector2(x, iu))
		inner_lo.append(Vector2(x, il))
		outer_up.append(Vector2(x, iu - lip_up * taper))
		outer_lo.append(Vector2(x, il + lip_lo * taper))

	# 1) 口腔内部
	var cavity := PackedVector2Array()
	for p in inner_up:
		cavity.append(p)
	for i in range(N, -1, -1):
		cavity.append(inner_lo[i])
	draw_colored_polygon(cavity, Color(0.085, 0.018, 0.028))

	# 2) 舌头（嘴张大了才看得见）
	if o > 0.22:
		var ty := cy + 10.0 + o * h_lo - 26.0
		draw_set_transform(Vector2(cx, ty), 0.0, Vector2(1.0, 0.36))
		draw_circle(Vector2.ZERO, 92.0, Color(0.52, 0.16, 0.19))
		draw_circle(Vector2.ZERO, 64.0, Color(0.62, 0.21, 0.23))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 3) 牙（上下各一排）
	if o > 0.16:
		var k := clampf((o - 0.10) * 2.6, 0.0, 1.0)
		var tooth_col := Color(0.93, 0.90, 0.82)
		var gap_col := Color(0.42, 0.38, 0.36)
		var u0 := -0.60
		var u1 := 0.60
		var count := 8
		for j in count:
			var ua := u0 + (u1 - u0) * float(j) / float(count)
			var ub := u0 + (u1 - u0) * float(j + 1) / float(count)
			var g := 0.018
			var a1 := ua + g
			var a2 := ub - g
			# 上牙：挂在上唇内沿往下
			var p1 := _edge_pt(cx, cy, W, o, h_up, h_lo, true, a1)
			var p2 := _edge_pt(cx, cy, W, o, h_up, h_lo, true, a2)
			var th := 17.0 * k
			draw_colored_polygon(PackedVector2Array([p1, p2, p2 + Vector2(0, th), p1 + Vector2(0, th - 2.0)]), tooth_col)
			draw_line(p1 + Vector2(0, th - 1.0), p2 + Vector2(0, th - 1.0), gap_col, 1.2)
			# 下牙：立在下唇内沿往上
			var q1 := _edge_pt(cx, cy, W, o, h_up, h_lo, false, a1 + 0.02)
			var q2 := _edge_pt(cx, cy, W, o, h_up, h_lo, false, a2 - 0.02)
			var th2 := 13.0 * k
			draw_colored_polygon(PackedVector2Array([q1, q2, q2 + Vector2(0, -th2), q1 + Vector2(0, -th2 + 2.0)]), tooth_col)
			draw_line(q1 + Vector2(0, -th2 + 1.0), q2 + Vector2(0, -th2 + 1.0), gap_col, 1.2)

	# 4) 嘴唇：上唇、下唇（比口腔亮）
	var lip_up_poly := PackedVector2Array()
	for p in outer_up:
		lip_up_poly.append(p)
	for i in range(N, -1, -1):
		lip_up_poly.append(inner_up[i])
	draw_colored_polygon(lip_up_poly, Color(0.40, 0.13, 0.13))

	var lip_lo_poly := PackedVector2Array()
	for p in inner_lo:
		lip_lo_poly.append(p)
	for i in range(N, -1, -1):
		lip_lo_poly.append(outer_lo[i])
	draw_colored_polygon(lip_lo_poly, Color(0.47, 0.16, 0.14))

	# 下唇高光
	var hl := PackedVector2Array()
	for i in range(6, N - 5):
		var u := -1.0 + 2.0 * float(i) / float(N)
		var arch := 1.0 - u * u
		var taper := pow(maxf(arch, 0.0), 0.6)
		hl.append(Vector2(cx + u * W, cy + 10.0 * arch + (3.0 + o * h_lo) * arch + lip_lo * taper * 0.45))
	if hl.size() >= 2:
		draw_polyline(hl, Color(0.70, 0.30, 0.26, 0.55), 3.0, true)

	# 5) 外轮廓
	var outline := PackedVector2Array()
	for p in outer_up:
		outline.append(p)
	for i in range(N, -1, -1):
		outline.append(outer_lo[i])
	outline.append(outer_up[0])
	draw_polyline(outline, Color(0.14, 0.05, 0.06, 0.92), 4.5, true)

	# 6) 两侧的声波弧线（说话时往外扩）
	for side in [-1.0, 1.0]:
		var base_ang := 0.0 if side > 0.0 else PI
		for k in 3:
			var rr := W + 42.0 + float(k) * 34.0 + 8.0 * sin(t * 4.0 + float(k))
			var pts := PackedVector2Array()
			for j in 7:
				var da := deg_to_rad(-26.0 + 52.0 * float(j) / 6.0)
				pts.append(Vector2(cx + cos(base_ang + da) * rr, cy + sin(base_ang + da) * rr * 0.92 + 6.0))
			var al := (0.16 + 0.34 * o) * (1.0 - 0.24 * float(k))
			draw_polyline(pts, Color(1.0, 0.78, 0.55, al), 3.0, true)

## 嘴内沿（上/下）在参数 u 处的点
func _edge_pt(cx: float, cy: float, W: float, o: float, h_up: float, h_lo: float, upper: bool, u: float) -> Vector2:
	var arch := 1.0 - u * u
	var line_y := cy + 10.0 * arch
	if upper:
		return Vector2(cx + u * W, line_y - (3.0 + o * h_up) * arch)
	return Vector2(cx + u * W, line_y + (3.0 + o * h_lo) * arch)