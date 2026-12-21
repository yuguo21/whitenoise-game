extends Node2D
## Autumn Walk · 秋日漫步 的世界（全部代码绘制）
## 深秋霜后的山毛榉枯林：冷雾、裸枝挂霜、枝头锈橙残叶、厚落叶小径、前景垂枝剪影
## 12 段按叙事重排，每段有自己的环境参数 ENV：
##   wind 风 / rain 雨 / birds 天空鸟群 / crows 枝头乌鸦 / sing 歌树 / mush 蘑菇 / frost 霜
##   dark 天暗 / thunder 远雷闪电 / fog 雾 / calm 静止（静音段画面几乎定格）/ beams 光柱
## 段号 seg、相机中心 cam_x、玩家 x（player_x）由 aw_main.gd 每帧写入

const LEFT := -320.0
const GROUND_Y := 560.0
const START_X := 120.0
const SEG_W := 560.0
const SEG_N := 12
const WORLD_W := START_X + SEG_W * SEG_N

const SING_A := START_X + 6.0 * SEG_W + 130.0   # 3610：歌树（左）
const SING_B := START_X + 6.0 * SEG_W + 440.0   # 3920：歌树（右）
const CLEAR_X := START_X + 8.0 * SEG_W + 280.0  # 4880：无风空地中心
const END_X := 6560.0                            # 再往右林子渐稀，露出天光

const LEAF_PAL := [
	Color(0.82, 0.44, 0.17), Color(0.74, 0.34, 0.12),
	Color(0.88, 0.58, 0.24), Color(0.64, 0.29, 0.14),
]
const GROUND_PAL := [
	Color(0.50, 0.27, 0.12), Color(0.42, 0.22, 0.10),
	Color(0.58, 0.35, 0.15), Color(0.34, 0.19, 0.11),
	Color(0.64, 0.43, 0.18), Color(0.46, 0.24, 0.12),
]
const CAP_PAL := [
	Color(0.74, 0.36, 0.17), Color(0.64, 0.42, 0.24), Color(0.80, 0.70, 0.54),
]

# 每段环境：见文件头注释
const ENV := [
	# 0 林缘·入林（Meditation Room 全零）：冷、静、浓雾
	{"wind": 0.0, "rain": 0.0, "birds": 0.0, "crows": 0.0, "sing": 0.0, "mush": 0.05, "frost": 0.35, "dark": 0.30, "thunder": 0.0, "fog": 1.0, "calm": 1.0, "beams": 0.0, "tint": Color(0.70, 0.76, 0.86)},
	# 1 霜白小径（White）：白霜泛光、冷亮
	{"wind": 0.12, "rain": 0.0, "birds": 0.15, "crows": 0.0, "sing": 0.0, "mush": 0.10, "frost": 1.0, "dark": 0.05, "thunder": 0.0, "fog": 0.55, "calm": 0.15, "beams": 0.5, "tint": Color(0.90, 0.95, 1.0)},
	# 2 薄雾林道（Pink）：均衡、薄雾、暖粉光柱
	{"wind": 0.2, "rain": 0.0, "birds": 0.15, "crows": 0.0, "sing": 0.0, "mush": 0.15, "frost": 0.35, "dark": 0.12, "thunder": 0.0, "fog": 0.80, "calm": 0.0, "beams": 0.6, "tint": Color(0.96, 0.84, 0.86)},
	# 3 深棕叶道（Brown）：琥珀暖光、厚落叶
	{"wind": 0.22, "rain": 0.0, "birds": 0.15, "crows": 0.1, "sing": 0.0, "mush": 0.25, "frost": 0.10, "dark": 0.30, "thunder": 0.0, "fog": 0.35, "calm": 0.0, "beams": 0.3, "tint": Color(0.92, 0.80, 0.62)},
	# 4 蘑菇坡（Mushroom Picker）：小雨、蘑菇冒出来
	{"wind": 0.12, "rain": 0.55, "birds": 0.0, "crows": 0.0, "sing": 0.0, "mush": 1.0, "frost": 0.20, "dark": 0.25, "thunder": 0.0, "fog": 0.45, "calm": 0.0, "beams": 0.0, "tint": Color(0.86, 0.84, 0.80)},
	# 5 鸦鸣岔口（Autumn Birds）：风、鸟群、乌鸦
	{"wind": 0.45, "rain": 0.0, "birds": 1.0, "crows": 1.0, "sing": 0.0, "mush": 0.10, "frost": 0.25, "dark": 0.15, "thunder": 0.0, "fog": 0.30, "calm": 0.0, "beams": 0.25, "tint": Color(0.90, 0.88, 0.86)},
	# 6 歌树（Singing Trees）：两棵大树发暖光、声波弧线
	{"wind": 0.15, "rain": 0.0, "birds": 0.1, "crows": 0.0, "sing": 1.0, "mush": 0.15, "frost": 0.30, "dark": 0.22, "thunder": 0.0, "fog": 0.35, "calm": 0.0, "beams": 0.35, "tint": Color(0.98, 0.86, 0.66)},
	# 7 风起林涛（Windy Forest）：最大风、落叶横扫
	{"wind": 1.0, "rain": 0.0, "birds": 0.3, "crows": 0.0, "sing": 0.0, "mush": 0.10, "frost": 0.20, "dark": 0.22, "thunder": 0.0, "fog": 0.30, "calm": 0.0, "beams": 0.2, "tint": Color(0.82, 0.86, 0.92)},
	# 8 无风空地（Zeroed 全零）：一切静止、浓雾、林地空出来
	{"wind": 0.0, "rain": 0.0, "birds": 0.0, "crows": 0.0, "sing": 0.0, "mush": 0.0, "frost": 0.50, "dark": 0.22, "thunder": 0.0, "fog": 1.0, "calm": 1.0, "beams": 0.15, "tint": Color(0.76, 0.82, 0.90)},
	# 9 细雨疏林（Quiet Winds）：细雨落进落叶层
	{"wind": 0.35, "rain": 0.50, "birds": 0.0, "crows": 0.0, "sing": 0.0, "mush": 0.15, "frost": 0.10, "dark": 0.35, "thunder": 0.0, "fog": 0.55, "calm": 0.0, "beams": 0.0, "tint": Color(0.76, 0.80, 0.86)},
	# 10 雷雨林（Thunder & Rain）：天最暗、雨最大、闪电远雷
	{"wind": 0.45, "rain": 1.0, "birds": 0.0, "crows": 0.0, "sing": 0.0, "mush": 0.05, "frost": 0.0, "dark": 0.80, "thunder": 1.0, "fog": 0.55, "calm": 0.0, "beams": 0.0, "tint": Color(0.50, 0.55, 0.66)},
	# 11 尽头·孤独（Solitude）：所有声音汇合，林子尽头云开
	{"wind": 0.5, "rain": 0.55, "birds": 0.5, "crows": 0.5, "sing": 0.3, "mush": 0.3, "frost": 0.15, "dark": 0.35, "thunder": 0.8, "fog": 0.60, "calm": 0.0, "beams": 0.45, "tint": Color(0.90, 0.86, 0.82)},
]

