extends Node2D
## Dark Seas · 暗夜之海 的世界（全部代码绘制）
## 深夜的海边：月亮、层叠的海浪、月光的海面倒影、停泊的帆船、幽灵船、风暴闪电
## 9 段按叙事重排，每段有自己的环境参数 ENV（见下）
## 段号 seg、相机中心 cam_x、玩家 x（player_x）由 ds_main.gd 每帧写入；晃动 shake_x / shake_y 由这里算

const LEFT := -320.0
const GROUND_Y := 560.0
const START_X := 120.0
const SEG_W := 560.0
const SEG_N := 9
const WORLD_W := START_X + SEG_W * SEG_N   # 5160
const HORIZON := 392.0

const BAY_HOLDS := START_X + 5.0 * SEG_W + SEG_W * 0.5    # 3200 停泊
const BAY_GHOST := START_X + 6.0 * SEG_W + SEG_W * 0.5    # 3760 水手哀歌
const BAY_STORM := START_X + 7.0 * SEG_W + SEG_W * 0.5    # 4320 海上风暴

# 每段环境：top/mid/bot 天空；sea_top/sea_bot 海水；light 岸边亮度；calm 静止；wave 浪高；
# speed 浪/云流速；moon 月光；stars 星；cloud 云；rain 雨；lightning 闪电；fog 雾；foam 浪花；ship 船型；shake 晃动
const ENV := [
	# 0 无风夜海（Meditation Room 全零）：黑海、满月、海面静止定格
	{"top": Color(0.015, 0.025, 0.05), "mid": Color(0.035, 0.05, 0.10), "bot": Color(0.09, 0.11, 0.18), "sea_top": Color(0.09, 0.12, 0.19), "sea_bot": Color(0.03, 0.045, 0.075), "light": 0.45, "calm": 1.0, "wave": 0.0, "speed": 0.0, "moon": 0.38, "stars": 0.35, "cloud": 0.15, "rain": 0.0, "lightning": 0.0, "fog": 0.55, "foam": 0.15, "ship": "none", "shake": 0.0},
	# 1 月光如昼（White）：白月光铺满海面、细碎银浪
	{"top": Color(0.10, 0.16, 0.30), "mid": Color(0.28, 0.38, 0.56), "bot": Color(0.64, 0.74, 0.86), "sea_top": Color(0.34, 0.46, 0.62), "sea_bot": Color(0.10, 0.18, 0.32), "light": 0.92, "calm": 0.0, "wave": 0.18, "speed": 0.35, "moon": 1.0, "stars": 0.85, "cloud": 0.30, "rain": 0.0, "lightning": 0.0, "fog": 0.20, "foam": 0.5, "ship": "none", "shake": 0.12},
	# 2 薄暮粉霞（Pink）：粉紫晚霞、海面泛粉
	{"top": Color(0.22, 0.16, 0.34), "mid": Color(0.62, 0.38, 0.52), "bot": Color(0.95, 0.62, 0.60), "sea_top": Color(0.64, 0.44, 0.56), "sea_bot": Color(0.20, 0.15, 0.30), "light": 0.82, "calm": 0.0, "wave": 0.22, "speed": 0.32, "moon": 0.65, "stars": 0.35, "cloud": 0.65, "rain": 0.0, "lightning": 0.0, "fog": 0.25, "foam": 0.45, "ship": "none", "shake": 0.15},
	# 3 暗褐涌流（Brown）：褐暗浑浊的深海、层层涌浪、低频厚重
	{"top": Color(0.05, 0.045, 0.05), "mid": Color(0.17, 0.135, 0.11), "bot": Color(0.36, 0.28, 0.19), "sea_top": Color(0.30, 0.24, 0.15), "sea_bot": Color(0.08, 0.065, 0.05), "light": 0.56, "calm": 0.0, "wave": 0.45, "speed": 0.45, "moon": 0.30, "stars": 0.15, "cloud": 0.55, "rain": 0.0, "lightning": 0.0, "fog": 0.40, "foam": 0.35, "ship": "none", "shake": 0.28},
	# 4 平静海浪（Calm Ocean Waves）：平缓涌浪、银亮海面
	{"top": Color(0.05, 0.10, 0.22), "mid": Color(0.12, 0.22, 0.40), "bot": Color(0.34, 0.48, 0.66), "sea_top": Color(0.18, 0.34, 0.52), "sea_bot": Color(0.06, 0.14, 0.28), "light": 0.80, "calm": 0.0, "wave": 0.34, "speed": 0.40, "moon": 0.95, "stars": 0.85, "cloud": 0.35, "rain": 0.0, "lightning": 0.0, "fog": 0.18, "foam": 0.75, "ship": "none", "shake": 0.18},
	# 5 停泊（Holds）：近岸抛锚的大小帆船、船灯、锚链
	{"top": Color(0.05, 0.08, 0.16), "mid": Color(0.12, 0.17, 0.30), "bot": Color(0.26, 0.32, 0.46), "sea_top": Color(0.14, 0.24, 0.38), "sea_bot": Color(0.05, 0.09, 0.16), "light": 0.72, "calm": 0.0, "wave": 0.20, "speed": 0.28, "moon": 0.85, "stars": 0.72, "cloud": 0.40, "rain": 0.0, "lightning": 0.0, "fog": 0.25, "foam": 0.40, "ship": "anchored", "shake": 0.12},
	# 6 水手哀歌（Sailors Lament）：幽灵大帆船 The Pilgrim、幽绿船灯、声波与鬼火
	{"top": Color(0.035, 0.055, 0.11), "mid": Color(0.09, 0.13, 0.21), "bot": Color(0.18, 0.25, 0.34), "sea_top": Color(0.12, 0.18, 0.26), "sea_bot": Color(0.04, 0.07, 0.12), "light": 0.60, "calm": 0.0, "wave": 0.28, "speed": 0.30, "moon": 0.80, "stars": 0.72, "cloud": 0.55, "rain": 0.0, "lightning": 0.0, "fog": 0.75, "foam": 0.45, "ship": "ghost", "shake": 0.16},
	# 7 海上风暴（Storm At Sea）：乌云、狂风巨浪、斜雨、闪电、倾斜的船
	{"top": Color(0.025, 0.035, 0.05), "mid": Color(0.07, 0.09, 0.12), "bot": Color(0.14, 0.17, 0.21), "sea_top": Color(0.10, 0.14, 0.17), "sea_bot": Color(0.03, 0.045, 0.06), "light": 0.52, "calm": 0.0, "wave": 1.0, "speed": 1.0, "moon": 0.0, "stars": 0.0, "cloud": 1.0, "rain": 1.0, "lightning": 1.0, "fog": 0.55, "foam": 1.0, "ship": "storm", "shake": 0.9},
	# 8 死寂（Zeroed 全零）：风浪骤停、雨停在半空、浓雾、一切定格
	{"top": Color(0.015, 0.022, 0.035), "mid": Color(0.04, 0.055, 0.075), "bot": Color(0.085, 0.10, 0.13), "sea_top": Color(0.08, 0.10, 0.13), "sea_bot": Color(0.03, 0.04, 0.055), "light": 0.42, "calm": 1.0, "wave": 0.0, "speed": 0.0, "moon": 0.32, "stars": 0.20, "cloud": 0.22, "rain": 0.0, "lightning": 0.0, "fog": 0.85, "foam": 0.10, "ship": "none", "shake": 0.0},
]

