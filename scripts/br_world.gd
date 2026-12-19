extends Node2D
## Berber Tent · 月下帐篷 的世界（全部代码绘制）
## 撒哈拉沙漠的夜晚：星空 + 大月亮 + 天上慢慢走过的骆驼商队剪影
## 12 段路按「帐外 → 帐内 → 睡 → 茶 → 厨房」排列：
##   段 0~2 在沙丘和帐篷外（静夜沙丘 / 沙漠的风 / 风吹帐篷），段 3 起走进帐篷内部
## 帐内仍能看见上方的夜空：大月亮、星星和骆驼商队剪影一直挂在场景上空
## 段号 seg 和相机中心 cam_x 由 br_main.gd 每帧写入

const LEFT := -320.0
const GROUND_Y := 560.0
const START_X := 120.0
const SEG_W := 560.0
const SEG_N := 12
const WORLD_W := START_X + SEG_W * SEG_N
const TENT_X := START_X + 3.0 * SEG_W        # 1800：帐篷门口，往右就是帐内
const SKY_Y := 236.0                          # 帐内后布幔的顶边，上面留着夜空
const EXT_X0 := 1230.0                        # 外帐左角
const ROOF_PEAK_X := 1520.0

# 每段的风强度（0..1）
const WIND := [0.12, 1.0, 0.85, 0.30, 0.16, 0.12, 0.06, 0.04, 0.03, 0.05, 0.05, 0.05]
# 每段的主题色相
const HUES := [0.12, 0.09, 0.06, 0.10, 0.96, 0.88, 0.60, 0.09, 0.68, 0.08, 0.07, 0.05]

# 灶、壶、睡铺的固定位置（世界 x）
const STOVE_COLD_X := 3480.0 + 320.0
const SLEEP1_X := 4040.0 + 300.0
const SLEEP2_X := 4600.0 + 230.0
const SLEEP3_X := 4600.0 + 470.0
const KETTLE_X := 5160.0 + 300.0
const POT_X := 5720.0 + 280.0
const TAGINE_X := 6280.0 + 280.0

var seg := 0
var cam_x := 640.0
var t := 0.0
var _stars: Array = []
var _sand: Array = []
var _wind: Array = []
var _puffs: Array = []
var _spawn_t := 0.0
var _font: SystemFont

func _ready() -> void:
	_font = SystemFont.new()
	_font.font_names = PackedStringArray(["Microsoft YaHei", "Georgia", "Arial"])
	var rng := RandomNumberGenerator.new()
	rng.seed = 20260917
	for i in 200:
		_stars.append({
			"x": rng.randf_range(LEFT, WORLD_W), "y": rng.randf_range(4.0, 330.0),
			"r": rng.randf_range(0.6, 1.6), "ph": rng.randf() * TAU, "sp": rng.randf_range(0.5, 1.9),
			"warm": rng.randf() < 0.25,
		})
	for i in 260:
		_sand.append({"x": rng.randf_range(LEFT, WORLD_W), "y": rng.randf_range(GROUND_Y + 6.0, 716.0), "r": rng.randf_range(0.6, 1.4)})
	for i in 70:
		_wind.append({
			"x": rng.randf_range(-900.0, 900.0), "y": rng.randf_range(GROUND_Y - 150.0, GROUND_Y - 4.0),
			"len": rng.randf_range(40.0, 130.0), "sp": rng.randf_range(210.0, 420.0),
			"ph": rng.randf() * TAU, "a": rng.randf_range(0.12, 0.34),
		})
	_spawn_t = 0.3

func _process(dt: float) -> void:
	t += dt
	# 沙尘风线：相对相机循环
	for w in _wind:
		w["x"] = float(w["x"]) + float(w["sp"]) * dt * (0.35 + WIND[seg] * 0.9)
		if float(w["x"]) > 820.0:
			w["x"] = float(w["x"]) - 1640.0
			w["y"] = GROUND_Y - randf_range(4.0, 150.0)
	# 蒸汽 / z 字
	_spawn_puffs(dt)
	var i := _puffs.size() - 1
	while i >= 0:
		var p: Dictionary = _puffs[i]
		p["life"] = float(p["life"]) - dt
		p["pos"] = p["pos"] + Vector2(float(p["vx"]) + sin(t * 2.2 + float(p["ph"])) * 10.0, float(p["vy"])) * dt
		if float(p["life"]) <= 0.0:
			_puffs.remove_at(i)
		i -= 1
	queue_redraw()

## 每段生成自己应有的蒸汽/睡意
func _spawn_puffs(dt: float) -> void:
	_spawn_t -= dt
	if _spawn_t > 0.0:
		return
	var pos := Vector2.ZERO
	var kind := "steam"
	var vr := 0.0
	match seg:
		7:
			_spawn_t = 0.85
			pos = Vector2(SLEEP1_X + 58.0, GROUND_Y - 96.0)
			kind = "z"
			vr = 1.0
		8:
			_spawn_t = 0.95
			pos = Vector2(SLEEP2_X + 58.0 if randf() < 0.5 else SLEEP3_X + 40.0, GROUND_Y - 92.0)
			kind = "z"
			vr = 1.0
		9:
			_spawn_t = 0.11
			pos = Vector2(KETTLE_X + 42.0, GROUND_Y - 122.0)
			kind = "steam"
			vr = randf_range(5.0, 9.0)
		10:
			_spawn_t = 0.2
			pos = Vector2(POT_X + randf_range(-16.0, 16.0), GROUND_Y - 108.0)
			kind = "steam"
			vr = randf_range(6.0, 11.0)
		11:
			_spawn_t = 0.3
			pos = Vector2(TAGINE_X + randf_range(-4.0, 4.0), GROUND_Y - 96.0)
			kind = "steam"
			vr = randf_range(4.0, 7.0)
		_:
			_spawn_t = 0.25
			return
	var life := randf_range(1.6, 2.6) if kind == "steam" else randf_range(2.2, 3.4)
	_puffs.append({
		"pos": pos, "vx": randf_range(-6.0, 10.0), "vy": -randf_range(20.0, 34.0) if kind == "steam" else -randf_range(16.0, 24.0),
		"r": vr, "life": life, "maxlife": life, "ph": randf() * TAU, "kind": kind,
	})