var seg := 0
var cam_x := 640.0
var player_x := 210.0
var t := 0.0      # 全局时间（闪电用）
var mt := 0.0     # 运动时间：静音段（calm）几乎不前进，所以风、落叶、涟漪都停住

var _far: Array = []
var _trees: Array = []
var _big_trees: Array = []
var _fg: Array = []
var _ground_leaves: Array = []
var _frost_dots: Array = []
var _grass: Array = []
var _puddles: Array = []
var _mushrooms: Array = []
var _motes: Array = []
var _crows: Array = []
var _rain: Array = []
var _drift: Array = []
var _last_seg := -1

func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261219

	# 远景雾林（视差层，比中景走得慢）
	var x := LEFT - 600.0
	while x < WORLD_W + 900.0:
		_far.append({"x": x, "w": rng.randf_range(6.0, 16.0), "top": rng.randf_range(-40.0, 250.0),
			"a": rng.randf_range(0.20, 0.50), "lean": rng.randf_range(-10.0, 10.0)})
		x += rng.randf_range(70.0, 150.0)

	# 中景山毛榉
	x = LEFT - 200.0
	while x < END_X:
		var skip := false
		if absf(x - CLEAR_X) < 195.0:                      # 无风空地：树让开
			skip = true
		if absf(x - SING_A) < 135.0 or absf(x - SING_B) < 135.0:  # 歌树的位置
			skip = true
		if not skip:
			_make_tree(rng, x)
		x += rng.randf_range(175.0, 285.0)

	# 两棵歌树
	_big_trees.append(_make_big_tree(rng, SING_A, 56.0, 22.0))
	_big_trees.append(_make_big_tree(rng, SING_B, 64.0, -18.0))

	# 地面落叶（世界坐标铺满整条路）
	x = LEFT - 400.0
	while x < WORLD_W + 500.0:
		_ground_leaves.append({"x": x, "y": rng.randf_range(GROUND_Y + 8.0, 716.0),
			"rx": rng.randf_range(3.2, 7.4), "ry": rng.randf_range(1.8, 3.4),
			"rot": rng.randf_range(-1.4, 1.4), "col": GROUND_PAL[rng.randi_range(0, GROUND_PAL.size() - 1)]})
		x += rng.randf_range(4.0, 10.0)
	# 霜粒
	for i in 420:
		_frost_dots.append({"x": rng.randf_range(LEFT, WORLD_W), "y": rng.randf_range(GROUND_Y + 3.0, 700.0),
			"r": rng.randf_range(0.9, 2.0), "ph": rng.randf() * TAU})
	# 枯草
	x = LEFT - 100.0
	while x < WORLD_W + 200.0:
		_grass.append({"x": x, "y": rng.randf_range(GROUND_Y + 2.0, GROUND_Y + 14.0),
			"h": rng.randf_range(12.0, 26.0), "ph": rng.randf() * TAU})
		x += rng.randf_range(38.0, 110.0)
	# 水洼（下雨的段落才会有水）
	x = -220.0
	while x < WORLD_W + 300.0:
		_puddles.append({"x": x + rng.randf_range(-60.0, 60.0), "y": rng.randf_range(598.0, 668.0),
			"rx": rng.randf_range(46.0, 88.0), "ry": rng.randf_range(9.0, 16.0), "ph": rng.randf() * TAU})
		x += 250.0

	# 蘑菇：集中长在「蘑菇坡」和结尾，其它段零星
	_add_mushrooms(rng, 2400.0, 2900.0, 16)
	_add_mushrooms(rng, 6320.0, 6800.0, 7)
	_add_mushrooms(rng, 1840.0, 2300.0, 4)
	_add_mushrooms(rng, 3600.0, 3950.0, 4)
	_add_mushrooms(rng, 400.0, 1000.0, 3)

	# 歌树周围的金色光点
	for i in 22:
		_motes.append({"x": rng.randf_range(SING_A - 80.0, SING_B + 80.0), "y": rng.randf_range(150.0, 520.0),
			"r": rng.randf_range(1.6, 3.2), "ph": rng.randf() * TAU, "sp": rng.randf_range(0.3, 0.7)})

	# 乌鸦：鸦鸣岔口（段 5）与尽头（段 11）
	for p in [Vector2(3120, 300), Vector2(3215, 262), Vector2(3335, 318), Vector2(3435, 240),
			Vector2(6460, 286), Vector2(6670, 246)]:
		_crows.append({"x": p.x, "y": p.y, "st": 0, "fx": p.x, "fy": p.y, "vx": 0.0, "vy": 0.0,
			"ph": rng.randf() * TAU, "life": 0.0})

	# 雨线（相对相机）
	for i in 150:
		_rain.append({"x": rng.randf_range(-680.0, 680.0), "y": rng.randf_range(-40.0, 720.0),
			"sp": rng.randf_range(640.0, 920.0), "len": rng.randf_range(16.0, 30.0), "a": rng.randf_range(0.10, 0.30)})
	# 飘落的叶子（相对相机，静音段会悬停在空中）
	for i in 26:
		_drift.append({"x": rng.randf_range(-700.0, 700.0), "y": rng.randf_range(40.0, 650.0),
			"vx": rng.randf_range(18.0, 58.0), "vy": rng.randf_range(16.0, 40.0),
			"rot": rng.randf_range(-1.4, 1.4), "vr": rng.randf_range(-2.0, 2.0),
			"s": rng.randf_range(4.2, 8.0), "ph": rng.randf() * TAU, "col": LEAF_PAL[rng.randi_range(0, LEAF_PAL.size() - 1)]})

	# 前景垂枝剪影（顶部垂下来，视差比世界快一点，直接呼应原站封面构图）
	x = -1500.0
	while x < WORLD_W + 1800.0:
		_make_fg(rng, x)
		x += rng.randf_range(300.0, 470.0)

