extends Node2D
## Dark Dungeon · 蓝鲸 的世界（全部代码绘制）
## 幽暗的地牢：洞顶石钟乳 + 远壁 + 石板地面 + 12 段（每段一个 myNoise 预设，段头一根火把柱，走进去才亮）
## 上空有一只半透明的蓝色鲸鱼慢慢游荡（跟着相机、左右缓慢巡游、上下起伏、摆尾鳍），不时张开嘴吐出泡泡
## 段号 seg 和相机中心 cam_x 由 dg_main.gd 每帧写入

const LEFT := -320.0
const GROUND_Y := 560.0
const START_X := 120.0
const SEG_W := 560.0
const SEG_N := 12
const WORLD_W := START_X + SEG_W * SEG_N

var seg := 0
var cam_x := 640.0
var t := 0.0
var _dust: Array = []
var _ceiling: Array = []
var _bubbles: Array = []

# 鲸鱼张嘴状态机：0 闭着等下一次，1 张开中，2 张着，3 合上中
var _m_state := 0
var _m_t := 0.0
var _next_open := 4.0
var _mouth := 0.0
var _bub_t := 0.0

var _body := PackedVector2Array([
	Vector2(255, -8), Vector2(232, -46), Vector2(160, -82), Vector2(50, -90),
	Vector2(-60, -78), Vector2(-150, -52), Vector2(-205, -26),
	Vector2(-262, -60), Vector2(-248, -16), Vector2(-264, 30), Vector2(-205, 2),
	Vector2(-140, 26), Vector2(-50, 52), Vector2(40, 64), Vector2(118, 44),
	Vector2(252, 4),
])
var _jaw := PackedVector2Array([
	Vector2(118, 44), Vector2(252, 4), Vector2(247, 26), Vector2(112, 66), Vector2(42, 64),
])
var _flipper := PackedVector2Array([
	Vector2(96, 48), Vector2(34, 62), Vector2(-16, 112), Vector2(30, 98), Vector2(96, 72),
])
var _body_s := PackedVector2Array()
var _jaw_s := PackedVector2Array()
var _flipper_s := PackedVector2Array()

## Chaikin 切角：把多边形折线磨圆，鲸鱼轮廓才顺滑
func _chaikin(pts: PackedVector2Array, iters: int) -> PackedVector2Array:
	var cur := pts
	for _it in iters:
		var out := PackedVector2Array()
		var n := cur.size()
		for i in n:
			var a := cur[i]
			var b := cur[(i + 1) % n]
			out.append(a.lerp(b, 0.25))
			out.append(a.lerp(b, 0.75))
		cur = out
	return cur