var seg := 0
var cam_x := 640.0
var player_x := 210.0
var t := 0.0
var mt := 0.0
var shake_x := 0.0
var shake_y := 0.0

var _stars: Array = []
var _clouds: Array = []
var _pebbles: Array = []
var _rocks: Array = []
var _rain: Array = []
var _wisps: Array = []
var _ships: Array = []
var _bolt: Array = []
var _foam_dots: Array = []

func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261221

	for i in 110:
		_stars.append({"x": rng.randf_range(0.0, 1400.0), "y": rng.randf_range(6.0, 330.0),
			"r": rng.randf_range(0.7, 1.8), "ph": rng.randf() * TAU})
	for i in 11:
		_clouds.append({"x": rng.randf_range(0.0, 1800.0), "y": rng.randf_range(26.0, 300.0),
			"rx": rng.randf_range(110.0, 300.0), "ry": rng.randf_range(20.0, 56.0),
			"sp": rng.randf_range(0.5, 1.5), "a": rng.randf_range(0.28, 0.70)})
	# 岸滩碎石
	for i in 190:
		_pebbles.append({"x": rng.randf_range(LEFT, WORLD_W), "y": rng.randf_range(GROUND_Y + 10.0, 716.0),
			"r": rng.randf_range(1.2, 4.4), "col": rng.randf_range(0.16, 0.38)})
	# 岸边礁石
	var rx := LEFT + 60.0
	while rx < WORLD_W + 100.0:
		_rocks.append({"x": rx + rng.randf_range(-40.0, 40.0), "w": rng.randf_range(16.0, 46.0),
			"h": rng.randf_range(9.0, 26.0), "ph": rng.randf() * TAU})
		rx += rng.randf_range(150.0, 330.0)
	# 雨线（相对相机）
	for i in 170:
		_rain.append({"x": rng.randf_range(-720.0, 720.0), "y": rng.randf_range(-40.0, 720.0),
			"sp": rng.randf_range(660.0, 960.0), "len": rng.randf_range(16.0, 32.0), "a": rng.randf_range(0.10, 0.30)})
	# 鬼火（幽灵船周围）
	for i in 20:
		_wisps.append({"x": rng.randf_range(-130.0, 130.0), "y": rng.randf_range(-150.0, -6.0),
			"r": rng.randf_range(1.6, 3.2), "ph": rng.randf() * TAU, "sp": rng.randf_range(0.4, 0.9)})
	# 浪尖泡沫点（相对相机）
	for i in 46:
		_foam_dots.append({"x": rng.randf_range(0.0, 1440.0), "y": rng.randf_range(398.0, 548.0),
			"r": rng.randf_range(1.4, 3.4), "ph": rng.randf() * TAU})
	# 停泊的帆船（段 5）：一远一近，都在海面里
	_ships.append({"x": BAY_HOLDS - 190.0, "y": 438.0, "s": 0.72, "ph": 0.4})
	_ships.append({"x": BAY_HOLDS + 150.0, "y": 492.0, "s": 1.18, "ph": 1.9})
	_ships.append({"x": BAY_HOLDS + 330.0, "y": 446.0, "s": 0.62, "ph": 3.1})
	# 闪电折线（相对坐标，从云里劈到海平线）
	var bx := -120.0
	var by := 40.0
	_bolt.append(Vector2(bx, by))
	while by < HORIZON - 6.0:
		bx += rng.randf_range(-46.0, 46.0)
		by += rng.randf_range(16.0, 40.0)
		_bolt.append(Vector2(bx, by))