func _env() -> Dictionary:
	return ENV[clampi(seg, 0, ENV.size() - 1)]

# ---------------- 生成 ----------------

## 递归长枝：折线点列（绝对世界坐标）
func _grow(rng: RandomNumberGenerator, base: Vector2, ang: float, length: float, width: float,
		depth: int, out: Array, weight: float) -> void:
	var pts := PackedVector2Array([base])
	var p := base
	var a := ang
	var n := 5
	for i in n:
		a += rng.randf_range(-0.18, 0.18)
		p += Vector2(cos(a), sin(a)) * (length / float(n))
		pts.append(p)
	out.append({"pts": pts, "w": width, "ph": rng.randf() * TAU, "sp": rng.randf_range(1.0, 2.0), "wt": weight})
	if depth > 0:
		var k := 2 if depth > 1 else 1
		for j in k:
			var frac := 0.55 + 0.45 * float(j) / float(k)
			var b0: Vector2 = pts[clampi(int(round(frac * n)), 1, n)]
			var spread := rng.randf_range(0.45, 0.85) * (1.0 if j == 0 else -1.0)
			_grow(rng, b0, a + spread, length * rng.randf_range(0.55, 0.72), width * 0.62, depth - 1, out, weight * 0.8)

func _make_tree(rng: RandomNumberGenerator, tx: float) -> void:
	var w := rng.randf_range(16.0, 27.0)
	var top := rng.randf_range(-70.0, 10.0)
	if rng.randf() < 0.22:
		top = rng.randf_range(24.0, 76.0)      # 少数矮一点的树，树冠露在画面里
	var lean := rng.randf_range(-26.0, 26.0)
	var col := Color(0.215, 0.205, 0.215).lerp(Color(0.30, 0.27, 0.25), rng.randf())
	var br: Array = []
	var nb := rng.randi_range(5, 7)
	for k in nb:
		var f := rng.randf_range(0.22, 0.86)          # 挂点高度：0 地面 → 1 树顶
		var by := lerpf(GROUND_Y - 10.0, top, f)
		var side := 1.0 if (k % 2 == 0) else -1.0
		var bx := tx + lean * f
		var ang := -PI * 0.5 + side * rng.randf_range(0.75, 1.25)
		_grow(rng, Vector2(bx, by), ang, rng.randf_range(70.0, 130.0), rng.randf_range(3.6, 5.2), 2, br, 1.0)
	var leaves: Array = []
	for b in br:
		if rng.randf() < 0.24:
			var p: Vector2 = b["pts"][b["pts"].size() - 1]
			for j in rng.randi_range(2, 4):
				leaves.append({"pos": p + Vector2(rng.randf_range(-22.0, 22.0), rng.randf_range(-14.0, 14.0)),
					"rx": rng.randf_range(3.4, 6.0), "ry": rng.randf_range(2.4, 3.8),
					"rot": rng.randf_range(-1.2, 1.2), "ph": rng.randf() * TAU,
					"col": LEAF_PAL[rng.randi_range(0, LEAF_PAL.size() - 1)]})
	_trees.append({"x": tx, "w": w, "top": top, "lean": lean, "col": col, "br": br, "leaves": leaves,
		"patch": rng.randf() * 10.0})

func _make_big_tree(rng: RandomNumberGenerator, tx: float, w: float, lean: float) -> Dictionary:
	var top := -40.0
	var col := Color(0.20, 0.185, 0.185)
	var br: Array = []
	for k in 10:
		var f := rng.randf_range(0.18, 0.90)
		var by := lerpf(GROUND_Y - 10.0, top, f)
		var side := 1.0 if (k % 2 == 0) else -1.0
		var ang := -PI * 0.5 + side * rng.randf_range(0.70, 1.30)
		_grow(rng, Vector2(tx + lean * f, by), ang, rng.randf_range(110.0, 185.0), rng.randf_range(5.2, 7.4), 2, br, 1.15)
	var leaves: Array = []
	for b in br:
		if rng.randf() < 0.3:
			var p: Vector2 = b["pts"][b["pts"].size() - 1]
			for j in rng.randi_range(2, 5):
				leaves.append({"pos": p + Vector2(rng.randf_range(-26.0, 26.0), rng.randf_range(-16.0, 16.0)),
					"rx": rng.randf_range(3.8, 6.6), "ry": rng.randf_range(2.6, 4.2),
					"rot": rng.randf_range(-1.2, 1.2), "ph": rng.randf() * TAU,
					"col": LEAF_PAL[rng.randi_range(0, LEAF_PAL.size() - 1)]})
	return {"x": tx, "w": w, "top": top, "lean": lean, "col": col, "br": br, "leaves": leaves,
		"patch": rng.randf() * 10.0}

