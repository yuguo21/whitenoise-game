extends Node2D
## Cinematic East · 东方电影 的世界（全部代码绘制）
## 一条穿过东方电影场景的路（14 段，按叙事重排 / 方案 B）：
## 寂夜山门 → 雪原破晓 → 桃霞春晓 → 黄土古道 → 雾锁长亭 → 战鼓城关 → 东瀛回响 → 神州灯火 →
## 幻舞（湖上法阵） → 余烬消逝 → 呼吸之灵（巨佛） → 双生文化 → 东方帝国 → 灯火归夜（天灯）
## 段号 seg、相机中心 cam_x、玩家 x（player_x）由 ce_main.gd 每帧写入；镜头晃动 shake_x / shake_y 由这里算

const LEFT := -320.0
const GROUND_Y := 560.0
const START_X := 120.0
const SEG_W := 560.0
const SEG_N := 14
const WORLD_W := START_X + SEG_W * SEG_N   # 7960
const HORIZON := 400.0

# 每段环境（同段号对应 ce_main.gd 的 PRESET_CN / ORDER_EN）：
# top/mid/bot 天空；m1/m2 远/近山；g1/g2 地面；sun 日月颜色；sx/sy/sr 位置半径（sx 是相对相机中心的偏移）；sg 光晕强度
# stars 星；cloud 云；fog 雾；light 地面亮度；calm 静止；shake 镜头晃动；petal 粒子类型 + pden 密度 + pcol 颜色
# accent / accent2 主题色；land 地标
const ENV := [
	# 0 寂夜山门 Meditation Room（全零静音）：暗夜牌坊、淡月、雾、一切定格
	{"top": Color(0.02, 0.02, 0.035), "mid": Color(0.045, 0.045, 0.08), "bot": Color(0.10, 0.085, 0.13),
	 "m1": Color(0.075, 0.075, 0.11), "m2": Color(0.035, 0.035, 0.058),
	 "g1": Color(0.075, 0.07, 0.075), "g2": Color(0.03, 0.03, 0.038),
	 "sun": Color(0.82, 0.84, 0.88), "sx": 880.0, "sy": 150.0, "sr": 22.0, "sg": 0.35,
	 "stars": 0.4, "cloud": 0.10, "fog": 0.55, "light": 0.46, "calm": 1.0, "shake": 0.0,
	 "petal": "none", "pden": 0.0, "pcol": Color(1, 1, 1),
	 "accent": Color(0.78, 0.32, 0.26), "accent2": Color(0.85, 0.82, 0.74), "land": "gate"},
	# 1 雪原破晓 White：冷白天空、雪地、细雪飘落
	{"top": Color(0.22, 0.28, 0.40), "mid": Color(0.55, 0.62, 0.74), "bot": Color(0.87, 0.89, 0.93),
	 "m1": Color(0.66, 0.72, 0.82), "m2": Color(0.42, 0.48, 0.60),
	 "g1": Color(0.82, 0.86, 0.92), "g2": Color(0.46, 0.50, 0.60),
	 "sun": Color(1.0, 0.96, 0.88), "sx": 0.0, "sy": 322.0, "sr": 34.0, "sg": 0.85,
	 "stars": 0.08, "cloud": 0.30, "fog": 0.40, "light": 0.95, "calm": 0.0, "shake": 0.05,
	 "petal": "snow", "pden": 0.7, "pcol": Color(0.96, 0.97, 1.0),
	 "accent": Color(0.78, 0.55, 0.32), "accent2": Color(0.88, 0.92, 0.98), "land": "snow_peaks"},
	# 2 桃霞春晓 Pink：粉紫晚霞、桃林、花瓣纷飞
	{"top": Color(0.36, 0.24, 0.42), "mid": Color(0.86, 0.52, 0.60), "bot": Color(1.0, 0.78, 0.74),
	 "m1": Color(0.70, 0.46, 0.56), "m2": Color(0.42, 0.27, 0.37),
	 "g1": Color(0.44, 0.31, 0.34), "g2": Color(0.18, 0.12, 0.14),
	 "sun": Color(1.0, 0.88, 0.80), "sx": -210.0, "sy": 300.0, "sr": 42.0, "sg": 0.9,
	 "stars": 0.15, "cloud": 0.50, "fog": 0.25, "light": 0.85, "calm": 0.0, "shake": 0.06,
	 "petal": "petal", "pden": 0.9, "pcol": Color(1.0, 0.74, 0.82),
	 "accent": Color(0.96, 0.55, 0.66), "accent2": Color(1.0, 0.86, 0.84), "land": "peach"},
	# 3 黄土古道 Brown：黄褐古道、尘、土坯房、驿站旗
	{"top": Color(0.18, 0.14, 0.10), "mid": Color(0.48, 0.36, 0.22), "bot": Color(0.80, 0.62, 0.38),
	 "m1": Color(0.46, 0.35, 0.22), "m2": Color(0.28, 0.20, 0.13),
	 "g1": Color(0.44, 0.33, 0.21), "g2": Color(0.20, 0.14, 0.09),
	 "sun": Color(1.0, 0.88, 0.62), "sx": 80.0, "sy": 250.0, "sr": 36.0, "sg": 0.7,
	 "stars": 0.0, "cloud": 0.40, "fog": 0.35, "light": 0.80, "calm": 0.0, "shake": 0.08,
	 "petal": "dust", "pden": 0.6, "pcol": Color(0.95, 0.82, 0.55),
	 "accent": Color(0.82, 0.30, 0.22), "accent2": Color(0.96, 0.84, 0.58), "land": "loess"},
	# 4 雾锁长亭 Zeroed（全零静音）：浓雾、灰调、长亭与石碑，一切定格
	{"top": Color(0.14, 0.16, 0.18), "mid": Color(0.28, 0.31, 0.34), "bot": Color(0.46, 0.50, 0.52),
	 "m1": Color(0.38, 0.42, 0.44), "m2": Color(0.24, 0.27, 0.29),
	 "g1": Color(0.25, 0.26, 0.25), "g2": Color(0.11, 0.12, 0.12),
	 "sun": Color(0.85, 0.86, 0.84), "sx": 120.0, "sy": 200.0, "sr": 24.0, "sg": 0.18,
	 "stars": 0.0, "cloud": 0.30, "fog": 0.95, "light": 0.58, "calm": 1.0, "shake": 0.0,
	 "petal": "none", "pden": 0.0, "pcol": Color(1, 1, 1),
	 "accent": Color(0.55, 0.60, 0.62), "accent2": Color(0.80, 0.82, 0.80), "land": "pavilion"},
	# 5 战鼓城关 War Drums：暗红天、关城城楼、战旗、大鼓、火盆、余烬与晃动
	{"top": Color(0.06, 0.04, 0.05), "mid": Color(0.28, 0.10, 0.08), "bot": Color(0.64, 0.27, 0.12),
	 "m1": Color(0.24, 0.11, 0.09), "m2": Color(0.12, 0.06, 0.055),
	 "g1": Color(0.18, 0.11, 0.09), "g2": Color(0.07, 0.045, 0.035),
	 "sun": Color(1.0, 0.52, 0.26), "sx": 200.0, "sy": 330.0, "sr": 40.0, "sg": 0.55,
	 "stars": 0.15, "cloud": 0.65, "fog": 0.30, "light": 0.72, "calm": 0.0, "shake": 0.5,
	 "petal": "ember", "pden": 0.85, "pcol": Color(1.0, 0.55, 0.25),
	 "accent": Color(1.0, 0.45, 0.22), "accent2": Color(0.95, 0.80, 0.45), "land": "fortress"},
	# 6 东瀛回响 Echoes of Japan：夜蓝天空、明月、富士、朱红鸟居、石灯笼、樱花瓣
	{"top": Color(0.07, 0.09, 0.20), "mid": Color(0.20, 0.24, 0.42), "bot": Color(0.56, 0.52, 0.62),
	 "m1": Color(0.30, 0.30, 0.48), "m2": Color(0.15, 0.15, 0.28),
	 "g1": Color(0.24, 0.21, 0.25), "g2": Color(0.09, 0.08, 0.11),
	 "sun": Color(0.98, 0.94, 0.84), "sx": 120.0, "sy": 168.0, "sr": 46.0, "sg": 0.6,
	 "stars": 0.7, "cloud": 0.30, "fog": 0.20, "light": 0.72, "calm": 0.0, "shake": 0.06,
	 "petal": "petal", "pden": 0.55, "pcol": Color(0.98, 0.84, 0.88),
	 "accent": Color(0.86, 0.26, 0.20), "accent2": Color(0.96, 0.90, 0.82), "land": "torii"},
	# 7 神州灯火 Made in China：夜色宫墙、重檐大殿、成串红灯笼、萤火暖光
	{"top": Color(0.05, 0.03, 0.06), "mid": Color(0.20, 0.07, 0.10), "bot": Color(0.44, 0.15, 0.12),
	 "m1": Color(0.26, 0.10, 0.11), "m2": Color(0.12, 0.05, 0.06),
	 "g1": Color(0.22, 0.12, 0.11), "g2": Color(0.08, 0.045, 0.045),
	 "sun": Color(0.96, 0.86, 0.70), "sx": 260.0, "sy": 148.0, "sr": 26.0, "sg": 0.5,
	 "stars": 0.5, "cloud": 0.20, "fog": 0.20, "light": 0.76, "calm": 0.0, "shake": 0.06,
	 "petal": "firefly", "pden": 0.6, "pcol": Color(1.0, 0.68, 0.34),
	 "accent": Color(1.0, 0.36, 0.22), "accent2": Color(1.0, 0.80, 0.42), "land": "palace"},
	# 8 幻舞 Trancer：紫蓝夜空、湖面、旋转法阵光环、浮灯光球、上升火花
	{"top": Color(0.04, 0.03, 0.12), "mid": Color(0.14, 0.08, 0.32), "bot": Color(0.34, 0.18, 0.52),
	 "m1": Color(0.22, 0.15, 0.44), "m2": Color(0.11, 0.08, 0.26),
	 "g1": Color(0.18, 0.13, 0.32), "g2": Color(0.06, 0.04, 0.13),
	 "sun": Color(0.76, 0.56, 1.0), "sx": 0.0, "sy": 246.0, "sr": 26.0, "sg": 1.0,
	 "stars": 0.9, "cloud": 0.15, "fog": 0.15, "light": 0.76, "calm": 0.0, "shake": 0.15,
	 "petal": "spark", "pden": 0.9, "pcol": Color(0.62, 0.88, 1.0),
	 "accent": Color(0.55, 0.86, 1.0), "accent2": Color(0.95, 0.52, 1.0), "land": "lake_spin"},
	# 9 余烬消逝 Evanescence：冷灰蓝、倾斜残塔断柱、淡蓝余烬上升
	{"top": Color(0.08, 0.09, 0.12), "mid": Color(0.20, 0.22, 0.28), "bot": Color(0.42, 0.44, 0.50),
	 "m1": Color(0.32, 0.34, 0.40), "m2": Color(0.17, 0.18, 0.22),
	 "g1": Color(0.21, 0.21, 0.24), "g2": Color(0.09, 0.09, 0.11),
	 "sun": Color(0.86, 0.89, 0.96), "sx": -20.0, "sy": 178.0, "sr": 26.0, "sg": 0.35,
	 "stars": 0.4, "cloud": 0.40, "fog": 0.50, "light": 0.62, "calm": 0.0, "shake": 0.05,
	 "petal": "ember", "pden": 0.5, "pcol": Color(0.72, 0.86, 1.0),
	 "accent": Color(0.74, 0.86, 0.98), "accent2": Color(0.90, 0.94, 1.0), "land": "ruins"},
	# 10 呼吸之灵 Breathing Spirit：青绿雾山、巨大坐佛剪影随呼吸起伏、光环脉动、萤火
	{"top": Color(0.05, 0.08, 0.12), "mid": Color(0.14, 0.22, 0.28), "bot": Color(0.36, 0.48, 0.48),
	 "m1": Color(0.22, 0.34, 0.36), "m2": Color(0.11, 0.19, 0.21),
	 "g1": Color(0.13, 0.19, 0.19), "g2": Color(0.05, 0.08, 0.08),
	 "sun": Color(0.86, 0.96, 0.86), "sx": 120.0, "sy": 158.0, "sr": 30.0, "sg": 0.6,
	 "stars": 0.3, "cloud": 0.60, "fog": 0.60, "light": 0.64, "calm": 0.0, "shake": 0.08,
	 "petal": "firefly", "pden": 0.75, "pcol": Color(0.60, 0.98, 0.84),
	 "accent": Color(0.55, 0.95, 0.82), "accent2": Color(0.86, 0.98, 0.90), "land": "spirit"},
	# 11 双生文化 Dual Culture：中线一道光带，左和风（富士/鸟居/樱）右中华（宝塔/红墙/灯笼）
	{"top": Color(0.07, 0.07, 0.17), "mid": Color(0.30, 0.22, 0.36), "bot": Color(0.78, 0.58, 0.56),
	 "m1": Color(0.42, 0.32, 0.48), "m2": Color(0.22, 0.16, 0.28),
	 "g1": Color(0.28, 0.20, 0.26), "g2": Color(0.10, 0.07, 0.10),
	 "sun": Color(0.99, 0.90, 0.80), "sx": 0.0, "sy": 214.0, "sr": 42.0, "sg": 0.7,
	 "stars": 0.4, "cloud": 0.40, "fog": 0.25, "light": 0.76, "calm": 0.0, "shake": 0.08,
	 "petal": "petal", "pden": 0.7, "pcol": Color(1.0, 0.80, 0.84),
	 "accent": Color(0.95, 0.44, 0.56), "accent2": Color(0.95, 0.36, 0.24), "land": "duo"},
	# 12 东方帝国 Eastern Empire：巨型金日、层叠宫殿、阙楼、华表、成排龙旗、火盆、金光
	{"top": Color(0.06, 0.05, 0.14), "mid": Color(0.42, 0.22, 0.30), "bot": Color(0.98, 0.66, 0.34),
	 "m1": Color(0.46, 0.28, 0.30), "m2": Color(0.24, 0.14, 0.20),
	 "g1": Color(0.36, 0.23, 0.17), "g2": Color(0.14, 0.09, 0.07),
	 "sun": Color(1.0, 0.82, 0.45), "sx": 0.0, "sy": 270.0, "sr": 52.0, "sg": 1.0,
	 "stars": 0.2, "cloud": 0.60, "fog": 0.20, "light": 0.92, "calm": 0.0, "shake": 0.25,
	 "petal": "spark", "pden": 0.85, "pcol": Color(1.0, 0.82, 0.44),
	 "accent": Color(1.0, 0.78, 0.36), "accent2": Color(0.96, 0.32, 0.20), "land": "empire"},
	# 13 灯火归夜 Lāfěiěr：深蓝星空、远岸剪影、满天天灯缓缓升起、水面倒影
	{"top": Color(0.02, 0.03, 0.09), "mid": Color(0.06, 0.09, 0.20), "bot": Color(0.14, 0.16, 0.32),
	 "m1": Color(0.11, 0.13, 0.24), "m2": Color(0.055, 0.065, 0.13),
	 "g1": Color(0.11, 0.11, 0.15), "g2": Color(0.045, 0.045, 0.07),
	 "sun": Color(0.92, 0.92, 0.86), "sx": 220.0, "sy": 140.0, "sr": 30.0, "sg": 0.7,
	 "stars": 1.0, "cloud": 0.20, "fog": 0.35, "light": 0.56, "calm": 0.0, "shake": 0.05,
	 "petal": "lantern", "pden": 0.85, "pcol": Color(1.0, 0.72, 0.38),
	 "accent": Color(1.0, 0.72, 0.38), "accent2": Color(0.85, 0.88, 0.96), "land": "sky_lanterns"},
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
var _marks: Array = []
var _parts: Array = []
var _lanterns: Array = []

func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261222
	for i in 120:
		_stars.append({"x": rng.randf_range(0.0, 1400.0), "y": rng.randf_range(6.0, 340.0),
			"r": rng.randf_range(0.7, 1.9), "ph": rng.randf() * TAU})
	for i in 12:
		_clouds.append({"x": rng.randf_range(0.0, 1800.0), "y": rng.randf_range(26.0, 300.0),
			"rx": rng.randf_range(100.0, 290.0), "ry": rng.randf_range(18.0, 52.0),
			"sp": rng.randf_range(0.5, 1.5), "a": rng.randf_range(0.20, 0.60)})
	# 地面上的小石子 / 草叶（世界坐标）
	for i in 260:
		_marks.append({"x": rng.randf_range(LEFT, WORLD_W + 100.0), "y": rng.randf_range(GROUND_Y + 8.0, 714.0),
			"r": rng.randf_range(1.2, 4.0), "kind": 0 if rng.randf() < 0.7 else 1, "ph": rng.randf() * TAU})
	# 飘落 / 上升的粒子（相对相机）
	for i in 90:
		_parts.append({"x": rng.randf_range(0.0, 1440.0), "y": rng.randf_range(0.0, 780.0),
			"sp": rng.randf_range(0.55, 1.5), "ph": rng.randf() * TAU, "r": rng.randf_range(1.6, 3.4)})
	# 天灯（相对相机，高度循环）
	for i in 26:
		_lanterns.append({"x": rng.randf_range(0.0, 1500.0), "y0": rng.randf_range(0.0, 720.0),
			"sp": rng.randf_range(0.5, 1.3), "ph": rng.randf() * TAU, "r": rng.randf_range(6.0, 15.0)})

func _env() -> Dictionary:
	return ENV[clampi(seg, 0, ENV.size() - 1)]

func _scene_x(s: int) -> float:
	return START_X + SEG_W * float(s) + SEG_W * 0.5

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

# ================= 绘制入口 =================

func _draw() -> void:
	var e := _env()
	_sky(e)
	_mountains(e)
	_landmarks(e)
	_ground(e)
	_particles(e)
	_fog(e)

# ================= 天空 =================

func _sky(e: Dictionary) -> void:
	var x0 := cam_x - 740.0
	var w := 1480.0
	var bands := 20
	for i in bands:
		var f := float(i) / float(bands - 1)
		var col: Color
		if f < 0.55:
			col = (e["top"] as Color).lerp(e["mid"] as Color, f / 0.55)
		else:
			col = (e["mid"] as Color).lerp(e["bot"] as Color, (f - 0.55) / 0.45)
		draw_rect(Rect2(x0, f * (HORIZON + 6.0) - 2.0, w, (HORIZON + 6.0) / float(bands) + 3.0), col)

	var stars := float(e["stars"])
	if stars > 0.05:
		for s in _stars:
			var sx := cam_x + fposmod(float(s["x"]) - cam_x * 0.2, 1400.0) - 700.0
			var tw := 0.5 + 0.5 * sin(mt * 2.0 + float(s["ph"]))
			draw_circle(Vector2(sx, float(s["y"])), float(s["r"]), Color(0.88, 0.90, 1.0, stars * (0.28 + 0.55 * tw)))

	# 日月
	var sg := float(e["sg"])
	if sg > 0.02:
		var sc: Color = e["sun"]
		var mp := Vector2(cam_x + float(e["sx"]), float(e["sy"]))
		var sr := float(e["sr"])
		for k in 7:
			draw_circle(mp, sr * (5.2 - float(k) * 0.62), Color(sc.r, sc.g, sc.b, 0.026 * sg * (1.0 - float(k) / 8.0)))
		draw_circle(mp, sr, Color(sc.r, sc.g, sc.b, clampf(0.45 + 0.5 * sg, 0.0, 1.0)))
		draw_circle(mp + Vector2(-sr * 0.28, -sr * 0.22), sr * 0.16, Color(sc.r * 0.86, sc.g * 0.86, sc.b * 0.86, 0.30 * sg))
		draw_circle(mp + Vector2(sr * 0.30, sr * 0.26), sr * 0.22, Color(sc.r * 0.86, sc.g * 0.86, sc.b * 0.86, 0.22 * sg))

	# 云
	var cloud := float(e["cloud"])
	var speed := 0.4 + float(e["shake"]) * 0.8 + 0.25
	if cloud > 0.03:
		var base: Color = (e["mid"] as Color).lerp(e["bot"] as Color, 0.5)
		var litc := base.lerp(Color(1.0, 1.0, 1.0), 0.22)
		for c in _clouds:
			var cx := cam_x + fposmod(float(c["x"]) - mt * speed * 14.0 * float(c["sp"]), 1800.0) - 900.0
			var a := float(c["a"]) * cloud
			_ellipse(Vector2(cx, float(c["y"])), float(c["rx"]), float(c["ry"]), 0.0, Color(litc.r, litc.g, litc.b, 0.78 * a), 18)
			_ellipse(Vector2(cx + float(c["rx"]) * 0.28, float(c["y"]) - float(c["ry"]) * 0.36),
				float(c["rx"]) * 0.55, float(c["ry"]) * 0.55, 0.0, Color(1.0, 1.0, 1.0, 0.30 * a), 16)

# ================= 远山 =================

func _mountains(e: Dictionary) -> void:
	_ridge(e, 418.0, 78.0, 0.0021, 0.26, 1.3, e["m1"] as Color, 3.0)
	_ridge(e, 452.0, 52.0, 0.0033, 0.62, 4.1, e["m2"] as Color, 5.0)

func _ridge(e: Dictionary, base_y: float, amp: float, freq: float, parallax: float, ph0: float, col: Color, seed: float) -> void:
	var xl := cam_x - 740.0
	var xr := cam_x + 740.0
	var pts := PackedVector2Array()
	var x := xl
	while x <= xr + 26.0:
		var wx := x * parallax + seed * 173.0 + cam_x * (1.0 - parallax)
		var h := amp * (0.42 + 0.26 * sin(wx * freq + ph0) + 0.16 * sin(wx * freq * 2.3 + ph0 * 2.0 + seed)
			+ 0.14 * absf(sin(wx * freq * 0.7 + ph0 * 3.1)))
		pts.append(Vector2(x, base_y - h))
		x += 26.0
	var poly := PackedVector2Array()
	for p in pts:
		poly.append(p)
	poly.append(Vector2(xr + 26.0, GROUND_Y + 2.0))
	poly.append(Vector2(xl, GROUND_Y + 2.0))
	draw_colored_polygon(poly, col)
	# 山脊高光
	draw_polyline(pts, _col(col, 1.35, 0.5), 1.6, true)

# ================= 地面 =================

func _ground(e: Dictionary) -> void:
	var x0 := cam_x - 740.0
	var w := 1480.0
	var g1: Color = e["g1"]
	var g2: Color = e["g2"]
	var bands := 12
	var gh := 720.0 - GROUND_Y
	for i in bands:
		var f := float(i) / float(bands - 1)
		var col := g1.lerp(g2, f)
		draw_rect(Rect2(x0, GROUND_Y + f * gh, w, gh / float(bands) + 2.0), Color(col.r, col.g, col.b, 1.0))
	# 地面顶边亮线
	draw_rect(Rect2(x0, GROUND_Y, w, 3.0), _col(Color(1.0, 1.0, 1.0).lerp(g1, 0.35), 1.0, 0.35))
	# 小石子 / 草叶
	var light := float(e["light"])
	for m in _marks:
		var mx: float = float(m["x"])
		if mx < cam_x - 720.0 or mx > cam_x + 720.0:
			continue
		var cc := g2.lerp(Color(0.0, 0.0, 0.0), 0.25)
		if int(m["kind"]) == 0:
			draw_circle(Vector2(mx, float(m["y"])), float(m["r"]), Color(cc.r * 1.25, cc.g * 1.25, cc.b * 1.25, 0.85))
		else:
			var gx := mx
			var gy := float(m["y"])
			var gc := _col(g1, 1.25, 0.75)
			for k in 3:
				var sw := sin(mt * 1.2 + float(m["ph"]) + float(k)) * 2.0
				draw_line(Vector2(gx + float(k - 1) * 3.0, gy), Vector2(gx + float(k - 1) * 5.0 + sw, gy - 9.0 - float(k % 2) * 3.0), Color(gc.r, gc.g, gc.b, 0.55 * light + 0.2), 1.4, true)

# ================= 地标分发 =================

func _landmarks(e: Dictionary) -> void:
	var land := str(e["land"])
	var cx := _scene_x(seg)
	var light := float(e["light"])
	var acc: Color = e["accent"]
	var acc2: Color = e["accent2"]
	match land:
		"gate": _lm_gate(cx, light, acc, acc2)
		"snow_peaks": _lm_snow(cx, light, acc, acc2)
		"peach": _lm_peach(cx, light, acc, acc2)
		"loess": _lm_loess(cx, light, acc, acc2)
		"pavilion": _lm_pavilion(cx, light, acc, acc2)
		"fortress": _lm_fortress(cx, light, acc, acc2)
		"torii": _lm_torii(cx, light, acc, acc2, e)
		"palace": _lm_palace(cx, light, acc, acc2)
		"lake_spin": _lm_lake(cx, light, acc, acc2)
		"ruins": _lm_ruins(cx, light, acc, acc2)
		"spirit": _lm_spirit(cx, light, acc, acc2)
		"duo": _lm_duo(cx, light, acc, acc2, e)
		"empire": _lm_empire(cx, light, acc, acc2)
		"sky_lanterns": _lm_sky_lanterns(cx, light, acc, acc2)

# ---------- 通用零件 ----------

## 飞檐屋顶：底边 y，半宽 halfw，高 h，两端上翘
func _roof(cx: float, y: float, halfw: float, h: float, col: Color, edge: Color, lift: float = 10.0) -> void:
	var pts := PackedVector2Array([
		Vector2(cx - halfw * 1.04, y - lift),
		Vector2(cx - halfw * 0.74, y - h - lift * 0.4),
		Vector2(cx + halfw * 0.74, y - h - lift * 0.4),
		Vector2(cx + halfw * 1.04, y - lift),
		Vector2(cx + halfw * 0.86, y + h * 0.20),
		Vector2(cx - halfw * 0.86, y + h * 0.20),
	])
	draw_colored_polygon(pts, col)
	draw_line(Vector2(cx - halfw * 0.74, y - h - lift * 0.4), Vector2(cx + halfw * 0.74, y - h - lift * 0.4), Color(edge.r, edge.g, edge.b, 0.85), 2.2, true)
	draw_line(Vector2(cx - halfw * 0.86, y + h * 0.20), Vector2(cx - halfw * 1.04, y - lift), Color(edge.r, edge.g, edge.b, 0.5), 1.6, true)
	draw_line(Vector2(cx + halfw * 0.86, y + h * 0.20), Vector2(cx + halfw * 1.04, y - lift), Color(edge.r, edge.g, edge.b, 0.5), 1.6, true)

## 多层宝塔 / 楼阁：base_y 是地面，sc 缩放，tiers 层数，flat_body 是否用矩形殿身（不是塔的收分）
func _pagoda(cx: float, base_y: float, sc: float, body: Color, roof: Color, edge: Color, glow: Color, tiers: int, lit: float, shrink: float = 0.13) -> void:
	var w := 96.0 * sc
	var th := 42.0 * sc
	var y := base_y
	for i in tiers:
		var ww := w * (1.0 - shrink * float(i))
		var hh := th * (1.0 - 0.04 * float(i))
		draw_rect(Rect2(cx - ww * 0.5, y - hh, ww, hh), body)
		# 立柱
		var ncol := 5
		for k in ncol:
			var px := cx - ww * 0.5 + ww * float(k) / float(ncol - 1)
			draw_line(Vector2(px, y - hh), Vector2(px, y), _col(body, 1.45, 0.55), 2.2 * sc, true)
		# 亮窗
		var nwin := 4 if i == 0 else 3
		for k in nwin:
			var wx := cx + (float(k) - float(nwin - 1) * 0.5) * ww * 0.20
			var fl := 0.65 + 0.35 * sin(mt * 2.4 + float(k) * 1.3 + float(i))
			draw_rect(Rect2(wx - ww * 0.045, y - hh * 0.72, ww * 0.09, hh * 0.44), Color(glow.r, glow.g, glow.b, 0.20 + 0.55 * lit * fl))
		_roof(cx, y - hh, ww * 0.5 + 20.0 * sc, 15.0 * sc, roof, _col(edge, 1.1), 11.0 * sc)
		y -= hh + 18.0 * sc
	# 塔刹
	draw_line(Vector2(cx, y + 2.0), Vector2(cx, y - 30.0 * sc), _col(edge, 1.2, 0.9), 3.0 * sc, true)
	for k in 3:
		draw_circle(Vector2(cx, y - 8.0 * sc - float(k) * 8.0 * sc), 4.2 * sc - float(k) * 0.8 * sc, Color(edge.r, edge.g, edge.b, 0.85))
	draw_circle(Vector2(cx, y - 34.0 * sc), 4.6 * sc, Color(glow.r, glow.g, glow.b, 0.55 + 0.4 * lit))

## 树（圆团树冠）
func _tree(cx: float, base_y: float, sc: float, trunk: Color, leaf: Color, ph: float) -> void:
	var sway := sin(mt * 0.9 + ph) * 2.5 * sc
	for k in 3:
		var tw := (9.0 - float(k) * 2.0) * sc
		var y0 := base_y - float(k) * 34.0 * sc
		var x0 := cx + float(k) * sway * 0.5
		draw_line(Vector2(x0, y0), Vector2(x0 + sway, y0 - 38.0 * sc), trunk, tw, true)
	var top := Vector2(cx + sway * 1.5, base_y - 108.0 * sc)
	_ellipse(top + Vector2(0, 8.0 * sc), 66.0 * sc, 42.0 * sc, 0.0, leaf, 16)
	_ellipse(top + Vector2(-40.0 * sc, 20.0 * sc), 40.0 * sc, 28.0 * sc, 0.0, _col(leaf, 0.9, 0.95), 14)
	_ellipse(top + Vector2(42.0 * sc, 22.0 * sc), 42.0 * sc, 28.0 * sc, 0.0, _col(leaf, 0.9, 0.95), 14)
	_ellipse(top + Vector2(-12.0 * sc, -20.0 * sc), 38.0 * sc, 24.0 * sc, 0.0, _col(leaf, 1.16, 0.85), 14)

## 桃树 / 樱树（粉色花团）
func _blossom_tree(cx: float, base_y: float, sc: float, trunk: Color, blossom: Color, blossom2: Color, ph: float) -> void:
	var sway := sin(mt * 0.8 + ph) * 2.5 * sc
	draw_line(Vector2(cx, base_y), Vector2(cx - 8.0 * sc + sway * 0.4, base_y - 46.0 * sc), trunk, 10.0 * sc, true)
	draw_line(Vector2(cx - 8.0 * sc, base_y - 46.0 * sc), Vector2(cx - 40.0 * sc + sway, base_y - 86.0 * sc), trunk, 7.0 * sc, true)
	draw_line(Vector2(cx - 8.0 * sc, base_y - 46.0 * sc), Vector2(cx + 28.0 * sc + sway, base_y - 92.0 * sc), trunk, 7.0 * sc, true)
	var blobs: Array = [
		[Vector2(cx + sway * 1.4, base_y - 106.0 * sc), 46.0, 0.0],
		[Vector2(cx - 48.0 * sc + sway, base_y - 86.0 * sc), 34.0, 1.0],
		[Vector2(cx + 42.0 * sc + sway, base_y - 92.0 * sc), 36.0, 2.0],
		[Vector2(cx - 12.0 * sc + sway, base_y - 132.0 * sc), 30.0, 3.0],
		[Vector2(cx + 22.0 * sc + sway, base_y - 62.0 * sc), 26.0, 4.0],
	]
	for b in blobs:
		var p: Vector2 = b[0]
		var rr: float = float(b[1]) * sc
		_ellipse(p, rr, rr * 0.82, 0.0, blossom, 14)
		_ellipse(p + Vector2(-rr * 0.25, -rr * 0.25), rr * 0.55, rr * 0.45, 0.0, blossom2, 12)

## 旗（旗杆 + 飘动旗面）
func _flag(cx: float, base_y: float, h: float, col: Color, col2: Color, ph: float, w: float = 62.0) -> void:
	draw_line(Vector2(cx, base_y), Vector2(cx, base_y - h), Color(0.16, 0.14, 0.13, 0.95), 3.0, true)
	draw_circle(Vector2(cx, base_y - h - 4.0), 4.0, Color(col2.r, col2.g, col2.b, 0.95))
	var pts := PackedVector2Array()
	var n := 6
	for k in n + 1:
		var f := float(k) / float(n)
		var wy := sin(f * 4.2 - mt * 4.0 + ph) * 6.0 * f
		pts.append(Vector2(cx + w * f, base_y - h + 6.0 + wy))
	for k in range(n, -1, -1):
		var f2 := float(k) / float(n)
		var wy2 := sin(f2 * 4.2 - mt * 4.0 + ph + 0.9) * 6.0 * f2
		pts.append(Vector2(cx + w * f2 * 0.96, base_y - h + 44.0 + wy2))
	draw_colored_polygon(pts, col)
	draw_line(pts[0].lerp(pts[2 * n + 1], 0.12), pts[n].lerp(pts[n + 1], 0.12), Color(col2.r, col2.g, col2.b, 0.8), 2.6, true)

## 灯笼（发光圆挂）
func _lantern(cx: float, cy: float, r: float, glow: Color, core: Color, ph: float = 0.0) -> void:
	var fl := 0.80 + 0.20 * sin(mt * 4.2 + ph)
	draw_circle(Vector2(cx, cy), r * 3.4, Color(glow.r, glow.g, glow.b, 0.07 * fl))
	draw_circle(Vector2(cx, cy), r * 1.9, Color(glow.r, glow.g, glow.b, 0.16 * fl))
	# 灯身
	draw_colored_polygon(_oval_pts(Vector2(cx, cy), r * 0.86, r, 14), Color(glow.r, glow.g, glow.b, 0.92))
	draw_rect(Rect2(cx - r * 0.42, cy - r - 2.5, r * 0.84, 4.0), Color(0.24, 0.14, 0.10, 0.95))
	draw_rect(Rect2(cx - r * 0.42, cy + r - 1.5, r * 0.84, 4.0), Color(0.24, 0.14, 0.10, 0.95))
	draw_circle(Vector2(cx, cy), r * 0.42, Color(core.r, core.g, core.b, 0.92 * fl))
	draw_line(Vector2(cx, cy + r + 2.5), Vector2(cx, cy + r + 12.0), Color(core.r, core.g, core.b, 0.75 * fl), 2.0, true)

## 石灯笼
func _stone_lantern(cx: float, base_y: float, sc: float, stone: Color, glow: Color) -> void:
	draw_rect(Rect2(cx - 15.0 * sc, base_y - 8.0 * sc, 30.0 * sc, 8.0 * sc), stone)
	draw_rect(Rect2(cx - 6.5 * sc, base_y - 46.0 * sc, 13.0 * sc, 38.0 * sc), _col(stone, 0.92))
	draw_rect(Rect2(cx - 13.0 * sc, base_y - 62.0 * sc, 26.0 * sc, 18.0 * sc), _col(stone, 1.05))
	var fl := 0.75 + 0.25 * sin(mt * 3.4 + cx)
	draw_circle(Vector2(cx, base_y - 53.0 * sc), 11.0 * sc, Color(glow.r, glow.g, glow.b, 0.16 * fl))
	draw_rect(Rect2(cx - 7.0 * sc, base_y - 58.0 * sc, 14.0 * sc, 10.0 * sc), Color(glow.r, glow.g, glow.b, 0.72 * fl))
	draw_colored_polygon(PackedVector2Array([
		Vector2(cx - 26.0 * sc, base_y - 62.0 * sc), Vector2(cx, base_y - 80.0 * sc), Vector2(cx + 26.0 * sc, base_y - 62.0 * sc),
	]), _col(stone, 0.85))

## 火焰（火盆里 / 旗杆下等）
func _flame(cx: float, base_y: float, sc: float, col: Color, col2: Color, ph: float) -> void:
	var f1 := sin(mt * 9.0 + ph)
	var f2 := sin(mt * 13.0 + ph * 2.0)
	_ellipse(Vector2(cx, base_y - 16.0 * sc), 22.0 * sc, 40.0 * sc, 0.0, Color(col.r, col.g, col.b, 0.10), 12)
	draw_colored_polygon(PackedVector2Array([
		Vector2(cx - 14.0 * sc, base_y), Vector2(cx - 10.0 * sc + f1 * 3.0 * sc, base_y - 24.0 * sc),
		Vector2(cx + f2 * 4.0 * sc, base_y - 46.0 * sc - f1 * 5.0 * sc),
		Vector2(cx + 10.0 * sc + f2 * 3.0 * sc, base_y - 22.0 * sc), Vector2(cx + 14.0 * sc, base_y),
	]), Color(col.r, col.g, col.b, 0.92))
	draw_colored_polygon(PackedVector2Array([
		Vector2(cx - 7.0 * sc, base_y), Vector2(cx - 3.0 * sc, base_y - 16.0 * sc),
		Vector2(cx + f1 * 2.0 * sc, base_y - 30.0 * sc), Vector2(cx + 6.0 * sc, base_y - 14.0 * sc), Vector2(cx + 7.0 * sc, base_y),
	]), Color(col2.r, col2.g, col2.b, 0.95))

func _brazier(cx: float, base_y: float, sc: float, col: Color, col2: Color, ph: float) -> void:
	# 三脚架 + 火盆
	draw_line(Vector2(cx - 14.0 * sc, base_y), Vector2(cx, base_y - 30.0 * sc), Color(0.12, 0.10, 0.10, 0.95), 3.0 * sc, true)
	draw_line(Vector2(cx + 14.0 * sc, base_y), Vector2(cx, base_y - 30.0 * sc), Color(0.12, 0.10, 0.10, 0.95), 3.0 * sc, true)
	draw_colored_polygon(PackedVector2Array([
		Vector2(cx - 26.0 * sc, base_y - 46.0 * sc), Vector2(cx + 26.0 * sc, base_y - 46.0 * sc),
		Vector2(cx + 16.0 * sc, base_y - 28.0 * sc), Vector2(cx - 16.0 * sc, base_y - 28.0 * sc),
	]), Color(0.14, 0.11, 0.10, 0.96))
	draw_line(Vector2(cx - 26.0 * sc, base_y - 46.0 * sc), Vector2(cx + 26.0 * sc, base_y - 46.0 * sc), Color(col.r, col.g, col.b, 0.65), 2.4 * sc, true)
	_flame(cx, base_y - 44.0 * sc, sc, col, col2, ph)

# 单位圆顶点缓存：避免 _oval_pts/_ellipse 每帧重复计算 segs 组 cos/sin（角度与顺序不变，画面零变化）
var _unit_circle: Dictionary = {}

func _unit_circle_pts(segs: int) -> PackedVector2Array:
	if not _unit_circle.has(segs):
		var u := PackedVector2Array()
		for i in segs:
			var a := TAU * float(i) / float(segs)
			u.append(Vector2(cos(a), sin(a)))
		_unit_circle[segs] = u
	return _unit_circle[segs]

func _oval_pts(c: Vector2, rx: float, ry: float, segs: int = 16) -> PackedVector2Array:
	var u := _unit_circle_pts(segs)
	var pts := PackedVector2Array()
	pts.resize(segs)
	for i in segs:
		var d: Vector2 = u[i]
		pts[i] = Vector2(c.x + d.x * rx, c.y + d.y * ry)
	return pts

func _ellipse(center: Vector2, rx: float, ry: float, rot: float, col: Color, segs: int = 16) -> void:
	var u := _unit_circle_pts(segs)
	var pts := PackedVector2Array()
	pts.resize(segs)
	for i in segs:
		var d: Vector2 = u[i]
		pts[i] = Vector2(d.x * rx, d.y * ry).rotated(rot) + center
	draw_colored_polygon(pts, col)

# ---------- 各地标 ----------

## 0 寂夜山门：牌坊 + 石阶 + 小灯笼
func _lm_gate(cx: float, light: float, acc: Color, acc2: Color) -> void:
	var stone := _col(Color(0.17, 0.16, 0.17), light)
	var stone_hi := _col(Color(0.30, 0.29, 0.30), light)
	var roof := _col(Color(0.10, 0.095, 0.11), light)
	# 石阶
	for k in 3:
		var sw := 112.0 - float(k) * 16.0
		draw_rect(Rect2(cx - sw, GROUND_Y - 2.0 + float(k) * 0.0, sw * 2.0, 7.0), Color(stone_hi.r, stone_hi.g, stone_hi.b, 0.9))
		draw_line(Vector2(cx - sw, GROUND_Y + 4.0), Vector2(cx + sw, GROUND_Y + 4.0), Color(0, 0, 0, 0.35), 2.0, true)
	# 两根石柱
	for sx in [-86.0, 86.0]:
		draw_rect(Rect2(cx + sx - 13.0, 426.0, 26.0, 132.0), stone)
		draw_rect(Rect2(cx + sx - 13.0, 426.0, 5.0, 132.0), stone_hi)
		draw_rect(Rect2(cx + sx - 19.0, 548.0, 38.0, 12.0), _col(stone, 0.9))
	# 额枋 + 匾
	draw_rect(Rect2(cx - 108.0, 424.0, 216.0, 22.0), stone)
	draw_rect(Rect2(cx - 36.0, 428.0, 72.0, 14.0), _col(acc, 0.42, 0.95))
	draw_line(Vector2(cx - 30.0, 435.0), Vector2(cx + 30.0, 435.0), Color(acc2.r, acc2.g, acc2.b, 0.55), 1.6, true)
	# 重檐
	_roof(cx, 424.0, 132.0, 20.0, roof, stone_hi, 11.0)
	draw_rect(Rect2(cx - 92.0, 392.0, 184.0, 14.0), stone)
	_roof(cx, 392.0, 104.0, 18.0, roof, stone_hi, 11.0)
	# 檐下小灯笼（暗）
	_lantern(cx - 62.0, 458.0, 8.0, _col(acc, 0.55), Color(acc2.r * 0.8, acc2.g * 0.8, acc2.b * 0.8), 0.4)
	_lantern(cx + 62.0, 458.0, 8.0, _col(acc, 0.55), Color(acc2.r * 0.8, acc2.g * 0.8, acc2.b * 0.8), 2.1)

## 1 雪原破晓：雪亭 + 雪松
func _lm_snow(cx: float, light: float, acc: Color, acc2: Color) -> void:
	var wood := _col(Color(0.24, 0.22, 0.28), light)
	var roof := _col(Color(0.20, 0.20, 0.26), light)
	var snow := Color(0.95, 0.97, 1.0, 0.95)
	# 雪松
	_snow_pine(cx - 190.0, 552.0, 1.15, _col(Color(0.12, 0.24, 0.22), light), snow)
	_snow_pine(cx + 180.0, 552.0, 0.92, _col(Color(0.12, 0.24, 0.22), light), snow)
	# 亭子
	for sx in [-46.0, -18.0, 18.0, 46.0]:
		draw_rect(Rect2(cx + sx - 4.0, 470.0, 8.0, 82.0), wood)
	draw_line(Vector2(cx - 46.0, 506.0), Vector2(cx + 46.0, 506.0), wood, 4.0, true)
	draw_line(Vector2(cx - 46.0, 520.0), Vector2(cx + 46.0, 520.0), _col(wood, 1.25), 3.0, true)
	_roof(cx, 470.0, 78.0, 30.0, roof, _col(roof, 1.5), 12.0)
	# 屋顶积雪
	draw_colored_polygon(PackedVector2Array([
		Vector2(cx - 68.0, 446.0), Vector2(cx - 22.0, 432.0), Vector2(cx + 22.0, 432.0), Vector2(cx + 68.0, 446.0),
		Vector2(cx + 52.0, 448.0), Vector2(cx, 440.0), Vector2(cx - 52.0, 448.0),
	]), snow)
	draw_circle(Vector2(cx, 428.0), 5.0, snow)
	draw_line(Vector2(cx, 430.0), Vector2(cx, 452.0), wood, 2.4, true)
	# 雪堆
	_ellipse(Vector2(cx - 90.0, 556.0), 70.0, 10.0, 0.0, snow, 16)
	_ellipse(Vector2(cx + 110.0, 558.0), 54.0, 8.0, 0.0, snow, 16)

func _snow_pine(cx: float, base_y: float, sc: float, green: Color, snow: Color) -> void:
	draw_rect(Rect2(cx - 5.0 * sc, base_y - 24.0 * sc, 10.0 * sc, 24.0 * sc), Color(green.r * 0.7, green.g * 0.7, green.b * 0.7, 1.0))
	for k in 4:
		var w := (54.0 - float(k) * 10.0) * sc
		var yb := base_y - (24.0 + float(k) * 34.0) * sc
		draw_colored_polygon(PackedVector2Array([
			Vector2(cx - w * 0.5, yb), Vector2(cx, yb - 52.0 * sc), Vector2(cx + w * 0.5, yb),
		]), green)
		# 雪沿
		draw_line(Vector2(cx - w * 0.30, yb - 22.0 * sc), Vector2(cx, yb - 52.0 * sc), snow, 3.4 * sc, true)
		draw_line(Vector2(cx, yb - 52.0 * sc), Vector2(cx + w * 0.30, yb - 22.0 * sc), snow, 3.4 * sc, true)
		draw_line(Vector2(cx - w * 0.5, yb), Vector2(cx + w * 0.5, yb), Color(1, 1, 1, 0.85), 2.0 * sc, true)

## 2 桃霞春晓：几株桃树 + 落花
func _lm_peach(cx: float, light: float, acc: Color, acc2: Color) -> void:
	var trunk := _col(Color(0.20, 0.12, 0.11), light)
	var b1 := Color(acc.r, acc.g, acc.b, 0.92)
	var b2 := Color(acc2.r, acc2.g, acc2.b, 0.9)
	_blossom_tree(cx - 196.0, 550.0, 0.86, trunk, b1, b2, 0.3)
	_blossom_tree(cx - 44.0, 552.0, 1.14, trunk, b1, b2, 1.7)
	_blossom_tree(cx + 112.0, 550.0, 0.96, trunk, b1, b2, 3.0)
	_blossom_tree(cx + 244.0, 552.0, 0.78, trunk, b1, b2, 4.4)
	# 地上的落花
	for k in 26:
		var fx := cx - 280.0 + float(k) * 22.0 + sin(float(k) * 2.3) * 8.0
		draw_circle(Vector2(fx, 562.0 + 6.0 * sin(float(k) * 1.7)), 2.6, Color(b2.r, b2.g, b2.b, 0.55))

## 3 黄土古道：土坡、窑洞、土坯房、旗杆、枯树
func _lm_loess(cx: float, light: float, acc: Color, acc2: Color) -> void:
	var earth := _col(Color(0.42, 0.30, 0.18), light)
	var earth_hi := _col(Color(0.56, 0.42, 0.26), light)
	var earth_dk := _col(Color(0.26, 0.18, 0.11), light)
	# 土坡
	draw_colored_polygon(PackedVector2Array([
		Vector2(cx - 280.0, 556.0), Vector2(cx - 190.0, 500.0), Vector2(cx - 70.0, 486.0),
		Vector2(cx + 40.0, 506.0), Vector2(cx + 150.0, 530.0), Vector2(cx + 290.0, 556.0),
	]), earth)
	# 窑洞（土坡上的拱门）
	draw_rect(Rect2(cx - 160.0, 512.0, 44.0, 46.0), earth_dk)
	draw_circle(Vector2(cx - 138.0, 512.0), 22.0, earth_dk)
	draw_arc(Vector2(cx - 138.0, 512.0), 24.0, PI, TAU, 16, earth_hi, 3.0, true)
	# 土坯房
	draw_rect(Rect2(cx + 56.0, 470.0, 136.0, 86.0), earth_hi)
	draw_rect(Rect2(cx + 56.0, 470.0, 136.0, 6.0), earth)
	draw_rect(Rect2(cx + 56.0, 470.0, 8.0, 86.0), _col(earth_hi, 0.82))
	draw_rect(Rect2(cx + 108.0, 508.0, 30.0, 48.0), Color(0.08, 0.055, 0.04, 0.95))
	draw_circle(Vector2(cx + 123.0, 508.0), 15.0, Color(0.08, 0.055, 0.04, 0.95))
	draw_rect(Rect2(cx + 70.0, 488.0, 22.0, 16.0), Color(0.10, 0.07, 0.05, 0.9))
	draw_rect(Rect2(cx + 156.0, 490.0, 22.0, 16.0), Color(0.10, 0.07, 0.05, 0.9))
	# 旗杆
	_flag(cx - 22.0, 552.0, 168.0, Color(acc.r, acc.g, acc.b, 0.92), acc2, 0.8, 58.0)
	# 枯树
	var trunk := _col(Color(0.16, 0.11, 0.08), light)
	draw_line(Vector2(cx - 244.0, 552.0), Vector2(cx - 248.0, 476.0), trunk, 8.0, true)
	draw_line(Vector2(cx - 246.0, 500.0), Vector2(cx - 278.0, 468.0), trunk, 4.0, true)
	draw_line(Vector2(cx - 247.0, 492.0), Vector2(cx - 214.0, 462.0), trunk, 4.0, true)
	draw_line(Vector2(cx - 220.0, 464.0), Vector2(cx - 208.0, 448.0), trunk, 2.4, true)
	# 古道石板
	for k in 5:
		var sx := cx - 240.0 + float(k) * 118.0
		_ellipse(Vector2(sx, 570.0 + sin(float(k) * 1.9) * 4.0), 26.0, 5.0, 0.0, Color(0.62, 0.54, 0.40, 0.35 * light), 12)

## 4 雾锁长亭：四柱长亭、石凳、石碑
func _lm_pavilion(cx: float, light: float, acc: Color, acc2: Color) -> void:
	var stone := _col(Color(0.30, 0.32, 0.33), light)
	var wood := _col(Color(0.30, 0.20, 0.17), light)
	var roof := _col(Color(0.14, 0.16, 0.17), light)
	# 台基
	draw_rect(Rect2(cx - 136.0, 544.0, 272.0, 12.0), stone)
	draw_rect(Rect2(cx - 150.0, 552.0, 300.0, 8.0), _col(stone, 0.8))
	# 四柱
	for sx in [-98.0, -34.0, 34.0, 98.0]:
		draw_rect(Rect2(cx + sx - 5.5, 448.0, 11.0, 96.0), wood)
		draw_rect(Rect2(cx + sx - 8.0, 540.0, 16.0, 6.0), _col(stone, 1.1))
	# 美人靠（栏杆 / 长凳）
	draw_line(Vector2(cx - 98.0, 520.0), Vector2(cx - 34.0, 520.0), wood, 4.0, true)
	draw_line(Vector2(cx + 34.0, 520.0), Vector2(cx + 98.0, 520.0), wood, 4.0, true)
	draw_line(Vector2(cx - 98.0, 530.0), Vector2(cx + 98.0, 530.0), _col(wood, 1.3), 3.0, true)
	for k in 5:
		draw_line(Vector2(cx - 92.0 + float(k) * 46.0, 520.0), Vector2(cx - 92.0 + float(k) * 46.0, 530.0), _col(wood, 1.2), 2.0, true)
	# 重檐
	_roof(cx, 448.0, 140.0, 30.0, roof, _col(roof, 1.6), 13.0)
	draw_rect(Rect2(cx - 88.0, 408.0, 176.0, 14.0), wood)
	_roof(cx, 408.0, 98.0, 26.0, roof, _col(roof, 1.6), 12.0)
	draw_line(Vector2(cx, 380.0), Vector2(cx, 396.0), _col(roof, 1.8), 3.0, true)
	draw_circle(Vector2(cx, 378.0), 5.0, _col(acc2, 0.85))
	# 石碑
	draw_rect(Rect2(cx + 168.0, 492.0, 30.0, 60.0), _col(stone, 1.05))
	draw_circle(Vector2(cx + 183.0, 492.0), 15.0, _col(stone, 1.05))
	draw_rect(Rect2(cx + 162.0, 550.0, 42.0, 8.0), _col(stone, 0.85))
	for k in 3:
		draw_line(Vector2(cx + 177.0, 504.0 + float(k) * 12.0), Vector2(cx + 189.0, 504.0 + float(k) * 12.0), Color(0.12, 0.13, 0.14, 0.6), 2.0, true)

## 5 战鼓城关：城墙垛口、城门、城楼、战旗、大鼓、火盆
func _lm_fortress(cx: float, light: float, acc: Color, acc2: Color) -> void:
	var wall := _col(Color(0.19, 0.12, 0.11), light)
	var wall_hi := _col(Color(0.28, 0.18, 0.15), light)
	var roof := _col(Color(0.10, 0.085, 0.095), light)
	var red := _col(Color(0.34, 0.11, 0.10), light)
	# 城墙
	draw_rect(Rect2(cx - 380.0, 440.0, 760.0, 118.0), wall)
	for k in 15:
		draw_rect(Rect2(cx - 380.0 + float(k) * 52.0, 424.0, 28.0, 18.0), wall)
	# 墙砖线
	for k in 4:
		draw_line(Vector2(cx - 380.0, 462.0 + float(k) * 22.0), Vector2(cx + 380.0, 462.0 + float(k) * 22.0), Color(0, 0, 0, 0.22), 1.6)
	# 城门洞
	draw_rect(Rect2(cx - 40.0, 480.0, 80.0, 80.0), Color(0.035, 0.025, 0.025, 0.97))
	draw_circle(Vector2(cx, 480.0), 40.0, Color(0.035, 0.025, 0.025, 0.97))
	draw_arc(Vector2(cx, 480.0), 44.0, PI, TAU, 18, wall_hi, 4.0, true)
	# 城楼（两层）
	draw_rect(Rect2(cx - 108.0, 420.0, 216.0, 20.0), wall_hi)
	draw_rect(Rect2(cx - 84.0, 372.0, 168.0, 50.0), red)
	for k in 5:
		draw_rect(Rect2(cx - 66.0 + float(k) * 33.0, 384.0, 14.0, 22.0), Color(acc.r, acc.g, acc.b, 0.30 + 0.16 * sin(mt * 6.0 + float(k))))
	_roof(cx, 372.0, 124.0, 24.0, roof, _col(acc, 0.8), 12.0)
	draw_rect(Rect2(cx - 52.0, 340.0, 104.0, 34.0), red)
	draw_rect(Rect2(cx - 34.0, 348.0, 68.0, 18.0), _col(acc, 0.35, 0.85))
	_roof(cx, 340.0, 88.0, 22.0, roof, _col(acc, 0.8), 11.0)
	draw_line(Vector2(cx, 318.0), Vector2(cx, 300.0), _col(acc2, 1.0), 3.0, true)
	draw_circle(Vector2(cx, 298.0), 5.0, acc2)
	# 城楼檐下灯
	_lantern(cx - 74.0, 400.0, 8.0, acc, acc2, 0.5)
	_lantern(cx + 74.0, 400.0, 8.0, acc, acc2, 2.6)
	# 战旗
	_flag(cx - 214.0, 552.0, 206.0, Color(acc.r, acc.g, acc.b, 0.92), acc2, 0.3, 64.0)
	_flag(cx + 214.0, 552.0, 206.0, Color(acc.r, acc.g, acc.b, 0.92), acc2, 2.0, 64.0)
	# 火盆
	_brazier(cx - 128.0, 556.0, 1.0, acc, acc2, 1.1)
	_brazier(cx + 128.0, 556.0, 1.0, acc, acc2, 2.8)
	# 战鼓（大鼓 + 鼓架 + 震动）
	_war_drum(cx - 268.0, 552.0, 1.05, light, acc, acc2, 0.0)
	_war_drum(cx + 268.0, 552.0, 1.05, light, acc, acc2, 1.9)

func _war_drum(cx: float, base_y: float, sc: float, light: float, acc: Color, acc2: Color, ph: float) -> void:
	var pulse := absf(sin(mt * 3.6 + ph))
	# 鼓架
	draw_line(Vector2(cx - 30.0 * sc, base_y), Vector2(cx - 16.0 * sc, base_y - 46.0 * sc), Color(0.12, 0.09, 0.08, 0.95), 4.0 * sc, true)
	draw_line(Vector2(cx + 30.0 * sc, base_y), Vector2(cx + 16.0 * sc, base_y - 46.0 * sc), Color(0.12, 0.09, 0.08, 0.95), 4.0 * sc, true)
	draw_line(Vector2(cx - 26.0 * sc, base_y - 20.0 * sc), Vector2(cx + 26.0 * sc, base_y - 20.0 * sc), Color(0.12, 0.09, 0.08, 0.95), 3.0 * sc, true)
	var c := Vector2(cx, base_y - 52.0 * sc)
	# 鼓身
	draw_circle(c, 34.0 * sc, _col(Color(0.52, 0.34, 0.20), light))
	draw_circle(c, 30.0 * sc, _col(Color(0.66, 0.48, 0.30), light))
	# 鼓面（皮）
	draw_circle(c, 24.0 * sc, _col(Color(0.86, 0.76, 0.62), light))
	draw_arc(c, 24.0 * sc, 0.0, TAU, 24, Color(0.20, 0.12, 0.08, 0.9), 2.4 * sc, true)
	for k in 8:
		var a := TAU * float(k) / 8.0 + 0.2
		draw_circle(c + Vector2(cos(a), sin(a)) * 27.0 * sc, 1.8 * sc, Color(0.20, 0.12, 0.08, 0.85))
	# 鼓槌（两根）
	draw_line(c + Vector2(-12, 6) * sc, c + Vector2(10, -24) * sc, Color(0.28, 0.20, 0.14, 0.95), 2.6 * sc, true)
	draw_line(c + Vector2(12, 6) * sc, c + Vector2(-10, -24) * sc, Color(0.28, 0.20, 0.14, 0.95), 2.6 * sc, true)
	# 震动：向外扩散的光环
	for k in 3:
		var rr := (30.0 + float(k) * 16.0 + pulse * 12.0) * sc
		draw_arc(c, rr, 0.0, TAU, 20, Color(acc.r, acc.g, acc.b, 0.30 * pulse * (1.0 - float(k) * 0.28)), 2.4, true)
	draw_circle(c, 8.0 * sc, Color(acc2.r, acc2.g, acc2.b, 0.30 * pulse))

## 6 东瀛回响：富士山、三座鸟居、石灯笼、樱树
func _lm_torii(cx: float, light: float, acc: Color, acc2: Color, e: Dictionary) -> void:
	# 富士山
	var fuji_col := (e["m1"] as Color).lerp(Color(0.40, 0.42, 0.62), 0.45)
	var summit := Vector2(cx + 20.0, 236.0)
	var base_y := 476.0
	draw_colored_polygon(PackedVector2Array([
		Vector2(cx - 300.0, base_y), Vector2(cx - 24.0, summit.y + 18.0), Vector2(cx + 20.0, summit.y),
		Vector2(cx + 66.0, summit.y + 20.0), Vector2(cx + 344.0, base_y),
	]), Color(fuji_col.r, fuji_col.g, fuji_col.b, 0.95))
	# 雪顶
	var snow := Color(acc2.r, acc2.g, acc2.b, 0.92)
	draw_colored_polygon(PackedVector2Array([
		Vector2(cx + 20.0, summit.y), Vector2(cx + 66.0, summit.y + 20.0),
		Vector2(cx + 100.0, summit.y + 72.0), Vector2(cx + 64.0, summit.y + 52.0), Vector2(cx + 40.0, summit.y + 82.0),
		Vector2(cx + 12.0, summit.y + 48.0), Vector2(cx - 16.0, summit.y + 70.0), Vector2(cx - 24.0, summit.y + 18.0),
	]), snow)
	# 山脚薄雾
	_ellipse(Vector2(cx + 20.0, 478.0), 380.0, 22.0, 0.0, Color(acc2.r, acc2.g, acc2.b, 0.16), 24)
	# 三座鸟居（近大远小）
	var verm := _col(Color(0.80, 0.24, 0.18), light)
	var dark := _col(Color(0.10, 0.09, 0.11), light)
	_torii(cx - 196.0, 548.0, 0.62, verm, dark, acc2)
	_torii(cx + 172.0, 552.0, 0.80, verm, dark, acc2)
	_torii(cx - 20.0, 556.0, 1.0, verm, dark, acc2)
	# 石灯笼
	_stone_lantern(cx - 286.0, 556.0, 1.0, _col(Color(0.34, 0.34, 0.36), light), acc2)
	_stone_lantern(cx + 290.0, 556.0, 0.9, _col(Color(0.34, 0.34, 0.36), light), acc2)
	# 樱树
	_blossom_tree(cx + 268.0, 550.0, 0.84, _col(Color(0.18, 0.12, 0.14), light),
		Color(0.98, 0.78, 0.84, 0.9), Color(1.0, 0.90, 0.93, 0.9), 1.2)

func _torii(cx: float, base_y: float, sc: float, col: Color, dark: Color, acc2: Color) -> void:
	var lean := 10.0 * sc
	# 两根柱子（略微内倾）
	draw_line(Vector2(cx - 62.0 * sc, base_y), Vector2(cx - 50.0 * sc, base_y - 190.0 * sc), col, 10.0 * sc, true)
	draw_line(Vector2(cx + 62.0 * sc, base_y), Vector2(cx + 50.0 * sc, base_y - 190.0 * sc), col, 10.0 * sc, true)
	draw_rect(Rect2(cx - 72.0 * sc, base_y - 12.0 * sc, 20.0 * sc, 12.0 * sc), dark)
	draw_rect(Rect2(cx + 52.0 * sc, base_y - 12.0 * sc, 20.0 * sc, 12.0 * sc), dark)
	# 贯（下横梁）
	draw_line(Vector2(cx - 74.0 * sc, base_y - 142.0 * sc), Vector2(cx + 74.0 * sc, base_y - 142.0 * sc), col, 10.0 * sc, true)
	# 额束 + 匾
	draw_rect(Rect2(cx - 8.0 * sc, base_y - 172.0 * sc, 16.0 * sc, 30.0 * sc), dark)
	draw_rect(Rect2(cx - 14.0 * sc, base_y - 168.0 * sc, 28.0 * sc, 20.0 * sc), _col(acc2, 0.85, 0.9))
	# 笠木（顶梁，两端上翘）
	var top_y := base_y - 190.0 * sc
	draw_colored_polygon(PackedVector2Array([
		Vector2(cx - 96.0 * sc, top_y - 8.0 * sc), Vector2(cx - 76.0 * sc, top_y - 18.0 * sc),
		Vector2(cx + 76.0 * sc, top_y - 18.0 * sc), Vector2(cx + 96.0 * sc, top_y - 8.0 * sc),
		Vector2(cx + 92.0 * sc, top_y + 2.0 * sc), Vector2(cx - 92.0 * sc, top_y + 2.0 * sc),
	]), dark)
	draw_line(Vector2(cx - 92.0 * sc, top_y - 1.0 * sc), Vector2(cx + 92.0 * sc, top_y - 1.0 * sc), Color(col.r, col.g, col.b, 0.9), 3.0 * sc, true)
	# 注连绳
	var rope := PackedVector2Array()
	for k in 9:
		var f := float(k) / 8.0
		rope.append(Vector2(cx - 66.0 * sc + 132.0 * sc * f, base_y - 146.0 * sc + sin(f * PI) * 10.0 * sc))
	draw_polyline(rope, Color(0.86, 0.80, 0.62, 0.85), 3.0 * sc, true)
	# 纸垂
	for k in 3:
		var fx2 := cx - 36.0 * sc + float(k) * 36.0 * sc
		draw_line(Vector2(fx2, base_y - 140.0 * sc), Vector2(fx2 + 4.0 * sc, base_y - 122.0 * sc), Color(0.95, 0.95, 0.92, 0.85), 2.4 * sc, true)

## 7 神州灯火：红墙大殿 + 重檐 + 成串红灯笼
func _lm_palace(cx: float, light: float, acc: Color, acc2: Color) -> void:
	var red := _col(Color(0.50, 0.12, 0.11), light)
	var red_dk := _col(Color(0.38, 0.09, 0.09), light)
	var roof := _col(Color(0.11, 0.15, 0.17), light)
	var stone := _col(Color(0.36, 0.34, 0.33), light)
	# 台基
	draw_rect(Rect2(cx - 336.0, 540.0, 672.0, 18.0), stone)
	draw_rect(Rect2(cx - 352.0, 552.0, 704.0, 8.0), _col(stone, 0.75))
	# 两侧红墙
	draw_rect(Rect2(cx - 336.0, 484.0, 190.0, 58.0), red_dk)
	draw_rect(Rect2(cx + 146.0, 484.0, 190.0, 58.0), red_dk)
	draw_rect(Rect2(cx - 344.0, 476.0, 206.0, 12.0), roof)
	draw_rect(Rect2(cx + 138.0, 476.0, 206.0, 12.0), roof)
	# 丹陛（台阶）
	for k in 4:
		var sw := 62.0 + float(k) * 11.0
		draw_rect(Rect2(cx - sw, 528.0 + float(k) * 6.0, sw * 2.0, 6.0), _col(stone, 0.92 + float(k) * 0.04))
	# 大殿墙身
	draw_rect(Rect2(cx - 150.0, 422.0, 300.0, 120.0), red)
	for k in 7:
		var px := cx - 150.0 + float(k) * 50.0
		draw_rect(Rect2(px - 6.0, 422.0, 12.0, 120.0), _col(red, 1.32))
	# 中门 + 窗
	draw_rect(Rect2(cx - 28.0, 462.0, 56.0, 80.0), Color(0.09, 0.04, 0.04, 0.92))
	for r in 3:
		for c2 in 3:
			draw_circle(Vector2(cx - 16.0 + float(c2) * 16.0, 476.0 + float(r) * 18.0), 2.6, Color(acc2.r, acc2.g, acc2.b, 0.8))
	for wx in [-104.0, -66.0, 66.0, 104.0]:
		draw_rect(Rect2(cx + wx - 13.0, 452.0, 26.0, 34.0), Color(acc2.r, acc2.g, acc2.b, 0.34 + 0.14 * sin(mt * 2.2 + wx)))
		draw_line(Vector2(cx + wx, 452.0), Vector2(cx + wx, 486.0), _col(red, 0.6, 0.7), 2.0, true)
		draw_line(Vector2(cx + wx - 13.0, 469.0), Vector2(cx + wx + 13.0, 469.0), _col(red, 0.6, 0.7), 2.0, true)
	# 重檐
	_roof(cx, 422.0, 196.0, 34.0, roof, _col(acc2, 1.0), 15.0)
	draw_rect(Rect2(cx - 96.0, 348.0, 192.0, 42.0), red)
	draw_rect(Rect2(cx - 24.0, 356.0, 48.0, 16.0), _col(acc2, 0.35, 0.85))
	_roof(cx, 348.0, 142.0, 36.0, roof, _col(acc2, 1.0), 15.0)
	# 正脊宝顶
	draw_line(Vector2(cx - 86.0, 314.0), Vector2(cx + 86.0, 314.0), _col(acc2, 1.0, 0.9), 3.0, true)
	draw_circle(Vector2(cx - 86.0, 311.0), 5.0, acc2)
	draw_circle(Vector2(cx + 86.0, 311.0), 5.0, acc2)
	draw_circle(Vector2(cx, 306.0), 7.0, Color(acc2.r, acc2.g, acc2.b, 0.95))
	# 檐下成串红灯笼
	for k in 7:
		var lx := cx - 162.0 + float(k) * 54.0
		var drop := 26.0 + 8.0 * absf(sin(float(k) * 1.3))
		draw_line(Vector2(lx, 428.0), Vector2(lx, 428.0 + drop), Color(0.2, 0.1, 0.08, 0.9), 2.0, true)
		_lantern(lx, 428.0 + drop + 10.0, 11.0, acc, acc2, float(k) * 0.9)
	# 两侧高杆灯笼
	for sxx in [-286.0, 286.0]:
		draw_line(Vector2(cx + sxx, 552.0), Vector2(cx + sxx, 420.0), Color(0.16, 0.12, 0.11, 0.95), 4.0, true)
		draw_line(Vector2(cx + sxx, 424.0), Vector2(cx + sxx - 22.0 * signf(sxx), 424.0), Color(0.16, 0.12, 0.11, 0.95), 3.0, true)
		_lantern(cx + sxx - 26.0 * signf(sxx), 442.0, 13.0, acc, acc2, sxx * 0.01)

## 8 幻舞：湖面、旋转法阵、浮灯光球、光柱
func _lm_lake(cx: float, light: float, acc: Color, acc2: Color) -> void:
	# 湖面
	var lake := _col(Color(0.10, 0.08, 0.28), light)
	draw_rect(Rect2(cx - 360.0, 492.0, 720.0, 68.0), Color(lake.r, lake.g, lake.b, 0.92))
	_ellipse(Vector2(cx - 360.0, 526.0), 26.0, 34.0, 0.0, Color(lake.r, lake.g, lake.b, 0.92), 16)
	_ellipse(Vector2(cx + 360.0, 526.0), 26.0, 34.0, 0.0, Color(lake.r, lake.g, lake.b, 0.92), 16)
	# 湖面波光
	for k in 12:
		var wx := cx - 320.0 + float(k) * 58.0 + sin(mt * 1.2 + float(k)) * 14.0
		var wy := 502.0 + float(k % 4) * 14.0
		draw_line(Vector2(wx - 18.0, wy), Vector2(wx + 18.0, wy), Color(acc.r, acc.g, acc.b, 0.16 + 0.10 * sin(mt * 1.6 + float(k))), 2.0, true)
	# 光柱
	for k in 3:
		var bx := cx - 90.0 + float(k) * 90.0
		draw_colored_polygon(PackedVector2Array([
			Vector2(bx - 26.0, 520.0), Vector2(bx - 70.0, 250.0), Vector2(bx + 70.0, 250.0), Vector2(bx + 26.0, 520.0),
		]), Color(acc.r, acc.g, acc.b, 0.045 + 0.02 * sin(mt * 1.3 + float(k))))
	# 法阵中心
	var c := Vector2(cx, 524.0)
	var pulse := 0.5 + 0.5 * sin(mt * 2.2)
	draw_circle(c, 60.0 + pulse * 12.0, Color(acc.r, acc.g, acc.b, 0.07))
	draw_circle(c, 34.0, Color(acc.r, acc.g, acc.b, 0.16))
	draw_circle(c, 15.0 + pulse * 3.0, Color(0.92, 0.98, 1.0, 0.9))
	# 外环（顺时针转）
	var rot1 := mt * 0.8
	for k in 2:
		var rr := 186.0 - float(k) * 20.0
		_ring_poly(c, rr, rr * 0.20, 40, Color(acc.r, acc.g, acc.b, 0.55 + 0.2 * float(k)), 3.2)
		for t2 in 12:
			var a := rot1 + TAU * float(t2) / 12.0
			var p1 := Vector2(cos(a) * rr, sin(a) * rr * 0.20) + c
			var p2 := Vector2(cos(a) * (rr + 14.0), sin(a) * (rr + 14.0) * 0.20) + c
			draw_line(p1, p2, Color(acc.r, acc.g, acc.b, 0.8), 2.6, true)
	# 内环（逆时针转，accent2）
	var rot2 := -mt * 1.1
	_ring_poly(c, 122.0, 26.0, 36, Color(acc2.r, acc2.g, acc2.b, 0.7), 3.0)
	for t3 in 8:
		var a2 := rot2 + TAU * float(t3) / 8.0
		var q := Vector2(cos(a2) * 122.0, sin(a2) * 26.0) + c
		draw_circle(q, 5.0, Color(acc2.r, acc2.g, acc2.b, 0.9))
	# 环绕光球
	for k in 4:
		var a3 := mt * 1.25 + TAU * float(k) / 4.0
		var q2 := Vector2(cos(a3) * 152.0, sin(a3) * 30.0) + c + Vector2(0, -10.0 - 6.0 * sin(mt * 2.0 + float(k)))
		draw_circle(q2, 22.0, Color(acc2.r, acc2.g, acc2.b, 0.10))
		draw_circle(q2, 10.0, Color(acc2.r, acc2.g, acc2.b, 0.30))
		draw_circle(q2, 4.6, Color(1.0, 0.95, 1.0, 0.95))
	# 浮空灯球
	for k in 5:
		var fx := cx - 236.0 + float(k) * 118.0
		var fy := 372.0 - float(k % 2) * 38.0 + sin(mt * 1.4 + float(k) * 1.3) * 12.0
		_lantern(fx, fy, 12.0, acc, acc2 if k % 2 == 0 else acc, float(k) * 1.1)

func _ring_poly(c: Vector2, rx: float, ry: float, segs: int, col: Color, width: float) -> void:
	var pts := PackedVector2Array()
	for i in segs + 1:
		var a := TAU * float(i) / float(segs)
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	draw_polyline(pts, col, width, true)

## 9 余烬消逝：倾斜残塔、断柱、碎石、残灯
func _lm_ruins(cx: float, light: float, acc: Color, acc2: Color) -> void:
	var stone := _col(Color(0.22, 0.22, 0.26), light)
	var stone_hi := _col(Color(0.34, 0.35, 0.40), light)
	var roof := _col(Color(0.15, 0.15, 0.19), light)
	# 残塔（向左倾，顶部残破）
	var tilt := -0.10
	var base_y := 554.0
	for i in 3:
		var ww := 94.0 - float(i) * 15.0
		var hh := 46.0 - float(i) * 4.0
		var ox := cx + sin(tilt) * float(i) * 62.0
		var yb := base_y - float(i) * 60.0
		draw_rect(Rect2(ox - ww * 0.5, yb - hh, ww, hh), stone)
		if i < 2:
			_roof(ox, yb - hh, ww * 0.5 + 18.0, 15.0, roof, stone_hi, 10.0)
	# 顶部残墙（锯齿）
	draw_colored_polygon(PackedVector2Array([
		Vector2(cx - 40.0, 374.0), Vector2(cx - 40.0, 344.0), Vector2(cx - 20.0, 356.0), Vector2(cx - 4.0, 328.0),
		Vector2(cx + 16.0, 352.0), Vector2(cx + 34.0, 338.0), Vector2(cx + 36.0, 374.0),
	]), stone)
	# 残塔上的小窗（微光将熄）
	draw_rect(Rect2(cx - 12.0, 420.0, 16.0, 24.0), Color(acc.r, acc.g, acc.b, 0.20 + 0.10 * sin(mt * 2.0)))
	# 断柱
	for k in 4:
		var px := cx - 236.0 + float(k) * 138.0
		if absf(px - cx) < 64.0:
			px += 96.0
		var hh2 := 42.0 + float((k * 37) % 52)
		draw_rect(Rect2(px - 9.0, 552.0 - hh2, 18.0, hh2), stone)
		draw_colored_polygon(PackedVector2Array([
			Vector2(px - 9.0, 552.0 - hh2), Vector2(px - 2.0, 552.0 - hh2 - 9.0),
			Vector2(px + 5.0, 552.0 - hh2 - 2.0), Vector2(px + 9.0, 552.0 - hh2 - 10.0), Vector2(px + 9.0, 552.0 - hh2),
		]), stone)
		draw_line(Vector2(px - 6.0, 552.0 - hh2 + 6.0), Vector2(px - 6.0, 548.0), stone_hi, 2.0, true)
	# 倒塌的石块
	for k in 7:
		var rx := cx - 300.0 + float(k) * 100.0 + sin(float(k) * 1.9) * 14.0
		_ellipse(Vector2(rx, 566.0 + 4.0 * sin(float(k) * 2.4)), 16.0 + float(k % 3) * 6.0, 7.0, 0.0, _col(stone, 0.9), 8)
	# 残破灯杆
	draw_line(Vector2(cx + 262.0, 552.0), Vector2(cx + 256.0, 420.0), Color(0.16, 0.16, 0.19, 0.95), 4.0, true)
	draw_line(Vector2(cx + 256.0, 424.0), Vector2(cx + 236.0, 430.0), Color(0.16, 0.16, 0.19, 0.95), 3.0, true)
	var fl := 0.28 + 0.16 * sin(mt * 3.0)
	draw_circle(Vector2(cx + 232.0, 442.0), 20.0, Color(acc.r, acc.g, acc.b, 0.08 * fl))
	_ellipse(Vector2(cx + 232.0, 442.0), 9.0, 11.0, 0.0, _col(Color(0.24, 0.24, 0.28), 1.0), 12)
	draw_circle(Vector2(cx + 232.0, 442.0), 3.4, Color(acc.r, acc.g, acc.b, fl))

## 10 呼吸之灵：巨大的坐佛 / 山灵剪影随呼吸起伏 + 背光 + 供案香烟
func _lm_spirit(cx: float, light: float, acc: Color, acc2: Color) -> void:
	var br := sin(mt * 0.62)          # 呼吸
	var body := _col(Color(0.11, 0.22, 0.24), light)
	var body_hi := _col(Color(0.17, 0.32, 0.33), light)
	var dark := _col(Color(0.06, 0.12, 0.13), light)
	# 背光
	_ellipse(Vector2(cx, 430.0), 212.0 + br * 4.0, 252.0, 0.0, Color(acc.r, acc.g, acc.b, 0.055 + 0.02 * br), 28)
	for k in 4:
		var rr := 78.0 + float(k) * 26.0 + br * (3.0 + float(k))
		_ring_poly(Vector2(cx, 336.0 - br * 5.0), rr * 0.86, rr, 32, Color(acc.r, acc.g, acc.b, (0.26 - float(k) * 0.05) * (0.8 + 0.2 * br) * 0.7), 2.4)
	# 莲座
	_ellipse(Vector2(cx, 548.0), 196.0, 32.0, 0.0, body, 22)
	for k in 7:
		var a := PI + PI * (float(k) + 0.5) / 7.0
		var px := cx + cos(a) * 170.0
		var py := 544.0 + sin(a) * 12.0
		_ellipse(Vector2(px, py), 30.0, 14.0, a + PI * 0.5, body_hi, 12)
	_ellipse(Vector2(cx, 532.0), 168.0, 20.0, 0.0, _col(body, 1.12), 20)
	# 盘坐的腿 / 膝
	_ellipse(Vector2(cx - 128.0, 514.0), 66.0, 30.0, -0.15, body, 16)
	_ellipse(Vector2(cx + 128.0, 514.0), 66.0, 30.0, 0.15, body, 16)
	# 身体（随呼吸轻微起伏）
	var dy := -br * 4.5
	draw_colored_polygon(PackedVector2Array([
		Vector2(cx - 132.0, 548.0 + dy * 0.4), Vector2(cx - 98.0, 400.0 + dy), Vector2(cx - 44.0, 378.0 + dy),
		Vector2(cx + 44.0, 378.0 + dy), Vector2(cx + 98.0, 400.0 + dy), Vector2(cx + 132.0, 548.0 + dy * 0.4),
	]), body)
	_ellipse(Vector2(cx, 396.0 + dy), 114.0, 28.0, 0.0, body, 18)
	# 袈裟褶（斜披）
	draw_line(Vector2(cx - 70.0, 404.0 + dy), Vector2(cx + 78.0, 506.0 + dy * 0.5), Color(body_hi.r, body_hi.g, body_hi.b, 0.65), 4.0, true)
	draw_line(Vector2(cx - 44.0, 398.0 + dy), Vector2(cx + 104.0, 494.0 + dy * 0.5), Color(body_hi.r, body_hi.g, body_hi.b, 0.45), 3.0, true)
	# 双手叠放腹前
	_ellipse(Vector2(cx, 492.0 + dy * 0.7), 46.0, 13.0, 0.0, body_hi, 14)
	_ellipse(Vector2(cx, 484.0 + dy * 0.7), 30.0, 9.0, 0.0, _col(body, 1.2), 12)
	# 头 + 肉髻 + 耳朵
	var hy := 320.0 + dy * 1.15
	draw_circle(Vector2(cx - 46.0, hy + 12.0), 11.0, body)
	draw_circle(Vector2(cx + 46.0, hy + 12.0), 11.0, body)
	draw_circle(Vector2(cx, hy), 46.0, body)
	draw_circle(Vector2(cx, hy - 50.0), 15.0, body_hi)
	# 闭目 + 嘴 + 白毫
	var fx := acc2
	draw_arc(Vector2(cx - 17.0, hy - 2.0), 9.0, 0.15, PI - 0.15, 8, Color(dark.r, dark.g, dark.b, 0.9), 2.6, true)
	draw_arc(Vector2(cx + 17.0, hy - 2.0), 9.0, 0.15, PI - 0.15, 8, Color(dark.r, dark.g, dark.b, 0.9), 2.6, true)
	draw_arc(Vector2(cx, hy + 16.0), 10.0, 0.25, PI - 0.25, 8, Color(dark.r, dark.g, dark.b, 0.85), 2.4, true)
	draw_circle(Vector2(cx, hy - 10.0), 3.4, Color(fx.r, fx.g, fx.b, 0.85 + 0.15 * br))
	# 身上飘过的浮雾
	_ellipse(Vector2(cx - 40.0 + sin(mt * 0.3) * 30.0, 430.0), 150.0, 20.0, 0.0, Color(acc2.r, acc2.g, acc2.b, 0.07), 20)
	_ellipse(Vector2(cx + 50.0 - sin(mt * 0.25) * 30.0, 500.0), 170.0, 18.0, 0.0, Color(acc2.r, acc2.g, acc2.b, 0.07), 20)
	# 两侧静修小树
	_tree(cx - 300.0, 552.0, 0.8, dark, _col(Color(0.10, 0.20, 0.20), light), 0.6)
	_tree(cx + 300.0, 552.0, 0.72, dark, _col(Color(0.10, 0.20, 0.20), light), 2.4)
	# 供案 + 香烟
	draw_rect(Rect2(cx - 38.0, 548.0, 76.0, 10.0), dark)
	draw_rect(Rect2(cx - 30.0, 542.0, 12.0, 10.0), body_hi)
	draw_rect(Rect2(cx - 12.0, 536.0, 24.0, 14.0), _col(Color(0.30, 0.26, 0.20), light))
	for k in 3:
		var sx := cx - 6.0 + float(k) * 6.0
		var pts := PackedVector2Array()
		for j in 7:
			var f := float(j) / 6.0
			pts.append(Vector2(sx + sin(mt * 1.3 + f * 5.0 + float(k) * 1.7) * 6.0 * f, 534.0 - f * 54.0))
		draw_polyline(pts, Color(0.86, 0.92, 0.90, 0.30 * (1.0 - 0.3)), 2.2, true)

## 11 双生文化：左和风（富士 + 鸟居 + 樱 + 石灯），右中华（红墙 + 宝塔 + 灯笼），中线光带
func _lm_duo(cx: float, light: float, acc: Color, acc2: Color, e: Dictionary) -> void:
	var verm := acc
	var red := _col(Color(0.48, 0.12, 0.11), light)
	var roof := _col(Color(0.11, 0.14, 0.17), light)
	var stone := _col(Color(0.34, 0.34, 0.36), light)
	# 中线光带（波浪飘带）
	var ribbon := PackedVector2Array()
	for k in 26:
		var f := float(k) / 25.0
		ribbon.append(Vector2(cx + sin(f * 7.0 + mt * 1.4) * 20.0, 30.0 + f * (552.0 - 30.0)))
	draw_polyline(ribbon, Color(acc2.r * 0.5 + 0.5, acc2.g * 0.5 + 0.5, acc2.b * 0.5 + 0.5, 0.35), 9.0, true)
	draw_polyline(ribbon, Color(1.0, 0.97, 0.92, 0.85), 3.0, true)
	# 左：富士
	var fuji := (e["m1"] as Color).lerp(Color(0.42, 0.44, 0.64), 0.55)
	draw_colored_polygon(PackedVector2Array([
		Vector2(cx - 330.0, 492.0), Vector2(cx - 196.0, 320.0), Vector2(cx - 190.0, 318.0),
		Vector2(cx - 186.0, 320.0), Vector2(cx - 56.0, 492.0),
	]), Color(fuji.r, fuji.g, fuji.b, 0.92))
	draw_colored_polygon(PackedVector2Array([
		Vector2(cx - 196.0, 320.0), Vector2(cx - 186.0, 320.0), Vector2(cx - 170.0, 352.0),
		Vector2(cx - 188.0, 342.0), Vector2(cx - 206.0, 360.0),
	]), Color(0.96, 0.95, 0.97, 0.9))
	# 左：鸟居 + 石灯 + 樱
	_torii(cx - 118.0, 554.0, 0.74, verm, _col(Color(0.10, 0.09, 0.11), light), acc2)
	_stone_lantern(cx - 46.0, 554.0, 0.72, stone, acc2)
	_blossom_tree(cx - 268.0, 552.0, 0.80, _col(Color(0.18, 0.12, 0.14), light), Color(0.98, 0.76, 0.82, 0.9), Color(1.0, 0.90, 0.93, 0.9), 0.7)
	# 右：红墙
	draw_rect(Rect2(cx + 56.0, 492.0, 270.0, 62.0), red)
	draw_rect(Rect2(cx + 48.0, 484.0, 286.0, 12.0), roof)
	for k in 4:
		draw_rect(Rect2(cx + 84.0 + float(k) * 66.0, 508.0, 30.0, 26.0), Color(acc2.r, acc2.g, acc2.b, 0.28 + 0.14 * sin(mt * 2.4 + float(k))))
	# 右：宝塔
	_pagoda(cx + 128.0, 554.0, 0.86, red, roof, _col(acc2, 1.0), acc2, 3, 0.9)
	# 右：灯笼高杆 + 串灯
	draw_line(Vector2(cx + 286.0, 554.0), Vector2(cx + 286.0, 420.0), Color(0.16, 0.12, 0.11, 0.95), 4.0, true)
	draw_line(Vector2(cx + 286.0, 424.0), Vector2(cx + 240.0, 424.0), Color(0.16, 0.12, 0.11, 0.95), 3.0, true)
	_lantern(cx + 246.0, 444.0, 13.0, acc2, Color(1.0, 0.9, 0.7), 0.8)
	for k in 3:
		_lantern(cx + 92.0 + float(k) * 62.0, 502.0, 8.0, acc2, Color(1.0, 0.9, 0.7), float(k) * 1.4)

## 12 东方帝国：巨型四层宫殿 + 两侧阙楼 + 红墙 + 华表 + 成排龙旗 + 火盆
func _lm_empire(cx: float, light: float, acc: Color, acc2: Color) -> void:
	var red := _col(Color(0.52, 0.13, 0.11), light)
	var red_dk := _col(Color(0.40, 0.10, 0.09), light)
	var roof := _col(Color(0.10, 0.12, 0.16), light)
	var stone := _col(Color(0.46, 0.38, 0.32), light)
	# 发光地平线光晕
	_ellipse(Vector2(cx, 540.0), 460.0, 60.0, 0.0, Color(acc.r, acc.g, acc.b, 0.12), 26)
	# 两侧红墙
	draw_rect(Rect2(cx - 380.0, 496.0, 260.0, 58.0), red_dk)
	draw_rect(Rect2(cx + 120.0, 496.0, 260.0, 58.0), red_dk)
	draw_rect(Rect2(cx - 388.0, 488.0, 276.0, 12.0), roof)
	draw_rect(Rect2(cx + 112.0, 488.0, 276.0, 12.0), roof)
	draw_line(Vector2(cx - 388.0, 488.0), Vector2(cx - 112.0, 488.0), Color(acc.r, acc.g, acc.b, 0.8), 2.4, true)
	draw_line(Vector2(cx + 112.0, 488.0), Vector2(cx + 388.0, 488.0), Color(acc.r, acc.g, acc.b, 0.8), 2.4, true)
	# 侧阙楼（两座）
	_pagoda(cx - 258.0, 552.0, 0.92, red, roof, _col(acc, 1.0), acc, 2, 0.95, 0.16)
	_pagoda(cx + 258.0, 552.0, 0.92, red, roof, _col(acc, 1.0), acc, 2, 0.95, 0.16)
	# 长阶
	for k in 5:
		var sw := 54.0 + float(k) * 14.0
		draw_rect(Rect2(cx - sw, 504.0 + float(k) * 10.0, sw * 2.0, 10.0), _col(stone, 0.9 + float(k) * 0.035))
		draw_line(Vector2(cx - sw, 504.0 + float(k) * 10.0), Vector2(cx + sw, 504.0 + float(k) * 10.0), Color(1, 1, 1, 0.14), 1.6)
	# 主殿（四层塔式大殿）
	_pagoda(cx, 504.0, 1.62, red, roof, _col(acc, 1.05), acc, 4, 1.0, 0.10)
	# 华表（两根）
	for sxx in [-150.0, 150.0]:
		var hx: float = cx + float(sxx)
		draw_rect(Rect2(hx - 6.0, 398.0, 12.0, 154.0), stone)
		draw_rect(Rect2(hx - 12.0, 546.0, 24.0, 8.0), _col(stone, 0.82))
		# 云板
		draw_colored_polygon(PackedVector2Array([
			Vector2(hx - 30.0, 420.0), Vector2(hx - 18.0, 410.0), Vector2(hx - 6.0, 418.0),
			Vector2(hx + 6.0, 418.0), Vector2(hx + 18.0, 410.0), Vector2(hx + 30.0, 420.0), Vector2(hx + 10.0, 428.0), Vector2(hx - 10.0, 428.0),
		]), _col(stone, 1.12))
		# 承露盘 + 小兽 + 光点
		draw_circle(Vector2(hx, 396.0), 10.0, _col(stone, 1.15))
		draw_circle(Vector2(hx, 380.0), 6.0, Color(acc.r, acc.g, acc.b, 0.85 + 0.15 * sin(mt * 3.0 + sxx)))
	# 成排龙旗
	var flag_x := [-344.0, -214.0, -86.0, 86.0, 214.0, 344.0]
	for k in flag_x.size():
		var fx: float = float(flag_x[k])
		var fh := 190.0 + (30.0 if k == 2 or k == 3 else 0.0)
		_flag(cx + fx, 556.0, fh, Color(acc2.r, acc2.g, acc2.b, 0.92), acc, float(k) * 0.9, 56.0)
	# 四座火盆
	_brazier(cx - 112.0, 558.0, 0.9, acc, Color(1.0, 0.95, 0.75), 0.3)
	_brazier(cx + 112.0, 558.0, 0.9, acc, Color(1.0, 0.95, 0.75), 1.7)
	_brazier(cx - 316.0, 558.0, 0.8, acc, Color(1.0, 0.95, 0.75), 2.9)
	_brazier(cx + 316.0, 558.0, 0.8, acc, Color(1.0, 0.95, 0.75), 4.1)
	# 檐角灯笼
	for k in 4:
		_lantern(cx - 132.0 + float(k) * 88.0, 462.0, 10.0, acc, Color(1.0, 0.94, 0.80), float(k) * 1.2)

## 13 灯火归夜：远岸剪影、远塔、水面倒影；天灯主体在粒子层
func _lm_sky_lanterns(cx: float, light: float, acc: Color, acc2: Color) -> void:
	var far := _col(Color(0.07, 0.08, 0.15), light + 0.25)
	# 远岸低丘
	draw_colored_polygon(PackedVector2Array([
		Vector2(cx - 560.0, 556.0), Vector2(cx - 430.0, 524.0), Vector2(cx - 300.0, 534.0), Vector2(cx - 150.0, 512.0),
		Vector2(cx - 20.0, 528.0), Vector2(cx + 150.0, 508.0), Vector2(cx + 300.0, 528.0), Vector2(cx + 460.0, 516.0),
		Vector2(cx + 560.0, 556.0),
	]), far)
	# 远岸宝塔剪影
	_pagoda(cx - 120.0, 524.0, 0.5, _col(Color(0.055, 0.06, 0.12), 1.0), _col(Color(0.04, 0.045, 0.09), 1.0), _col(acc, 0.8), acc, 3, 0.8, 0.14)
	# 远岸小屋灯火
	for k in 11:
		var lx := cx - 420.0 + float(k) * 82.0 + sin(float(k) * 2.1) * 16.0
		var ly := 536.0 + 8.0 * sin(float(k) * 1.4)
		var fl := 0.55 + 0.45 * sin(mt * 2.6 + float(k) * 1.7)
		draw_circle(Vector2(lx, ly), 12.0, Color(acc.r, acc.g, acc.b, 0.10 * fl))
		draw_circle(Vector2(lx, ly), 3.2, Color(acc.r, acc.g, acc2.b, 0.55 + 0.35 * fl))
		# 水面倒影
		draw_line(Vector2(lx - 8.0 - 4.0 * fl, ly + 14.0), Vector2(lx + 8.0 + 4.0 * fl, ly + 14.0), Color(acc.r, acc.g, acc.b, 0.22 + 0.12 * fl), 2.4, true)
		draw_line(Vector2(lx - 5.0 + 3.0 * fl, ly + 22.0), Vector2(lx + 5.0 - 3.0 * fl, ly + 22.0), Color(acc.r, acc.g, acc.b, 0.14), 2.0, true)

# ================= 粒子 =================

func _particles(e: Dictionary) -> void:
	var ptype := str(e["petal"])
	if ptype == "none":
		return
	var pden := float(e["pden"])
	var col: Color = e["pcol"]
	var n := int(float(_parts.size()) * clampf(0.25 + pden * 0.85, 0.0, 1.0))

	if ptype == "lantern":
		# 天灯：从画面下方缓缓升到夜空，循环
		for l in _lanterns:
			var sp: float = float(l["sp"])
			var ph: float = float(l["ph"])
			var r: float = float(l["r"])
			var ly := 740.0 - fposmod(float(l["y0"]) + mt * sp * 15.0, 800.0)
			if ly < -40.0 or ly > 760.0:
				continue
			var lx := cam_x + fposmod(float(l["x"]) + sin(mt * 0.45 + ph) * 28.0 + mt * 9.0 * sp, 1520.0) - 760.0
			_sky_lantern(lx, ly, r, ph, col)
		return

	for i in n:
		var d: Dictionary = _parts[i]
		var x: float = float(d["x"])
		var y: float = float(d["y"])
		var sp: float = float(d["sp"])
		var ph: float = float(d["ph"])
		var r: float = float(d["r"])
		match ptype:
			"snow":
				var px := cam_x + fposmod(x + sin(mt * 0.5 + ph) * 36.0 + mt * 14.0 * sp, 1440.0) - 720.0
				var py := fposmod(y + mt * sp * 42.0, 780.0) - 20.0
				draw_circle(Vector2(px, py), r * 0.95, Color(col.r, col.g, col.b, 0.75))
			"petal":
				var px2 := cam_x + fposmod(x + sin(mt * 0.7 + ph) * 74.0 + mt * 30.0 * sp, 1440.0) - 720.0
				var py2 := fposmod(y + mt * sp * 34.0, 780.0) - 20.0
				var rot := mt * 1.5 * sp + ph
				_ellipse(Vector2(px2, py2), r * 1.9, r * 0.95, rot, Color(col.r, col.g, col.b, 0.82), 8)
			"dust":
				var px3 := cam_x + fposmod(x + mt * 26.0 * sp, 1440.0) - 720.0
				var py3 := y * 0.82 + sin(mt * 0.6 + ph) * 18.0
				draw_circle(Vector2(px3, py3), r * 0.8, Color(col.r, col.g, col.b, 0.30))
			"ember":
				var px4 := cam_x + fposmod(x + sin(mt * 0.8 + ph) * 40.0 + mt * 12.0, 1440.0) - 720.0
				var py4 := 750.0 - fposmod(y + mt * sp * 48.0 + ph * 40.0, 790.0)
				var tw := 0.5 + 0.5 * sin(mt * 3.0 + ph * 3.0)
				draw_circle(Vector2(px4, py4), r * 2.8, Color(col.r, col.g, col.b, 0.11))
				draw_circle(Vector2(px4, py4), r * 0.85, Color(col.r, col.g, col.b, 0.35 + 0.5 * tw))
				draw_circle(Vector2(px4, py4), r * 0.38, Color(1.0, 0.96, 0.86, 0.55 + 0.35 * tw))
			"spark":
				var px5 := cam_x + fposmod(x + sin(mt * 1.3 + ph) * 34.0, 1440.0) - 720.0
				var py5 := 760.0 - fposmod(y + mt * sp * 110.0, 800.0)
				var tw2 := 0.5 + 0.5 * sin(mt * 4.0 + ph * 4.0)
				draw_circle(Vector2(px5, py5), r * 3.0, Color(col.r, col.g, col.b, 0.10 * tw2))
				draw_circle(Vector2(px5, py5), r * 0.7, Color(col.r, col.g, col.b, 0.35 + 0.5 * tw2))
				draw_line(Vector2(px5, py5 + 4.0), Vector2(px5, py5 + 14.0 + 8.0 * tw2), Color(col.r, col.g, col.b, 0.35), 1.6, true)
			"firefly":
				var px6 := cam_x + fposmod(x + sin(mt * 0.35 + ph) * 92.0 + mt * 9.0 * sp, 1440.0) - 720.0
				var py6 := 60.0 + y * 0.62 + sin(mt * 0.5 + ph * 2.0) * 24.0
				var pulse := maxf(0.0, sin(mt * 1.6 + ph * 3.0))
				draw_circle(Vector2(px6, py6), r * 3.4, Color(col.r, col.g, col.b, 0.13 * pulse))
				draw_circle(Vector2(px6, py6), r * 0.9, Color(col.r, col.g, col.b, 0.78 * pulse))

func _sky_lantern(x: float, y: float, r: float, ph: float, warm: Color) -> void:
	var fl := 0.82 + 0.18 * sin(mt * 5.0 + ph)
	draw_circle(Vector2(x, y), r * 4.6, Color(warm.r, warm.g, warm.b, 0.06 * fl))
	draw_circle(Vector2(x, y), r * 2.7, Color(warm.r, warm.g, warm.b, 0.13 * fl))
	# 灯身（上宽下窄）
	draw_colored_polygon(PackedVector2Array([
		Vector2(x - r * 0.72, y - r * 1.05), Vector2(x + r * 0.72, y - r * 1.05),
		Vector2(x + r * 0.92, y + r * 0.1), Vector2(x + r * 0.56, y + r * 1.05),
		Vector2(x - r * 0.56, y + r * 1.05), Vector2(x - r * 0.92, y + r * 0.1),
	]), Color(warm.r, warm.g * 0.95, warm.b * 0.85, 0.92 * fl))
	# 顶部和底部的暗边
	draw_line(Vector2(x - r * 0.72, y - r * 1.05), Vector2(x + r * 0.72, y - r * 1.05), Color(0.32, 0.18, 0.12, 0.9), 2.4, true)
	draw_line(Vector2(x - r * 0.56, y + r * 1.05), Vector2(x + r * 0.56, y + r * 1.05), Color(0.32, 0.18, 0.12, 0.9), 2.4, true)
	# 灯芯
	draw_circle(Vector2(x, y + r * 0.35), r * 0.34, Color(1.0, 0.97, 0.84, 0.85 * fl))

# ================= 雾 =================

func _fog(e: Dictionary) -> void:
	var fog := float(e["fog"])
	if fog < 0.03:
		return
	var tint: Color = e["bot"]
	for k in 5:
		var fx := cam_x - 560.0 + float(k) * 280.0 + sin(mt * 0.10 + float(k) * 1.7) * 40.0
		_ellipse(Vector2(fx, 470.0 + 14.0 * sin(float(k) * 2.3)), 380.0, 54.0, 0.0,
			Color(tint.r, tint.g, tint.b, 0.075 * fog), 22)
	_ellipse(Vector2(cam_x, 508.0), 800.0, 32.0, 0.0, Color(tint.r, tint.g, tint.b, 0.055 * fog), 24)
	if fog > 0.8:
		_ellipse(Vector2(cam_x, 300.0), 800.0, 150.0, 0.0, Color(tint.r, tint.g, tint.b, 0.10 * fog), 24)