func _draw() -> void:
	_sky()
	_stars_draw()
	_moon_draw()
	_caravan_draw()
	_dunes()
	_tent_exterior()
	_interior()
	_ground()
	_props()
	_wind_draw()
	_posts()
	_puffs_draw()

func _sky() -> void:
	var top := Color(0.032, 0.042, 0.098)
	var mid := Color(0.105, 0.094, 0.180)
	var low := Color(0.270, 0.185, 0.205)
	var bands := 26
	for i in bands:
		var f := float(i) / float(bands - 1)
		var col: Color
		if f < 0.55:
			col = top.lerp(mid, f / 0.55)
		else:
			col = mid.lerp(low, (f - 0.55) / 0.45)
		draw_rect(Rect2(LEFT, f * GROUND_Y, WORLD_W - LEFT, GROUND_Y / float(bands) + 1.0), col)

func _stars_draw() -> void:
	for s in _stars:
		var tw := absf(sin(t * float(s["sp"]) + float(s["ph"])))
		var col := Color(1.0, 0.90, 0.74, 0.16 + 0.55 * tw) if bool(s["warm"]) else Color(0.82, 0.88, 1.0, 0.16 + 0.55 * tw)
		draw_circle(Vector2(float(s["x"]), float(s["y"])), float(s["r"]), col)
	# 几颗亮星带十字星芒
	for k in 7:
		var bx: float = cam_x - 560.0 + float(k) * 175.0 + 40.0 * sin(k * 2.3)
		var by: float = 40.0 + 34.0 * absf(sin(k * 1.7))
		if bx < TENT_X - 30.0:
			var a := 0.45 + 0.35 * sin(t * 1.7 + k * 1.3)
			draw_line(Vector2(bx - 7, by), Vector2(bx + 7, by), Color(0.95, 0.95, 1.0, a), 1.2)
			draw_line(Vector2(bx, by - 7), Vector2(bx, by + 7), Color(0.95, 0.95, 1.0, a), 1.2)

## 大月亮：挂在相机右上方，暖色月晕
func _moon_draw() -> void:
	var mp := Vector2(cam_x + 300.0, 138.0)
	for i in 12:
		var k := 1.0 - float(i) / 12.0
		draw_circle(mp, 62.0 + 96.0 * k, Color(0.98, 0.90, 0.68, 0.030 * (0.5 + 0.5 * k)))
	draw_circle(mp, 64.0, Color(0.98, 0.94, 0.80, 1.0))
	# 月海斑点
	draw_circle(mp + Vector2(-22, -14), 13.0, Color(0.86, 0.80, 0.64, 0.55))
	draw_circle(mp + Vector2(14, 10), 10.0, Color(0.86, 0.80, 0.64, 0.50))
	draw_circle(mp + Vector2(28, -24), 7.0, Color(0.86, 0.80, 0.64, 0.45))
	draw_circle(mp + Vector2(-8, 28), 6.0, Color(0.86, 0.80, 0.64, 0.40))
	draw_circle(mp + Vector2(-36, 16), 5.0, Color(0.86, 0.80, 0.64, 0.40))

## 天上的骆驼商队剪影：五匹骆驼慢慢向右走过，微微起伏
func _caravan_draw() -> void:
	var cx := cam_x + fposmod(t * 16.0 + 620.0, 1800.0) - 900.0
	var col := Color(0.034, 0.030, 0.056)
	var prev_nose := Vector2.ZERO
	for k in 5:
		var s := 1.02 - 0.04 * float(k % 3)
		var bx := cx + float(k) * 128.0
		var by := 220.0 + sin(t * 0.8 + float(k) * 0.9) * 3.0
		if k > 0:
			# 缰绳：前一匹的鼻尖连到这一匹的尾巴
			draw_line(prev_nose, Vector2(bx - 56.0 * s, by - 50.0 * s), Color(0.034, 0.030, 0.056, 0.65), 1.4, true)
		_camel(Vector2(bx, by), s, t * 3.0 + float(k) * 1.05, col, k == 0)
		prev_nose = Vector2(bx + 84.0 * s, by - 104.0 * s)

func _camel(base: Vector2, s: float, ph: float, col: Color, rider: bool) -> void:
	draw_set_transform(base + Vector2(0.0, sin(ph * 2.0) * 1.6 * s), 0.0, Vector2(s, s))
	# 腿（两段式，前后交错摆动）
	var piv := [Vector2(-38, -36), Vector2(-28, -36), Vector2(26, -38), Vector2(36, -38)]
	for k in 4:
		var p: Vector2 = piv[k]
		var sw := sin(ph + (PI * 0.55 if k < 2 else 0.0) + (PI if k % 2 == 1 else 0.0)) * 0.42
		var knee := p + Vector2(sin(sw), cos(sw)) * 23.0
		var shin := sw - 0.30 - maxf(0.0, sin(sw)) * 0.35
		var foot := knee + Vector2(sin(shin), cos(shin)) * 23.0
		var lc := Color(col.r, col.g, col.b, 0.85 if k % 2 == 1 else 1.0)
		draw_line(p, knee, lc, 6.4, true)
		draw_line(knee, foot, lc, 5.2, true)
		draw_circle(knee, 3.2, lc)
		draw_circle(foot, 3.6, lc)
	# 尾巴
	draw_line(Vector2(-54, -56), Vector2(-62, -38), col, 2.6, true)
	draw_circle(Vector2(-62, -37), 2.6, col)
	# 身体 + 驼峰
	draw_colored_polygon(PackedVector2Array([
		Vector2(-54, -50), Vector2(-48, -68), Vector2(-30, -74), Vector2(-14, -88),
		Vector2(2, -93), Vector2(18, -82), Vector2(34, -74), Vector2(46, -62),
		Vector2(50, -48), Vector2(40, -36), Vector2(18, -32), Vector2(-32, -32), Vector2(-48, -38),
	]), col)
	# 脖子 + 头
	draw_line(Vector2(40, -58), Vector2(64, -102), col, 12.0, true)
	draw_circle(Vector2(40, -58), 6.5, col)
	draw_set_transform(base + Vector2(0.0, sin(ph * 2.0) * 1.6 * s) + Vector2(72, -108) * s, -0.22, Vector2(13.5 * s, 8.5 * s))
	draw_circle(Vector2.ZERO, 1.0, col)
	draw_set_transform(base + Vector2(0.0, sin(ph * 2.0) * 1.6 * s), 0.0, Vector2(s, s))
	draw_circle(Vector2(82, -104), 4.6, col)
	draw_colored_polygon(PackedVector2Array([Vector2(63, -115), Vector2(65, -124), Vector2(70, -115)]), col)
	if rider:
		draw_circle(Vector2(-2, -105), 6.8, col)
		draw_colored_polygon(PackedVector2Array([Vector2(-15, -97), Vector2(11, -97), Vector2(5, -72), Vector2(-11, -72)]), col)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _dunes() -> void:
	var far := Color(0.115, 0.088, 0.140)
	var near := Color(0.078, 0.058, 0.098)
	var p1 := PackedVector2Array([Vector2(LEFT, 470)])
	var x := LEFT
	while x <= WORLD_W:
		p1.append(Vector2(x, 470.0 - 46.0 * sin(x * 0.0016) - 20.0 * sin(x * 0.0006 + 1.4)))
		x += 70.0
	p1.append(Vector2(WORLD_W, GROUND_Y + 20.0))
	p1.append(Vector2(LEFT, GROUND_Y + 20.0))
	draw_colored_polygon(p1, far)

	var p2 := PackedVector2Array([Vector2(LEFT, 506)])
	x = LEFT
	while x <= WORLD_W:
		p2.append(Vector2(x, 506.0 - 30.0 * sin(x * 0.0023 + 2.2) - 12.0 * sin(x * 0.0009)))
		x += 60.0
	p2.append(Vector2(WORLD_W, GROUND_Y + 20.0))
	p2.append(Vector2(LEFT, GROUND_Y + 20.0))
	draw_colored_polygon(p2, near)