func _add_mushrooms(rng: RandomNumberGenerator, x0: float, x1: float, clusters: int) -> void:
	for c in clusters:
		var cx := rng.randf_range(x0, x1)
		var cy := rng.randf_range(GROUND_Y + 6.0, GROUND_Y + 64.0)
		var n := rng.randi_range(2, 5)
		for k in n:
			var s := rng.randf_range(0.75, 1.5)
			_mushrooms.append({
				"x": cx + rng.randf_range(-26.0, 26.0), "y": cy + rng.randf_range(-6.0, 8.0),
				"s": s, "tilt": rng.randf_range(-0.35, 0.35),
				"col": CAP_PAL[rng.randi_range(0, CAP_PAL.size() - 1)],
			})

func _make_fg(rng: RandomNumberGenerator, fx: float) -> void:
	var strands: Array = []
	var n := rng.randi_range(2, 3)
	for k in n:
		_grow_twig(rng, Vector2(fx + float(k) * rng.randf_range(10.0, 40.0), -26.0),
			PI * 0.5 + rng.randf_range(-0.85, 0.85), rng.randf_range(70.0, 170.0), 0, strands)
	_fg.append({"x": fx, "strands": strands, "ph": rng.randf() * TAU, "sp": rng.randf_range(0.7, 1.3)})

func _grow_twig(rng: RandomNumberGenerator, base: Vector2, ang: float, length: float, depth: int, out: Array) -> void:
	var pts := PackedVector2Array([base])
	var p := base
	var a := ang
	var n := 4
	for i in n:
		a += rng.randf_range(-0.35, 0.35)
		p += Vector2(cos(a), sin(a)) * (length / float(n))
		pts.append(p)
	out.append({"pts": pts, "w": 3.4 if depth == 0 else 1.8, "depth": depth})
	if depth < 1:
		for j in rng.randi_range(1, 2):
			var b0: Vector2 = pts[rng.randi_range(1, n)]
			_grow_twig(rng, b0, a + rng.randf_range(-0.9, 0.9), length * rng.randf_range(0.35, 0.55), depth + 1, out)

# ---------------- 每帧更新 ----------------

func _process(dt: float) -> void:
	t += dt
	var e := _env()
	var calm := float(e["calm"])
	var wind := float(e["wind"])
	mt += dt * (1.0 - calm * 0.98)

	# 飘叶
	for l in _drift:
		var w := 0.25 + wind * 1.5
		l["x"] = float(l["x"]) + (float(l["vx"]) * w + sin(mt * 1.3 + float(l["ph"])) * 26.0 * w) * dt
		l["y"] = float(l["y"]) + float(l["vy"]) * (0.5 + wind * 0.9) * dt
		l["rot"] = float(l["rot"]) + float(l["vr"]) * dt * (0.4 + wind)
		if float(l["y"]) > 660.0:
			l["y"] = -10.0
			l["x"] = randf_range(-700.0, 700.0)
		if float(l["x"]) > 720.0:
			l["x"] = float(l["x"]) - 1440.0
		elif float(l["x"]) < -720.0:
			l["x"] = float(l["x"]) + 1440.0

	# 雨线
	for d in _rain:
		d["y"] = float(d["y"]) + float(d["sp"]) * dt
		d["x"] = float(d["x"]) - float(d["sp"]) * 0.30 * dt
		if float(d["y"]) > 730.0:
			d["y"] = float(d["y"]) - 770.0
			d["x"] = randf_range(-680.0, 680.0)
		if float(d["x"]) < -680.0:
			d["x"] = float(d["x"]) + 1360.0

	# 乌鸦：切换段落时归位；玩家走到 150px 以内就飞走
	if seg != _last_seg:
		_last_seg = seg
		for c in _crows:
			c["st"] = 0
			c["fx"] = c["x"]
			c["fy"] = c["y"]
	var cw := float(e["crows"])
	for c in _crows:
		var st: int = c["st"]
		if st == 0 and cw > 0.3 and absf(float(c["x"]) - player_x) < 150.0:
			c["st"] = 1
			c["fx"] = float(c["x"])
			c["fy"] = float(c["y"])
			c["vx"] = 150.0 if player_x < float(c["x"]) else -150.0
			c["vy"] = -110.0
			c["life"] = 0.0
		elif st == 1:
			c["life"] = float(c["life"]) + dt
			c["fx"] = float(c["fx"]) + float(c["vx"]) * dt
			c["vy"] = lerpf(float(c["vy"]), -14.0, 1.0 - exp(-dt * 1.6))
			c["fy"] = float(c["fy"]) + float(c["vy"]) * dt + sin(t * 18.0 + float(c["ph"])) * 16.0 * dt
			if float(c["life"]) > 5.0 or float(c["fy"]) < -90.0:
				c["st"] = 2

	queue_redraw()

# ---------------- 绘制 ----------------

func _draw() -> void:
	var e := _env()
	_sky(e)
	_far_forest(e)
	_beams(e)
	for tr in _trees:
		var tx: float = tr["x"]
		if tx < cam_x - 580.0 or tx > cam_x + 580.0:
			continue
		_draw_tree(tr, e)
	_sing_trees(e)
	_ground(e)
	_grass_draw(e)
	_mushrooms_draw(e)
	_crows_draw(e)
	_birds_draw(e)
	_fg_draw(e)
	_drift_draw(e)
	_rain_draw(e)
	_fog(e)
	_lightning(e)