func _env() -> Dictionary:
	return ENV[clampi(seg, 0, ENV.size() - 1)]

func _col(c: Color, k: float, a: float = 1.0) -> Color:
	return Color(c.r * k, c.g * k, c.b * k, a)

func _process(dt: float) -> void:
	t += dt
	var e := _env()
	var calm := float(e["calm"])
	mt += dt * (1.0 - calm * 0.98)
	var amp := float(e["shake"]) * (1.0 - calm)
	shake_x = sin(t * 23.0) * amp * 1.8 + sin(t * 37.0) * amp * 0.9
	shake_y = cos(t * 17.0) * amp * 2.2 + sin(t * 29.0) * amp * 1.0
	queue_redraw()

# ---------------- 绘制入口 ----------------

func _draw() -> void:
	var e := _env()
	_sky(e)
	_sea(e)
	_ships_draw(e)
	_shore(e)
	_rain_draw(e)
	_fog(e)
	_lightning(e)

# ---------------- 天空 ----------------

func _sky(e: Dictionary) -> void:
	var x0 := cam_x - 720.0
	var w := 1440.0
	var bands := 20
	for i in bands:
		var f := float(i) / float(bands - 1)
		var col: Color
		if f < 0.55:
			col = (e["top"] as Color).lerp(e["mid"] as Color, f / 0.55)
		else:
			col = (e["mid"] as Color).lerp(e["bot"] as Color, (f - 0.55) / 0.45)
		draw_rect(Rect2(x0, f * (HORIZON + 4.0) - 2.0, w, (HORIZON + 4.0) / float(bands) + 3.0), col)

	var stars := float(e["stars"])
	if stars > 0.05:
		for s in _stars:
			var sx := cam_x + fposmod(float(s["x"]) - cam_x * 0.2, 1400.0) - 700.0
			var tw := 0.5 + 0.5 * sin(mt * 2.0 + float(s["ph"]))
			draw_circle(Vector2(sx, float(s["y"])), float(s["r"]), Color(0.86, 0.90, 1.0, stars * (0.30 + 0.55 * tw)))

	# 月亮（固定在画面右上方）
	var moon := float(e["moon"])
	if moon > 0.02:
		var mp := Vector2(cam_x + 250.0, 138.0)
		for k in 6:
			draw_circle(mp, 150.0 - float(k) * 22.0, Color(0.72, 0.80, 0.92, 0.030 * moon * (1.0 - float(k) / 7.0)))
		draw_circle(mp, 27.0, Color(0.93, 0.93, 0.86, 0.55 + 0.4 * moon))
		draw_circle(mp + Vector2(-8, -6), 5.0, Color(0.80, 0.82, 0.78, 0.30 * moon))
		draw_circle(mp + Vector2(9, 7), 7.0, Color(0.80, 0.82, 0.78, 0.24 * moon))
		draw_circle(mp + Vector2(-4, 12), 3.4, Color(0.80, 0.82, 0.78, 0.22 * moon))

	# 云
	var cloud := float(e["cloud"])
	var speed := float(e["speed"]) * (1.0 - float(e["calm"]) * 0.98)
	if cloud > 0.03:
		var base: Color = (e["mid"] as Color).lerp(e["bot"] as Color, 0.45)
		for c in _clouds:
			var cx := cam_x + fposmod(float(c["x"]) - mt * speed * 46.0 * float(c["sp"]), 1800.0) - 900.0
			var a := float(c["a"]) * cloud
			_ellipse(Vector2(cx, float(c["y"])), float(c["rx"]), float(c["ry"]), 0.0, _col(base, 0.80, 0.62 * a), 18)
			_ellipse(Vector2(cx + float(c["rx"]) * 0.25, float(c["y"]) - float(c["ry"]) * 0.35),
				float(c["rx"]) * 0.55, float(c["ry"]) * 0.55, 0.0, _col(base, 1.15, 0.38 * a), 16)
	# 风暴压顶的乌云
	if cloud > 0.7:
		for k in 7:
			var cx2 := cam_x - 660.0 + float(k) * 210.0 + 30.0 * sin(float(k) * 2.1)
			_ellipse(Vector2(cx2, 18.0 + 16.0 * sin(float(k) * 1.3)), 190.0, 54.0, 0.0, Color(0.035, 0.045, 0.06, 0.80 * cloud), 18)

# ---------------- 海 ----------------

