extends Node2D
## Flying Fortress · 飞行堡垒 的世界（全部代码绘制）
## 玩家在 B-17 的铝制机身通道里从机头走到机尾：机舱内饰、铆钉、隔框、舷窗、地板格栅
## 舷窗外是流动的天空：云层、编队、机翼与旋转的螺旋桨、探照灯、高炮火、沙暴、旧胶片颗粒
## 14 段按叙事重排，每段有自己的环境参数 ENV（见下）
## 段号 seg、相机中心 cam_x、玩家 x（player_x）由 ff_main.gd 每帧写入；震动 shake_x / shake_y 由这里算

const LEFT := -320.0
const GROUND_Y := 560.0
const START_X := 120.0
const SEG_W := 560.0
const SEG_N := 14
const WORLD_W := START_X + SEG_W * SEG_N   # 7960

const WALL_TOP := 104.0
const ROOF_BOT := 100.0
const WIN_Y0 := 300.0
const WIN_Y1 := 400.0
const WIN_W := 112.0
const WIN_GAP := 300.0      # 舷窗中心间距
const WIN_OFF := 150.0

const BAY_COCKPIT := START_X + 5.0 * SEG_W + SEG_W * 0.5   # 3200
const BAY_RADIO := START_X + 9.0 * SEG_W + SEG_W * 0.5     # 5440
const BAY_OPEN := START_X + 7.0 * SEG_W + SEG_W * 0.5      # 4320