func _sky(e: Dictionary) -> void:
	var dk := 1.0 - 0.60 * float(e["dark"])
	var tint: Color = e["tint"]
	var top := Color(0.10, 0.14, 0.21).lerp(tint, 0.18) * dk
	var mid := Color(0.24, 0.29, 0.37).lerp(tint, 0.30) * dk
	var low := Color(0.58, 0.55, 0.50).lerp(tint, 0.35) * dk
	var bands := 22
	for i in bands:
		var f := float(i) / float(bands - 1)
		var col: Color
		if f < 0.55:
			col = top.lerp(mid, f / 0.55)
		else:
			col = mid.lerp(low, (f - 0.55) / 0.45)
		draw_rect(Rect2(LEFT, f * GROUND_Y - 2.0, WORLD_W - LEFT, GROUND_Y / float(bands) + 3.0), col)

	# 尽头：林子的尽头云开见光
	if cam_x > 5850.0:
		var open := clampf((cam_x - 5850.0) / 600.0, 0.0, 1.0)
		for k in 6:
			_ellipse(Vector2(WORLD_W - 120.0, 412.0), 300.0 + k * 46.0, 120.0 + k * 18.0, 0.0,
				Color(1.0, 0.88, 0.66, 0.040 * open * (1.0 - float(k) / 7.0)), 22)

	# 低垂的雨云
	var dark := float(e["dark"])
	if dark > 0.4:
		var col := Color(0.10, 0.11, 0.15, 0.55 * dark)
		for k in 7:
			var cx := cam_x - 640.0 + float(k) * 200.0 + 60.0 * sin(float(k) * 2.1)
			_ellipse(Vector2(cx, 60.0 + 26.0 * sin(float(k) * 1.3)), 150.0, 52.0, 0.0, col, 16)

func _far_forest(e: Dictionary) -> void:
	var fog := float(e["fog"])
	var dk := 1.0 - 0.55 * float(e["dark"])
	var tint: Color = e["tint"]
	var col_base := Color(0.30, 0.35, 0.42).lerp(tint, 0.25) * dk
	for tr in _far:
		var dx := cam_x + (float(tr["x"]) - cam_x) * 0.55
		if dx < cam_x - 700.0 or dx > cam_x + 700.0:
			continue
		var top: float = tr["top"]
		var w: float = tr["w"]
		var lean: float = tr["lean"]
		var poly := PackedVector2Array([
			Vector2(dx - w * 0.5, GROUND_Y + 4.0), Vector2(dx + w * 0.5, GROUND_Y + 4.0),
			Vector2(dx + w * 0.22 + lean, top), Vector2(dx - w * 0.22 + lean, top)])
		draw_colored_polygon(poly, Color(col_base.r, col_base.g, col_base.b, float(tr["a"]) * (1.0 - 0.35 * fog)))
		# 远树枝桠的一点点影子
		draw_line(Vector2(dx + lean * 0.6, top + 46.0), Vector2(dx + lean * 0.6 + w * 2.4, top - 6.0),
			Color(col_base.r, col_base.g, col_base.b, 0.35 * float(tr["a"])), maxf(1.0, w * 0.16), true)
		draw_line(Vector2(dx + lean * 0.7, top + 86.0), Vector2(dx + lean * 0.7 - w * 2.2, top + 26.0),
			Color(col_base.r, col_base.g, col_base.b, 0.30 * float(tr["a"])), maxf(1.0, w * 0.14), true)
	# 林间雾带
	_ellipse(Vector2(cam_x, 336.0), 760.0, 120.0, 0.0,
		Color(tint.r, tint.g, tint.b, 0.10 + 0.20 * fog), 26)
	# 尽头远处的山影
	if cam_x > 6200.0:
		var hill := PackedVector2Array([Vector2(WORLD_W - 520.0, GROUND_Y)])
		var hx := WORLD_W - 520.0
		while hx <= WORLD_W + 160.0:
			hill.append(Vector2(hx, 470.0 - 26.0 * sin((hx - 6300.0) * 0.004) - 12.0 * sin((hx - 6300.0) * 0.011)))
			hx += 40.0
		hill.append(Vector2(WORLD_W + 160.0, GROUND_Y))
		draw_colored_polygon(hill, Color(0.44, 0.46, 0.52, 0.55))

## 斜照的光柱（薄雾林道、白霜小径、歌树等）
func _beams(e: Dictionary) -> void:
	var b := float(e["beams"])
	if b < 0.02:
		return
	var tint: Color = e["tint"]
	var beam_col := Color(1.0, 0.93, 0.80, 0.050 * b).lerp(Color(tint.r, tint.g, tint.b, 0.055 * b), 0.5)
	for k in 3:
		var bx := cam_x - 460.0 + float(k) * 340.0 + 40.0 * sin(float(k) * 2.3)
		var top_w := 46.0
		var bot_w := 150.0
		var lean := 110.0
		var poly := PackedVector2Array([
			Vector2(bx - top_w, -20.0), Vector2(bx + top_w, -20.0),
			Vector2(bx + bot_w + lean, 560.0), Vector2(bx - bot_w + lean, 560.0)])
		draw_colored_polygon(poly, beam_col)

func _draw_tree(tr: Dictionary, e: Dictionary) -> void:
	var dk := 1.0 - 0.5 * float(e["dark"])
	var wind := float(e["wind"]) * (1.0 - float(e["calm"]))
	var frost := float(e["frost"])
	var tx: float = tr["x"]
	var top: float = tr["top"]
	var w: float = tr["w"]
	var lean: float = tr["lean"]
	var patch: float = tr["patch"]
	var col: Color = (tr["col"] as Color) * dk
	var steps := 8
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	for i in steps + 1:
		var f := float(i) / float(steps)
		var y := lerpf(GROUND_Y + 8.0, top, f)
		var sx := tx + lean * f + sin(f * 2.4 + tx * 0.011) * 7.0 + sin(mt * 0.9 + tx * 0.02) * wind * 5.0 * f * f
		var hw := w * (0.62 - 0.40 * f) + 1.0
		left.append(Vector2(sx - hw, y))
		right.append(Vector2(sx + hw, y))
	var poly := PackedVector2Array()
	for p in left:
		poly.append(p)
	for i in range(right.size() - 1, -1, -1):
		poly.append(right[i])
	draw_colored_polygon(poly, col)
	# 山毛榉树皮的暗斑
	for k in 3:
		var f2 := 0.24 + 0.22 * float(k) + 0.04 * sin(patch + float(k))
		var yy := lerpf(GROUND_Y + 8.0, top, f2)
		var sx2 := tx + lean * f2 + sin(f2 * 2.4 + tx * 0.011) * 7.0
		_ellipse(Vector2(sx2 + sin(float(k) * 2.1 + patch) * w * 0.16, yy), w * 0.22, 15.0 + 6.0 * sin(float(k) + patch), 0.0,
			Color(0.09, 0.085, 0.10, 0.36), 12)
	# 迎光侧的霜边
	if frost > 0.05:
		var edge := PackedVector2Array()
		for i in range(2, steps + 1):
			edge.append(Vector2(right[i].x - 2.6, right[i].y))
		draw_polyline(edge, Color(0.84, 0.90, 0.98, 0.58 * frost), maxf(1.6, w * 0.13), true)
	# 枝条
	for b in tr["br"]:
		_draw_branch(b, wind, frost, dk)
	# 枝头残叶
	for lf in tr["leaves"]:
		_draw_leaf_cluster(lf, wind, dk)