func _sea(e: Dictionary) -> void:
	var wave := float(e["wave"])
	var foam := float(e["foam"])
	var moon := float(e["moon"])
	var speed := float(e["speed"]) * (1.0 - float(e["calm"]) * 0.98)
	var sea_top: Color = e["sea_top"]
	var sea_bot: Color = e["sea_bot"]
	var xl := cam_x - 740.0
	var xr := cam_x + 740.0
	var step := 24.0
	var moon_x := cam_x + 250.0

	# 四层浪：远 → 近
	var layers := [
		{"y": HORIZON + 2.0, "a0": 1.6, "a1": 9.0, "fq": 0.017, "spd": 0.55, "mix": 0.00, "ph": 0.0},
		{"y": HORIZON + 28.0, "a0": 2.6, "a1": 15.0, "fq": 0.013, "spd": 0.85, "mix": 0.28, "ph": 1.7},
		{"y": HORIZON + 64.0, "a0": 4.2, "a1": 25.0, "fq": 0.010, "spd": 1.20, "mix": 0.56, "ph": 3.3},
		{"y": HORIZON + 116.0, "a0": 6.0, "a1": 44.0, "fq": 0.007, "spd": 1.65, "mix": 0.88, "ph": 5.1},
	]
	for li in layers.size():
		var L: Dictionary = layers[li]
		var base: float = float(L["y"])
		var amp: float = float(L["a0"]) + float(L["a1"]) * wave
		var fq: float = float(L["fq"])
		var spd: float = float(L["spd"]) * (0.45 + speed * 1.4)
		var ph0: float = float(L["ph"])
		var mix: float = float(L["mix"])
		var crest := PackedVector2Array()
		var x := xl
		while x <= xr + step:
			var dx := x - cam_x
			var y := base + amp * (sin(dx * fq + mt * spd + ph0) * 0.62 + sin(dx * fq * 1.9 - mt * spd * 0.7 + ph0 * 2.0) * 0.38)
			crest.append(Vector2(x, y))
			x += step
		var poly := PackedVector2Array()
		for p in crest:
			poly.append(p)
		poly.append(Vector2(xr + step, 720.0))
		poly.append(Vector2(xl, 720.0))
		var lc := sea_top.lerp(sea_bot, mix)
		draw_colored_polygon(poly, lc)

		# 月光在海面上的碎倒影
		if moon > 0.05:
			for j in 7:
				var dy2 := base + 6.0 + float(j) * (9.0 + float(li) * 3.0)
				var sh := sin(mt * (1.3 + float(li) * 0.3) + float(j) * 1.7 + float(li))
				var half_len := (18.0 + float(j) * 9.0 + float(li) * 4.0) * (0.5 + 0.5 * moon)
				var lx := moon_x + sh * (6.0 + float(li) * 3.0)
				var al := (0.26 + 0.30 * absf(sin(mt * 1.1 + float(j) * 0.9 + float(li) * 1.3))) * moon * (1.0 - float(j) / 8.0) * (1.0 - 0.22 * float(li))
				draw_line(Vector2(lx - half_len, dy2), Vector2(lx + half_len, dy2), Color(0.92, 0.94, 0.88, al), 2.4 + float(li) * 0.5, true)

		# 浪尖白沫线
		var foam_a := foam * (0.18 + 0.55 * float(li) / 3.0) * (0.35 + 0.65 * wave)
		if foam_a > 0.02:
			draw_polyline(crest, Color(0.86, 0.92, 0.98, foam_a), 1.6 + float(li) * 0.6, true)

		# 近岸两层加一些白色碎浪 / 浪花
		if li >= 2 and foam * wave > 0.12:
			var n_cap := 10 + li * 4
			for k in n_cap:
				var cx := xl + fposmod(float(k) * 143.0 + mt * (60.0 + float(li) * 40.0) * speed, 1480.0)
				var dxc := cx - cam_x
				var cy := base + amp * (sin(dxc * fq + mt * spd + ph0) * 0.62 + sin(dxc * fq * 1.9 - mt * spd * 0.7 + ph0 * 2.0) * 0.38)
				var cw := 12.0 + 16.0 * foam * wave
				draw_line(Vector2(cx - cw, cy + 1.0), Vector2(cx + cw, cy - 1.0), Color(0.92, 0.96, 1.0, 0.55 * foam * wave), 2.6, true)
		# 浪谷之间零散的泡沫点（暴风时更密）
		if li == 3 and foam * wave > 0.2:
			for fd in _foam_dots:
				var fx := cam_x + fposmod(float(fd["x"]) - mt * 90.0 * speed, 1440.0) - 720.0
				var fy := float(fd["y"]) + sin(mt * 2.0 + float(fd["ph"])) * 7.0
				if fy > HORIZON + 40.0 and fy < GROUND_Y - 2.0:
					draw_circle(Vector2(fx, fy), float(fd["r"]), Color(0.90, 0.95, 1.0, 0.36 * foam * wave))

# ---------------- 船 ----------------

func _ships_draw(e: Dictionary) -> void:
	var ship := str(e["ship"])
	var wave := float(e["wave"])
	var light := float(e["light"])
	if ship == "anchored":
		for s in _ships:
			_ship_anchored(s, light, wave)
	elif ship == "ghost":
		_ship_ghost(Vector2(BAY_GHOST + 34.0 * sin(mt * 0.18), 486.0), 1.85, wave)
	elif ship == "storm":
		var bob := sin(mt * 1.05) * (6.0 + 8.0 * wave)
		var tilt := -0.10 + sin(mt * 0.85) * 0.15 * (0.4 + wave)
		_ship_storm(Vector2(BAY_STORM, 498.0 + bob), 1.5, tilt)