## 外帐：条纹布帐，走进「风吹帐篷」那段会鼓动
func _tent_exterior() -> void:
	var wf := 0.25 + 0.85 * float(WIND[seg])
	var pal := [Color(0.34, 0.27, 0.20), Color(0.30, 0.10, 0.10), Color(0.34, 0.27, 0.20), Color(0.10, 0.085, 0.10), Color(0.33, 0.20, 0.10), Color(0.30, 0.10, 0.10)]
	var sw := 40.0
	var n := int((EXT_X0 + 0.0) / sw)
	var i0 := int(floor(EXT_X0 / sw))
	var i1 := int(ceil(TENT_X / sw))
	for k in range(i0, i1):
		var x0 := maxf(EXT_X0, float(k) * sw)
		var x1 := minf(TENT_X, float(k + 1) * sw)
		if x1 <= x0:
			continue
		var y0 := _roof_y(x0, wf)
		var y1 := _roof_y(x1, wf)
		var c: Color = pal[posmod(k, pal.size())]
		draw_colored_polygon(PackedVector2Array([Vector2(x0, y0), Vector2(x1, y1), Vector2(x1, GROUND_Y + 2.0), Vector2(x0, GROUND_Y + 2.0)]), c)
	# 帐顶受月光的一圈亮边
	var ridge := PackedVector2Array()
	var rx := EXT_X0
	while rx <= TENT_X:
		ridge.append(Vector2(rx, _roof_y(rx, wf)))
		rx += 20.0
	draw_polyline(ridge, Color(0.80, 0.72, 0.58, 0.55), 2.4, true)
	# 帐杆与门口帘子
	draw_line(Vector2(TENT_X, 344.0), Vector2(TENT_X, GROUND_Y), Color(0.24, 0.18, 0.14), 5.0)
	draw_line(Vector2(ROOF_PEAK_X, 250.0), Vector2(ROOF_PEAK_X, GROUND_Y), Color(0.16, 0.12, 0.11), 4.0)
	var flap := sin(t * 2.6) * 10.0 * wf
	draw_colored_polygon(PackedVector2Array([
		Vector2(TENT_X - 34, 348), Vector2(TENT_X, 344), Vector2(TENT_X - 10 + flap, 470), Vector2(TENT_X - 40 + flap, 486),
	]), Color(0.36, 0.14, 0.12, 0.92))
	draw_line(Vector2(TENT_X - 34, 350), Vector2(TENT_X - 10 + flap, 470), Color(0.76, 0.58, 0.34, 0.7), 2.0)
	# 地脚阴影
	draw_rect(Rect2(EXT_X0, GROUND_Y, TENT_X - EXT_X0, 5.0), Color(0.02, 0.015, 0.02, 0.6))

func _roof_y(x: float, wf: float) -> float:
	var y := 0.0
	if x < ROOF_PEAK_X:
		var u := (ROOF_PEAK_X - x) / 290.0
		y = 250.0 + 304.0 * pow(clampf(u, 0.0, 1.0), 1.9)
	else:
		var u2 := (x - ROOF_PEAK_X) / 280.0
		y = 250.0 + 96.0 * pow(clampf(u2, 0.0, 1.0), 1.5)
	y += sin(x * 0.018 - t * 3.4) * 9.0 * wf + sin(x * 0.046 + t * 2.1) * 4.0 * wf
	return y