# 每段环境参数
# top/mid/bot 窗外天色；light 舱内亮度；calm 静止（静音段）；speed 云/编队流速；
# shake 发动机/乱流震动；props 螺旋桨转速；cloud 云量；formation 编队数量；
# night 夜色（星/探照灯/高炮）；flak 高炮火；search 探照灯；dust 沙暴；
# radio 电台指示灯；red 红色应急灯；film 旧胶片；bay 开放弹舱；cockpit 驾驶舱仪表；orb 窗外光球颜色
const ENV := [
	# 0 机库·熄灯（Meditation Room 全零）：黑、静、一切定格
	{"top": Color(0.03, 0.04, 0.06), "mid": Color(0.05, 0.06, 0.09), "bot": Color(0.07, 0.08, 0.11), "light": 0.34, "calm": 1.0, "speed": 0.0, "shake": 0.0, "props": 0.0, "cloud": 0.15, "formation": 0.0, "night": 0.25, "flak": 0.0, "search": 0.0, "dust": 0.0, "radio": 0.0, "red": 0.0, "film": 0.0, "bay": 0.0, "cockpit": 0.0, "orb": Color(0.30, 0.36, 0.50)},
	# 1 引擎暖机（Hoverfly）：拂晓灰蓝，怠速慢转，轻微抖动
	{"top": Color(0.16, 0.21, 0.32), "mid": Color(0.36, 0.42, 0.52), "bot": Color(0.66, 0.62, 0.56), "light": 0.58, "calm": 0.0, "speed": 0.10, "shake": 0.22, "props": 0.35, "cloud": 0.5, "formation": 0.0, "night": 0.0, "flak": 0.0, "search": 0.0, "dust": 0.0, "radio": 0.35, "red": 0.0, "film": 0.0, "bay": 0.0, "cockpit": 0.0, "orb": Color(0.95, 0.72, 0.50)},
	# 2 起飞（White）：白昼强光、云面发白
	{"top": Color(0.62, 0.74, 0.88), "mid": Color(0.82, 0.88, 0.94), "bot": Color(0.96, 0.97, 0.98), "light": 0.95, "calm": 0.0, "speed": 0.9, "shake": 0.42, "props": 0.75, "cloud": 0.8, "formation": 0.0, "night": 0.0, "flak": 0.0, "search": 0.0, "dust": 0.0, "radio": 0.25, "red": 0.0, "film": 0.0, "bay": 0.0, "cockpit": 0.0, "orb": Color(1.0, 0.98, 0.90)},
	# 3 云海巡航（Pink）：粉霞云海
	{"top": Color(0.52, 0.44, 0.62), "mid": Color(0.92, 0.68, 0.70), "bot": Color(0.99, 0.86, 0.82), "light": 0.88, "calm": 0.0, "speed": 0.5, "shake": 0.24, "props": 0.6, "cloud": 0.95, "formation": 0.0, "night": 0.0, "flak": 0.0, "search": 0.0, "dust": 0.0, "radio": 0.25, "red": 0.0, "film": 0.0, "bay": 0.0, "cockpit": 0.0, "orb": Color(1.0, 0.86, 0.74)},
	# 4 沙暴航线（Brown）：黄褐沙暴、乱流颠簸
	{"top": Color(0.46, 0.34, 0.20), "mid": Color(0.66, 0.50, 0.30), "bot": Color(0.82, 0.66, 0.42), "light": 0.64, "calm": 0.0, "speed": 0.85, "shake": 0.80, "props": 0.7, "cloud": 0.3, "formation": 0.0, "night": 0.0, "flak": 0.0, "search": 0.0, "dust": 1.0, "radio": 0.3, "red": 0.0, "film": 0.0, "bay": 0.0, "cockpit": 0.0, "orb": Color(0.96, 0.78, 0.50)},
	# 5 驾驶舱（Cockpit View）：晴空、仪表盘、耳机通话
	{"top": Color(0.22, 0.44, 0.74), "mid": Color(0.50, 0.70, 0.90), "bot": Color(0.84, 0.90, 0.95), "light": 0.82, "calm": 0.0, "speed": 0.5, "shake": 0.20, "props": 0.6, "cloud": 0.5, "formation": 0.35, "night": 0.0, "flak": 0.0, "search": 0.0, "dust": 0.0, "radio": 0.45, "red": 0.0, "film": 0.0, "bay": 0.0, "cockpit": 1.0, "orb": Color(1.0, 0.96, 0.82)},
	# 6 飞行堡垒（B-17 Flying Fortress）：晴空、大队编队、机翼螺旋桨
	{"top": Color(0.20, 0.42, 0.72), "mid": Color(0.48, 0.68, 0.88), "bot": Color(0.82, 0.88, 0.94), "light": 0.86, "calm": 0.0, "speed": 0.5, "shake": 0.30, "props": 0.72, "cloud": 0.55, "formation": 1.0, "night": 0.0, "flak": 0.0, "search": 0.0, "dust": 0.0, "radio": 0.45, "red": 0.0, "film": 0.0, "bay": 0.0, "cockpit": 0.0, "orb": Color(1.0, 0.96, 0.84)},
	# 7 开放的弹舱（Open Bay）：高空深蓝，地板中间敞开见云海
	{"top": Color(0.10, 0.28, 0.62), "mid": Color(0.32, 0.54, 0.84), "bot": Color(0.70, 0.82, 0.94), "light": 0.84, "calm": 0.0, "speed": 0.62, "shake": 0.48, "props": 0.65, "cloud": 0.7, "formation": 0.55, "night": 0.0, "flak": 0.0, "search": 0.0, "dust": 0.0, "radio": 0.35, "red": 0.0, "film": 0.0, "bay": 1.0, "cockpit": 0.0, "orb": Color(1.0, 0.98, 0.90)},
	# 8 超级堡垒（B-29 Superfortress）：更高更冷的天、另一支编队
	{"top": Color(0.12, 0.24, 0.52), "mid": Color(0.34, 0.52, 0.78), "bot": Color(0.74, 0.82, 0.92), "light": 0.90, "calm": 0.0, "speed": 0.55, "shake": 0.30, "props": 0.78, "cloud": 0.45, "formation": 0.7, "night": 0.0, "flak": 0.0, "search": 0.0, "dust": 0.0, "radio": 0.4, "red": 0.0, "film": 0.0, "bay": 0.0, "cockpit": 0.0, "orb": Color(0.94, 0.98, 1.0)},
	# 9 塔台频道（ATC Comms）：只有无线电——引擎全停，滑翔，电台灯亮、声波扩散
	{"top": Color(0.20, 0.22, 0.30), "mid": Color(0.40, 0.42, 0.50), "bot": Color(0.62, 0.60, 0.60), "light": 0.56, "calm": 0.0, "speed": 0.14, "shake": 0.0, "props": 0.0, "cloud": 0.6, "formation": 0.0, "night": 0.1, "flak": 0.0, "search": 0.0, "dust": 0.0, "radio": 1.0, "red": 0.0, "film": 0.0, "bay": 0.0, "cockpit": 0.0, "orb": Color(0.86, 0.80, 0.72)},
	# 10 夜间轰炸（Night Bombing）：黑夜、探照灯、高炮火、红色应急灯
	{"top": Color(0.04, 0.055, 0.12), "mid": Color(0.09, 0.12, 0.22), "bot": Color(0.20, 0.19, 0.26), "light": 0.44, "calm": 0.0, "speed": 0.6, "shake": 0.50, "props": 0.75, "cloud": 0.4, "formation": 0.85, "night": 1.0, "flak": 1.0, "search": 1.0, "dust": 0.0, "radio": 0.5, "red": 0.55, "film": 0.0, "bay": 0.0, "cockpit": 0.0, "orb": Color(0.12, 0.14, 0.22)},
	# 11 战争档案（WW2 Archives）：旧胶片、棕褐色、颗粒划痕
	{"top": Color(0.36, 0.34, 0.30), "mid": Color(0.56, 0.52, 0.44), "bot": Color(0.74, 0.68, 0.56), "light": 0.72, "calm": 0.0, "speed": 0.5, "shake": 0.34, "props": 0.6, "cloud": 0.6, "formation": 0.75, "night": 0.0, "flak": 0.25, "search": 0.0, "dust": 0.0, "radio": 0.35, "red": 0.0, "film": 1.0, "bay": 0.0, "cockpit": 0.0, "orb": Color(0.90, 0.86, 0.74)},
	# 12 停车·寂静（Zeroed 全零）：全暗、一切停住
	{"top": Color(0.02, 0.03, 0.05), "mid": Color(0.04, 0.05, 0.07), "bot": Color(0.06, 0.07, 0.09), "light": 0.40, "calm": 1.0, "speed": 0.0, "shake": 0.0, "props": 0.0, "cloud": 0.1, "formation": 0.0, "night": 0.35, "flak": 0.0, "search": 0.0, "dust": 0.0, "radio": 0.0, "red": 0.0, "film": 0.0, "bay": 0.0, "cockpit": 0.0, "orb": Color(0.20, 0.24, 0.34)},
	# 13 真实原声（The Real Thing !!! very LOUD）：全开——最响、最抖、火光冲天
	{"top": Color(0.16, 0.10, 0.12), "mid": Color(0.42, 0.22, 0.18), "bot": Color(0.78, 0.44, 0.24), "light": 0.66, "calm": 0.0, "speed": 0.85, "shake": 1.0, "props": 0.95, "cloud": 0.5, "formation": 1.0, "night": 0.65, "flak": 1.0, "search": 1.0, "dust": 0.0, "radio": 0.7, "red": 0.95, "film": 0.0, "bay": 0.0, "cockpit": 0.0, "orb": Color(1.0, 0.62, 0.36)},
]

var seg := 0
var cam_x := 640.0
var player_x := 210.0
var t := 0.0
var mt := 0.0
var shake_x := 0.0
var shake_y := 0.0

var _clouds: Array = []
var _stars: Array = []
var _grain: Array = []
var _scratches: Array = []
var _flaks: Array = []
var _escorts: Array = []
var _dust: Array = []
var _bombs: Array = []
var _wind_streaks: Array = []