## 停泊的帆船：船体、桅杆、卷起的帆、缆绳、船尾灯、锚链、倒影
func _ship_anchored(s: Dictionary, light: float, wave: float) -> void:
	var sx: float = float(s["x"])
	if sx < cam_x - 760.0 or sx > cam_x + 760.0:
		return
	var sc: float = float(s["s"])
	var bob := sin(mt * 0.95 + float(s["ph"])) * (1.6 + 4.0 * wave)
	var tilt := sin(mt * 0.8 + float(s["ph"])) * 0.025 * (0.4 + wave)
	var center := Vector2(sx, float(s["y"]) + bob)
	# 倒影
	for k in 4:
		var ry := center.y + 8.0 + float(k) * 7.0
		var rw := (42.0 - float(k) * 7.0) * sc + sin(mt * 1.8 + float(k)) * 5.0
		draw_line(Vector2(sx - rw, ry), Vector2(sx + rw, ry), Color(0.03, 0.04, 0.06, 0.34), 4.0 * sc, true)
	var ca := cos(tilt)
	var sa := sin(tilt)
	# 船体
	var hull := PackedVector2Array([Vector2(-48, 0), Vector2(48, 0), Vector2(37, -15), Vector2(-36, -15)])
	var hull_w := PackedVector2Array()
	for p in hull:
		hull_w.append(center + Vector2(p.x * ca - p.y * sa, p.x * sa + p.y * ca) * sc)
	draw_colored_polygon(hull_w, _col(Color(0.13, 0.10, 0.085), light))
	# 甲板亮边
	draw_line(center + Vector2(-36, -15) * sc, center + Vector2(37, -15) * sc, _col(Color(0.34, 0.27, 0.20), light), 2.2 * sc, true)
	# 桅杆
	var mast_top := center + Vector2(-4.0 * sc + sa * 94.0 * sc, -15.0 * sc - ca * 94.0 * sc)
	draw_line(center + Vector2(-4, -15) * sc, mast_top, _col(Color(0.10, 0.08, 0.07), light), 3.2 * sc, true)
	# 卷起的帆（横桁）
	var boom_a := center + Vector2(-38.0 * sc, -34.0 * sc)
	var boom_b := center + Vector2(30.0 * sc, -34.0 * sc)
	draw_line(boom_a, boom_b, _col(Color(0.24, 0.20, 0.16), light), 4.6 * sc, true)
	draw_line(boom_a + Vector2(0, 2.6 * sc), boom_b + Vector2(0, 2.6 * sc), _col(Color(0.44, 0.38, 0.30), light), 1.2 * sc, true)
	# 缆绳
	draw_line(mast_top, center + Vector2(44, -14) * sc, Color(0.52, 0.48, 0.40, 0.65), 1.2 * sc, true)
	draw_line(mast_top, center + Vector2(-44, -14) * sc, Color(0.52, 0.48, 0.40, 0.65), 1.2 * sc, true)
	# 锚链：从船头斜垂进水里
	var chain_a := center + Vector2(-44, -12) * sc
	var chain_b := center + Vector2(-62, 16) * sc
	draw_line(chain_a, chain_b, Color(0.30, 0.31, 0.33, 0.9), 2.0 * sc, true)
	for k in 5:
		var cp := chain_a.lerp(chain_b, float(k) / 5.0)
		draw_circle(cp, 1.8 * sc, Color(0.52, 0.54, 0.56, 0.9))
	# 船尾灯（暖黄光晕）
	var lp := center + Vector2(34, -22) * sc
	var flick := 0.82 + 0.18 * sin(mt * 5.0 + float(s["ph"]) * 3.0)
	draw_circle(lp, 16.0 * sc, Color(1.0, 0.74, 0.36, 0.10 * flick))
	draw_circle(lp, 8.0 * sc, Color(1.0, 0.78, 0.40, 0.22 * flick))
	draw_circle(lp, 3.2 * sc, Color(1.0, 0.88, 0.58, 0.95 * flick))