## 帐内：后布幔（顶边 SKY_Y，上面留出夜空）+ 顶棚条纹垂帘
func _interior() -> void:
	var x0 := TENT_X
	# 后布幔
	var top := Color(0.082, 0.058, 0.064)
	var low := Color(0.165, 0.110, 0.100)
	var bands := 14
	for i in bands:
		var f := float(i) / float(bands - 1)
		var col := top.lerp(low, f)
		draw_rect(Rect2(x0, SKY_Y + f * (GROUND_Y - SKY_Y), WORLD_W - x0, (GROUND_Y - SKY_Y) / float(bands) + 1.0), col)
	# 后布幔的竖褶
	var px := x0 + 20.0
	while px < WORLD_W:
		draw_line(Vector2(px, SKY_Y), Vector2(px, GROUND_Y), Color(0.03, 0.02, 0.025, 0.22), 2.0)
		draw_line(Vector2(px + 7.0, SKY_Y), Vector2(px + 7.0, GROUND_Y), Color(0.30, 0.22, 0.20, 0.07), 2.0)
		px += 66.0
	# 后布幔顶边的花边（红/米条纹小垂帘）
	var vw := 34.0
	var v0 := int(floor(x0 / vw))
	var v1 := int(ceil(WORLD_W / vw))
	for k in range(v0, v1):
		var sx0 := maxf(x0, float(k) * vw)
		var sx1 := minf(WORLD_W, float(k + 1) * vw)
		var vc := Color(0.34, 0.12, 0.11) if posmod(k, 2) == 0 else Color(0.36, 0.28, 0.20)
		draw_rect(Rect2(sx0, SKY_Y, sx1 - sx0, 12.0), vc)
		draw_colored_polygon(PackedVector2Array([Vector2(sx0, SKY_Y + 12.0), Vector2(sx1, SKY_Y + 12.0), Vector2((sx0 + sx1) * 0.5, SKY_Y + 24.0)]), vc)
	draw_rect(Rect2(x0, SKY_Y - 3.0, WORLD_W - x0, 3.0), Color(0.42, 0.32, 0.20, 0.7))
	# seg 6 熄炉区加一层冷色
	if seg == 6:
		draw_rect(Rect2(START_X + 6.0 * SEG_W, SKY_Y + 4.0, SEG_W, GROUND_Y - SKY_Y - 4.0), Color(0.25, 0.36, 0.72, 0.12))
	# 顶棚：红/米/炭黑条纹布，下缘随风轻轻摆动
	var cw := 44.0
	var sway := 4.0 + 10.0 * float(WIND[seg])
	var left := maxf(x0, cam_x - 760.0)
	var right := minf(WORLD_W, cam_x + 760.0)
	var c0 := int(floor(left / cw))
	var c1 := int(ceil(right / cw))
	var cpal := [Color(0.30, 0.10, 0.10), Color(0.34, 0.27, 0.19), Color(0.10, 0.085, 0.095), Color(0.30, 0.19, 0.10), Color(0.34, 0.27, 0.19), Color(0.28, 0.095, 0.10), Color(0.10, 0.085, 0.095)]
	for k in range(c0, c1):
		var sx0 := maxf(x0, float(k) * cw)
		var sx1 := minf(WORLD_W, float(k + 1) * cw)
		if sx1 <= sx0:
			continue
		var e0 := _canopy_edge(sx0, sway)
		var e1 := _canopy_edge(sx1, sway)
		var cc: Color = cpal[posmod(k, cpal.size())]
		draw_colored_polygon(PackedVector2Array([Vector2(sx0, -4.0), Vector2(sx1, -4.0), Vector2(sx1, e1), Vector2(sx0, e0)]), cc)
		# 流苏
		var ex := sx0
		var ey := e0 + 2.0
		if ex >= x0 + 1.0:
			draw_colored_polygon(PackedVector2Array([Vector2(ex - 3.0, ey), Vector2(ex + 3.0, ey), Vector2(ex, ey + 10.0)]), Color(0.72, 0.55, 0.24, 0.8))
	var edge := PackedVector2Array()
	if right > left + 10.0:
		var qx := left
		while qx <= right:
			edge.append(Vector2(qx, _canopy_edge(qx, sway)))
			qx += 22.0
		if edge.size() >= 2:
			draw_polyline(edge, Color(0.62, 0.46, 0.22, 0.55), 2.0, true)

func _canopy_edge(x: float, sway: float) -> float:
	return 86.0 + 12.0 * sin(x * 0.013) + sway * sin(t * 1.3 + x * 0.008)

func _ground() -> void:
	draw_rect(Rect2(LEFT, GROUND_Y, WORLD_W - LEFT, 720.0 - GROUND_Y), Color(0.132, 0.098, 0.100))
	draw_rect(Rect2(LEFT, GROUND_Y, WORLD_W - LEFT, 2.0), Color(0.36, 0.27, 0.24, 0.85))
	# 沙纹
	for s in _sand:
		var sx: float = s["x"]
		if sx > TENT_X - 20.0 or absf(sx - cam_x) > 760.0:
			continue
		draw_circle(Vector2(sx, float(s["y"])), float(s["r"]), Color(0.42, 0.33, 0.28, 0.5))
	# 帐内的地毯
	draw_rect(Rect2(TENT_X, GROUND_Y, WORLD_W - TENT_X, 720.0 - GROUND_Y), Color(0.175, 0.085, 0.075))
	draw_rect(Rect2(TENT_X, GROUND_Y, WORLD_W - TENT_X, 4.0), Color(0.52, 0.36, 0.18, 0.9))
	# 地毯花纹（只在相机附近画）
	var gx0 := maxf(TENT_X, floor((cam_x - 780.0) / 64.0) * 64.0)
	var gx := gx0
	while gx < minf(WORLD_W, cam_x + 780.0):
		var dx := gx + 32.0
		# 菱形
		draw_colored_polygon(PackedVector2Array([Vector2(dx, 590), Vector2(dx + 20, 606), Vector2(dx, 622), Vector2(dx - 20, 606)]), Color(0.44, 0.22, 0.14, 0.75))
		draw_colored_polygon(PackedVector2Array([Vector2(dx, 598), Vector2(dx + 10, 606), Vector2(dx, 614), Vector2(dx - 10, 606)]), Color(0.66, 0.46, 0.22, 0.65))
		draw_line(Vector2(gx, 648), Vector2(gx + 64, 648), Color(0.50, 0.30, 0.16, 0.6), 2.0)
		draw_line(Vector2(gx + 32, 660), Vector2(gx + 32, 684), Color(0.50, 0.30, 0.16, 0.45), 2.0)
		draw_colored_polygon(PackedVector2Array([Vector2(gx + 32, 668), Vector2(gx + 42, 676), Vector2(gx + 32, 684), Vector2(gx + 22, 676)]), Color(0.50, 0.30, 0.16, 0.5))
		gx += 64.0
	# 当前段落地面底部亮一条
	var sx0 := START_X + float(seg) * SEG_W
	var gc: Color = Color.from_hsv(float(HUES[seg]), 0.60, 1.0)
	draw_rect(Rect2(sx0 + 8.0, 690.0, SEG_W - 16.0, 4.0), Color(gc.r, gc.g, gc.b, 0.6))

func _in_view(x: float, half: float = 520.0) -> bool:
	return absf(x - cam_x) <= half

# ---------- 各段的小场景 ----------