func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261220

	# 云（相对相机的横向偏移带，循环平铺）
	for i in 16:
		_clouds.append({"x": rng.randf_range(0.0, 1800.0), "y": rng.randf_range(232.0, 392.0),
			"rx": rng.randf_range(90.0, 230.0), "ry": rng.randf_range(22.0, 46.0),
			"sp": rng.randf_range(0.55, 1.6), "a": rng.randf_range(0.35, 0.8)})
	# 星星
	for i in 90:
		_stars.append({"x": rng.randf_range(0.0, 1400.0), "y": rng.randf_range(120.0, 400.0),
			"r": rng.randf_range(0.7, 1.7), "ph": rng.randf() * TAU})
	# 旧胶片颗粒 / 划痕
	for i in 170:
		_grain.append({"x": rng.randf_range(0.0, 1280.0), "y": rng.randf_range(0.0, 720.0),
			"r": rng.randf_range(0.8, 2.2), "a": rng.randf_range(0.05, 0.22), "ph": rng.randf() * TAU})
	for i in 7:
		_scratches.append({"x": rng.randf_range(0.0, 1280.0), "w": rng.randf_range(0.8, 1.8),
			"sp": rng.randf_range(0.2, 0.9), "ph": rng.randf() * TAU})
	# 高炮烟团（相对相机）
	for i in 12:
		_flaks.append({"x": rng.randf_range(0.0, 1400.0), "y": rng.randf_range(286.0, 396.0),
			"r": rng.randf_range(12.0, 26.0), "ph": rng.randf() * TAU})
	# 编队（窗外远景飞机）
	for i in 5:
		_escorts.append({"x": rng.randf_range(0.0, 1600.0), "y": rng.randf_range(318.0, 390.0),
			"s": rng.randf_range(0.65, 1.1), "sp": rng.randf_range(0.5, 1.1)})
	# 沙暴颗粒
	for i in 60:
		_dust.append({"x": rng.randf_range(0.0, 1400.0), "y": rng.randf_range(250.0, 410.0),
			"len": rng.randf_range(24.0, 70.0), "sp": rng.randf_range(0.7, 1.5), "a": rng.randf_range(0.12, 0.34)})
	# 弹舱里下坠的炸弹
	for i in 2:
		_bombs.append({"ph": float(i) * 0.5, "dx": -28.0 + float(i) * 56.0, "len": rng.randf_range(20.0, 28.0)})
	# 弹舱上升气流
	for i in 18:
		_wind_streaks.append({"x": rng.randf_range(-190.0, 190.0), "y": rng.randf_range(0.0, 200.0),
			"len": rng.randf_range(14.0, 34.0), "sp": rng.randf_range(0.8, 1.6), "a": rng.randf_range(0.15, 0.4)})

func _env() -> Dictionary:
	return ENV[clampi(seg, 0, ENV.size() - 1)]

func _process(dt: float) -> void:
	t += dt
	var e := _env()
	var calm := float(e["calm"])
	mt += dt * (1.0 - calm * 0.98)
	var amp := float(e["shake"]) * (1.0 - calm)
	shake_x = sin(t * 37.0) * amp * 1.8 + sin(t * 53.0) * amp * 0.9
	shake_y = cos(t * 41.0) * amp * 1.5 + sin(t * 29.0) * amp * 0.8
	queue_redraw()

# ---------------- 绘制入口 ----------------

func _draw() -> void:
	var e := _env()
	_exterior(e)
	if float(e["bay"]) > 0.5:
		_bay_sky(e)
	_interior(e)
	_bay_front(e)
	_film(e)
	_lamps(e)
	_red(e)

# ---------------- 窗外 ----------------