## 幽灵船 The Pilgrim：三桅大帆船、破烂的淡青色帆、船灯、幽光、鬼火、声波弧线
func _ship_ghost(pos: Vector2, sc: float, wave: float) -> void:
	var bob := sin(mt * 0.75) * (3.0 + 5.0 * wave)
	var tilt := sin(mt * 0.55 + 0.6) * 0.035
	var c := pos + Vector2(0, bob)
	# 幽灵幽光
	for k in 7:
		draw_circle(c + Vector2(0, -58.0 * sc), (150.0 - float(k) * 18.0) * sc, Color(0.42, 0.86, 0.78, 0.028))
	# 船体（高艉楼 + 尖船首）
	var ca := cos(tilt)
	var sa := sin(tilt)
	var hull := PackedVector2Array([
		Vector2(-108, -14), Vector2(112, -14), Vector2(132, -34), Vector2(120, 2),
		Vector2(-86, 4), Vector2(-112, -6),
	])
	var hw := PackedVector2Array()
	for p in hull:
		hw.append(c + Vector2(p.x * ca - p.y * sa, p.x * sa + p.y * ca) * sc)
	draw_colored_polygon(hw, Color(0.045, 0.075, 0.085, 0.94))
	# 船舷幽绿描边
	draw_polyline(hw, Color(0.50, 0.88, 0.80, 0.55), 2.4 * sc, true)
	# 船身木纹线
	draw_line(c + Vector2(-84, -5) * sc, c + Vector2(112, -6) * sc, Color(0.24, 0.44, 0.42, 0.5), 2.0 * sc, true)
	# 艉楼窗（三盏幽灯）
	for k in 3:
		var wx := c + Vector2(-94.0 + float(k) * 18.0, -22.0) * sc
		draw_circle(wx, 4.6 * sc, Color(0.62, 1.0, 0.86, 0.28 + 0.12 * sin(mt * 3.0 + float(k) * 1.4)))
		draw_circle(wx, 2.2 * sc, Color(0.86, 1.0, 0.92, 0.9))
	# 三根桅杆与破帆
	var masts := [-58.0, 4.0, 62.0]
	var mh := [-118.0, -150.0, -112.0]
	for mi in 3:
		var mx: float = masts[mi] * sc
		var top := c + Vector2(mx + 3.0 * sc, float(mh[mi]) * sc)
		var bot := c + Vector2(mx, -14.0 * sc)
		draw_line(bot, top, Color(0.10, 0.15, 0.16, 0.96), 4.0 * sc, true)
		# 横桁
		var yards := [0.36, 0.64, 0.86]
		for yi in yards.size():
			var yf: float = float(yards[yi])
			var yp := bot.lerp(top, yf)
			var halfw := (30.0 - float(yi) * 4.0) * sc
			draw_line(yp + Vector2(-halfw, 0), yp + Vector2(halfw, 0), Color(0.14, 0.20, 0.21, 0.95), 2.8 * sc, true)
			# 帆：上沿挂在横桁，下沿是随风起伏的破口
			var sail_h := (22.0 + float(yi) * 4.0) * sc
			var sail := PackedVector2Array()
			var nx := 7
			var sag := sin(mt * 1.4 + float(mi) * 1.7 + float(yi) * 0.9) * 3.0 * sc
			for k in nx + 1:
				var fx := -halfw + 2.0 * halfw * float(k) / float(nx)
				var tear := absf(sin(float(k) * 2.3 + float(mi) * 1.1 + float(yi) * 2.0)) * 9.0 * sc * (0.5 + 0.5 * wave)
				sail.append(Vector2(yp.x + fx * ca + sag * 0.4, yp.y + fx * sa * 0.3 + sail_h * (0.55 + 0.25 * float(k % 2)) - tear * 0.4))
			for k in range(nx, -1, -1):
				var fx2 := -halfw + 2.0 * halfw * float(k) / float(nx)
				sail.append(Vector2(yp.x + fx2, yp.y + 2.0 * sc - absf(sin(float(k) * 1.9 + float(yi))) * 6.0 * sc))
			var sa_alpha := 0.30 + 0.10 * sin(mt * 0.9 + float(mi) * 2.0)
			draw_colored_polygon(sail, Color(0.74, 0.94, 0.88, sa_alpha))
			draw_polyline(sail, Color(0.86, 1.0, 0.94, 0.42), 1.4 * sc, true)
		# 桅顶幽灯
		var lf := 0.6 + 0.4 * sin(mt * 4.4 + float(mi) * 2.1)
		draw_circle(top, 13.0 * sc, Color(0.60, 1.0, 0.86, 0.16 * lf))
		draw_circle(top, 4.2 * sc, Color(0.84, 1.0, 0.92, 0.85 * lf))
	# 船首灯（最亮）
	var bow := c + Vector2(120, -26) * sc
	var bf := 0.75 + 0.25 * sin(mt * 6.0)
	draw_circle(bow, 26.0 * sc, Color(0.60, 1.0, 0.84, 0.12 * bf))
	draw_circle(bow, 11.0 * sc, Color(0.74, 1.0, 0.90, 0.26 * bf))
	draw_circle(bow, 4.2 * sc, Color(0.92, 1.0, 0.95, 0.95))
	# 水线倒影
	for k in 5:
		var ry := c.y + 8.0 + float(k) * 8.0
		var rw := (96.0 - float(k) * 14.0) * sc * 0.72 + sin(mt * 1.6 + float(k)) * 7.0
		draw_line(Vector2(c.x - rw, ry), Vector2(c.x + rw, ry), Color(0.40, 0.80, 0.74, 0.16 - float(k) * 0.02), 4.0 * sc * 0.6, true)
	# 鬼火
	for w in _wisps:
		var ph: float = float(w["ph"])
		var wx2 := q_posx(c.x + float(w["x"]) * sc + sin(mt * float(w["sp"]) + ph) * 16.0)
		var wy2 := c.y + float(w["y"]) * sc + sin(mt * 0.8 + ph) * 12.0
		var wa := 0.35 + 0.5 * absf(sin(mt * 1.3 + ph * 2.0))
		draw_circle(Vector2(wx2, wy2), float(w["r"]) * sc * 0.8, Color(0.70, 1.0, 0.86, wa * 0.8))
	# 哀歌：从船身向外扩散的声波弧线（淡青色）
	for k in 3:
		var ph2 := fposmod(mt * 0.5 + float(k) / 3.0, 1.0)
		var rad := 60.0 + 150.0 * ph2
		var aa := (1.0 - ph2) * 0.34
		draw_arc(c + Vector2(0, -58.0 * sc), rad * sc * 0.75, -PI * 0.86, -PI * 0.14, 20, Color(0.62, 0.94, 0.86, aa), 2.2, true)