func _props() -> void:
	# 段 3（白色）入口：吊灯 + 一摞叠好的毯子
	if _in_view(2060.0):
		_hang_lamp(2040.0, 242.0, Color(0.98, 0.93, 0.80), 96.0)
		_hang_lamp(2170.0, 272.0, Color(0.98, 0.90, 0.72), 78.0)
	if _in_view(2270.0):
		_blanket_stack(2270.0, 3, Color(0.78, 0.70, 0.56))
	# 段 4（粉色）：靠垫堆 + 铜托盘矮桌 + 粉灯罩
	if _in_view(2510.0):
		_cushion(Vector2(2470, GROUND_Y - 20), 46.0, 26.0, -0.15, Color(0.66, 0.24, 0.30))
		_cushion(Vector2(2530, GROUND_Y - 22), 48.0, 28.0, 0.12, Color(0.80, 0.36, 0.42))
		_cushion(Vector2(2500, GROUND_Y - 52), 36.0, 22.0, 0.05, Color(0.54, 0.16, 0.28))
	if _in_view(2700.0):
		_tray_table(2700.0)
	if _in_view(2840.0):
		_hang_lamp(2840.0, 236.0, Color(0.92, 0.48, 0.50), 86.0)
	# 段 5（棕色）：木箱 + 挂毯 + 棕靠垫
	if _in_view(3040.0):
		_chest(3040.0)
	if _in_view(3220.0):
		_wall_rug(3220.0, 300.0, 118.0, 96.0)
	if _in_view(3380.0):
		_cushion(Vector2(3350, GROUND_Y - 22), 50.0, 28.0, -0.1, Color(0.40, 0.25, 0.16))
		_cushion(Vector2(3420, GROUND_Y - 24), 44.0, 26.0, 0.16, Color(0.30, 0.18, 0.13))
	# 段 6（Zeroed）：熄了的炉子、冷锅、空毯子
	if _in_view(STOVE_COLD_X):
		_stove(STOVE_COLD_X, 0.0, false)
		# 冷锅
		_ellipse(Vector2(STOVE_COLD_X, GROUND_Y - 86.0), 26.0, 10.0, 0.0, Color(0.16, 0.17, 0.21))
		_ellipse(Vector2(STOVE_COLD_X, GROUND_Y - 92.0), 26.0, 7.0, 0.0, Color(0.20, 0.21, 0.26))
		draw_arc(Vector2(STOVE_COLD_X + 2.0, GROUND_Y - 108.0), 12.0, PI * 1.05, PI * 1.9, 12, Color(0.20, 0.21, 0.26), 2.4, true)
	if _in_view(3990.0):
		_ellipse(Vector2(3990.0, GROUND_Y - 12.0), 62.0, 14.0, 0.0, Color(0.30, 0.28, 0.27))
		_ellipse(Vector2(3996.0, GROUND_Y - 20.0), 50.0, 10.0, 0.0, Color(0.38, 0.34, 0.32))
		draw_line(Vector2(3950, GROUND_Y - 22.0), Vector2(4040, GROUND_Y - 26.0), Color(0.55, 0.42, 0.28, 0.55), 2.0)
	# 段 7（午睡）：睡铺 + 打鼾的人
	if _in_view(SLEEP1_X):
		_sleeper(SLEEP1_X, 1.0, Color(0.56, 0.25, 0.24), 0.0, true)
	# 段 8（深睡）：两个人
	if _in_view(SLEEP2_X):
		_sleeper(SLEEP2_X, 1.0, Color(0.40, 0.24, 0.34), 1.4, false)
	if _in_view(SLEEP3_X):
		_sleeper(SLEEP3_X, 0.68, Color(0.34, 0.26, 0.38), 2.6, false)
	# 段 9（茶）：炉子 + 沸腾的水壶
	if _in_view(KETTLE_X):
		_stove(KETTLE_X, 1.0, true)
		_kettle(KETTLE_X, seg == 9)
	# 段 10（厨房）：炉子 + 大锅 + 墙上的架子 + 挂着的辣椒
	if _in_view(POT_X):
		_stove(POT_X, 0.9, true)
		_pot(POT_X)
	if _in_view(5880.0):
		_shelf(5880.0)
	if _in_view(6060.0):
		_hang_string(6060.0, 262.0, 384.0, Color(0.70, 0.16, 0.12), 7)
	if _in_view(5790.0):
		_hang_string(5790.0, 262.0, 352.0, Color(0.80, 0.74, 0.56), 5)
	# 段 11（慢食）：炭火 + 塔吉锅 + 茶盘
	if _in_view(TAGINE_X):
		_stove(TAGINE_X, 0.55, true, true)
		_tagine(TAGINE_X)
	if _in_view(6750.0):
		_tray_table(6750.0)

func _glow(pos: Vector2, r: float, col: Color, a: float) -> void:
	# 多圈低透明度叠加，边缘才不会有硬环
	for i in 9:
		var k := 1.0 - float(i) / 9.0
		draw_circle(pos, r * (0.18 + 0.82 * k), Color(col.r, col.g, col.b, a * 0.085 * (0.55 + 0.45 * k)))

func _ellipse(pos: Vector2, rx: float, ry: float, rot: float, col: Color) -> void:
	draw_set_transform(pos, rot, Vector2(rx, ry))
	draw_circle(Vector2.ZERO, 1.0, col)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _cushion(pos: Vector2, rx: float, ry: float, rot: float, col: Color) -> void:
	_ellipse(pos, rx, ry, rot, col)
	_ellipse(pos + Vector2(0, -ry * 0.25), rx * 0.82, ry * 0.5, rot, Color(col.r * 1.25, col.g * 1.25, col.b * 1.25, 0.75))
	draw_arc(pos, rx * 0.55, PI * 0.15 + rot, PI * 0.85 + rot, 12, Color(0.9, 0.75, 0.45, 0.35), 1.6, true)

func _hang_lamp(x: float, y: float, col: Color, glow_r: float) -> void:
	draw_line(Vector2(x, 84.0), Vector2(x, y - 16.0), Color(0.32, 0.26, 0.20), 2.0)
	_glow(Vector2(x, y + 6.0), glow_r, col, 0.55)
	draw_colored_polygon(PackedVector2Array([
		Vector2(x - 13, y - 14), Vector2(x + 13, y - 14), Vector2(x + 10, y + 8), Vector2(x - 10, y + 8),
	]), Color(col.r * 0.8, col.g * 0.8, col.b * 0.8, 0.88))
	_ellipse(Vector2(x, y + 2.0), 6.5, 8.0, 0.0, Color(1.0, 0.96, 0.86, 0.95))