func _exterior(e: Dictionary) -> void:
	var x0 := cam_x - 720.0
	var w := 1440.0
	# 天空渐变
	var bands := 24
	for i in bands:
		var f := float(i) / float(bands - 1)
		var col: Color
		if f < 0.5:
			col = (e["top"] as Color).lerp(e["mid"] as Color, f / 0.5)
		else:
			col = (e["mid"] as Color).lerp(e["bot"] as Color, (f - 0.5) / 0.5)
		draw_rect(Rect2(x0, f * 720.0 - 2.0, w, 720.0 / float(bands) + 3.0), col)

	var night := float(e["night"])
	var speed := float(e["speed"]) * (1.0 - float(e["calm"]) * 0.98)

	# 星星
	if night > 0.2:
		for s in _stars:
			var sx := cam_x + fposmod(float(s["x"]) - cam_x * 0.25, 1400.0) - 700.0
			var tw := 0.5 + 0.5 * sin(mt * 2.0 + float(s["ph"]))
			draw_circle(Vector2(sx, float(s["y"])), float(s["r"]),
				Color(0.86, 0.90, 1.0, night * (0.35 + 0.5 * tw)))

	# 太阳 / 月亮光晕
	var orb: Color = e["orb"]
	var ox := cam_x + 180.0
	var oy := 356.0
	for k in 5:
		draw_circle(Vector2(ox, oy), 120.0 - float(k) * 22.0, Color(orb.r, orb.g, orb.b, 0.05 + 0.03 * float(k)))
	draw_circle(Vector2(ox, oy), 15.0, Color(orb.r, orb.g, orb.b, 0.75))

	# 云层
	var cloud := float(e["cloud"])
	if cloud > 0.03:
		var ccol: Color = (e["mid"] as Color).lerp(Color(1, 1, 1), 0.35)
		for c in _clouds:
			var cx := cam_x + fposmod(float(c["x"]) - mt * speed * 70.0 * float(c["sp"]), 1800.0) - 900.0
			var a := float(c["a"]) * cloud
			_ellipse(Vector2(cx, float(c["y"])), float(c["rx"]), float(c["ry"]), 0.0,
				Color(ccol.r, ccol.g, ccol.b, a * 0.55), 18)
			_ellipse(Vector2(cx + float(c["rx"]) * 0.3, float(c["y"]) - float(c["ry"]) * 0.3),
				float(c["rx"]) * 0.55, float(c["ry"]) * 0.6, 0.0, Color(1, 1, 1, a * 0.35), 16)

	# 机翼与四台发动机（螺旋桨旋转的模糊盘）；亮度随窗外天色走
	var ext_k := clampf(0.32 + (e["mid"] as Color).get_luminance() * 1.5, 0.30, 1.0)
	var props := float(e["props"])
	if props > 0.03:
		var wing_y := 386.0
		draw_rect(Rect2(x0, wing_y, w, 16.0), Color(0.64 * ext_k, 0.68 * ext_k, 0.70 * ext_k, 0.95))
		draw_rect(Rect2(x0, wing_y, w, 3.0), Color(0.82 * ext_k, 0.86 * ext_k, 0.88 * ext_k, 0.6))
		# 发动机短舱沿世界 x 每 1400 一台（视差 1）
		var k0 := int(floor((cam_x - 760.0) / 1400.0))
		var nx := float(k0) * 1400.0 + 420.0
		while nx < cam_x + 760.0:
			_draw_engine(nx, wing_y + 10.0, props, ext_k)
			nx += 1400.0

	# 编队
	var form := float(e["formation"])
	if form > 0.05:
		var count := int(ceil(5.0 * form))
		for i in count:
			var pl: Dictionary = _escorts[i]
			var px := cam_x + fposmod(float(pl["x"]) - mt * speed * 42.0 * float(pl["sp"]), 1600.0) - 800.0
			_draw_plane(Vector2(px, float(pl["y"])), float(pl["s"]) * 0.9, Color(0.24 * ext_k, 0.26 * ext_k, 0.30 * ext_k, 0.78))

	# 探照灯：光束起点对齐最近的舷窗，保证从窗口里能看见光柱扫过
	var search := float(e["search"])
	if search > 0.05:
		var wbase: float = WIN_OFF + WIN_GAP * float(round((cam_x - 320.0) / WIN_GAP))
		for k in 3:
			var bx: float = wbase + float(k) * WIN_GAP
			var ang := -PI * 0.5 + sin(mt * 0.5 + float(k) * 1.7) * 0.5
			var dirv := Vector2(cos(ang), sin(ang))
			var perp := Vector2(-dirv.y, dirv.x)
			var base := Vector2(bx, 404.0)
			var top := base + dirv * 260.0
			var poly := PackedVector2Array([base - perp * 5.0, base + perp * 5.0, top + perp * 40.0, top - perp * 40.0])
			draw_colored_polygon(poly, Color(0.88, 0.94, 1.0, 0.26 * search))
			draw_line(base, top, Color(0.96, 0.98, 1.0, 0.22 * search), 2.4)

	# 高炮火
	var flak := float(e["flak"])
	if flak > 0.05:
		for fl in _flaks:
			var fx := cam_x + fposmod(float(fl["x"]) - mt * speed * 26.0, 1400.0) - 700.0
			var fy := float(fl["y"])
			var pulse := 0.5 + 0.5 * sin(mt * 3.0 + float(fl["ph"]))
			_ellipse(Vector2(fx, fy), float(fl["r"]), float(fl["r"]) * 0.85, 0.0,
				Color(0.10, 0.10, 0.12, (0.4 + 0.4 * pulse) * flak), 12)
			draw_circle(Vector2(fx, fy), float(fl["r"]) * 0.42, Color(1.0, 0.62, 0.26, (0.45 + 0.5 * pulse) * flak))
			draw_circle(Vector2(fx, fy), float(fl["r"]) * 0.2, Color(1.0, 0.92, 0.72, (0.5 + 0.5 * pulse) * flak))

	# 沙暴
	var dust := float(e["dust"])
	if dust > 0.03:
		draw_rect(Rect2(x0, 280.0, w, 140.0), Color(0.62, 0.46, 0.26, 0.26 * dust))
		for d in _dust:
			var dx := cam_x + fposmod(float(d["x"]) - mt * speed * 260.0 * float(d["sp"]), 1400.0) - 700.0
			var dy := float(d["y"]) + sin(mt * 3.0 + float(d["x"])) * 8.0
			draw_line(Vector2(dx, dy), Vector2(dx - float(d["len"]), dy + 3.0),
				Color(0.94, 0.82, 0.60, float(d["a"]) * dust), 1.6, true)

func _draw_engine(cx: float, cy: float, props: float, k: float = 1.0) -> void:
	# 短舱
	_ellipse(Vector2(cx, cy), 30.0, 16.0, 0.0, Color(0.30 * k, 0.32 * k, 0.34 * k, 0.95), 14)
	_ellipse(Vector2(cx, cy - 2.0), 26.0, 10.0, 0.0, Color(0.44 * k, 0.47 * k, 0.50 * k, 0.9), 12)
	# 螺旋桨模糊盘
	var ang0 := mt * (10.0 + props * 42.0)
	draw_arc(Vector2(cx - 34.0, cy), 27.0, 0.0, TAU, 22, Color(0.80 * k, 0.84 * k, 0.88 * k, 0.10 + 0.20 * props), 1.5, true)
	for j in 3:
		var a := ang0 + float(j) * TAU / 3.0
		var p1 := Vector2(cx - 34.0, cy) + Vector2(cos(a), sin(a) * 0.55) * 27.0
		draw_line(Vector2(cx - 34.0, cy), p1, Color(0.16 * k, 0.17 * k, 0.19 * k, 0.85), 2.4, true)
	draw_circle(Vector2(cx - 34.0, cy), 3.5, Color(0.86 * k, 0.88 * k, 0.92 * k, 0.9))

## 编队里的飞机剪影（四发重型轰炸机），中心为机身中点
func _draw_plane(pos: Vector2, s: float, col: Color) -> void:
	var pts := PackedVector2Array([
		pos + Vector2(-34, 0) * s, pos + Vector2(-10, -3.5) * s, pos + Vector2(6, -4) * s,
		pos + Vector2(15, -15) * s, pos + Vector2(19, -15) * s, pos + Vector2(15, -3.5) * s,
		pos + Vector2(30, -2.5) * s, pos + Vector2(30, 2.5) * s, pos + Vector2(15, 3.5) * s,
		pos + Vector2(19, 15) * s, pos + Vector2(15, 15) * s, pos + Vector2(6, 4) * s,
		pos + Vector2(-10, 3.5) * s,
	])
	draw_colored_polygon(pts, col)
	# 机身上一点点高光
	draw_line(pos + Vector2(-26, -1.0) * s, pos + Vector2(24, -1.0) * s, Color(col.r + 0.16, col.g + 0.16, col.b + 0.16, 0.5), 1.4 * s, true)

# ---------------- 舱内 ----------------