func q_posx(v: float) -> float:
	return v

## 风暴里的大船：倾斜、颠簸、破帆
func _ship_storm(pos: Vector2, sc: float, tilt: float) -> void:
	var ca := cos(tilt)
	var sa := sin(tilt)
	var c := pos
	if c.x < cam_x - 760.0 or c.x > cam_x + 760.0:
		return
	var hull := PackedVector2Array([Vector2(-96, 0), Vector2(96, 0), Vector2(74, -28), Vector2(-72, -28)])
	var hw := PackedVector2Array()
	for p in hull:
		hw.append(c + Vector2(p.x * ca - p.y * sa, p.x * sa + p.y * ca) * sc)
	draw_colored_polygon(hw, Color(0.055, 0.065, 0.08, 0.96))
	draw_polyline(hw, Color(0.24, 0.29, 0.34, 0.8), 2.0 * sc, true)
	# 两根桅杆
	for mi in 2:
		var mx := -36.0 if mi == 0 else 30.0
		var mh := -126.0 if mi == 0 else -104.0
		var bot := c + Vector2(mx, -28) * sc
		var top := c + Vector2(mx + 3, mh) * sc
		draw_line(bot, top, Color(0.09, 0.11, 0.13, 0.96), 4.0 * sc, true)
		# 破帆：上沿是横桁，下沿随风翻卷撕裂（按 上左→上右→下右→…→下左 的顺序闭合，避免自相交）
		var yp := bot.lerp(top, 0.55)
		var halfw := 34.0 * sc
		var bottom := PackedVector2Array()
		for k in 8:
			var f := float(k) / 7.0
			var fx := -halfw + 2.0 * halfw * f
			var flap := sin(mt * 4.0 + f * 5.0 + float(mi) * 1.7) * 7.0 * sc
			var tear := absf(sin(float(k) * 2.1 + float(mi))) * 12.0 * sc
			bottom.append(Vector2(yp.x + fx, yp.y + 44.0 * sc + flap - tear * 0.4))
		var sail := PackedVector2Array()
		sail.append(Vector2(yp.x - halfw, yp.y - 2.0 * sc))
		sail.append(Vector2(yp.x + halfw, yp.y - 2.0 * sc))
		for k in range(bottom.size() - 1, -1, -1):
			sail.append(bottom[k])
		draw_colored_polygon(sail, Color(0.16, 0.19, 0.22, 0.88))
		draw_line(yp + Vector2(-halfw, 0), yp + Vector2(halfw, 0), Color(0.20, 0.24, 0.28, 0.95), 3.0 * sc, true)
	# 大风浪拍在船身上溅起的白沫
	for k in 3:
		var sp := sin(mt * 2.2 + float(k) * 2.1)
		draw_circle(c + Vector2((float(k) - 1.0) * 70.0 * sc, 2.0 + sp * 5.0), 12.0 * sc, Color(0.84, 0.90, 0.96, 0.20 + 0.14 * absf(sp)))

# ---------------- 岸滩 ----------------