func _blanket_stack(x: float, n: int, col: Color) -> void:
	for k in n:
		var yy := GROUND_Y - 8.0 - float(k) * 12.0
		draw_rect(Rect2(x - 36.0 + float(k % 2) * 3.0, yy - 10.0, 70.0, 11.0), Color(col.r * (1.0 - 0.08 * k), col.g * (1.0 - 0.08 * k), col.b * (1.0 - 0.08 * k), 0.95))
		draw_line(Vector2(x - 34.0, yy - 5.0), Vector2(x + 32.0, yy - 5.0), Color(0.42, 0.16, 0.14, 0.7), 2.0)

func _tray_table(x: float) -> void:
	# 铜托盘矮桌
	draw_line(Vector2(x, GROUND_Y), Vector2(x, GROUND_Y - 30.0), Color(0.20, 0.14, 0.10), 6.0)
	_ellipse(Vector2(x, GROUND_Y - 4.0), 22.0, 6.0, 0.0, Color(0.18, 0.13, 0.10))
	_ellipse(Vector2(x, GROUND_Y - 32.0), 58.0, 13.0, 0.0, Color(0.44, 0.31, 0.14))
	_ellipse(Vector2(x, GROUND_Y - 35.0), 54.0, 11.0, 0.0, Color(0.66, 0.48, 0.22))
	_ellipse(Vector2(x, GROUND_Y - 37.0), 44.0, 8.0, 0.0, Color(0.52, 0.37, 0.17, 0.8))
	# 两只小茶玻璃杯
	for dx in [-18.0, 14.0]:
		draw_colored_polygon(PackedVector2Array([
			Vector2(x + dx - 5.0, GROUND_Y - 56.0), Vector2(x + dx + 5.0, GROUND_Y - 56.0),
			Vector2(x + dx + 3.5, GROUND_Y - 38.0), Vector2(x + dx - 3.5, GROUND_Y - 38.0),
		]), Color(0.86, 0.62, 0.28, 0.82))
		draw_circle(Vector2(x + dx, GROUND_Y - 52.0), 2.0, Color(1.0, 0.9, 0.7, 0.6))

func _chest(x: float) -> void:
	draw_rect(Rect2(x - 44.0, GROUND_Y - 46.0, 88.0, 42.0), Color(0.28, 0.18, 0.11))
	draw_rect(Rect2(x - 48.0, GROUND_Y - 62.0, 96.0, 18.0), Color(0.34, 0.22, 0.13))
	draw_rect(Rect2(x - 44.0, GROUND_Y - 50.0, 88.0, 3.0), Color(0.62, 0.44, 0.20, 0.8))
	for dx in [-30.0, 30.0]:
		draw_rect(Rect2(x + dx - 3.0, GROUND_Y - 62.0, 6.0, 58.0), Color(0.60, 0.42, 0.18, 0.85))
	draw_rect(Rect2(x - 5.0, GROUND_Y - 52.0, 10.0, 12.0), Color(0.72, 0.54, 0.24, 0.9))

func _wall_rug(x: float, y: float, w: float, h: float) -> void:
	draw_rect(Rect2(x - w * 0.5, y, w, h), Color(0.32, 0.17, 0.12))
	draw_rect(Rect2(x - w * 0.5 + 6.0, y + 6.0, w - 12.0, h - 12.0), Color(0.44, 0.21, 0.13, 0.9))
	draw_colored_polygon(PackedVector2Array([Vector2(x, y + 20), Vector2(x + 22, y + h * 0.5), Vector2(x, y + h - 20), Vector2(x - 22, y + h * 0.5)]), Color(0.68, 0.48, 0.22, 0.85))
	draw_colored_polygon(PackedVector2Array([Vector2(x, y + 34), Vector2(x + 11, y + h * 0.5), Vector2(x, y + h - 34), Vector2(x - 11, y + h * 0.5)]), Color(0.25, 0.12, 0.10, 0.9))
	draw_line(Vector2(x - w * 0.5 + 4.0, y + h + 4.0), Vector2(x + w * 0.5 - 4.0, y + h + 4.0), Color(0.70, 0.52, 0.26, 0.6), 2.0)

## 炉子：lit=false 是熄了的冷炉；ember=true 是只有炭火的小炉
func _stove(x: float, heat: float, lit: bool, ember: bool = false) -> void:
	if lit:
		var fl := 0.85 + 0.15 * sin(t * 11.0) * sin(t * 7.3)
		var fc := Color(1.0, 0.56, 0.22)
		_glow(Vector2(x, GROUND_Y - 24.0), 120.0 * (0.6 + 0.4 * heat), fc, 0.55 * heat * fl)
		_glow(Vector2(x, GROUND_Y - 40.0), 70.0, Color(1.0, 0.72, 0.36), 0.32 * heat * fl)
	# 炉体
	var body := Color(0.24, 0.20, 0.19) if lit else Color(0.19, 0.20, 0.24)
	draw_rect(Rect2(x - 34.0, GROUND_Y - 44.0, 68.0, 44.0), body)
	draw_rect(Rect2(x - 38.0, GROUND_Y - 50.0, 76.0, 8.0), body.lightened(0.12))
	draw_rect(Rect2(x - 4.0, GROUND_Y - 118.0, 8.0, 70.0), body.darkened(0.15))
	if lit:
		var fl2 := 0.8 + 0.2 * sin(t * 13.0 + x)
		var oc := Color(1.0, 0.60, 0.22) if not ember else Color(0.95, 0.36, 0.14)
		draw_rect(Rect2(x - 14.0, GROUND_Y - 32.0, 28.0, 18.0), Color(oc.r, oc.g, oc.b, 0.85 * fl2))
		draw_rect(Rect2(x - 9.0, GROUND_Y - 27.0, 18.0, 9.0), Color(1.0, 0.86, 0.5, 0.9 * fl2))
	else:
		draw_rect(Rect2(x - 14.0, GROUND_Y - 32.0, 28.0, 18.0), Color(0.08, 0.09, 0.12))