func _interior(e: Dictionary) -> void:
	var light := float(e["light"])
	var x0 := cam_x - 720.0
	var w := 1440.0
	var wall := Color(0.32 * light, 0.355 * light, 0.33 * light, 1.0)
	var wall_hi := Color(0.40 * light, 0.435 * light, 0.40 * light, 1.0)
	var wall_dk := Color(0.19 * light, 0.215 * light, 0.20 * light, 1.0)
	var rib_col := Color(0.135 * light, 0.155 * light, 0.145 * light, 1.0)
	var rivet_col := Color(0.50, 0.54, 0.50, 0.55 * minf(1.0, light + 0.15))
	var frame_col := Color(0.10 * light, 0.115 * light, 0.11 * light, 1.0)
	var frame_hi := Color(0.56 * light, 0.60 * light, 0.58 * light, 1.0)

	# 顶部（机舱顶棚）
	draw_rect(Rect2(x0, -12.0, w, ROOF_BOT + 12.0), Color(0.085 * light, 0.10 * light, 0.095 * light, 1.0))
	# 顶棚管线
	for k in 3:
		var py := 46.0 + float(k) * 17.0
		draw_line(Vector2(x0, py), Vector2(x0 + w, py), Color(0.20 * light, 0.23 * light, 0.22 * light, 1.0), 3.0, true)
		draw_line(Vector2(x0, py - 1.0), Vector2(x0 + w, py - 1.0), Color(0.34 * light, 0.37 * light, 0.34 * light, 0.6), 1.0, true)

	# 墙体上带（窗上）
	draw_rect(Rect2(x0, WALL_TOP, w, WIN_Y0 - WALL_TOP), wall)
	# 墙体下带（窗下 → 地板）
	draw_rect(Rect2(x0, WIN_Y1, w, GROUND_Y - WIN_Y1), wall)
	# 上带亮边与接缝
	draw_rect(Rect2(x0, WALL_TOP, w, 4.0), wall_hi)
	draw_line(Vector2(x0, 190.0), Vector2(x0 + w, 190.0), wall_dk, 1.6)
	draw_line(Vector2(x0, 466.0), Vector2(x0 + w, 466.0), wall_dk, 1.6)
	# 下带一条管线
	draw_line(Vector2(x0, 486.0), Vector2(x0 + w, 486.0), wall_dk, 3.0, true)

	# 铆钉（水平接缝，世界坐标步进 26）
	var kx0 := int(floor((x0 - 150.0) / 26.0))
	var kx1 := int(ceil((x0 + w - 150.0) / 26.0))
	for k in range(kx0, kx1 + 1):
		var rvx := 150.0 + float(k) * 26.0
		draw_circle(Vector2(rvx, 186.0), 1.6, rivet_col)
		draw_circle(Vector2(rvx, 194.0), 1.6, rivet_col)
		draw_circle(Vector2(rvx, 462.0), 1.6, rivet_col)
		draw_circle(Vector2(rvx, 470.0), 1.6, rivet_col)

	# 舷窗与窗间立柱
	var win_k0 := int(floor((x0 - WIN_W - WIN_OFF) / WIN_GAP))
	var win_k1 := int(ceil((x0 + w + WIN_OFF) / WIN_GAP))
	var centers: Array = []
	for k in range(win_k0, win_k1 + 1):
		centers.append(WIN_OFF + float(k) * WIN_GAP)
	# 立柱：两块窗之间
	for i in range(0, centers.size() - 1):
		var a: float = centers[i] + WIN_W * 0.5
		var b: float = centers[i + 1] - WIN_W * 0.5
		if b > a:
			draw_rect(Rect2(a, WALL_TOP, b - a, GROUND_Y - WALL_TOP), wall)
	# 竖直接缝（立柱中间）
	for i in range(0, centers.size() - 1):
		var mx: float = (float(centers[i]) + float(centers[i + 1])) * 0.5
		draw_line(Vector2(mx, WALL_TOP), Vector2(mx, WIN_Y0), wall_dk, 1.6)
		draw_line(Vector2(mx, WIN_Y1), Vector2(mx, GROUND_Y), wall_dk, 1.6)
	# 窗框
	for c in centers:
		var cx: float = float(c)
		var r := Rect2(cx - WIN_W * 0.5 - 6.0, WIN_Y0 - 6.0, WIN_W + 12.0, WIN_Y1 - WIN_Y0 + 12.0)
		draw_rect(r, frame_col, false, 7.0)
		draw_rect(Rect2(cx - WIN_W * 0.5 - 2.0, WIN_Y0 - 2.0, WIN_W + 4.0, 3.0), frame_hi)
		# 窗角铆钉
		for sx in [-1.0, 1.0]:
			for sy in [-1.0, 1.0]:
				draw_circle(Vector2(cx + sx * (WIN_W * 0.5 + 2.0), (WIN_Y0 + WIN_Y1) * 0.5 + sy * ((WIN_Y1 - WIN_Y0) * 0.5 + 2.0) - sy * 2.0), 2.0, rivet_col)

	# 隔框（曲线肋条，每 140px 一道）
	var rx0 := int(floor((x0 - 140.0) / 140.0))
	var rx1 := int(ceil((x0 + w) / 140.0))
	for k in range(rx0, rx1 + 1):
		var rx := float(k) * 140.0 + 40.0
		# 上段
		draw_polyline(PackedVector2Array([Vector2(rx - 5.0, WALL_TOP), Vector2(rx, 190.0), Vector2(rx + 5.0, WIN_Y0)]), rib_col, 5.0, true)
		# 下段
		draw_polyline(PackedVector2Array([Vector2(rx + 5.0, WIN_Y1), Vector2(rx, 470.0), Vector2(rx - 5.0, GROUND_Y)]), rib_col, 5.0, true)
		draw_line(Vector2(rx - 5.0, WALL_TOP), Vector2(rx, 190.0), Color(0.32 * light, 0.35 * light, 0.33 * light, 0.35), 1.3, true)
		# 肋条上的铆钉
		for j in 7:
			draw_circle(Vector2(rx - 5.0 + float(j) * 10.0 / 6.0, WALL_TOP + 8.0 + float(j) * 24.0), 1.4, rivet_col)
		for j in 4:
			draw_circle(Vector2(rx - 5.0 + float(j) * 10.0 / 3.0, GROUND_Y - 8.0 - float(j) * 34.0), 1.4, rivet_col)

	# 地板
	_floor(e, wall, wall_dk, wall_hi)

	# 专属布景
	_cockpit_draw(e, light)
	_radio_draw(e, light)