func _ready() -> void:
	_body_s = _chaikin(_body, 2)
	_jaw_s = _chaikin(_jaw, 2)
	_flipper_s = _chaikin(_flipper, 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7712
	for i in 110:
		_dust.append({
			"x": rng.randf_range(LEFT, WORLD_W), "y": rng.randf_range(40.0, GROUND_Y - 30.0),
			"r": rng.randf_range(0.6, 1.4), "ph": rng.randf() * TAU, "sp": rng.randf_range(0.4, 1.4),
		})
	var x := LEFT
	while x < WORLD_W:
		_ceiling.append({"x": x, "w": rng.randf_range(26.0, 70.0), "h": rng.randf_range(34.0, 130.0)})
		x += rng.randf_range(90.0, 190.0)
	_next_open = rng.randf_range(3.0, 5.0)

func _process(dt: float) -> void:
	t += dt
	# 鲸鱼张嘴循环
	match _m_state:
		0:
			_next_open -= dt
			if _next_open <= 0.0:
				_m_state = 1
				_m_t = 0.0
		1:
			_m_t += dt
			_mouth = clampf(_m_t / 0.5, 0.0, 1.0)
			if _m_t >= 0.5:
				_m_state = 2
				_m_t = 0.0
		2:
			_mouth = 1.0
			_m_t += dt
			if _m_t >= 1.05:
				_m_state = 3
				_m_t = 0.0
		3:
			_mouth = clampf(1.0 - _m_t / 0.55, 0.0, 1.0)
			_m_t += dt
			if _m_t >= 0.55:
				_m_state = 0
				_mouth = 0.0
				_m_t = 0.0
				_next_open = randf_range(5.0, 10.0)

	# 张嘴时从嘴边冒泡泡
	if _mouth > 0.45:
		_bub_t -= dt
		if _bub_t <= 0.0:
			_bub_t = 0.16
			var mp := _whale_pos()
			var face := _whale_face()
			_bubbles.append({
				"pos": Vector2(mp.x + face * (232.0 + randf_range(-14.0, 10.0)), mp.y + 34.0 + randf_range(0.0, 26.0)),
				"r": randf_range(2.0, 5.5), "life": randf_range(1.4, 2.4), "maxlife": 2.4, "ph": randf() * TAU,
			})
	var i := _bubbles.size() - 1
	while i >= 0:
		var b: Dictionary = _bubbles[i]
		b["pos"] = b["pos"] + Vector2(sin(t * 3.0 + float(b["ph"])) * 22.0 * dt, -46.0 * dt)
		b["life"] = float(b["life"]) - dt
		if float(b["life"]) <= 0.0:
			_bubbles.remove_at(i)
		i -= 1
	queue_redraw()

func _whale_pos() -> Vector2:
	return Vector2(cam_x + sin(t * 0.22) * 430.0, 152.0 + sin(t * 0.55) * 16.0)

func _whale_face() -> float:
	return 1.0 if cos(t * 0.22) >= 0.0 else -1.0

func _draw() -> void:
	_sky()
	_dust_draw()
	_hills()
	_ground()
	_posts()
	_whale()
	_bubbles_draw()

func _sky() -> void:
	var top := Color(0.016, 0.022, 0.040)
	var mid := Color(0.030, 0.044, 0.070)
	var low := Color(0.056, 0.080, 0.112)
	var bands := 26
	for i in bands:
		var f := float(i) / float(bands - 1)
		var col: Color
		if f < 0.55:
			col = top.lerp(mid, f / 0.55)
		else:
			col = mid.lerp(low, (f - 0.55) / 0.45)
		draw_rect(Rect2(LEFT, f * GROUND_Y, WORLD_W - LEFT, GROUND_Y / float(bands) + 1.0), col)
	# 洞顶石钟乳剪影
	for c in _ceiling:
		var cx: float = c["x"]
		var w: float = c["w"]
		var h: float = c["h"]
		draw_colored_polygon(PackedVector2Array([Vector2(cx - w, -2), Vector2(cx + w, -2), Vector2(cx, h)]), Color(0.040, 0.055, 0.082))

func _dust_draw() -> void:
	for s in _dust:
		var tw := absf(sin(t * float(s["sp"]) + float(s["ph"])))
		draw_circle(Vector2(float(s["x"]), float(s["y"])), float(s["r"]), Color(0.62, 0.80, 1.0, 0.06 + 0.16 * tw))

func _hills() -> void:
	var far := Color(0.050, 0.070, 0.100)
	var near := Color(0.030, 0.044, 0.064)
	var p1 := PackedVector2Array([Vector2(LEFT, 486)])
	var x := LEFT
	while x <= WORLD_W:
		p1.append(Vector2(x, 486.0 - 44.0 * sin(x * 0.0019) - 22.0 * sin(x * 0.0007 + 1.0)))
		x += 70.0
	p1.append(Vector2(WORLD_W, GROUND_Y + 20.0))
	p1.append(Vector2(LEFT, GROUND_Y + 20.0))
	draw_colored_polygon(p1, far)

	var p2 := PackedVector2Array([Vector2(LEFT, 512)])
	x = LEFT
	while x <= WORLD_W:
		p2.append(Vector2(x, 512.0 - 26.0 * sin(x * 0.0027 + 2.1) - 12.0 * sin(x * 0.0010)))
		x += 60.0
	p2.append(Vector2(WORLD_W, GROUND_Y + 20.0))
	p2.append(Vector2(LEFT, GROUND_Y + 20.0))
	draw_colored_polygon(p2, near)

func _ground() -> void:
	draw_rect(Rect2(LEFT, GROUND_Y, WORLD_W - LEFT, 720.0 - GROUND_Y), Color(0.042, 0.054, 0.076))
	draw_rect(Rect2(LEFT, GROUND_Y, WORLD_W - LEFT, 2.0), Color(0.24, 0.32, 0.42, 0.85))
	var sx := LEFT + 40.0
	while sx < WORLD_W:
		draw_line(Vector2(sx, GROUND_Y + 6.0), Vector2(sx - 26.0, 720.0), Color(0.10, 0.13, 0.17, 0.7), 1.5)
		sx += 150.0
	# 当前段落地面底部亮一条
	var gx := START_X + float(seg) * SEG_W
	var gc: Color = Color.from_hsv(float(seg) / float(SEG_N), 0.60, 1.0)
	draw_rect(Rect2(gx + 8.0, 690.0, SEG_W - 16.0, 4.0), Color(gc.r, gc.g, gc.b, 0.55))

## 每段段头的火把柱：走进该段，那段才亮（柱旁不写字）
func _posts() -> void:
	for i in SEG_N + 1:
		var x := START_X + float(i) * SEG_W
		var lit := (i == seg) and i < SEG_N
		var pole_col := Color(0.50, 0.56, 0.68) if lit else Color(0.16, 0.19, 0.25)
		draw_line(Vector2(x, GROUND_Y), Vector2(x, GROUND_Y - 82.0), pole_col, 3.0)
		if i >= SEG_N:
			draw_circle(Vector2(x, GROUND_Y - 86.0), 4.2, Color(0.15, 0.18, 0.24))
			continue
		var c: Color = Color.from_hsv(float(i) / float(SEG_N), 0.58, 1.0)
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
			draw_circle(lp, 5.0, Color(0.20, 0.24, 0.31))
			draw_circle(lp, 3.0, Color(0.13, 0.16, 0.21))

# ---------- 鲸鱼 ----------

## 把鲸鱼本地坐标（朝右）换到世界坐标：先按朝向镜像，再随游动方向轻微倾斜
func _wpt(p: Vector2, wp: Vector2, face: float, tilt: float) -> Vector2:
	return wp + Vector2(p.x * face, p.y).rotated(tilt)

func _whale() -> void:
	var wp := _whale_pos()
	var vx := cos(t * 0.22)
	var face := _whale_face()
	var tilt := clampf(vx, -1.0, 1.0) * 0.07
	var open_ang := _mouth * 0.46   # 张嘴角度（弧度，约 26°）
	var hinge := Vector2(118, 44)

	# 身体（半透明蓝）
	var body_w := PackedVector2Array()
	for p in _body_s:
		body_w.append(_wpt(p, wp, face, tilt))
	draw_colored_polygon(body_w, Color(0.22, 0.52, 0.95, 0.26))
	var body_line := body_w.duplicate()
	body_line.append(body_w[0])
	draw_polyline(body_line, Color(0.56, 0.84, 1.0, 0.72), 3.0, true)

	# 肚皮浅色带 + 褶皱
	var belly := PackedVector2Array([
		_wpt(Vector2(150, 34), wp, face, tilt), _wpt(Vector2(60, 62), wp, face, tilt),
		_wpt(Vector2(-40, 50), wp, face, tilt), _wpt(Vector2(-130, 26), wp, face, tilt),
		_wpt(Vector2(-128, 16), wp, face, tilt), _wpt(Vector2(-38, 38), wp, face, tilt),
		_wpt(Vector2(60, 48), wp, face, tilt),
	])
	draw_colored_polygon(belly, Color(0.70, 0.88, 1.0, 0.10))
	for k in 3:
		var off := float(k) * 9.0
		var pts := PackedVector2Array([
			_wpt(Vector2(170 - off, 30 + off * 0.4), wp, face, tilt),
			_wpt(Vector2(90 - off, 56 + off * 0.3), wp, face, tilt),
			_wpt(Vector2(0 - off, 54 + off * 0.2), wp, face, tilt),
		])
		draw_polyline(pts, Color(0.70, 0.88, 1.0, 0.24), 1.4, true)

	# 胸鳍（轻轻上下扇）
	var flap := sin(t * 1.4) * 0.14
	var fl_hinge := Vector2(96, 56)
	var fl_w := PackedVector2Array()
	for p in _flipper_s:
		var rel := Vector2((p.x - fl_hinge.x) * face, p.y - fl_hinge.y).rotated(flap * face)
		fl_w.append(_wpt(fl_hinge, wp, face, tilt) + rel.rotated(tilt))
	draw_colored_polygon(fl_w, Color(0.20, 0.46, 0.90, 0.30))
	var fl_line := fl_w.duplicate()
	fl_line.append(fl_w[0])
	draw_polyline(fl_line, Color(0.56, 0.84, 1.0, 0.55), 2.2, true)

	# 嘴张开时：口腔里的暗色
	if open_ang > 0.01:
		var hinge_m := Vector2(hinge.x * face, hinge.y)
		var cavity := PackedVector2Array()
		cavity.append(_wpt(hinge, wp, face, tilt))
		cavity.append(_wpt(Vector2(252, 4), wp, face, tilt))
		for jp in [Vector2(247, 26), Vector2(112, 66)]:
			var rel := Vector2((jp.x - hinge.x) * face, jp.y - hinge.y).rotated(open_ang * face)
			cavity.append(_wpt(hinge, wp, face, tilt) + rel.rotated(tilt))
		draw_colored_polygon(cavity, Color(0.03, 0.07, 0.16, 0.62))
		# 舌头
		var t_rel := Vector2((200.0 - hinge.x) * face, 26.0 - hinge.y).rotated(open_ang * 0.45 * face)
		draw_circle(_wpt(hinge, wp, face, tilt) + t_rel.rotated(tilt), 13.0, Color(0.42, 0.62, 0.95, 0.42))

	# 下颚（绕铰点转开）
	var jaw_w := PackedVector2Array()
	for p in _jaw_s:
		var rel2 := Vector2((p.x - hinge.x) * face, p.y - hinge.y).rotated(open_ang * face)
		jaw_w.append(_wpt(hinge, wp, face, tilt) + rel2.rotated(tilt))
	draw_colored_polygon(jaw_w, Color(0.26, 0.56, 0.96, 0.30))
	var jaw_line := jaw_w.duplicate()
	jaw_line.append(jaw_w[0])
	draw_polyline(jaw_line, Color(0.58, 0.86, 1.0, 0.62), 2.4, true)

	# 眼睛
	var eye := _wpt(Vector2(182, -26), wp, face, tilt)
	draw_circle(eye, 7.0, Color(0.05, 0.10, 0.22, 0.92))
	draw_circle(eye + Vector2(-2.0 * face, -2.2), 2.4, Color(0.90, 0.97, 1.0, 0.95))

	# 头顶喷水孔在张嘴时喷一小股水汽
	if _mouth > 0.5:
		var hole := _wpt(Vector2(120, -86), wp, face, tilt)
		for k in 5:
			var a := -PI * 0.5 + (float(k) - 2.0) * 0.22
			var d := 18.0 + 26.0 * _mouth * (0.6 + 0.4 * sin(t * 9.0 + float(k)))
			draw_circle(hole + Vector2(cos(a), sin(a)) * d, 3.0 - float(k) * 0.2, Color(0.70, 0.90, 1.0, 0.30 * _mouth))

func _bubbles_draw() -> void:
	for b in _bubbles:
		var k := clampf(float(b["life"]) / float(b["maxlife"]), 0.0, 1.0)
		var p: Vector2 = b["pos"]
		draw_circle(p, float(b["r"]), Color(0.55, 0.82, 1.0, 0.10 * k))
		draw_arc(p, float(b["r"]), 0.0, TAU, 12, Color(0.70, 0.90, 1.0, 0.55 * k), 1.3, true)