func _shore(e: Dictionary) -> void:
	var x0 := cam_x - 740.0
	var w := 1480.0
	var light := float(e["light"])
	var wave := float(e["wave"])
	var foam := float(e["foam"])
	var speed := float(e["speed"]) * (1.0 - float(e["calm"]) * 0.98)

	# 沙滩（越往下越暗）
	var bands := 12
	var gh := 720.0 - GROUND_Y
	for i in bands:
		var f := float(i) / float(bands - 1)
		var r := lerpf(0.165, 0.055, f) * light
		var g := lerpf(0.150, 0.055, f) * light
		var b := lerpf(0.135, 0.062, f) * light
		draw_rect(Rect2(x0, GROUND_Y + f * gh, w, gh / float(bands) + 2.0), Color(r, g, b, 1.0))
	# 湿沙反光（海水的颜色淡淡映在岸边）
	var sea_top: Color = e["sea_top"]
	draw_rect(Rect2(x0, GROUND_Y, w, 26.0), Color(sea_top.r, sea_top.g, sea_top.b, 0.22))
	draw_rect(Rect2(x0, GROUND_Y, w, 3.0), Color(0.42 * light, 0.46 * light, 0.48 * light, 0.55))

	# 拍岸的浪边泡沫线（随浪起伏）
	var edge := PackedVector2Array()
	var fx := x0
	while fx <= x0 + w + 24.0:
		var dx := fx - cam_x
		var ey := GROUND_Y - 2.0 + sin(dx * 0.018 + mt * 1.1 * (0.4 + speed)) * (1.6 + 6.0 * wave) + sin(dx * 0.007 - mt * 0.7 * (0.4 + speed)) * (1.0 + 4.0 * wave)
		edge.append(Vector2(fx, ey))
		fx += 26.0
	draw_polyline(edge, Color(0.86, 0.92, 0.98, 0.16 + 0.44 * foam * (0.35 + 0.65 * wave)), 2.6, true)
	# 泡沫碎点沿岸线
	if foam > 0.1:
		for k in 18:
			var bx := x0 + fposmod(float(k) * 83.0 + mt * 26.0 * speed, 1480.0)
			var bdx := bx - cam_x
			var by := GROUND_Y - 3.0 + sin(bdx * 0.018 + mt * 1.1 * (0.4 + speed)) * (1.6 + 6.0 * wave)
			draw_circle(Vector2(bx, by - 2.0), 1.6 + 1.6 * foam, Color(0.90, 0.95, 1.0, 0.35 * foam * (0.4 + 0.6 * wave)))

	# 礁石
	for r in _rocks:
		var rx: float = float(r["x"])
		if rx < cam_x - 720.0 or rx > cam_x + 720.0:
			continue
		var rw: float = float(r["w"])
		var rh: float = float(r["h"])
		var base_y := GROUND_Y + 6.0 + 6.0 * sin(float(r["ph"]))
		var poly := PackedVector2Array([
			Vector2(rx - rw * 0.5, base_y), Vector2(rx - rw * 0.30, base_y - rh * 0.82),
			Vector2(rx - rw * 0.06, base_y - rh), Vector2(rx + rw * 0.26, base_y - rh * 0.72),
			Vector2(rx + rw * 0.5, base_y),
		])
		draw_colored_polygon(poly, Color(0.075 * light, 0.080 * light, 0.090 * light, 1.0))
		draw_line(Vector2(rx - rw * 0.30, base_y - rh * 0.82), Vector2(rx - rw * 0.06, base_y - rh), Color(0.32 * light, 0.35 * light, 0.38 * light, 0.6), 1.6, true)
		draw_line(Vector2(rx - rw * 0.06, base_y - rh), Vector2(rx + rw * 0.26, base_y - rh * 0.72), Color(0.20 * light, 0.22 * light, 0.24 * light, 0.7), 1.4, true)

	# 碎石
	for pb in _pebbles:
		var px: float = float(pb["x"])
		if px < cam_x - 700.0 or px > cam_x + 700.0:
			continue
		var pc: float = float(pb["col"]) * light
		draw_circle(Vector2(px, float(pb["y"])), float(pb["r"]), Color(pc, pc * 1.02, pc * 1.08, 0.9))

# ---------------- 雨 / 雾 / 闪电 ----------------

func _rain_draw(e: Dictionary) -> void:
	var rain := float(e["rain"])
	if rain < 0.04:
		return
	var n := int(float(_rain.size()) * clampf(0.25 + rain * 0.75, 0.0, 1.0))
	var col := Color(0.76, 0.83, 0.92)
	for i in n:
		var d: Dictionary = _rain[i]
		var sp: float = float(d["sp"])
		var ln: float = float(d["len"])
		var ry := fposmod(float(d["y"]) + mt * sp, 800.0) - 40.0
		var rx := cam_x + float(d["x"]) - ry * 0.42
		draw_line(Vector2(rx, ry), Vector2(rx - ln * 0.42, ry + ln),
			Color(col.r, col.g, col.b, float(d["a"]) * rain), 1.4, true)

func _fog(e: Dictionary) -> void:
	var fog := float(e["fog"])
	if fog < 0.03:
		return
	var tint: Color = e["bot"]
	for k in 5:
		var cx := cam_x - 560.0 + float(k) * 280.0 + sin(mt * 0.10 + float(k) * 1.7) * 40.0
		_ellipse(Vector2(cx, HORIZON - 4.0 + 10.0 * sin(float(k) * 2.3)), 380.0, 46.0, 0.0,
			Color(tint.r, tint.g, tint.b, 0.085 * fog), 22)
	_ellipse(Vector2(cam_x, HORIZON + 6.0), 780.0, 30.0, 0.0, Color(tint.r, tint.g, tint.b, 0.06 * fog), 24)

func _flash_strength(e: Dictionary) -> float:
	var th := float(e["lightning"])
	if th <= 0.0:
		return 0.0
	var ph := fposmod(mt + 0.5, 6.0)
	var f := 0.0
	if ph < 0.09:
		f = 1.0 - ph / 0.09
	elif ph > 0.15 and ph < 0.23:
		f = 0.7 * (1.0 - (ph - 0.15) / 0.08)
	return f * th

func _lightning(e: Dictionary) -> void:
	var f := _flash_strength(e)
	if f <= 0.01:
		return
	draw_rect(Rect2(cam_x - 740.0, -20.0, 1480.0, 760.0), Color(0.78, 0.86, 1.0, 0.30 * f))
	_ellipse(Vector2(cam_x - 120.0, 40.0), 300.0, 70.0, 0.0, Color(0.92, 0.95, 1.0, 0.40 * f), 18)
	# 闪电折线（周期性出现在画面偏左，落在海平线）
	for k in range(1, _bolt.size()):
		var a := Vector2(cam_x + _bolt[k - 1].x, _bolt[k - 1].y)
		var b := Vector2(cam_x + _bolt[k].x, _bolt[k].y)
		draw_line(a, b, Color(0.94, 0.97, 1.0, 0.9 * f), 3.4, true)
		draw_line(a + Vector2(0, 1.5), b + Vector2(0, 1.5), Color(0.72, 0.82, 1.0, 0.35 * f), 7.0, true)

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