func _draw_branch(b: Dictionary, wind: float, frost: float, dk: float) -> void:
	var pts: PackedVector2Array = b["pts"]
	var n := pts.size()
	if n < 2:
		return
	var base: Vector2 = pts[0]
	var ang := sin(mt * float(b["sp"]) + float(b["ph"])) * 0.050 * wind * float(b["wt"])
	var ca := cos(ang)
	var sa := sin(ang)
	var sway := PackedVector2Array()
	sway.resize(n)
	sway[0] = base
	for i in range(1, n):
		var d: Vector2 = pts[i] - base
		sway[i] = base + Vector2(d.x * ca - d.y * sa, d.x * sa + d.y * ca)
	var col := Color(0.165, 0.155, 0.17) * dk
	draw_polyline(sway, col, float(b["w"]), true)
	if frost > 0.2 and n >= 3:
		draw_polyline(sway, Color(0.85, 0.90, 0.98, 0.32 * frost), maxf(1.0, float(b["w"]) * 0.35), true)

func _draw_leaf_cluster(lf: Dictionary, wind: float, dk: float) -> void:
	var off := Vector2(sin(mt * 1.6 + float(lf["ph"])), cos(mt * 1.1 + float(lf["ph"]))) * 2.6 * wind
	var col: Color = (lf["col"] as Color) * dk
	_ellipse((lf["pos"] as Vector2) + off, float(lf["rx"]), float(lf["ry"]), float(lf["rot"]), col, 8)

## 歌树：两棵大树 + 暖光 + 声波弧线 + 金色光点
func _sing_trees(e: Dictionary) -> void:
	var sing := float(e["sing"])
	var wind := float(e["wind"]) * (1.0 - float(e["calm"]))
	var frost := float(e["frost"])
	for tr in _big_trees:
		var tx: float = tr["x"]
		if tx < cam_x - 480.0 or tx > cam_x + 480.0:
			continue
		_draw_tree(tr, e)
		if sing > 0.03:
			var center := Vector2(tx + float(tr["lean"]) * 0.35, 292.0)
			for k in 8:
				var rr := 74.0 + 28.0 * float(k)
				draw_circle(center, rr, Color(1.0, 0.82, 0.48, 0.030 * sing * (1.0 - float(k) / 8.0)))
			for k in 3:
				var ph := fposmod(mt * 0.55 + float(k) / 3.0, 1.0)
				var rad := 54.0 + 160.0 * ph
				var aa := (1.0 - ph) * 0.55 * sing
				draw_arc(center, rad, -PI * 0.86, -PI * 0.14, 20, Color(1.0, 0.88, 0.58, aa), 3.0, true)
				draw_arc(center, rad * 0.92, PI * 0.18, PI * 0.82, 16, Color(1.0, 0.88, 0.58, aa * 0.32), 2.0, true)
			# 光点
			for m in _motes:
				var mx: float = m["x"]
				if mx < cam_x - 660.0 or mx > cam_x + 660.0:
					continue
				var my := float(m["y"]) + sin(mt * float(m["sp"]) + float(m["ph"])) * 16.0
				var a := sing * (0.35 + 0.45 * absf(sin(mt * 1.4 + float(m["ph"]))))
				draw_circle(Vector2(mx + sin(mt * 0.7 + float(m["ph"])) * 12.0, my), float(m["r"]), Color(1.0, 0.86, 0.52, a))
		# 歌树脚下也长几朵发光蘑菇
		if sing > 0.5:
			_ellipse(Vector2(tx, GROUND_Y + 6.0), 90.0, 14.0, 0.0, Color(1.0, 0.82, 0.50, 0.10 * sing), 16)

func _ground(e: Dictionary) -> void:
	var dk := 1.0 - 0.5 * float(e["dark"])
	var frost := float(e["frost"])
	var bands := 14
	var gh := 720.0 - GROUND_Y
	for i in bands:
		var f := float(i) / float(bands - 1)
		var col := Color(0.24, 0.165, 0.11).lerp(Color(0.085, 0.06, 0.045), f) * dk
		draw_rect(Rect2(LEFT, GROUND_Y + f * gh, WORLD_W - LEFT, gh / float(bands) + 2.0), col)
	# 远处地面的亮边
	draw_rect(Rect2(LEFT, GROUND_Y, WORLD_W - LEFT, 3.0), Color(0.42, 0.30, 0.19, 0.55 * dk))
	if frost > 0.05:
		draw_rect(Rect2(LEFT, GROUND_Y, WORLD_W - LEFT, 140.0), Color(0.80, 0.86, 0.95, 0.10 * frost))
	# 落叶
	for lf in _ground_leaves:
		var lx: float = lf["x"]
		if lx < cam_x - 670.0 or lx > cam_x + 670.0:
			continue
		_ellipse(Vector2(lx, float(lf["y"])), float(lf["rx"]), float(lf["ry"]), float(lf["rot"]),
			(lf["col"] as Color) * dk, 8)
	# 霜粒闪烁
	if frost > 0.05:
		for fd in _frost_dots:
			var fx: float = fd["x"]
			if fx < cam_x - 660.0 or fx > cam_x + 660.0:
				continue
			var tw := 0.25 + 0.75 * absf(sin(mt * 1.9 + float(fd["ph"])))
			draw_circle(Vector2(fx, float(fd["y"])), float(fd["r"]), Color(0.92, 0.96, 1.0, 0.70 * frost * tw))
	# 下雨时的水洼与涟漪
	if float(e["rain"]) > 0.05:
		var rain := float(e["rain"])
		for pd in _puddles:
			var px: float = pd["x"]
			if px < cam_x - 700.0 or px > cam_x + 700.0:
				continue
			var py: float = pd["y"]
			_ellipse(Vector2(px, py), float(pd["rx"]), float(pd["ry"]), 0.0,
				Color(0.30, 0.36, 0.44, 0.42 * (0.4 + 0.6 * rain)), 16)
			_ellipse(Vector2(px, py - 1.0), float(pd["rx"]) * 0.6, float(pd["ry"]) * 0.5, 0.0,
				Color(0.62, 0.70, 0.80, 0.20 * rain), 12)
			for k in 3:
				var ph := fposmod(mt * 0.9 + float(pd["ph"]) + float(k) / 3.0, 1.0)
				var rr := 5.0 + float(pd["rx"]) * 0.7 * ph
				draw_arc(Vector2(px + 12.0 * sin(float(k) * 2.3 + float(pd["ph"])), py), rr, 0.0, TAU, 14,
					Color(0.78, 0.84, 0.92, (1.0 - ph) * 0.38 * rain), 1.3, true)