func _kettle(x: float, boiling: bool) -> void:
	var top_y := GROUND_Y - 74.0
	var bob := sin(t * 15.0) * 1.4 if boiling else 0.0
	# 壶身
	_ellipse(Vector2(x, top_y), 27.0, 21.0, 0.0, Color(0.58, 0.44, 0.24))
	_ellipse(Vector2(x - 6.0, top_y - 5.0), 16.0, 10.0, -0.2, Color(0.76, 0.62, 0.36, 0.7))
	# 壶嘴
	draw_line(Vector2(x + 20.0, top_y - 2.0), Vector2(x + 42.0, top_y - 22.0), Color(0.52, 0.38, 0.20), 6.0, true)
	draw_circle(Vector2(x + 42.0, top_y - 22.0), 3.2, Color(0.42, 0.30, 0.16))
	# 壶盖（沸了会跳）+ 提手
	draw_line(Vector2(x - 3.0, top_y - 20.0 - bob), Vector2(x + 4.0, top_y - 20.0 - bob), Color(0.68, 0.54, 0.30), 4.0)
	draw_circle(Vector2(x, top_y - 25.0 - bob), 3.5, Color(0.80, 0.66, 0.38))
	draw_arc(Vector2(x, top_y - 20.0), 20.0, PI * 1.05, PI * 1.95, 14, Color(0.30, 0.22, 0.14), 3.4, true)

func _pot(x: float) -> void:
	var top_y := GROUND_Y - 82.0
	draw_rect(Rect2(x - 36.0, top_y, 72.0, 34.0), Color(0.26, 0.24, 0.26))
	_ellipse(Vector2(x, top_y), 37.0, 9.0, 0.0, Color(0.34, 0.32, 0.34))
	_ellipse(Vector2(x, top_y - 2.0), 31.0, 6.5, 0.0, Color(0.42, 0.30, 0.18))
	# 锅耳
	draw_line(Vector2(x - 36.0, top_y + 8.0), Vector2(x - 46.0, top_y + 8.0), Color(0.24, 0.22, 0.24), 4.0, true)
	draw_line(Vector2(x + 36.0, top_y + 8.0), Vector2(x + 46.0, top_y + 8.0), Color(0.24, 0.22, 0.24), 4.0, true)
	# 一把长柄勺搭在锅沿
	draw_line(Vector2(x + 20.0, top_y - 4.0), Vector2(x + 58.0, top_y - 42.0), Color(0.54, 0.40, 0.22), 4.0, true)
	draw_circle(Vector2(x + 58.0, top_y - 43.0), 4.5, Color(0.62, 0.48, 0.26))

func _shelf(x: float) -> void:
	# 墙上的木架 + 罐子
	draw_rect(Rect2(x - 78.0, 388.0, 156.0, 8.0), Color(0.34, 0.22, 0.14))
	draw_line(Vector2(x - 60.0, 396.0), Vector2(x - 60.0, 416.0), Color(0.26, 0.17, 0.11), 4.0)
	draw_line(Vector2(x + 60.0, 396.0), Vector2(x + 60.0, 416.0), Color(0.26, 0.17, 0.11), 4.0)
	var jars := [[-56.0, 18.0, 24.0, Color(0.50, 0.36, 0.20)], [-26.0, 14.0, 30.0, Color(0.62, 0.48, 0.28)], [2.0, 20.0, 20.0, Color(0.36, 0.42, 0.44)], [30.0, 14.0, 28.0, Color(0.66, 0.42, 0.24)], [54.0, 16.0, 22.0, Color(0.46, 0.30, 0.22)]]
	for j in jars:
		var jx: float = x + float(j[0])
		var jr: float = j[1]
		var jh: float = j[2]
		draw_rect(Rect2(jx - jr * 0.5, 388.0 - jh, jr, jh), j[3])
		draw_rect(Rect2(jx - jr * 0.5 - 1.5, 388.0 - jh - 4.0, jr + 3.0, 5.0), Color(0.26, 0.18, 0.12))

func _hang_string(x: float, y0: float, y1: float, col: Color, n: int) -> void:
	draw_line(Vector2(x, y0), Vector2(x, y1), Color(0.36, 0.28, 0.18, 0.8), 1.6)
	var dy := (y1 - y0) / float(n + 1)
	for k in n:
		draw_colored_polygon(PackedVector2Array([
			Vector2(x, y0 + dy * float(k + 1) - 7.0), Vector2(x + 7.0, y0 + dy * float(k + 1)),
			Vector2(x, y0 + dy * float(k + 1) + 8.0), Vector2(x - 7.0, y0 + dy * float(k + 1)),
		]), col)
		draw_circle(Vector2(x - 1.0, y0 + dy * float(k + 1) - 2.0), 2.0, Color(1.0, 0.9, 0.85, 0.35))

func _tagine(x: float) -> void:
	# 塔吉锅：宽底盘 + 圆锥盖 + 顶钮
	var base_y := GROUND_Y - 56.0
	_ellipse(Vector2(x, base_y), 46.0, 12.0, 0.0, Color(0.46, 0.28, 0.17))
	_ellipse(Vector2(x, base_y - 3.0), 42.0, 9.0, 0.0, Color(0.58, 0.36, 0.20))
	draw_colored_polygon(PackedVector2Array([
		Vector2(x - 36.0, base_y - 6.0), Vector2(x + 36.0, base_y - 6.0), Vector2(x + 9.0, base_y - 52.0), Vector2(x - 9.0, base_y - 52.0),
	]), Color(0.66, 0.42, 0.23))
	draw_line(Vector2(x - 20.0, base_y - 18.0), Vector2(x + 4.0, base_y - 46.0), Color(0.82, 0.58, 0.34, 0.5), 3.0, true)
	draw_circle(Vector2(x, base_y - 56.0), 5.5, Color(0.76, 0.50, 0.28))