func _floor(e: Dictionary, wall: Color, wall_dk: Color, wall_hi: Color) -> void:
	var light := float(e["light"])
	var x0 := cam_x - 720.0
	var w := 1440.0
	var bay := float(e["bay"]) > 0.5
	var g0 := BAY_OPEN - 190.0
	var g1 := BAY_OPEN + 190.0
	# 地板底色
	var fl := Color(0.165 * light, 0.185 * light, 0.175 * light, 1.0)
	var fl2 := Color(0.10 * light, 0.115 * light, 0.11 * light, 1.0)
	if bay:
		draw_rect(Rect2(x0, GROUND_Y, (g0 - x0), 720.0 - GROUND_Y), fl)
		draw_rect(Rect2(g1, GROUND_Y, (x0 + w - g1), 720.0 - GROUND_Y), fl)
	else:
		draw_rect(Rect2(x0, GROUND_Y, w, 720.0 - GROUND_Y), fl)
	# 地板上沿亮边
	draw_rect(Rect2(x0, GROUND_Y, w, 4.0), wall_hi)
	# 格栅横线与纵向肋
	for k in 4:
		var ly := GROUND_Y + 26.0 + float(k) * 34.0
		draw_line(Vector2(x0, ly), Vector2(x0 + w, ly), fl2, 2.0)
	var gx0 := int(floor(x0 / 92.0))
	var gx1 := int(ceil((x0 + w) / 92.0))
	for k in range(gx0, gx1 + 1):
		var gx := float(k) * 92.0 + 20.0
		if bay and gx > g0 and gx < g1:
			continue
		draw_line(Vector2(gx, GROUND_Y + 4.0), Vector2(gx, 720.0), fl2, 3.0)
		draw_line(Vector2(gx + 5.0, GROUND_Y + 4.0), Vector2(gx + 5.0, 720.0), Color(0.30 * light, 0.33 * light, 0.31 * light, 0.4), 1.0)
	# 弹舱开口边缘
	if bay:
		draw_rect(Rect2(g0 - 8.0, GROUND_Y - 2.0, 8.0, 160.0), Color(0.30 * light, 0.34 * light, 0.32 * light, 1.0))
		draw_rect(Rect2(g1, GROUND_Y - 2.0, 8.0, 160.0), Color(0.30 * light, 0.34 * light, 0.32 * light, 1.0))
		draw_line(Vector2(g0, GROUND_Y), Vector2(g0, 720.0), Color(0.86, 0.62, 0.22, 0.85), 2.4)
		draw_line(Vector2(g1, GROUND_Y), Vector2(g1, 720.0), Color(0.86, 0.62, 0.22, 0.85), 2.4)
		# 弹舱炸弹架（挂架）
		for k in 4:
			var bx := g0 + 36.0 + float(k) * 106.0
			draw_rect(Rect2(bx - 5.0, GROUND_Y - 16.0, 10.0, 16.0), Color(0.14 * light, 0.16 * light, 0.15 * light, 1.0))
			draw_line(Vector2(bx, GROUND_Y + 2.0), Vector2(bx, GROUND_Y + 26.0), Color(0.20 * light, 0.22 * light, 0.21 * light, 1.0), 3.0)
		# 弹舱上方横跨的窄格栅走道（玩家踩在上面）
		for k in 12:
			var wx := g0 + float(k) * 34.0
			draw_line(Vector2(wx, GROUND_Y - 1.0), Vector2(wx, GROUND_Y + 14.0), Color(0.22 * light, 0.25 * light, 0.24 * light, 0.9), 2.0)
		draw_line(Vector2(g0, GROUND_Y + 14.0), Vector2(g1, GROUND_Y + 14.0), Color(0.20 * light, 0.23 * light, 0.22 * light, 0.9), 2.4)

## 开放弹舱：地板缺口下面露出的云海、下坠的炸弹、上升气流
func _bay_sky(e: Dictionary) -> void:
	var g0 := BAY_OPEN - 190.0
	var g1 := BAY_OPEN + 190.0
	var speed := float(e["speed"]) * (1.0 - float(e["calm"]) * 0.98)
	# 缺口里覆盖上天空渐变（和窗外同一套色）
	for i in 10:
		var f := float(i) / 9.0
		var col: Color = (e["mid"] as Color).lerp(e["bot"] as Color, f)
		draw_rect(Rect2(g0, GROUND_Y + f * 160.0, g1 - g0, 18.0), col)
	# 下方掠过的云
	for k in 5:
		var cx := g0 + fposmod(float(k) * 90.0 - mt * speed * 80.0, 380.0)
		_ellipse(Vector2(cx, GROUND_Y + 60.0 + float(k % 3) * 34.0), 70.0, 16.0, 0.0, Color(1, 1, 1, 0.42), 14)
	# 下坠的炸弹
	if float(e["calm"]) < 0.5:
		for b in _bombs:
			var ph := fposmod(mt * 0.28 + float(b["ph"]), 1.0)
			var by := GROUND_Y + 16.0 + ph * 170.0
			var bx := BAY_OPEN + float(b["dx"])
			var len := float(b["len"])
			_ellipse(Vector2(bx, by), 4.2, len * 0.5, 0.0, Color(0.16, 0.17, 0.19, 0.95), 10)
			draw_line(Vector2(bx - 3.6, by - len * 0.35), Vector2(bx - 7.0, by - len * 0.6), Color(0.16, 0.17, 0.19, 0.9), 2.0)
			draw_line(Vector2(bx + 3.6, by - len * 0.35), Vector2(bx + 7.0, by - len * 0.6), Color(0.16, 0.17, 0.19, 0.9), 2.0)
	# 上升气流线
	for ws in _wind_streaks:
		var ph2 := fposmod(float(ws["y"]) - mt * speed * 120.0 * float(ws["sp"]), 180.0) / 180.0
		var wx := BAY_OPEN + float(ws["x"])
		var wy := 720.0 - ph2 * 160.0
		draw_line(Vector2(wx, wy), Vector2(wx, wy - float(ws["len"])), Color(0.94, 0.97, 1.0, float(ws["a"]) * 0.8), 1.4, true)