func _grass_draw(e: Dictionary) -> void:
	var wind := float(e["wind"]) * (1.0 - float(e["calm"]))
	for g in _grass:
		var gx: float = g["x"]
		if gx < cam_x - 660.0 or gx > cam_x + 660.0:
			continue
		var gy: float = g["y"]
		var h: float = g["h"]
		for k in 4:
			var la := (float(k) - 1.5) * 0.22 + sin(mt * 1.7 + float(g["ph"]) + float(k) * 0.5) * 0.20 * wind
			var bx := gx + float(k) * 2.2 - 3.0
			draw_line(Vector2(bx, gy), Vector2(bx + sin(la) * h * 0.9, gy - cos(la) * h),
				Color(0.58, 0.44, 0.24, 0.75), 1.6, true)

func _mushrooms_draw(e: Dictionary) -> void:
	var mush := float(e["mush"])
	var dk := 1.0 - 0.45 * float(e["dark"])
	for m in _mushrooms:
		var mx: float = m["x"]
		if mx < cam_x - 680.0 or mx > cam_x + 680.0:
			continue
		var s: float = m["s"]
		var my: float = m["y"]
		var tilt: float = m["tilt"]
		if mush > 0.25:
			draw_circle(Vector2(mx, my - 10.0 * s), 18.0 * s, Color(1.0, 0.78, 0.48, 0.042 * mush))
			draw_circle(Vector2(mx, my - 10.0 * s), 9.0 * s, Color(1.0, 0.82, 0.55, 0.070 * mush))
		draw_line(Vector2(mx, my), Vector2(mx + tilt * 6.0 * s, my - 13.0 * s), Color(0.86, 0.80, 0.68) * dk, 3.6 * s, true)
		var cap: Color = (m["col"] as Color) * dk
		_ellipse(Vector2(mx + tilt * 6.0 * s, my - 13.0 * s), 9.5 * s, 6.4 * s, tilt * 0.15, cap, 12)
		draw_circle(Vector2(mx + tilt * 6.0 * s - 3.0 * s, my - 15.0 * s), 1.6 * s, Color(0.95, 0.90, 0.80, 0.75 * dk))
		draw_circle(Vector2(mx + tilt * 6.0 * s + 3.2 * s, my - 14.0 * s), 1.2 * s, Color(0.95, 0.90, 0.80, 0.65 * dk))

func _crows_draw(e: Dictionary) -> void:
	var cw := float(e["crows"])
	if cw < 0.05:
		return
	for c in _crows:
		var st: int = c["st"]
		if st == 2:
			continue
		var px: float = float(c["x"]) if st == 0 else float(c["fx"])
		var py: float = float(c["y"]) if st == 0 else float(c["fy"])
		if px < cam_x - 720.0 or px > cam_x + 720.0:
			continue
		_crow_shape(Vector2(px, py), st == 1, float(c["ph"]))

func _crow_shape(pos: Vector2, flying: bool, ph: float) -> void:
	var col := Color(0.055, 0.055, 0.07, 0.95)
	if not flying:
		# 脚下的小枝
		draw_line(pos + Vector2(-20, 11), pos + Vector2(22, 8), Color(0.14, 0.13, 0.14, 0.9), 2.4, true)
		var bob := sin(mt * 1.1 + ph) * 1.5
		_ellipse(pos + Vector2(0, bob), 13.0, 8.2, -0.35, col, 12)
		draw_circle(pos + Vector2(9.5, -6.0 + bob), 5.6, col)
		draw_colored_polygon(PackedVector2Array([pos + Vector2(14, -7.5 + bob), pos + Vector2(24, -5.0 + bob), pos + Vector2(14, -3.5 + bob)]),
			Color(0.22, 0.18, 0.14, 0.95))
		draw_colored_polygon(PackedVector2Array([pos + Vector2(-10, -3), pos + Vector2(-22, 2), pos + Vector2(-9, 3)]), col)
		draw_line(pos + Vector2(-2, 8), pos + Vector2(-2, 12), col, 1.6)
		draw_line(pos + Vector2(3, 8), pos + Vector2(3, 12), col, 1.6)
	else:
		var fl := sin(t * 26.0 + ph)
		var wing := 16.0 * (0.35 + 0.65 * absf(fl))
		draw_colored_polygon(PackedVector2Array([pos + Vector2(-5, -2), pos + Vector2(-15, -2 - wing), pos + Vector2(1, -1)]), col)
		draw_colored_polygon(PackedVector2Array([pos + Vector2(2, -2), pos + Vector2(12, -2 - wing * 0.9), pos + Vector2(6, 0)]), col)
		_ellipse(pos, 11.0, 5.6, 0.0, col, 10)
		draw_circle(pos + Vector2(11, -2), 4.2, col)