## 裹着毯子睡觉的人：起伏的毯子 + 头巾 + 呼吸
func _sleeper(x: float, s: float, col: Color, ph: float, zzz: bool) -> void:
	# 铺垫
	_ellipse(Vector2(x, GROUND_Y - 10.0), 128.0 * s, 15.0 * s, 0.0, Color(0.30, 0.16, 0.14))
	_ellipse(Vector2(x, GROUND_Y - 14.0), 118.0 * s, 11.0 * s, 0.0, Color(0.40, 0.21, 0.17))
	# 身体（毯子鼓起，呼吸时微微上下）
	var br := sin(t * 1.5 + ph) * 2.4 * s
	var rx := 82.0 * s
	var ry := 34.0 * s + br
	_ellipse(Vector2(x - 6.0 * s, GROUND_Y - 14.0 - ry * 0.72), rx, ry, 0.0, col)
	# 毯子上的条纹
	for k in 3:
		var ox := x - 46.0 * s + float(k) * 30.0 * s
		draw_arc(Vector2(ox, GROUND_Y - 14.0), ry * 0.92, PI * 1.12, PI * 1.88, 12, Color(0.82, 0.68, 0.48, 0.42), 2.2, true)
	# 头巾 + 脸
	var hx := x + 66.0 * s
	var hy := GROUND_Y - 24.0 * s
	_ellipse(Vector2(hx, hy), 17.0 * s, 14.0 * s, 0.0, Color(0.78, 0.62, 0.46))
	_ellipse(Vector2(hx - 2.0 * s, hy - 9.0 * s), 18.0 * s, 10.0 * s, -0.1, Color(0.62, 0.46, 0.34))
	draw_line(Vector2(hx - 15.0 * s, hy - 4.0 * s), Vector2(hx + 13.0 * s, hy - 6.0 * s), Color(0.46, 0.32, 0.22, 0.85), 2.4)
	# 闭眼
	draw_line(Vector2(hx + 4.0 * s, hy + 1.0 * s), Vector2(hx + 11.0 * s, hy + 1.5 * s), Color(0.20, 0.14, 0.12), 1.6)

func _wind_draw() -> void:
	var w := float(WIND[seg])
	if w < 0.1:
		return
	var left := cam_x - 760.0
	var right := minf(cam_x + 760.0, TENT_X - 4.0)
	if right <= left:
		return
	for i in int(float(_wind.size()) * clampf(w, 0.0, 1.0)):
		var p: Dictionary = _wind[i]
		var x := cam_x + float(p["x"])
		if x < left or x > right:
			continue
		var y: float = p["y"] + sin(t * 2.0 + float(p["ph"])) * 6.0
		var ln: float = p["len"] * (0.5 + 0.5 * w)
		var a: float = float(p["a"]) * (0.4 + 0.6 * w)
		draw_line(Vector2(x, y), Vector2(x + ln, y + sin(t * 3.0 + float(p["ph"])) * 5.0), Color(0.86, 0.72, 0.52, a), 1.8, true)
		draw_line(Vector2(x + ln * 0.2, y + 3.0), Vector2(x + ln * 0.75, y + 3.0 + sin(t * 2.4 + float(p["ph"])) * 4.0), Color(0.86, 0.72, 0.52, a * 0.6), 1.4, true)

## 每段段头的灯：帐外是沙地上的立灯，帐内是吊灯；走进该段才亮（灯旁不写字）
func _posts() -> void:
	for i in SEG_N + 1:
		var x := START_X + float(i) * SEG_W
		var lit := (i == seg) and i < SEG_N
		var c: Color = Color.from_hsv(float(HUES[i % SEG_N]), 0.58, 1.0)
		if x < TENT_X - 1.0:
			var pc := Color(0.46, 0.38, 0.30) if lit else Color(0.17, 0.14, 0.15)
			draw_line(Vector2(x, GROUND_Y), Vector2(x, GROUND_Y - 86.0), pc, 3.0)
			draw_line(Vector2(x - 9.0, GROUND_Y), Vector2(x + 9.0, GROUND_Y), pc, 3.0)
			var lp := Vector2(x, GROUND_Y - 98.0)
			draw_colored_polygon(PackedVector2Array([
				Vector2(x - 9.0, GROUND_Y - 110.0), Vector2(x + 9.0, GROUND_Y - 110.0),
				Vector2(x + 7.0, GROUND_Y - 88.0), Vector2(x - 7.0, GROUND_Y - 88.0),
			]), Color(c.r, c.g, c.b, 0.75) if lit else Color(0.16, 0.14, 0.16))
			if lit:
				_glow(lp, 86.0, c, 0.42)
				draw_circle(lp, 5.6, Color(1.0, 0.96, 0.88, 0.95))
			else:
				draw_circle(lp, 4.0, Color(0.20, 0.18, 0.19))
		else:
			var cord := Color(0.36, 0.29, 0.22) if lit else Color(0.15, 0.12, 0.11)
			draw_line(Vector2(x, 88.0), Vector2(x, 196.0), cord, 2.0)
			var lp2 := Vector2(x, 214.0)
			draw_colored_polygon(PackedVector2Array([
				Vector2(x - 13.0, 198.0), Vector2(x + 13.0, 198.0),
				Vector2(x + 10.0, 224.0), Vector2(x - 10.0, 224.0),
			]), Color(c.r, c.g, c.b, 0.62) if lit else Color(0.15, 0.12, 0.12))
			if lit:
				_glow(lp2, 118.0, c, 0.34)
				draw_circle(lp2, 6.2, Color(1.0, 0.96, 0.88, 0.95))
			else:
				draw_circle(lp2, 4.2, Color(0.19, 0.16, 0.15))

func _puffs_draw() -> void:
	for p in _puffs:
		var k := clampf(float(p["life"]) / float(p["maxlife"]), 0.0, 1.0)
		var pos: Vector2 = p["pos"]
		if str(p["kind"]) == "z":
			var col := Color(0.86, 0.82, 0.95, 0.75 * k)
			var sz := int(round(float(p["r"]) * (16.0 + 8.0 * (1.0 - k))))
			draw_string(_font, pos + Vector2(sin(t * 2.0 + float(p["ph"])) * 8.0, 0.0), "z", HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)
		else:
			var a := 0.34 * k
			draw_circle(pos, float(p["r"]) * (1.4 + (1.0 - k) * 1.4), Color(0.90, 0.88, 0.84, a))
			draw_circle(pos + Vector2(4.0, -5.0), float(p["r"]) * (1.0 + (1.0 - k) * 1.2), Color(0.94, 0.92, 0.88, a * 0.7))