func _bay_front(_e: Dictionary) -> void:
	pass

## 驾驶舱仪表盘（段 5）
func _cockpit_draw(e: Dictionary, light: float) -> void:
	if float(e["cockpit"]) < 0.5:
		return
	var cx := BAY_COCKPIT
	# 仪表板（盖在墙面上，窗在它后面）
	draw_rect(Rect2(cx - 252.0, 306.0, 504.0, 172.0), Color(0.075, 0.085, 0.085, 0.97))
	draw_rect(Rect2(cx - 252.0, 306.0, 504.0, 6.0), Color(0.26, 0.29, 0.28))
	# 6 个圆形仪表
	var cols := [Color(0.30, 0.90, 0.55), Color(0.92, 0.78, 0.30), Color(0.36, 0.72, 0.95),
		Color(0.92, 0.78, 0.30), Color(0.30, 0.90, 0.55), Color(0.90, 0.45, 0.32)]
	for i in 6:
		var gx := cx - 190.0 + float(i) * 76.0
		var gy := 352.0
		draw_circle(Vector2(gx, gy), 23.0, Color(0.03, 0.035, 0.04))
		draw_arc(Vector2(gx, gy), 23.0, 0.0, TAU, 20, Color(0.55, 0.58, 0.55), 2.2, true)
		var gc: Color = cols[i]
		var ang := -PI * 0.78 + sin(mt * (0.9 + float(i) * 0.17) + float(i) * 1.3) * 0.9 + float(i) * 0.4
		draw_line(Vector2(gx, gy), Vector2(gx, gy) + Vector2(cos(ang), sin(ang)) * 17.0, gc, 2.2, true)
		draw_circle(Vector2(gx, gy), 3.0, Color(0.7, 0.72, 0.70))
		# 刻度
		for k in 5:
			var ta := -PI * 0.8 + float(k) * PI * 0.4
			draw_line(Vector2(gx, gy) + Vector2(cos(ta), sin(ta)) * 19.0, Vector2(gx, gy) + Vector2(cos(ta), sin(ta)) * 22.0, Color(0.5, 0.52, 0.5), 1.2)
	# 下方小开关
	for k in 8:
		var sx := cx - 170.0 + float(k) * 48.0
		draw_rect(Rect2(sx - 7.0, 424.0, 14.0, 22.0), Color(0.14, 0.16, 0.16))
		draw_rect(Rect2(sx - 4.0, 428.0 + (6.0 if k % 2 == 0 else 0.0), 8.0, 9.0), Color(0.72, 0.68, 0.52) if k % 2 == 0 else Color(0.42, 0.44, 0.42))
	# 驾驶盘
	draw_arc(Vector2(cx, 512.0), 54.0, PI * 1.05, PI * 1.95, 24, Color(0.10, 0.11, 0.11), 8.0, true)
	draw_line(Vector2(cx, 512.0), Vector2(cx, 556.0), Color(0.10, 0.11, 0.11), 8.0)
	# 顶部小灯
	draw_circle(Vector2(cx - 230.0, 322.0), 4.0, Color(0.95, 0.72, 0.32, 0.65 + 0.35 * sin(mt * 3.0)))
	draw_circle(Vector2(cx - 214.0, 322.0), 4.0, Color(0.35, 0.92, 0.55, 0.65 + 0.35 * sin(mt * 2.3 + 1.0)))

## 电台（段 9 大电台台面；其它段只有小指示灯）
func _radio_draw(e: Dictionary, light: float) -> void:
	var radio := float(e["radio"])
	if radio < 0.04:
		return
	if seg == 9:
		var cx := BAY_RADIO
		draw_rect(Rect2(cx - 172.0, 300.0, 344.0, 188.0), Color(0.085, 0.095, 0.09, 0.97))
		draw_rect(Rect2(cx - 172.0, 300.0, 344.0, 6.0), Color(0.28, 0.31, 0.29, 1.0))
		# 频率窗
		draw_rect(Rect2(cx - 146.0, 324.0, 168.0, 54.0), Color(0.93, 0.85, 0.60, 0.86))
		draw_line(Vector2(cx - 146.0, 351.0), Vector2(cx + 22.0, 351.0), Color(0.20, 0.16, 0.10), 1.6)
		for k in 9:
			var tx := cx - 140.0 + float(k) * 19.0
			draw_line(Vector2(tx, 336.0), Vector2(tx, 349.0), Color(0.24, 0.20, 0.12), 1.4)
		var needle := cx - 100.0 + sin(mt * 0.7) * 42.0
		draw_line(Vector2(needle, 326.0), Vector2(needle, 376.0), Color(0.80, 0.20, 0.14), 2.2)
		# 旋钮
		for k in 2:
			var kx := cx - 120.0 + float(k) * 96.0
			draw_circle(Vector2(kx, 420.0), 22.0, Color(0.16, 0.18, 0.17))
			draw_arc(Vector2(kx, 420.0), 22.0, 0.0, TAU, 18, Color(0.46, 0.50, 0.46), 2.0, true)
			var ka := mt * (0.5 + float(k) * 0.3) + float(k)
			draw_line(Vector2(kx, 420.0), Vector2(kx, 420.0) + Vector2(cos(ka), sin(ka)) * 17.0, Color(0.86, 0.82, 0.62), 2.4)
		# 喇叭格栅
		for k in 6:
			var gy := 394.0 + float(k) * 11.0
			draw_line(Vector2(cx + 62.0, gy), Vector2(cx + 146.0, gy), Color(0.24, 0.27, 0.25), 2.6)
		# 指示灯
		draw_circle(Vector2(cx + 136.0, 330.0), 5.0, Color(0.95, 0.35, 0.25, 0.6 + 0.4 * sin(mt * 5.0)))
		draw_circle(Vector2(cx + 118.0, 330.0), 5.0, Color(0.35, 0.92, 0.52, 0.6 + 0.4 * sin(mt * 3.7 + 1.0)))
		# 天线声波：从台面顶端向上扩散的弧线
		for k in 4:
			var ph := fposmod(mt * 0.65 + float(k) / 4.0, 1.0)
			var rr := 26.0 + 150.0 * ph
			var aa := (1.0 - ph) * 0.55 * radio
			draw_arc(Vector2(cx, 300.0), rr, -PI * 0.88, -PI * 0.12, 22, Color(0.52, 0.92, 0.70, aa), 2.6, true)
			draw_arc(Vector2(cx, 300.0), rr, PI * 0.12, PI * 0.88, 22, Color(0.52, 0.92, 0.70, aa), 2.6, true)
		# 耳机挂在右侧
		draw_arc(Vector2(cx + 208.0, 388.0), 17.0, PI, TAU, 14, Color(0.12, 0.13, 0.13), 4.0, true)
		draw_circle(Vector2(cx + 191.0, 392.0), 8.0, Color(0.10, 0.11, 0.11))
		draw_circle(Vector2(cx + 225.0, 392.0), 8.0, Color(0.10, 0.11, 0.11))
	else:
		# 小电台指示点：每段中心墙上一点暖光
		var cx2 := START_X + float(seg) * SEG_W + SEG_W * 0.5
		var pulse := 0.55 + 0.45 * sin(mt * 4.0)
		draw_circle(Vector2(cx2 + 236.0, 330.0), 18.0, Color(1.0, 0.72, 0.36, 0.10 * radio * pulse))
		draw_circle(Vector2(cx2 + 236.0, 330.0), 3.4, Color(1.0, 0.80, 0.46, (0.55 + 0.4 * pulse) * radio))