func _birds_draw(e: Dictionary) -> void:
	var b := float(e["birds"])
	if b < 0.05:
		return
	var bx := cam_x + fposmod(t * 44.0 + 500.0, 1800.0) - 900.0
	var by := 150.0 + 26.0 * sin(t * 0.4)
	var col := Color(0.12, 0.13, 0.18, 0.80 * minf(1.0, 0.5 + b))
	for i in 8:
		var row := (i + 1) / 2
		var sgn := 1.0 if i % 2 == 0 else -1.0
		var px := bx - float(row) * 30.0
		var py := by + sgn * float(row) * 14.0
		if px < cam_x - 690.0 or px > cam_x + 690.0:
			continue
		var flap := sin(t * 10.0 + float(i) * 1.1) * 4.5
		draw_line(Vector2(px, py), Vector2(px - 9.0, py - 3.0 - flap), col, 1.8, true)
		draw_line(Vector2(px, py), Vector2(px + 9.0, py - 3.0 - flap), col, 1.8, true)

## 前景垂枝剪影：世界 x 按 1.18 倍视差映射到屏幕，风大时摆动
func _fg_draw(e: Dictionary) -> void:
	var wind := float(e["wind"]) * (1.0 - float(e["calm"]))
	var col := Color(0.045, 0.050, 0.065, 0.96)
	for fg in _fg:
		var dx := cam_x + (float(fg["x"]) - cam_x) * 1.18
		if dx < cam_x - 760.0 or dx > cam_x + 760.0:
			continue
		var ang := sin(mt * float(fg["sp"]) + float(fg["ph"])) * 0.030 * wind
		var ca := cos(ang)
		var sa := sin(ang)
		for s in fg["strands"]:
			var pts: PackedVector2Array = s["pts"]
			var base: Vector2 = pts[0]
			var out := PackedVector2Array()
			out.resize(pts.size())
			var shift := dx - float(fg["x"])
			for i in pts.size():
				var d: Vector2 = pts[i] - base
				out[i] = base + Vector2(d.x * ca - d.y * sa, d.x * sa + d.y * ca) + Vector2(shift, 0.0)
			draw_polyline(out, col, float(s["w"]), true)

func _drift_draw(e: Dictionary) -> void:
	var dk := 1.0 - 0.4 * float(e["dark"])
	for l in _drift:
		var pos := Vector2(cam_x + float(l["x"]), float(l["y"]))
		_ellipse(pos, float(l["s"]), float(l["s"]) * 0.55, float(l["rot"]), (l["col"] as Color) * dk, 8)

func _rain_draw(e: Dictionary) -> void:
	var rain := float(e["rain"])
	if rain < 0.04:
		return
	var n := int(float(_rain.size()) * clampf(0.25 + rain * 0.75, 0.0, 1.0))
	var col := Color(0.75, 0.82, 0.92)
	for i in n:
		var d: Dictionary = _rain[i]
		var rx := cam_x + float(d["x"])
		draw_line(Vector2(rx, float(d["y"])), Vector2(rx - float(d["len"]) * 0.32, float(d["y"]) + float(d["len"])),
			Color(col.r, col.g, col.b, float(d["a"]) * rain), 1.3, true)

func _fog(e: Dictionary) -> void:
	var fog := float(e["fog"])
	if fog < 0.03:
		return
	var tint: Color = e["tint"]
	for k in 4:
		var cx := cam_x - 520.0 + float(k) * 320.0 + sin(mt * 0.12 + float(k) * 1.7) * 40.0
		_ellipse(Vector2(cx, 500.0 + 18.0 * sin(float(k) * 2.3)), 420.0, 70.0 + 20.0 * sin(float(k) * 1.1 + 1.0), 0.0,
			Color(tint.r, tint.g, tint.b, 0.085 * fog), 22)
	_ellipse(Vector2(cam_x, 548.0), 760.0, 46.0, 0.0, Color(tint.r, tint.g, tint.b, 0.06 * fog), 24)

# 远雷闪电：周期 6.5 秒，双闪
func _flash_strength(e: Dictionary) -> float:
	var th := float(e["thunder"])
	if th <= 0.0:
		return 0.0
	var ph := fposmod(t + 0.7, 6.5)
	var f := 0.0
	if ph < 0.10:
		f = 1.0 - ph / 0.10
	elif ph > 0.16 and ph < 0.24:
		f = 0.7 * (1.0 - (ph - 0.16) / 0.08)
	return f * th

func _lightning(e: Dictionary) -> void:
	var f := _flash_strength(e)
	if f > 0.01:
		draw_rect(Rect2(cam_x - 680.0, 0.0, 1360.0, 720.0), Color(0.82, 0.88, 1.0, 0.28 * f))
		_ellipse(Vector2(cam_x + 180.0, 70.0), 260.0, 70.0, 0.0, Color(0.92, 0.95, 1.0, 0.35 * f), 18)

# ---------------- 小工具 ----------------

# 单位圆顶点缓存：避免 _ellipse 每帧重复计算 segs 组 cos/sin（角度与顺序不变，画面零变化）
var _unit_circle: Dictionary = {}

func _unit_circle_pts(segs: int) -> PackedVector2Array:
	if not _unit_circle.has(segs):
		var u := PackedVector2Array()
		for i in segs:
			var a := TAU * float(i) / float(segs)
			u.append(Vector2(cos(a), sin(a)))
		_unit_circle[segs] = u
	return _unit_circle[segs]

func _ellipse(center: Vector2, rx: float, ry: float, rot: float, col: Color, segs: int = 16) -> void:
	var u := _unit_circle_pts(segs)
	var pts := PackedVector2Array()
	pts.resize(segs)
	for i in segs:
		var d: Vector2 = u[i]
		pts[i] = Vector2(d.x * rx, d.y * ry).rotated(rot) + center
	draw_colored_polygon(pts, col)