# ---------------- 灯光 / 效果 ----------------

func _lamps(e: Dictionary) -> void:
	var light := float(e["light"])
	# 顶部吊灯：每 620px 一盏，暖黄灯光向下洒
	var k0 := int(floor((cam_x - 720.0) / 620.0))
	var k1 := int(ceil((cam_x + 720.0) / 620.0))
	for k in range(k0, k1 + 1):
		var lx := float(k) * 620.0 + 180.0
		draw_rect(Rect2(lx - 16.0, ROOF_BOT - 4.0, 32.0, 7.0), Color(0.12, 0.13, 0.12))
		draw_circle(Vector2(lx, ROOF_BOT + 4.0), 5.0, Color(1.0, 0.86, 0.58, 0.85 * light))
		for j in 4:
			var rr := 26.0 + float(j) * 26.0
			draw_circle(Vector2(lx, ROOF_BOT + 26.0), rr, Color(1.0, 0.84, 0.56, 0.030 * light * (1.0 - float(j) / 4.5)))

func _red(e: Dictionary) -> void:
	var red := float(e["red"])
	if red < 0.03:
		return
	var calm := float(e["calm"])
	var pulse := 0.55 + 0.45 * sin(t * 4.2 * (1.0 - calm)) if calm < 0.5 else 0.7
	draw_rect(Rect2(cam_x - 720.0, -20.0, 1440.0, 760.0), Color(1.0, 0.16, 0.10, 0.105 * red * pulse))
	# 红色应急灯（段落中心上方）
	var cx := START_X + float(seg) * SEG_W + SEG_W * 0.5
	draw_circle(Vector2(cx, 128.0), 46.0, Color(1.0, 0.28, 0.18, 0.10 * red * pulse))
	draw_circle(Vector2(cx, 128.0), 12.0, Color(1.0, 0.34, 0.22, 0.55 * red * pulse))
	draw_rect(Rect2(cx - 22.0, 112.0, 44.0, 12.0), Color(0.14, 0.12, 0.12))

## 战争档案：旧胶片颗粒、竖向划痕、棕褐罩色、四角暗角
func _film(e: Dictionary) -> void:
	var film := float(e["film"])
	if film < 0.05:
		return
	var vx := cam_x - 720.0
	# 棕褐罩色
	draw_rect(Rect2(vx, -20.0, 1440.0, 760.0), Color(0.50, 0.38, 0.20, 0.26 * film))
	# 竖向划痕（随胶片走动轻微左右晃）
	for sc in _scratches:
		var sx := vx + fposmod(float(sc["x"]) + sin(t * 1.3 + float(sc["ph"])) * 30.0 + t * 40.0 * float(sc["sp"]) * 0.2, 1280.0)
		draw_line(Vector2(sx, -10.0), Vector2(sx, 730.0), Color(0.96, 0.92, 0.82, 0.16 * film), float(sc["w"]))
	# 颗粒
	for g in _grain:
		var gx := vx + float(g["x"]) + sin(t * 9.0 + float(g["ph"])) * 3.0
		var gy := float(g["y"]) + cos(t * 7.0 + float(g["ph"])) * 3.0
		draw_circle(Vector2(gx, gy), float(g["r"]), Color(0.08, 0.07, 0.05, float(g["a"]) * film * (0.6 + 0.4 * sin(t * 13.0 + float(g["ph"])))))
	# 暗角
	for k in 5:
		var a := 0.10 * film * (1.0 - float(k) / 5.0)
		draw_rect(Rect2(vx, -20.0 + float(k) * 26.0, 1440.0, 26.0), Color(0.04, 0.03, 0.02, a))
		draw_rect(Rect2(vx, 720.0 - float(k + 1) * 26.0, 1440.0, 26.0), Color(0.04, 0.03, 0.02, a))
		draw_rect(Rect2(vx + float(k) * 30.0, -20.0, 30.0, 760.0), Color(0.04, 0.03, 0.02, a))
		draw_rect(Rect2(vx + 1280.0 - float(k + 1) * 30.0, -20.0, 30.0, 760.0), Color(0.04, 0.03, 0.02, a))
	# 胶片轻微闪烁
	var flick := 0.04 * film * (0.5 + 0.5 * sin(t * 31.0))
	draw_rect(Rect2(vx, -20.0, 1440.0, 760.0), Color(0.98, 0.94, 0.84, flick))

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