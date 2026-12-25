extends Node2D
## 通用叙事场景世界（方案 B）：一个 myNoise 生成器按预设顺序分成 N 段路，一段一景一声
## 画面主题由 nw_<id>.json 的 world 决定：sky（天色/室内）/ ground（地面）/ props（每段主景，按段轮换）/
## ambient（雨雪花瓣等粒子）/ water（是否有水面）/ accent（主题色）/ shake / lightning / win_rain 等
## 全部代码绘制：天空 → 日月星云极光 → 远山 → 水面 → 地面 → 每段地景道具 → 前景细节 → 天气粒子 → 雾

const LEFT := -320.0
const START_X := 120.0
const SEG_W := 560.0
const GROUND_Y := 560.0
const HORIZON := 420.0
const WATER_Y := 438.0

# ---------------- 天色表 ----------------
const SKIES := {
	"day": {"top": Color(0.20, 0.46, 0.82), "mid": Color(0.50, 0.73, 0.94), "bot": Color(0.86, 0.93, 0.98),
		"m1": Color(0.56, 0.69, 0.82), "m2": Color(0.36, 0.50, 0.64), "sun": Color(1.0, 0.97, 0.86),
		"sx": 180.0, "sy": 150.0, "sr": 30.0, "sg": 0.65, "stars": 0.0, "cloud": 0.75, "fog": 0.08, "light": 1.0},
	"dawn": {"top": Color(0.16, 0.14, 0.34), "mid": Color(0.46, 0.32, 0.52), "bot": Color(0.98, 0.66, 0.50),
		"m1": Color(0.42, 0.34, 0.48), "m2": Color(0.24, 0.18, 0.30), "sun": Color(1.0, 0.86, 0.68),
		"sx": 0.0, "sy": 330.0, "sr": 38.0, "sg": 0.9, "stars": 0.3, "cloud": 0.55, "fog": 0.35, "light": 0.86},
	"dusk": {"top": Color(0.07, 0.07, 0.20), "mid": Color(0.34, 0.20, 0.40), "bot": Color(0.92, 0.50, 0.36),
		"m1": Color(0.34, 0.24, 0.40), "m2": Color(0.18, 0.12, 0.24), "sun": Color(1.0, 0.74, 0.48),
		"sx": -170.0, "sy": 320.0, "sr": 40.0, "sg": 0.85, "stars": 0.35, "cloud": 0.5, "fog": 0.22, "light": 0.8},
	"golden": {"top": Color(0.18, 0.12, 0.16), "mid": Color(0.56, 0.34, 0.22), "bot": Color(0.98, 0.74, 0.38),
		"m1": Color(0.48, 0.32, 0.24), "m2": Color(0.26, 0.17, 0.13), "sun": Color(1.0, 0.86, 0.52),
		"sx": 120.0, "sy": 300.0, "sr": 44.0, "sg": 1.0, "stars": 0.1, "cloud": 0.5, "fog": 0.2, "light": 0.9},
	"night": {"top": Color(0.015, 0.02, 0.06), "mid": Color(0.04, 0.06, 0.15), "bot": Color(0.10, 0.12, 0.24),
		"m1": Color(0.08, 0.10, 0.19), "m2": Color(0.04, 0.05, 0.10), "sun": Color(0.92, 0.93, 0.86),
		"sx": 200.0, "sy": 130.0, "sr": 30.0, "sg": 0.6, "stars": 0.9, "cloud": 0.22, "fog": 0.22, "light": 0.5},
	"starry": {"top": Color(0.02, 0.015, 0.08), "mid": Color(0.06, 0.04, 0.18), "bot": Color(0.18, 0.12, 0.32),
		"m1": Color(0.12, 0.10, 0.24), "m2": Color(0.06, 0.05, 0.13), "sun": Color(0.88, 0.90, 0.98),
		"sx": -180.0, "sy": 120.0, "sr": 26.0, "sg": 0.55, "stars": 1.0, "cloud": 0.15, "fog": 0.18, "light": 0.48},
	"moonlit": {"top": Color(0.03, 0.06, 0.12), "mid": Color(0.10, 0.17, 0.28), "bot": Color(0.30, 0.40, 0.52),
		"m1": Color(0.20, 0.29, 0.40), "m2": Color(0.10, 0.15, 0.22), "sun": Color(0.92, 0.96, 1.0),
		"sx": 150.0, "sy": 150.0, "sr": 38.0, "sg": 0.85, "stars": 0.7, "cloud": 0.35, "fog": 0.4, "light": 0.62},
	"pink": {"top": Color(0.34, 0.22, 0.46), "mid": Color(0.86, 0.54, 0.68), "bot": Color(1.0, 0.82, 0.84),
		"m1": Color(0.70, 0.48, 0.62), "m2": Color(0.42, 0.28, 0.42), "sun": Color(1.0, 0.92, 0.86),
		"sx": -140.0, "sy": 280.0, "sr": 38.0, "sg": 0.8, "stars": 0.15, "cloud": 0.6, "fog": 0.25, "light": 0.92},
	"sepia": {"top": Color(0.14, 0.10, 0.07), "mid": Color(0.46, 0.34, 0.22), "bot": Color(0.80, 0.64, 0.42),
		"m1": Color(0.44, 0.34, 0.24), "m2": Color(0.26, 0.19, 0.13), "sun": Color(0.98, 0.88, 0.66),
		"sx": 140.0, "sy": 230.0, "sr": 32.0, "sg": 0.6, "stars": 0.08, "cloud": 0.45, "fog": 0.3, "light": 0.8},
	"storm": {"top": Color(0.05, 0.06, 0.08), "mid": Color(0.16, 0.18, 0.22), "bot": Color(0.34, 0.37, 0.42),
		"m1": Color(0.20, 0.22, 0.26), "m2": Color(0.11, 0.12, 0.15), "sun": Color(0.72, 0.74, 0.78),
		"sx": 0.0, "sy": 120.0, "sr": 22.0, "sg": 0.1, "stars": 0.0, "cloud": 1.0, "fog": 0.45, "light": 0.6},
	"rain": {"top": Color(0.14, 0.17, 0.22), "mid": Color(0.30, 0.35, 0.42), "bot": Color(0.52, 0.58, 0.64),
		"m1": Color(0.34, 0.39, 0.46), "m2": Color(0.20, 0.23, 0.28), "sun": Color(0.86, 0.88, 0.90),
		"sx": 0.0, "sy": 140.0, "sr": 20.0, "sg": 0.15, "stars": 0.0, "cloud": 0.9, "fog": 0.5, "light": 0.72},
	"grey": {"top": Color(0.24, 0.25, 0.27), "mid": Color(0.44, 0.45, 0.47), "bot": Color(0.66, 0.67, 0.68),
		"m1": Color(0.48, 0.49, 0.51), "m2": Color(0.32, 0.33, 0.35), "sun": Color(0.86, 0.86, 0.86),
		"sx": 0.0, "sy": 150.0, "sr": 24.0, "sg": 0.15, "stars": 0.0, "cloud": 0.6, "fog": 0.5, "light": 0.8},
	"white": {"top": Color(0.44, 0.52, 0.64), "mid": Color(0.72, 0.79, 0.88), "bot": Color(0.94, 0.96, 0.99),
		"m1": Color(0.74, 0.80, 0.88), "m2": Color(0.54, 0.60, 0.70), "sun": Color(1.0, 0.98, 0.94),
		"sx": 0.0, "sy": 170.0, "sr": 26.0, "sg": 0.6, "stars": 0.0, "cloud": 0.45, "fog": 0.4, "light": 1.0},
	"ice": {"top": Color(0.08, 0.14, 0.26), "mid": Color(0.28, 0.42, 0.58), "bot": Color(0.78, 0.88, 0.94),
		"m1": Color(0.52, 0.66, 0.78), "m2": Color(0.30, 0.42, 0.56), "sun": Color(0.94, 0.98, 1.0),
		"sx": -140.0, "sy": 150.0, "sr": 34.0, "sg": 0.9, "stars": 0.55, "cloud": 0.35, "fog": 0.4, "light": 0.86},
	"space": {"top": Color(0.01, 0.01, 0.04), "mid": Color(0.05, 0.03, 0.13), "bot": Color(0.14, 0.08, 0.26),
		"m1": Color(0.12, 0.08, 0.22), "m2": Color(0.06, 0.04, 0.12), "sun": Color(0.86, 0.82, 1.0),
		"sx": 180.0, "sy": 140.0, "sr": 24.0, "sg": 0.8, "stars": 1.0, "cloud": 0.12, "fog": 0.05, "light": 0.6},
	"aurora": {"top": Color(0.01, 0.03, 0.08), "mid": Color(0.03, 0.10, 0.16), "bot": Color(0.08, 0.22, 0.28),
		"m1": Color(0.08, 0.18, 0.24), "m2": Color(0.04, 0.09, 0.13), "sun": Color(0.82, 0.94, 0.94),
		"sx": 190.0, "sy": 120.0, "sr": 26.0, "sg": 0.55, "stars": 0.95, "cloud": 0.1, "fog": 0.2, "light": 0.56, "aurora": 1.0},
	"teal": {"top": Color(0.04, 0.14, 0.18), "mid": Color(0.08, 0.30, 0.34), "bot": Color(0.24, 0.56, 0.56),
		"m1": Color(0.12, 0.32, 0.36), "m2": Color(0.06, 0.18, 0.22), "sun": Color(0.82, 1.0, 0.94),
		"sx": 60.0, "sy": 150.0, "sr": 26.0, "sg": 0.5, "stars": 0.15, "cloud": 0.35, "fog": 0.5, "light": 0.74},
	"violet": {"top": Color(0.05, 0.03, 0.14), "mid": Color(0.18, 0.10, 0.38), "bot": Color(0.42, 0.24, 0.62),
		"m1": Color(0.24, 0.16, 0.46), "m2": Color(0.12, 0.08, 0.26), "sun": Color(0.82, 0.66, 1.0),
		"sx": 120.0, "sy": 190.0, "sr": 30.0, "sg": 1.0, "stars": 0.85, "cloud": 0.25, "fog": 0.28, "light": 0.72},
	"cave": {"top": Color(0.02, 0.025, 0.035), "mid": Color(0.07, 0.08, 0.10), "bot": Color(0.16, 0.17, 0.19),
		"m1": Color(0.10, 0.11, 0.13), "m2": Color(0.05, 0.055, 0.07), "sun": Color(0.72, 0.82, 0.9),
		"sx": 200.0, "sy": 110.0, "sr": 14.0, "sg": 0.3, "stars": 0.0, "cloud": 0.0, "fog": 0.55, "light": 0.46, "cave": 1.0},
	"red": {"top": Color(0.07, 0.03, 0.03), "mid": Color(0.30, 0.09, 0.06), "bot": Color(0.72, 0.28, 0.10),
		"m1": Color(0.26, 0.11, 0.09), "m2": Color(0.12, 0.06, 0.05), "sun": Color(1.0, 0.58, 0.28),
		"sx": 150.0, "sy": 310.0, "sr": 40.0, "sg": 0.7, "stars": 0.12, "cloud": 0.6, "fog": 0.35, "light": 0.68},
	"rose": {"top": Color(0.12, 0.03, 0.06), "mid": Color(0.36, 0.10, 0.16), "bot": Color(0.78, 0.36, 0.40),
		"m1": Color(0.32, 0.12, 0.18), "m2": Color(0.16, 0.06, 0.09), "sun": Color(1.0, 0.78, 0.78),
		"sx": 0.0, "sy": 220.0, "sr": 44.0, "sg": 0.9, "stars": 0.15, "cloud": 0.35, "fog": 0.4, "light": 0.7},
	"mint": {"top": Color(0.16, 0.40, 0.42), "mid": Color(0.46, 0.76, 0.66), "bot": Color(0.86, 0.95, 0.84),
		"m1": Color(0.50, 0.72, 0.64), "m2": Color(0.28, 0.48, 0.42), "sun": Color(1.0, 0.98, 0.86),
		"sx": 180.0, "sy": 150.0, "sr": 30.0, "sg": 0.7, "stars": 0.0, "cloud": 0.65, "fog": 0.3, "light": 0.96},
	"sea": {"top": Color(0.12, 0.42, 0.74), "mid": Color(0.40, 0.72, 0.92), "bot": Color(0.84, 0.94, 0.98),
		"m1": Color(0.46, 0.62, 0.76), "m2": Color(0.28, 0.42, 0.56), "sun": Color(1.0, 0.97, 0.86),
		"sx": 200.0, "sy": 140.0, "sr": 32.0, "sg": 0.75, "stars": 0.0, "cloud": 0.75, "fog": 0.15, "light": 1.0},
	"sunset": {"top": Color(0.16, 0.10, 0.30), "mid": Color(0.66, 0.30, 0.36), "bot": Color(1.0, 0.66, 0.34),
		"m1": Color(0.48, 0.26, 0.34), "m2": Color(0.24, 0.14, 0.22), "sun": Color(1.0, 0.84, 0.50),
		"sx": 0.0, "sy": 372.0, "sr": 56.0, "sg": 1.0, "stars": 0.1, "cloud": 0.55, "fog": 0.2, "light": 0.88},
	"warm_in": {"top": Color(0.16, 0.10, 0.07), "mid": Color(0.32, 0.21, 0.14), "bot": Color(0.46, 0.31, 0.19),
		"m1": Color(0.28, 0.19, 0.13), "m2": Color(0.18, 0.12, 0.08), "sun": Color(1.0, 0.84, 0.58),
		"sx": 0.0, "sy": 150.0, "sr": 40.0, "sg": 0.6, "stars": 0.0, "cloud": 0.0, "fog": 0.0, "light": 0.92, "interior": 1.0},
	"cool_in": {"top": Color(0.04, 0.06, 0.11), "mid": Color(0.09, 0.13, 0.21), "bot": Color(0.15, 0.21, 0.30),
		"m1": Color(0.10, 0.15, 0.24), "m2": Color(0.06, 0.09, 0.15), "sun": Color(0.78, 0.88, 1.0),
		"sx": 0.0, "sy": 150.0, "sr": 30.0, "sg": 0.4, "stars": 0.0, "cloud": 0.0, "fog": 0.0, "light": 0.78, "interior": 1.0},
	"dark_in": {"top": Color(0.07, 0.05, 0.04), "mid": Color(0.16, 0.11, 0.08), "bot": Color(0.24, 0.17, 0.12),
		"m1": Color(0.14, 0.10, 0.07), "m2": Color(0.08, 0.06, 0.04), "sun": Color(1.0, 0.76, 0.44),
		"sx": 0.0, "sy": 150.0, "sr": 34.0, "sg": 0.55, "stars": 0.0, "cloud": 0.0, "fog": 0.0, "light": 0.74, "interior": 1.0},
}

const GROUNDS := {
	"grass": [Color(0.30, 0.46, 0.22), Color(0.10, 0.18, 0.10)],
	"snow": [Color(0.86, 0.90, 0.95), Color(0.46, 0.52, 0.62)],
	"sand": [Color(0.80, 0.68, 0.46), Color(0.46, 0.36, 0.22)],
	"stone": [Color(0.40, 0.40, 0.42), Color(0.16, 0.16, 0.18)],
	"wood": [Color(0.42, 0.28, 0.16), Color(0.18, 0.11, 0.06)],
	"tiles": [Color(0.50, 0.52, 0.56), Color(0.24, 0.26, 0.30)],
	"metal": [Color(0.34, 0.37, 0.42), Color(0.13, 0.15, 0.18)],
	"road": [Color(0.28, 0.29, 0.32), Color(0.11, 0.12, 0.14)],
	"dirt": [Color(0.42, 0.32, 0.22), Color(0.18, 0.13, 0.09)],
	"cloud": [Color(0.96, 0.88, 0.94), Color(0.62, 0.48, 0.66)],
}

var theme: Dictionary = {}
var seg := 0
var seg_n := 1
var cam_x := 640.0
var player_x := 210.0
var t := 0.0
var mt := 0.0
var shake_x := 0.0
var shake_y := 0.0
var calm := 0.0
var _accent := Color(0.70, 0.80, 0.95)
var _preset_names: Array = []
var _env_cache: Array = []

var _stars: Array = []
var _clouds: Array = []
var _dust: Array = []

func setup(p_theme: Dictionary, p_seg_n: int, p_presets: Array) -> void:
	theme = p_theme
	seg_n = maxi(1, p_seg_n)
	_preset_names = p_presets.duplicate()
	_accent = Color(str(theme.get("accent", "#a8c4ea")))
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261219
	for i in 170:
		_stars.append({"x": rng.randf() * 1400.0, "y": rng.randf() * 380.0, "s": rng.randf_range(0.8, 2.2), "ph": rng.randf() * 6.28})
	for i in 12:
		_clouds.append({"x": rng.randf() * 1500.0, "y": rng.randf_range(40.0, 300.0), "w": rng.randf_range(120.0, 280.0), "sp": rng.randf_range(4.0, 16.0)})
	_env_cache.clear()
	for i in seg_n:
		_env_cache.append(_mk_env(i))

func _col(c: Color, k: float, a: float = 1.0) -> Color:
	return Color(clampf(c.r * k, 0.0, 1.0), clampf(c.g * k, 0.0, 1.0), clampf(c.b * k, 0.0, 1.0), a)

func _grey(c: Color) -> Color:
	var g: float = c.r * 0.3 + c.g * 0.59 + c.b * 0.11
	return Color(g, g, g, c.a)

func _adj(c: Color, lum: float, desat: float, tint: Color) -> Color:
	var g := _grey(c)
	var m := c.lerp(g, desat)
	return Color(clampf(m.r * tint.r * lum, 0.0, 1.0), clampf(m.g * tint.g * lum, 0.0, 1.0), clampf(m.b * tint.b * lum, 0.0, 1.0), c.a)

func _mk_env(i: int) -> Dictionary:
	var sky_key := str(theme.get("sky", "day"))
	var base: Dictionary = (SKIES[sky_key] if SKIES.has(sky_key) else SKIES["day"]).duplicate()
	var pn: String = str(_preset_names[i]) if i < _preset_names.size() else ""
	var lum := 1.0
	var desat := 0.0
	var tint := Color(1, 1, 1)
	var c_flag := 0.0
	var hi := 0.0
	if pn == "Meditation Room" or pn == "Zeroed":
		lum = 0.62
		desat = 0.72
		c_flag = 1.0
	elif pn == "White":
		lum = 1.14
		desat = 0.72
	elif pn == "Pink":
		tint = Color(1.10, 0.86, 1.0)
		lum = 1.02
	elif pn == "Brown":
		tint = Color(1.06, 0.88, 0.66)
		lum = 0.88
	else:
		lum = 0.95 + 0.11 * sin(float(i) * 1.37)
		hi = 0.5 + 0.5 * sin(float(i) * 1.9)
	var e := {}
	for k in ["top", "mid", "bot", "m1", "m2", "sun"]:
		e[k] = _adj(base[k], lum, desat, tint)
	e["light"] = float(base["light"]) * clampf(lum, 0.55, 1.15)
	e["stars"] = float(base["stars"]) * (0.35 if c_flag > 0.5 else 1.0)
	e["cloud"] = float(base["cloud"]) * (0.5 if c_flag > 0.5 else 1.0)
	e["fog"] = clampf(float(base["fog"]) + (0.25 if c_flag > 0.5 else 0.0), 0.0, 1.0)
	e["sun"] = base["sun"]
	e["sun"] = _adj(base["sun"], lum, desat, tint)
	e["sx"] = float(base["sx"]); e["sy"] = float(base["sy"]); e["sr"] = float(base["sr"]); e["sg"] = float(base["sg"])
	e["interior"] = float(base.get("interior", 0.0)) > 0.5
	e["aurora"] = float(base.get("aurora", 0.0)) > 0.5
	e["cave"] = float(base.get("cave", 0.0)) > 0.5
	e["lightning"] = bool(theme.get("lightning", false))
	e["calm"] = c_flag
	var gkey := str(theme.get("ground", "grass"))
	var gc: Array = GROUNDS[gkey] if GROUNDS.has(gkey) else GROUNDS["grass"]
	var gl := clampf(e["light"] * 1.05, 0.45, 1.12)
	e["g1"] = _adj(gc[0], gl, desat * 0.6, tint)
	e["g2"] = _adj(gc[1], gl, desat * 0.6, tint)
	e["ground"] = gkey
	e["water"] = bool(theme.get("water", false))
	e["accent"] = _adj(_accent, clampf(lum, 0.7, 1.15), 0.0, tint)
	e["accent2"] = Color(1.0, 0.94, 0.80)
	e["leaf"] = theme.get("leaf", "")
	e["seg"] = i
	e["hi"] = hi
	e["snowcap"] = gkey == "snow" or sky_key == "white" or sky_key == "ice"
	return e

func _env() -> Dictionary:
	return _env_cache[clampi(seg, 0, _env_cache.size() - 1)]

func _process(dt: float) -> void:
	mt += dt
	var e := _env()
	calm = float(e["calm"])
	if calm < 0.5:
		t += dt
	var sh: float = float(theme.get("shake", 0.04)) * (0.0 if calm > 0.5 else 1.0)
	shake_x = sin(mt * 31.0) * sh * 9.0 + sin(mt * 17.3) * sh * 4.0
	shake_y = cos(mt * 27.0) * sh * 4.0
	queue_redraw()

func _draw() -> void:
	if theme.is_empty():
		return
	var e := _env()
	_sky(e)
	_celestial(e)
	if e["cave"]:
		_cave_ceiling(e)
	if not e["interior"]:
		_mountains(e)
	if e["water"]:
		_water(e)
	_ground(e)
	_props(e)
	_foreground(e)
	_weather(e)
	_fog(e)
	if e["lightning"] and calm < 0.5:
		_lightning(e)

func _ox() -> float:
	return cam_x - 640.0

# 单位圆顶点缓存：_oval 每帧被调用上百次，原先每次都要算 segs 组 cos/sin 并新建数组。
# 按分段数缓存单位圆（角度、顺序与原来完全一致），绘制时只做缩放平移，画面零变化。
var _unit_circle: Dictionary = {}

func _unit_circle_pts(segs: int) -> PackedVector2Array:
	if not _unit_circle.has(segs):
		var u := PackedVector2Array()
		for i in segs:
			var a := TAU * float(i) / float(segs)
			u.append(Vector2(cos(a), sin(a)))
		_unit_circle[segs] = u
	return _unit_circle[segs]

func _oval(c: Vector2, rx: float, ry: float, col: Color, segs: int = 18) -> void:
	var u := _unit_circle_pts(segs)
	var pts := PackedVector2Array()
	pts.resize(segs)
	for i in segs:
		var d: Vector2 = u[i]
		pts[i] = Vector2(c.x + d.x * rx, c.y + d.y * ry)
	draw_colored_polygon(pts, col)

# ---------------- 天空 ----------------
func _sky(e: Dictionary) -> void:
	var ox := _ox()
	var top: Color = e["top"]; var mid: Color = e["mid"]; var bot: Color = e["bot"]
	var bands := 14
	for i in bands:
		var f := float(i) / float(bands - 1)
		var c: Color
		if f < 0.5:
			c = top.lerp(mid, f * 2.0)
		else:
			c = mid.lerp(bot, (f - 0.5) * 2.0)
		var y0 := 720.0 * float(i) / float(bands)
		draw_rect(Rect2(ox - 4, y0 - 1, 1288, 720.0 / float(bands) + 2.0), c)
	if e["interior"]:
		# 墙面条纹 / 护墙板
		var wc: Color = _col(bot, 1.08, 0.16)
		var k := 0
		var x0 := -fmod(ox, 120.0)
		while x0 < 1280.0:
			draw_rect(Rect2(ox + x0, 0, 2, GROUND_Y), wc)
			x0 += 120.0; k += 1
		draw_rect(Rect2(ox, GROUND_Y - 28.0, 1280, 28), _col(bot, 0.72))
		draw_line(Vector2(ox, GROUND_Y - 28.0), Vector2(ox + 1280, GROUND_Y - 28.0), _col(bot, 1.5, 0.5), 2.0)
	if e["aurora"] and not e["interior"]:
		for b in 5:
			var pts := PackedVector2Array()
			var cols := PackedColorArray()
			var ph := t * 0.22 + float(b) * 1.3
			var steps := 24
			for i in steps + 1:
				var xx := ox - 60.0 + float(i) * (1400.0 / float(steps))
				var yy := 160.0 + float(b) * 26.0 + sin(xx * 0.0055 + ph) * 44.0 + sin(xx * 0.013 - ph * 1.4) * 16.0
				pts.append(Vector2(xx, yy))
				var g := 0.5 + 0.5 * sin(xx * 0.0062 - ph * 0.8)
				cols.append(Color(0.28 + 0.30 * g, 0.95 - 0.20 * g, 0.68 + 0.28 * g, 0.20))
			for i in range(steps, -1, -1):
				var xx := ox - 60.0 + float(i) * (1400.0 / float(steps))
				var yy := 160.0 + float(b) * 26.0 + sin(xx * 0.0055 + ph) * 44.0 + sin(xx * 0.013 - ph * 1.4) * 16.0
				var hh := 90.0 + 34.0 * sin(xx * 0.004 + ph * 0.7)
				pts.append(Vector2(xx, yy - hh))
				cols.append(Color(0.45, 0.55, 1.0, 0.0))
			draw_polygon(pts, cols)
	if e["cave"]:
		# 洞顶黑暗 + 垂下的钟乳石
		for i in 26:
			var cx := ox + fmod(float(i) * 97.0, 1320.0)
			var h := 26.0 + float((i * 37) % 70)
			var w := 12.0 + float((i * 13) % 14)
			draw_colored_polygon(PackedVector2Array([Vector2(cx - w, 0), Vector2(cx + w, 0), Vector2(cx, h)]), _col(e["m2"], 0.75))

func _celestial(e: Dictionary) -> void:
	var ox := _ox()
	if not e["interior"]:
		if e["stars"] > 0.01 and not e["cave"]:
			for s in _stars:
				var sx: float = float(s["x"]) - fmod(ox * 0.05, 1400.0)
				if sx < -20.0: sx += 1400.0
				if sx > 1300.0: continue
				var tw: float = 0.55 + 0.45 * sin(mt * 1.6 + float(s["ph"]))
				var a: float = clampf(e["stars"], 0.0, 1.0) * tw
				draw_circle(Vector2(ox + sx, float(s["y"])), float(s["s"]), Color(0.9, 0.94, 1.0, a))
		if e["cloud"] > 0.05:
			for c in _clouds:
				var cx: float = fmod(float(c["x"]) + t * float(c["sp"]) + 200.0, 1500.0) - 100.0
				var cy: float = float(c["y"])
				var w: float = float(c["w"])
				var cc: Color = _col(e["mid"].lerp(Color(1, 1, 1), 0.35), 1.0, 0.30 * float(e["cloud"]))
				_oval(Vector2(ox + cx, cy), w * 0.52, 22.0, cc)
				_oval(Vector2(ox + cx - w * 0.30, cy + 8.0), w * 0.34, 18.0, cc)
				_oval(Vector2(ox + cx + w * 0.32, cy + 7.0), w * 0.36, 17.0, cc)
		if e["stars"] > 0.5 and e["fog"] < 0.4:
			# 银河淡淡的斜带
			draw_line(Vector2(ox + 100, 60), Vector2(ox + 900, 330), Color(0.6, 0.62, 0.9, 0.07), 60.0)
	# 日月
	# 竖屏可见世界宽度只有约 405，日月偏移收窄到 ±124，避免跑到画面外
	var sun_pos := Vector2(ox + 640.0 + float(e["sx"]) * 0.62, float(e["sy"]))
	var col: Color = e["sun"]
	var sr: float = float(e["sr"])
	var sg: float = float(e["sg"])
	if sg > 0.02:
		for k in 3:
			_oval(sun_pos, sr * (1.5 + 0.5 * k), sr * (1.5 + 0.5 * k), Color(col.r, col.g, col.b, 0.07 * sg))
	draw_circle(sun_pos, sr, col)
	if e["interior"]:
		# 室内：天花板上的一盏暖灯
		var lamp_c := Vector2(ox + 640.0 + float(e["sx"]) * 0.4, 58.0)
		for k in 3:
			_oval(lamp_c, 120.0 + 60.0 * k, 60.0 + 30.0 * k, Color(col.r, col.g, col.b, 0.05))
		draw_line(Vector2(lamp_c.x, 0), Vector2(lamp_c.x, 26), _col(e["bot"], 0.5), 2.0)
		_oval(lamp_c + Vector2(0, 34), 26.0, 12.0, col)

func _cave_ceiling(e: Dictionary) -> void:
	var ox := _ox()
	draw_rect(Rect2(ox, 0, 1280, 30), _col(e["m2"], 0.55))

func _mountains(e: Dictionary) -> void:
	_ridge(e, 436.0, 120.0, 0.0045, 0.25, 0.0, e["m1"], 1.0)
	_ridge(e, 446.0, 72.0, 0.0082, 0.45, 2.0, e["m2"], 2.0)

func _ridge(e: Dictionary, base_y: float, amp: float, freq: float, parallax: float, ph0: float, col: Color, seed: float) -> void:
	var ox := _ox()
	var pts := PackedVector2Array()
	pts.append(Vector2(ox - 10.0, 720.0))
	var x := -10.0
	while x <= 1290.0:
		var wx := cam_x - 640.0 + x
		var y := base_y - amp * (0.55 + 0.45 * sin(wx * freq * parallax * 2.2 + ph0) * sin(wx * freq + seed * 1.7) + 0.22 * sin(wx * freq * 3.1 + seed))
		pts.append(Vector2(ox + x, y))
		x += 36.0
	pts.append(Vector2(ox + 1290.0, 720.0))
	draw_colored_polygon(pts, col)

# ---------------- 水面 ----------------
func _water(e: Dictionary) -> void:
	var ox := _ox()
	var top := WATER_Y
	var bot := GROUND_Y
	var rows := 12
	var wcol: Color = _col(e["mid"].lerp(e["bot"], 0.5), 0.82)
	for i in rows:
		var f := float(i) / float(rows - 1)
		var c := wcol.lerp(_col(e["bot"], 0.58), f)
		draw_rect(Rect2(ox - 4, top + (bot - top) * float(i) / float(rows), 1288, (bot - top) / float(rows) + 1.0), c)
	# 波光
	var n := 26
	for i in n:
		var wy := top + 8.0 + float(i) * ((bot - top - 14.0) / float(n))
		var sp := 0.6 + 0.5 * float(i % 3)
		var xx := ox + fmod(float(i) * 173.0 + t * 26.0 * sp, 1400.0) - 60.0
		var ln := 26.0 + float((i * 29) % 70)
		var a := 0.10 + 0.10 * (0.5 + 0.5 * sin(t * 1.3 + float(i)))
		draw_line(Vector2(xx, wy), Vector2(xx + ln, wy), Color(1, 1, 1, a + 0.06 * float(e["light"] - 0.6)), 1.6)
	# 日月倒影
	var ref_x := ox + 640.0 + float(e["sx"]) * 0.62
	if float(e["sg"]) > 0.05:
		var sc: Color = e["sun"]
		for i in 9:
			var ry := top + 10.0 + float(i) * 12.0
			var rw := 16.0 + float(i) * 3.0 + sin(t * 2.0 + float(i)) * 6.0
			draw_line(Vector2(ref_x - rw, ry), Vector2(ref_x + rw, ry), Color(sc.r, sc.g, sc.b, 0.20 * float(e["sg"])), 2.0)
	# 岸线
	draw_line(Vector2(ox - 4, bot), Vector2(ox + 1284, bot), Color(1, 1, 1, 0.22), 2.0)

# ---------------- 地面 ----------------
func _ground(e: Dictionary) -> void:
	var ox := _ox()
	if e["interior"]:
		# 室内地板
		var g1: Color = e["g1"]; var g2: Color = e["g2"]
		draw_rect(Rect2(ox - 4, GROUND_Y, 1288, 164), g1)
		draw_rect(Rect2(ox - 4, GROUND_Y + 70, 1288, 94), g1.lerp(g2, 0.55))
		draw_rect(Rect2(ox - 4, GROUND_Y + 128, 1288, 36), g2)
		var gk: String = e["ground"]
		if gk == "wood":
			var px := -fmod(ox, 150.0)
			while px < 1280.0:
				draw_line(Vector2(ox + px, GROUND_Y), Vector2(ox + px - 30.0, 720), _col(g2, 1.0, 0.35), 1.5)
				px += 150.0
			for ry in [GROUND_Y + 44.0, GROUND_Y + 92.0, GROUND_Y + 142.0]:
				draw_line(Vector2(ox, ry), Vector2(ox + 1280, ry), _col(g2, 1.0, 0.3), 1.5)
		elif gk == "tiles":
			var tx0 := -fmod(ox, 96.0)
			var row := 0
			var yy := GROUND_Y
			while yy < 720.0:
				var xx := tx0 - (48.0 if row % 2 == 1 else 0.0)
				while xx < 1280.0:
					if int((xx + 96.0 + fmod(ox, 96.0)) / 96.0 + row) % 2 == 0:
						draw_rect(Rect2(ox + xx + 1, yy + 1, 94, yy_step(row) - 2), _col(g1, 0.86, 0.8))
					xx += 96.0
				yy += yy_step(row); row += 1
		return
	var g1: Color = e["g1"]; var g2: Color = e["g2"]
	var gk: String = e["ground"]
	if gk == "cloud":
		# 云海：天空延续，底下堆满云团
		for i in 16:
			var cx := ox + float(i) * 92.0 - 30.0 + sin(t * 0.3 + float(i)) * 18.0
			var cy := GROUND_Y + 14.0 + float((i * 37) % 44)
			_oval(Vector2(cx, cy), 96.0, 46.0, Color(0.97, 0.90, 0.96, 0.75))
			_oval(Vector2(cx + 40.0, cy + 16.0), 80.0, 40.0, Color(0.90, 0.80, 0.92, 0.7))
		return
	draw_rect(Rect2(ox - 4, GROUND_Y, 1288, 164), g1)
	draw_rect(Rect2(ox - 4, GROUND_Y + 64, 1288, 100), g1.lerp(g2, 0.55))
	draw_rect(Rect2(ox - 4, GROUND_Y + 122, 1288, 42), g2)
	draw_line(Vector2(ox - 4, GROUND_Y), Vector2(ox + 1284, GROUND_Y), _col(g1, 1.25, 0.6), 2.0)
	if gk == "road":
		var dash := 46.0
		var x0: float = floor((ox - 40.0) / 110.0) * 110.0
		while x0 < ox + 1320.0:
			draw_line(Vector2(x0, GROUND_Y + 22), Vector2(x0 + dash, GROUND_Y + 22), Color(0.86, 0.86, 0.80, 0.55), 4.0)
			x0 += 110.0
	elif gk == "sand":
		var x1: float = floor((ox - 60.0) / 130.0) * 130.0
		while x1 < ox + 1360.0:
			draw_line(Vector2(x1, GROUND_Y + 34), Vector2(x1 + 74, GROUND_Y + 34), _col(g2, 1.3, 0.35), 2.0)
			draw_line(Vector2(x1 + 30, GROUND_Y + 82), Vector2(x1 + 116, GROUND_Y + 82), _col(g2, 1.3, 0.3), 2.0)
			x1 += 130.0
	elif gk == "stone" or gk == "metal":
		var x2: float = floor((ox - 80.0) / 140.0) * 140.0
		while x2 < ox + 1360.0:
			draw_line(Vector2(x2, GROUND_Y + 4), Vector2(x2 - 18.0, 720), _col(g2, 1.0, 0.35), 1.5)
			draw_circle(Vector2(x2 + 22, GROUND_Y + 16), 2.4, _col(g2, 1.6, 0.45))
			x2 += 140.0
	elif gk == "snow":
		for i in 40:
			var sx := ox + fmod(float(i) * 137.0, 1300.0)
			var sy := GROUND_Y + 8.0 + float((i * 53) % 140)
			draw_circle(Vector2(sx, sy), 1.6, Color(1, 1, 1, 0.5 + 0.3 * sin(mt * 2.0 + float(i))))
	elif gk == "dirt":
		for i in 26:
			var sx := ox + fmod(float(i) * 197.0, 1300.0)
			var sy := GROUND_Y + 12.0 + float((i * 71) % 140)
			_oval(Vector2(sx, sy), 8.0 + float(i % 4) * 3.0, 2.6, _col(g2, 1.2, 0.5))

func yy_step(row: int) -> float:
	return 32.0 + float(row) * 8.0

# ---------------- 前景细节 ----------------
func _foreground(e: Dictionary) -> void:
	if e["interior"]:
		return
	var ox := _ox()
	var gk: String = e["ground"]
	var x0: float = floor((ox - 60.0) / 84.0) * 84.0
	var x: float = x0
	var leaf_s: String = str(theme.get("leaf", ""))
	while x < ox + 1340.0:
		var h := float(absi(int(x) * 7919 + 13) % 1000) / 1000.0
		if gk == "grass":
			var c := _col(e["g1"], 0.72 + h * 0.3)
			if h < 0.62:
				_tuft(x + h * 40.0, GROUND_Y + 12.0 + h * 46.0, 0.7 + h * 0.8, c)
			else:
				draw_circle(Vector2(x + h * 30.0, GROUND_Y + 18.0 + h * 52.0), 3.0, _col(Color(1, 0.92, 0.62), 0.75 + 0.25 * sin(mt * 1.4 + h * 9.0)))
		elif gk == "snow":
			_tuft(x + h * 30.0, GROUND_Y + 20.0 + h * 50.0, 0.5, _col(e["g2"], 0.9, 0.55))
		elif gk == "sand":
			draw_line(Vector2(x, GROUND_Y + 30.0 + h * 60.0), Vector2(x + 22.0, GROUND_Y + 28.0 + h * 60.0), _col(e["g2"], 1.1, 0.35), 1.6)
		elif gk == "dirt" and h < 0.4:
			_tuft(x + h * 26.0, GROUND_Y + 16.0 + h * 54.0, 0.6, _col(e["g2"], 1.15))
		x += 84.0

func _tuft(cx: float, by: float, sc: float, col: Color) -> void:
	for i in 3:
		var dx := float(i - 1) * 5.0 * sc
		draw_line(Vector2(cx + dx, by), Vector2(cx + dx * 1.9, by - 12.0 * sc), col, 1.8)

# ---------------- 天气粒子 ----------------
func _weather(e: Dictionary) -> void:
	if e["calm"] > 0.5:
		return
	var ox := _ox()
	var amb: Array = theme.get("ambient", [])
	for a in amb:
		var kind: String = str(a)
		if kind == "rain":
			for i in 70:
				var sx := ox + fmod(float(i) * 173.0 + float((i * 37) % 90) - t * 120.0, 1400.0) - 40.0
				var sy := fmod(float(i) * 97.0 + t * (620.0 + float(i % 5) * 40.0), 720.0)
				draw_line(Vector2(sx, sy), Vector2(sx - 5.0, sy + 18.0), Color(0.78, 0.86, 0.96, 0.36), 1.4)
		elif kind == "snow":
			for i in 60:
				var sx := ox + fmod(float(i) * 211.0 + sin(t * 0.6 + float(i)) * 30.0, 1300.0)
				var sy := fmod(float(i) * 113.0 + t * (36.0 + float(i % 4) * 12.0), 720.0)
				draw_circle(Vector2(sx, sy), 1.8 + float(i % 3) * 0.7, Color(0.97, 0.98, 1.0, 0.75))
		elif kind == "petals":
			for i in 34:
				var sx := ox + fmod(float(i) * 233.0 + sin(t * 0.8 + float(i)) * 44.0 - t * 14.0, 1300.0)
				var sy := fmod(float(i) * 131.0 + t * (26.0 + float(i % 5) * 9.0), 720.0)
				_oval(Vector2(sx, sy), 4.6, 2.4, Color(1.0, 0.78, 0.86, 0.8))
		elif kind == "leaves":
			for i in 22:
				var sx := ox + fmod(float(i) * 257.0 + sin(t * 0.7 + float(i)) * 40.0 - t * 20.0, 1300.0)
				var sy := fmod(float(i) * 143.0 + t * (34.0 + float(i % 4) * 10.0), 720.0)
				_oval(Vector2(sx, sy), 5.2, 2.6, _col(Color(0.86, 0.54, 0.26), 0.9, 0.82))
		elif kind == "dust":
			for i in 40:
				var sx := ox + fmod(float(i) * 191.0 + sin(t * 0.3 + float(i)) * 26.0, 1300.0)
				var sy := 120.0 + fmod(float(i) * 89.0 + cos(t * 0.25 + float(i)) * 20.0, 480.0)
				draw_circle(Vector2(sx, sy), 1.5, Color(1.0, 0.95, 0.82, 0.28 + 0.18 * sin(t + float(i))))
		elif kind == "embers":
			for i in 28:
				var sx := ox + fmod(float(i) * 227.0 + sin(t * 1.2 + float(i)) * 22.0, 1300.0)
				var sy := 720.0 - fmod(float(i) * 91.0 + t * (60.0 + float(i % 4) * 26.0), 640.0)
				draw_circle(Vector2(sx, sy), 2.0, Color(1.0, 0.62, 0.28, 0.75))
		elif kind == "fireflies":
			for i in 22:
				var sx := ox + fmod(float(i) * 271.0 + sin(t * 0.5 + float(i) * 1.7) * 60.0, 1300.0)
				var sy := 240.0 + fmod(float(i) * 109.0 + cos(t * 0.4 + float(i)) * 40.0, 300.0)
				var ga := 0.35 + 0.55 * absf(sin(mt * 1.5 + float(i) * 1.3))
				_oval(Vector2(sx, sy), 9.0, 9.0, Color(0.85, 1.0, 0.55, 0.10 * ga))
				draw_circle(Vector2(sx, sy), 2.4, Color(0.92, 1.0, 0.62, ga))
		elif kind == "spark":
			for i in 30:
				var sx := ox + fmod(float(i) * 241.0 + sin(t * 0.9 + float(i)) * 18.0, 1300.0)
				var sy := 720.0 - fmod(float(i) * 127.0 + t * (50.0 + float(i % 6) * 22.0), 640.0)
				var a2 := 0.3 + 0.5 * absf(sin(mt * 2.2 + float(i)))
				draw_line(Vector2(sx, sy), Vector2(sx, sy + 10.0), Color(e["accent"].r, e["accent"].g, e["accent"].b, a2), 1.6)
				draw_circle(Vector2(sx, sy), 1.8, Color(1, 1, 1, a2))
		elif kind == "bubbles":
			for i in 22:
				var sx := ox + fmod(float(i) * 213.0 + sin(t * 0.6 + float(i)) * 16.0, 1300.0)
				var sy := 720.0 - fmod(float(i) * 103.0 + t * (40.0 + float(i % 4) * 16.0), 680.0)
				draw_arc(Vector2(sx, sy), 4.0 + float(i % 4) * 2.0, 0.0, TAU, 12, Color(0.85, 0.97, 1.0, 0.45), 1.3)
		elif kind == "mist":
			for i in 5:
				var sx := ox + fmod(float(i) * 330.0 + t * 10.0, 1640.0) - 180.0
				_oval(Vector2(sx, 486.0 + float(i % 2) * 30.0), 300.0, 22.0, Color(1, 1, 1, 0.032))
		elif kind == "sand":
			for i in 16:
				var sx := ox + fmod(float(i) * 263.0 - t * 160.0, 1400.0)
				var sy := 400.0 + fmod(float(i) * 61.0 + sin(t * 0.8 + float(i)) * 12.0, 280.0)
				draw_line(Vector2(sx, sy), Vector2(sx + 46.0, sy - 2.0), Color(0.95, 0.82, 0.56, 0.25), 1.4)
		elif kind == "streaks":
			for i in 46:
				var sx := ox + fmod(float(i) * 197.0, 1400.0) - 60.0
				var sy := fmod(float(i) * 83.0, 720.0)
				var dx := (sx - (ox + 640.0))
				var dy := (sy - 380.0)
				var d := Vector2(dx, dy)
				if d.length() > 20.0:
					draw_line(Vector2(sx, sy), Vector2(sx, sy) + d.normalized() * (30.0 + float(i % 4) * 16.0), Color(0.82, 0.86, 1.0, 0.4), 1.4)
		elif kind == "bats":
			for i in 7:
				var bx := ox + fmod(float(i) * 317.0 + sin(t * 0.7 + float(i) * 1.9) * 160.0 + float(i) * 150.0, 1300.0)
				var by := 130.0 + float((i * 67) % 160) + sin(t * 1.6 + float(i)) * 14.0
				var fl := sin(mt * 9.0 + float(i) * 1.3) * 6.0
				draw_line(Vector2(bx, by), Vector2(bx - 12.0, by - fl), Color(0.05, 0.05, 0.08, 0.85), 2.2)
				draw_line(Vector2(bx, by), Vector2(bx + 12.0, by - fl), Color(0.05, 0.05, 0.08, 0.85), 2.2)

func _fog(e: Dictionary) -> void:
	if e["fog"] < 0.05:
		return
	var ox := _ox()
	var base: Color = e["bot"].lerp(Color(1, 1, 1), 0.38)
	var a := 0.105 * float(e["fog"])
	for k in 3:
		var yy := 528.0 - float(k) * 26.0
		var ak := a * (1.0 + float(k) * 0.55)
		_oval(Vector2(ox + 180.0 + float(k) * 90.0, yy), 520.0 - float(k) * 60.0, 30.0, Color(base.r, base.g, base.b, ak))
		_oval(Vector2(ox + 850.0 - float(k) * 80.0, yy + 6.0), 560.0 - float(k) * 70.0, 28.0, Color(base.r, base.g, base.b, ak))

func _lightning(e: Dictionary) -> void:
	var ph := fmod(mt, 7.0)
	if ph < 0.14 or (ph > 0.24 and ph < 0.34):
		var ox := _ox()
		draw_rect(Rect2(ox, 0, 1280, 720), Color(0.85, 0.90, 1.0, 0.16))
		var bx := ox + 300.0 + 400.0 * float(int(mt / 7.0) % 3)
		var pts := PackedVector2Array()
		var yy := 0.0
		var xx := bx
		while yy < 380.0:
			pts.append(Vector2(xx, yy))
			yy += 34.0
			xx += sin(yy * 0.11 + float(int(mt / 7.0))) * 28.0
		draw_polyline(pts, Color(0.92, 0.96, 1.0, 0.85), 3.0)

# ================= 地景道具 =================
func _leaf_c(e: Dictionary, lum: float = 1.0) -> Color:
	var base := Color(0.30, 0.52, 0.30)
	var lk := str(theme.get("leaf", ""))
	if lk != "":
		base = Color(lk)
	var c: Color = _adj(base, float(e["light"]) * lum * 1.3, 0.0, Color(1, 1, 1))
	if float(e["calm"]) > 0.5:
		c = _adj(c, 0.8, 0.7, Color(1, 1, 1))
	return c

func _trunk_c(e: Dictionary) -> Color:
	return _adj(Color(0.30, 0.20, 0.13), float(e["light"]) * 1.1, 0.1, Color(1, 1, 1))

func _halo(c: Vector2, r: float, col: Color, a: float = 0.16) -> void:
	for k in 3:
		_oval(c, r * (1.0 + 0.55 * float(k)), r * (1.0 + 0.55 * float(k)), Color(col.r, col.g, col.b, a / (1.0 + float(k))))

func _props(e: Dictionary) -> void:
	var props: Array = theme.get("props", [])
	if props.is_empty():
		return
	var n := props.size()
	var ox := _ox()
	var by := GROUND_Y - (10.0 if e["water"] else 0.0)
	var s_lo := clampi(int(floor((ox - 560.0 - START_X) / SEG_W)), 0, seg_n - 1)
	var s_hi := clampi(int(floor((ox + 1840.0 - START_X) / SEG_W)), 0, seg_n - 1)
	for s in range(s_lo, s_hi + 1):
		var cx: float = START_X + SEG_W * float(s) + SEG_W * 0.5
		var es: Dictionary = _env_cache[s]
		_draw_prop(str(props[(s * 2 + 1) % n]), cx - 215.0, by, 0.72, es, s)
		_draw_prop(str(props[(s * 2 + 2) % n]), cx + 215.0, by, 0.78, es, s)
		_draw_prop(str(props[s % n]), cx, by, 1.0, es, s)

func _draw_prop(nm: String, cx: float, by: float, sc: float, e: Dictionary, s: int) -> void:
	match nm:
		"tree": _p_tree(cx, by, sc, e)
		"big_tree": _p_tree(cx, by, sc * 1.25, e)
		"jungle": _p_jungle(cx, by, sc, e)
		"rpg_tree": _p_rpg_tree(cx, by, sc, e)
		"pine": _p_pine(cx, by, sc, e)
		"cypress": _p_cypress(cx, by, sc, e)
		"bare": _p_bare(cx, by, sc, e)
		"sakura": _p_sakura(cx, by, sc, e)
		"palm": _p_palm(cx, by, sc, e)
		"bamboo": _p_bamboo(cx, by, sc, e)
		"willow": _p_willow(cx, by, sc, e)
		"oak": _p_oak(cx, by, sc, e)
		"bush": _p_bush(cx, by, sc, e)
		"fern": _p_fern(cx, by, sc, e)
		"flower": _p_flower(cx, by, sc, e)
		"reed": _p_reed(cx, by, sc, e)
		"mushroom": _p_mushroom(cx, by, sc, e)
		"rock": _p_rock(cx, by, sc, e)
		"crystal": _p_crystal(cx, by, sc, e)
		"stalagmite": _p_stalagmite(cx, by, sc, e)
		"coral": _p_coral(cx, by, sc, e)
		"dune": _p_dune(cx, by, sc, e)
		"mountain": _p_mountain(cx, by, sc, e)
		"waterfall": _p_waterfall(cx, by, sc, e)
		"iceberg": _p_iceberg(cx, by, sc, e)
		"house": _p_house(cx, by, sc, e, false)
		"cabin": _p_house(cx, by, sc, e, true)
		"haunted_house": _p_haunted(cx, by, sc, e)
		"tent": _p_tent(cx, by, sc, e)
		"yurt": _p_yurt(cx, by, sc, e)
		"shrine": _p_shrine(cx, by, sc, e)
		"temple": _p_temple(cx, by, sc, e)
		"spire": _p_spire(cx, by, sc, e)
		"torii": _p_torii(cx, by, sc, e)
		"stone_lantern": _p_stone_lantern(cx, by, sc, e)
		"church": _p_church(cx, by, sc, e)
		"abbey": _p_abbey(cx, by, sc, e)
		"tower": _p_tower(cx, by, sc, e)
		"lighthouse": _p_lighthouse(cx, by, sc, e)
		"mill": _p_mill(cx, by, sc, e)
		"stall": _p_stall(cx, by, sc, e)
		"skyline": _p_skyline(cx, by, sc, e)
		"factory": _p_factory(cx, by, sc, e)
		"crane": _p_crane(cx, by, sc, e)
		"bridge": _p_bridge(cx, by, sc, e)
		"pier": _p_pier(cx, by, sc, e)
		"rail": _p_rail(cx, by, sc, e)
		"signal": _p_signal(cx, by, sc, e)
		"train": _p_train(cx, by, sc, e)
		"car": _p_car(cx, by, sc, e)
		"sailboat": _p_sailboat(cx, by, sc, e)
		"whale": _p_whale(cx, by, sc, e)
		"jelly": _p_jelly(cx, by, sc, e)
		"nautilus": _p_nautilus(cx, by, sc, e)
		"dragon": _p_dragon(cx, by, sc, e)
		"buddha": _p_buddha(cx, by, sc, e)
		"gong": _p_gong(cx, by, sc, e)
		"drum": _p_drum(cx, by, sc, e)
		"totem": _p_totem(cx, by, sc, e)
		"prayer_flags": _p_prayer_flags(cx, by, sc, e)
		"campfire": _p_campfire(cx, by, sc, e)
		"lantern": _p_lantern(cx, by, sc, e)
		"streetlamp": _p_streetlamp(cx, by, sc, e)
		"bookshelf": _p_bookshelf(cx, by, sc, e)
		"fireplace": _p_fireplace(cx, by, sc, e)
		"candle": _p_candle(cx, by, sc, e)
		"lamp": _p_lamp(cx, by, sc, e)
		"window": _p_window(cx, by, sc, e)
		"clock": _p_clock(cx, by, sc, e)
		"piano": _p_piano(cx, by, sc, e)
		"gramophone": _p_gramophone(cx, by, sc, e)
		"cassette": _p_cassette(cx, by, sc, e)
		"table": _p_table(cx, by, sc, e)
		"chair": _p_chair(cx, by, sc, e)
		"sofa": _p_sofa(cx, by, sc, e)
		"bed": _p_bed(cx, by, sc, e)
		"cat": _p_cat(cx, by, sc, e)
		"plant": _p_plant(cx, by, sc, e)
		"desk": _p_desk(cx, by, sc, e)
		"rack": _p_rack(cx, by, sc, e)
		"gear": _p_gear(cx, by, sc, e)
		"fan": _p_fan(cx, by, sc, e)
		"washer": _p_washer(cx, by, sc, e)
		"screen": _p_screen(cx, by, sc, e)
		"speaker": _p_speaker(cx, by, sc, e)
		"dumbbell": _p_dumbbell(cx, by, sc, e)
		"bench": _p_bench(cx, by, sc, e)
		"pew": _p_bench(cx, by, sc, e)
		"fountain": _p_fountain(cx, by, sc, e)
		"antenna": _p_antenna(cx, by, sc, e)
		"planet": _p_planet(cx, by, sc, e)
		"eclipse": _p_eclipse(cx, by, sc, e)
		"rocket": _p_rocket(cx, by, sc, e)
		"rings": _p_rings(cx, by, sc, e)
		"monument": _p_monument(cx, by, sc, e)
		"ruin": _p_ruin(cx, by, sc, e)
		"marimba": _p_marimba(cx, by, sc, e)
		"birds": _p_birds(cx, by, sc, e)
		_: _p_tree(cx, by, sc, e)

func _p_tree(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var tr := _trunk_c(e)
	var lf := _leaf_c(e, 1.0)
	var sw := sin(t * 1.2 + cx * 0.01) * 3.0
	draw_rect(Rect2(cx - 9.0 * sc, by - 110.0 * sc, 18.0 * sc, 110.0 * sc), tr)
	_oval(Vector2(cx + sw, by - 150.0 * sc), 56.0 * sc, 48.0 * sc, lf)
	_oval(Vector2(cx - 40.0 * sc + sw, by - 118.0 * sc), 38.0 * sc, 34.0 * sc, _col(lf, 0.86))
	_oval(Vector2(cx + 42.0 * sc + sw, by - 122.0 * sc), 40.0 * sc, 34.0 * sc, _col(lf, 1.1))
	_oval(Vector2(cx + sw * 0.5, by - 182.0 * sc), 32.0 * sc, 26.0 * sc, _col(lf, 1.15))

func _p_jungle(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var tr := _trunk_c(e)
	var lf := _leaf_c(e, 0.92)
	draw_rect(Rect2(cx - 12.0 * sc, by - 140.0 * sc, 24.0 * sc, 140.0 * sc), tr)
	for i in 5:
		var a := -2.6 + float(i) * 0.62
		var ex := cx + cos(a) * 86.0 * sc
		var ey := by - 170.0 * sc + sin(a) * 44.0 * sc
		draw_line(Vector2(cx, by - 150.0 * sc), Vector2(ex, ey), _col(lf, 0.8), 5.0 * sc)
		_oval(Vector2(ex, ey), 36.0 * sc, 18.0 * sc, lf)
	for i in 3:
		draw_line(Vector2(cx - 30.0 * sc + float(i) * 30.0 * sc, by - 158.0 * sc), Vector2(cx - 34.0 * sc + float(i) * 34.0 * sc, by - 76.0 * sc), _col(lf, 0.7, 0.8), 2.0)

func _p_rpg_tree(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var tr := _adj(Color(0.16, 0.12, 0.10), float(e["light"]) * 1.2, 0.2, Color(1, 1, 1))
	var lf := _leaf_c(e, 0.7)
	draw_rect(Rect2(cx - 10.0 * sc, by - 120.0 * sc, 20.0 * sc, 120.0 * sc), tr)
	for i in 4:
		var dx := (-1.0 if i % 2 == 0 else 1.0) * (52.0 + float(i) * 8.0) * sc
		var yy := by - (98.0 + float(i) * 20.0) * sc
		draw_line(Vector2(cx, yy), Vector2(cx + dx, yy - 34.0 * sc), tr, 7.0 * sc)
		_oval(Vector2(cx + dx, yy - 42.0 * sc), 30.0 * sc, 15.0 * sc, lf)
	_oval(Vector2(cx, by - 160.0 * sc), 40.0 * sc, 30.0 * sc, lf)

func _p_pine(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var tr := _trunk_c(e)
	var lf := _leaf_c(e, 0.85)
	draw_rect(Rect2(cx - 6.0 * sc, by - 36.0 * sc, 12.0 * sc, 36.0 * sc), tr)
	var snow := bool(e["snowcap"])
	for i in 4:
		var w := (46.0 - float(i) * 9.0) * sc
		var yy := by - (34.0 + float(i) * 42.0) * sc
		var c := _col(lf, 0.86 + float(i) * 0.08)
		draw_colored_polygon(PackedVector2Array([Vector2(cx - w, yy), Vector2(cx + w, yy), Vector2(cx, yy - 64.0 * sc)]), c)
		if snow:
			draw_colored_polygon(PackedVector2Array([Vector2(cx - w * 0.7, yy - 38.0 * sc), Vector2(cx + w * 0.7, yy - 38.0 * sc), Vector2(cx, yy - 64.0 * sc)]), Color(0.96, 0.98, 1.0, 0.85))

func _p_cypress(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var tr := _trunk_c(e)
	var lf := _leaf_c(e, 0.62)
	draw_rect(Rect2(cx - 5.0 * sc, by - 30.0 * sc, 10.0 * sc, 30.0 * sc), tr)
	_oval(Vector2(cx, by - 128.0 * sc), 22.0 * sc, 106.0 * sc, lf)
	_oval(Vector2(cx - 5.0 * sc, by - 150.0 * sc), 13.0 * sc, 70.0 * sc, _col(lf, 1.14))

func _p_bare(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var tr := _trunk_c(e)
	draw_line(Vector2(cx, by), Vector2(cx, by - 132.0 * sc), tr, 12.0 * sc)
	for i in 5:
		var side := -1.0 if i % 2 == 0 else 1.0
		var y0 := by - (60.0 + float(i) * 16.0) * sc
		var x1 := cx + side * (44.0 + float(i) * 8.0) * sc
		draw_line(Vector2(cx, y0), Vector2(x1, y0 - 38.0 * sc), tr, 5.0 * sc)
		draw_line(Vector2(x1, y0 - 38.0 * sc), Vector2(x1 + side * 22.0 * sc, y0 - 62.0 * sc), tr, 3.0 * sc)

func _p_sakura(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var tr := _trunk_c(e)
	var lf := _adj(Color(0.96, 0.62, 0.76), float(e["light"]) * 1.1, 0.0, Color(1, 1, 1))
	var sw := sin(t * 1.1 + cx * 0.01) * 4.0
	draw_line(Vector2(cx, by), Vector2(cx - 6.0 * sc, by - 76.0 * sc), tr, 12.0 * sc)
	draw_line(Vector2(cx - 4.0 * sc, by - 70.0 * sc), Vector2(cx + 36.0 * sc, by - 112.0 * sc), tr, 7.0 * sc)
	for i in 6:
		var a := float(i) * 1.05 + 0.4
		var px := cx + cos(a) * (44.0 + sw) * sc
		var py := by - (140.0 + sin(a) * 30.0) * sc
		_oval(Vector2(px, py), 32.0 * sc, 26.0 * sc, lf if i % 2 == 0 else _col(lf, 1.12, 0.92))
	_oval(Vector2(cx + sw, by - 140.0 * sc), 40.0 * sc, 32.0 * sc, _col(lf, 1.08))

func _p_palm(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var tr := _adj(Color(0.42, 0.30, 0.18), float(e["light"]) * 1.05, 0.0, Color(1, 1, 1))
	var lf := _leaf_c(e, 0.95)
	for i in 7:
		var f := float(i) / 6.0
		draw_circle(Vector2(cx + sin(f * 1.6) * 26.0 * sc, by - f * 150.0 * sc), 9.0 * sc - f * 2.0, tr)
	var top := Vector2(cx + sin(1.6) * 26.0 * sc, by - 150.0 * sc)
	for i in 6:
		var a := -3.0 + float(i) * 0.62 + sin(t * 0.9 + i) * 0.04
		var ex := top.x + cos(a) * 88.0 * sc
		var ey := top.y + sin(a) * 46.0 * sc
		draw_line(top, Vector2((top.x + ex) * 0.5, top.y + sin(a) * 62.0 * sc), lf, 7.0 * sc)
		draw_line(Vector2((top.x + ex) * 0.5, top.y + sin(a) * 62.0 * sc), Vector2(ex, ey), lf, 5.0 * sc)

func _p_bamboo(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var lf := _leaf_c(e, 1.05)
	for i in 5:
		var bx := cx + float(i - 2) * 20.0 * sc
		var h := (140.0 + float((i * 37) % 50)) * sc
		var top_y := by - h
		draw_line(Vector2(bx, by), Vector2(bx + float(i - 2) * 3.0, top_y), _col(lf, 0.85), 6.0 * sc)
		for j in 5:
			var jy := by - h * float(j + 1) / 5.5
			draw_line(Vector2(bx - 5.0 * sc, jy), Vector2(bx + 5.0 * sc, jy), _col(lf, 0.55), 2.0)
		for j in 3:
			var ly := top_y + float(j) * 22.0 * sc
			var sgn := -1.0 if j % 2 == 0 else 1.0
			draw_line(Vector2(bx, ly), Vector2(bx + sgn * 26.0 * sc, ly - 10.0 * sc), lf, 3.0 * sc)

func _p_willow(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var tr := _trunk_c(e)
	var lf := _leaf_c(e, 0.95)
	draw_rect(Rect2(cx - 10.0 * sc, by - 110.0 * sc, 20.0 * sc, 110.0 * sc), tr)
	_oval(Vector2(cx, by - 148.0 * sc), 64.0 * sc, 38.0 * sc, lf)
	for i in 9:
		var dx := -64.0 + float(i) * 16.0
		var ln := 56.0 + float((i * 23) % 34)
		draw_line(Vector2(cx + dx * sc, by - 140.0 * sc), Vector2(cx + (dx + sin(t + i) * 6.0) * sc, by - 140.0 * sc + ln * sc), _col(lf, 0.82, 0.85), 3.0 * sc)

func _p_oak(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var tr := _trunk_c(e)
	var lf := _leaf_c(e, 1.0)
	draw_rect(Rect2(cx - 26.0 * sc, by - 110.0 * sc, 52.0 * sc, 110.0 * sc), tr)
	draw_rect(Rect2(cx - 46.0 * sc, by - 16.0 * sc, 92.0 * sc, 16.0 * sc), tr)
	for i in 7:
		var a := float(i) * 0.9
		_oval(Vector2(cx + cos(a) * 68.0 * sc, by - (162.0 + sin(a) * 36.0) * sc), 50.0 * sc, 40.0 * sc, _col(lf, 0.86 + 0.05 * float(i)))
	_oval(Vector2(cx, by - 190.0 * sc), 62.0 * sc, 46.0 * sc, _col(lf, 1.08))

func _p_bush(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var lf := _leaf_c(e, 0.9)
	_oval(Vector2(cx - 20.0 * sc, by - 18.0 * sc), 26.0 * sc, 20.0 * sc, lf)
	_oval(Vector2(cx + 16.0 * sc, by - 20.0 * sc), 28.0 * sc, 22.0 * sc, _col(lf, 1.1))
	_oval(Vector2(cx, by - 28.0 * sc), 24.0 * sc, 24.0 * sc, _col(lf, 0.95))

func _p_fern(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var lf := _leaf_c(e, 1.02)
	for i in 7:
		var a := -2.4 + float(i) * 0.42
		var ex := cx + cos(a) * 62.0 * sc
		var ey := by - 30.0 * sc + sin(a) * 58.0 * sc
		draw_line(Vector2(cx, by), Vector2(ex, ey), lf, 5.0 * sc)
		for j in 4:
			var f := float(j + 1) / 5.0
			var px := lerpf(cx, ex, f)
			var py := lerpf(by, ey, f)
			draw_line(Vector2(px, py), Vector2(px + 9.0 * sc, py - 6.0 * sc), _col(lf, 0.86), 2.6 * sc)

func _p_flower(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var stem := _leaf_c(e, 0.95)
	var cs := [Color(1.0, 0.72, 0.78), Color(1.0, 0.88, 0.48), Color(0.92, 0.80, 1.0), Color(1.0, 0.60, 0.46)]
	for i in 6:
		var fx := cx + float(i - 3) * 15.0 * sc + float((i * 17) % 9)
		var h := (24.0 + float((i * 13) % 18)) * sc
		draw_line(Vector2(fx, by), Vector2(fx, by - h), stem, 2.2 * sc)
		var pc: Color = _adj(cs[i % cs.size()], float(e["light"]) * 1.05, 0.0, Color(1, 1, 1))
		for k in 5:
			var a := TAU * float(k) / 5.0 + float(i)
			draw_circle(Vector2(fx + cos(a) * 5.0 * sc, by - h + sin(a) * 5.0 * sc), 4.2 * sc, pc)
		draw_circle(Vector2(fx, by - h), 3.0 * sc, Color(1.0, 0.94, 0.62))

func _p_reed(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var lf := _leaf_c(e, 0.86)
	for i in 7:
		var rx := cx + float(i - 3) * 11.0 * sc
		var h := (60.0 + float((i * 31) % 46)) * sc
		var bend := sin(t * 1.3 + float(i)) * 4.0 * sc
		draw_line(Vector2(rx, by), Vector2(rx + bend, by - h), lf, 3.0 * sc)
		if i % 2 == 0:
			_oval(Vector2(rx + bend, by - h - 8.0 * sc), 4.2 * sc, 12.0 * sc, _adj(Color(0.42, 0.28, 0.16), float(e["light"]) * 1.1, 0.0, Color(1, 1, 1)))

func _p_mushroom(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var cap: Color = _adj(Color(0.86, 0.34, 0.32), float(e["light"]) * 1.15, 0.1, Color(1, 1, 1))
	if str(theme.get("sky", "")) == "violet":
		cap = _adj(Color(0.62, 0.42, 1.0), float(e["light"]) * 1.2, 0.0, Color(1, 1, 1))
	var stem := _adj(Color(0.90, 0.86, 0.76), float(e["light"]) * 1.05, 0.1, Color(1, 1, 1))
	_halo(Vector2(cx, by - 70.0 * sc), 46.0 * sc, _col(cap, 1.2), 0.16)
	for i in 3:
		var mx := cx + float(i - 1) * 54.0 * sc
		var mh := (46.0 + float((i * 29) % 40)) * sc
		var mw := (30.0 + float(i % 2) * 16.0) * sc
		draw_rect(Rect2(mx - 7.0 * sc, by - mh, 14.0 * sc, mh), stem)
		_oval(Vector2(mx, by - mh), mw, mw * 0.62, cap)
		draw_circle(Vector2(mx - mw * 0.4, by - mh - mw * 0.2), 3.6 * sc, Color(1, 1, 1, 0.8))
		draw_circle(Vector2(mx + mw * 0.25, by - mh - mw * 0.28), 2.8 * sc, Color(1, 1, 1, 0.7))
		draw_circle(Vector2(mx + mw * 0.42, by - mh + mw * 0.05), 2.2 * sc, Color(1, 1, 1, 0.65))

func _p_rock(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var c: Color = _adj(e["m2"], 1.35, 0.1, Color(1, 1, 1))
	draw_colored_polygon(PackedVector2Array([Vector2(cx - 52.0 * sc, by), Vector2(cx - 36.0 * sc, by - 46.0 * sc), Vector2(cx - 4.0 * sc, by - 64.0 * sc), Vector2(cx + 30.0 * sc, by - 40.0 * sc), Vector2(cx + 48.0 * sc, by)]), c)
	draw_colored_polygon(PackedVector2Array([Vector2(cx - 36.0 * sc, by - 46.0 * sc), Vector2(cx - 4.0 * sc, by - 64.0 * sc), Vector2(cx + 2.0 * sc, by - 40.0 * sc)]), _col(c, 1.3))
	draw_colored_polygon(PackedVector2Array([Vector2(cx + 34.0 * sc, by), Vector2(cx + 48.0 * sc, by - 26.0 * sc), Vector2(cx + 72.0 * sc, by - 16.0 * sc), Vector2(cx + 74.0 * sc, by)]), _col(c, 0.82))

func _p_crystal(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var ac: Color = e["accent"]
	_halo(Vector2(cx, by - 70.0 * sc), 66.0 * sc, ac, 0.2)
	for i in 3:
		var mx := cx + float(i - 1) * 34.0 * sc
		var hh := (78.0 - absf(float(i - 1)) * 26.0) * sc
		var ww := 18.0 * sc
		var pts := PackedVector2Array([Vector2(mx - ww, by), Vector2(mx - ww, by - hh * 0.7), Vector2(mx, by - hh), Vector2(mx + ww, by - hh * 0.7), Vector2(mx + ww, by)])
		draw_colored_polygon(pts, _col(ac, 0.72, 0.92))
		draw_colored_polygon(PackedVector2Array([Vector2(mx - ww, by), Vector2(mx - ww, by - hh * 0.7), Vector2(mx, by - hh), Vector2(mx - 2.0 * sc, by)]), _col(ac, 1.25, 0.95))
		var gf := 0.5 + 0.5 * sin(mt * 2.0 + float(i))
		draw_circle(Vector2(mx, by - hh * 0.52), 4.0 * sc, Color(1, 1, 1, 0.5 + 0.4 * gf))

func _p_stalagmite(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var c: Color = _col(e["m2"], 1.3)
	for i in 3:
		var sx := cx + float(i - 1) * 40.0 * sc
		var h := (40.0 + float((i * 31) % 44)) * sc
		draw_colored_polygon(PackedVector2Array([Vector2(sx - 20.0 * sc, by), Vector2(sx + 20.0 * sc, by), Vector2(sx, by - h)]), c)
		draw_colored_polygon(PackedVector2Array([Vector2(sx - 20.0 * sc, by), Vector2(sx, by), Vector2(sx, by - h)]), _col(c, 1.3))

func _p_coral(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var c := Color(0.96, 0.54, 0.62)
	for i in 4:
		var ox2 := cx + float(i - 1) * 26.0 * sc
		var h := (50.0 + float((i * 37) % 40)) * sc
		draw_line(Vector2(ox2, by), Vector2(ox2, by - h), c, 7.0 * sc)
		draw_line(Vector2(ox2, by - h * 0.5), Vector2(ox2 - 18.0 * sc, by - h * 0.8), c, 5.0 * sc)
		draw_line(Vector2(ox2, by - h * 0.62), Vector2(ox2 + 18.0 * sc, by - h * 0.92), c, 5.0 * sc)
		draw_circle(Vector2(ox2 - 18.0 * sc, by - h * 0.8), 5.0 * sc, _col(c, 1.2))
		draw_circle(Vector2(ox2 + 18.0 * sc, by - h * 0.92), 5.0 * sc, _col(c, 1.2))

func _p_dune(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var c: Color = _col(e["g1"], 0.86)
	_oval(Vector2(cx - 40.0 * sc, by), 160.0 * sc, 62.0 * sc, c)
	_oval(Vector2(cx + 70.0 * sc, by), 130.0 * sc, 44.0 * sc, _col(c, 0.8))
	draw_arc(Vector2(cx - 30.0 * sc, by), 110.0 * sc, 3.5, 5.2, 18, _col(c, 1.2, 0.6), 2.0)

func _p_mountain(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var c: Color = _col(e["m1"], 0.9)
	var snow := Color(0.96, 0.97, 1.0, 0.92)
	var peak := Vector2(cx, by - 360.0 * sc)
	draw_colored_polygon(PackedVector2Array([Vector2(cx - 240.0 * sc, by), peak, Vector2(cx + 240.0 * sc, by)]), c)
	draw_colored_polygon(PackedVector2Array([Vector2(cx - 240.0 * sc, by), peak, Vector2(cx - 60.0 * sc, by)]), _col(c, 0.78))
	draw_colored_polygon(PackedVector2Array([Vector2(cx - 86.0 * sc, by - 230.0 * sc), peak, Vector2(cx + 94.0 * sc, by - 220.0 * sc), Vector2(cx + 44.0 * sc, by - 250.0 * sc), Vector2(cx - 20.0 * sc, by - 236.0 * sc)]), snow)

func _p_waterfall(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var ck: Color = _col(e["m2"], 1.15)
	draw_colored_polygon(PackedVector2Array([Vector2(cx - 130.0 * sc, by), Vector2(cx - 110.0 * sc, by - 250.0 * sc), Vector2(cx - 40.0 * sc, by - 270.0 * sc), Vector2(cx - 40.0 * sc, by)]), _col(ck, 0.9))
	draw_colored_polygon(PackedVector2Array([Vector2(cx + 130.0 * sc, by), Vector2(cx + 110.0 * sc, by - 240.0 * sc), Vector2(cx + 40.0 * sc, by - 264.0 * sc), Vector2(cx + 40.0 * sc, by)]), ck)
	var wc := Color(0.66, 0.84, 0.97, 0.62)
	draw_rect(Rect2(cx - 38.0 * sc, by - 262.0 * sc, 76.0 * sc, 262.0 * sc), wc)
	draw_rect(Rect2(cx - 20.0 * sc, by - 262.0 * sc, 40.0 * sc, 262.0 * sc), Color(0.90, 0.96, 1.0, 0.42))
	for i in 9:
		var yy := fmod(float(i) * 33.0 + t * 190.0, 262.0)
		draw_line(Vector2(cx - 34.0 * sc, by - 262.0 * sc + yy), Vector2(cx - 34.0 * sc, by - 262.0 * sc + yy + 22.0), Color(1, 1, 1, 0.7), 3.0)
		draw_line(Vector2(cx + 26.0 * sc, by - 262.0 * sc + fmod(yy + 60.0, 262.0)), Vector2(cx + 26.0 * sc, by - 262.0 * sc + fmod(yy + 82.0, 262.0)), Color(1, 1, 1, 0.6), 2.4)
	_oval(Vector2(cx, by - 4.0 * sc), 90.0 * sc, 22.0 * sc, Color(0.92, 0.97, 1.0, 0.6))

func _p_iceberg(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var c := Color(0.84, 0.94, 0.99, 0.92)
	draw_colored_polygon(PackedVector2Array([Vector2(cx - 90.0 * sc, by), Vector2(cx - 60.0 * sc, by - 70.0 * sc), Vector2(cx - 20.0 * sc, by - 120.0 * sc), Vector2(cx + 20.0 * sc, by - 84.0 * sc), Vector2(cx + 64.0 * sc, by - 60.0 * sc), Vector2(cx + 98.0 * sc, by)]), c)
	draw_colored_polygon(PackedVector2Array([Vector2(cx - 60.0 * sc, by - 70.0 * sc), Vector2(cx - 20.0 * sc, by - 120.0 * sc), Vector2(cx + 20.0 * sc, by - 84.0 * sc), Vector2(cx - 4.0 * sc, by)]), Color(1, 1, 1, 0.75))
	draw_line(Vector2(cx - 100.0 * sc, by), Vector2(cx + 108.0 * sc, by), Color(1, 1, 1, 0.5), 2.0)

func _p_house(cx: float, by: float, sc: float, e: Dictionary, log_cabin: bool) -> void:
	var wall0: Color = Color(0.46, 0.32, 0.20) if log_cabin else Color(0.72, 0.66, 0.58)
	var wall: Color = _adj(wall0, float(e["light"]) * 1.05, 0.1, Color(1, 1, 1))
	var roof0: Color = Color(0.30, 0.20, 0.14) if log_cabin else Color(0.42, 0.24, 0.22)
	var roof_c: Color = _adj(roof0, float(e["light"]) * 1.05, 0.1, Color(1, 1, 1))
	var w := 110.0 * sc; var h := 78.0 * sc
	draw_rect(Rect2(cx - w, by - h, w * 2.0, h), wall)
	if log_cabin:
		for i in 5:
			draw_line(Vector2(cx - w, by - h + float(i) * h / 5.0 + 8.0 * sc), Vector2(cx + w, by - h + float(i) * h / 5.0 + 8.0 * sc), _col(wall, 0.7, 0.6), 2.0)
	draw_colored_polygon(PackedVector2Array([Vector2(cx - w - 14.0 * sc, by - h), Vector2(cx, by - h - 62.0 * sc), Vector2(cx + w + 14.0 * sc, by - h)]), roof_c)
	if bool(e["snowcap"]):
		draw_colored_polygon(PackedVector2Array([Vector2(cx - w - 8.0 * sc, by - h - 8.0 * sc), Vector2(cx, by - h - 62.0 * sc), Vector2(cx + w + 8.0 * sc, by - h - 8.0 * sc), Vector2(cx + w * 0.5, by - h - 14.0 * sc), Vector2(cx, by - h - 30.0 * sc), Vector2(cx - w * 0.5, by - h - 14.0 * sc)]), Color(0.96, 0.98, 1.0, 0.92))
	# 烟囱
	draw_rect(Rect2(cx + w * 0.45, by - h - 74.0 * sc, 16.0 * sc, 40.0 * sc), _col(roof_c, 0.8))
	for i in 3:
		_oval(Vector2(cx + w * 0.45 + 8.0 * sc + sin(t * 0.8 + float(i)) * 6.0, by - h - 86.0 * sc - float(i) * 18.0 * sc - fmod(t * 10.0, 18.0)), 9.0 * sc, 7.0 * sc, Color(0.9, 0.9, 0.92, 0.22))
	# 门窗
	draw_rect(Rect2(cx - w * 0.62, by - h * 0.82, 30.0 * sc, 26.0 * sc), Color(1.0, 0.86, 0.52, 0.95))
	_halo(Vector2(cx - w * 0.62 + 15.0 * sc, by - h * 0.82 + 13.0 * sc), 22.0 * sc, Color(1.0, 0.82, 0.48), 0.22)
	draw_line(Vector2(cx - w * 0.62 + 15.0 * sc, by - h * 0.82), Vector2(cx - w * 0.62 + 15.0 * sc, by - h * 0.82 + 26.0 * sc), _col(roof_c, 0.8), 1.5)
	draw_rect(Rect2(cx + w * 0.22, by - h, 32.0 * sc, 58.0 * sc), _col(roof_c, 0.75))

func _p_haunted(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var wall := _adj(Color(0.20, 0.20, 0.22), float(e["light"]) * 1.1, 0.2, Color(1, 1, 1))
	var roof_c: Color = _col(wall, 0.6)
	draw_colored_polygon(PackedVector2Array([Vector2(cx - 110.0 * sc, by), Vector2(cx - 98.0 * sc, by - 120.0 * sc), Vector2(cx + 86.0 * sc, by - 148.0 * sc), Vector2(cx + 104.0 * sc, by)]), wall)
	draw_colored_polygon(PackedVector2Array([Vector2(cx - 122.0 * sc, by - 118.0 * sc), Vector2(cx - 6.0 * sc, by - 196.0 * sc), Vector2(cx + 110.0 * sc, by - 146.0 * sc)]), roof_c)
	var gc: Color = _adj(Color(0.62, 1.0, 0.62), 1.0, 0.0, Color(1, 1, 1))
	for i in 2:
		var wx := cx - 66.0 * sc + float(i) * 56.0 * sc
		var wy := by - 104.0 * sc + float(i) * 12.0 * sc
		draw_rect(Rect2(wx, wy, 26.0 * sc, 32.0 * sc), _col(gc, 0.85))
		_halo(Vector2(wx + 13.0 * sc, wy + 16.0 * sc), 24.0 * sc, gc, 0.25)
		draw_circle(Vector2(wx + 13.0 * sc, wy + 14.0 * sc), 4.0 * sc, Color(0.1, 0.25, 0.1, 0.9))
	var fl := sin(mt * 5.0) * 3.0
	draw_circle(Vector2(cx + 64.0 * sc, by - 96.0 * sc + fl), 7.0 * sc, gc)
	draw_line(Vector2(cx + 64.0 * sc, by - 160.0 * sc), Vector2(cx + 64.0 * sc, by - 110.0 * sc), _col(wall, 0.6), 2.0 * sc)

func _p_tent(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var c: Color = _adj(Color(0.80, 0.52, 0.26), float(e["light"]) * 1.1, 0.0, Color(1, 1, 1))
	var dk: Color = _col(c, 0.62)
	draw_colored_polygon(PackedVector2Array([Vector2(cx - 96.0 * sc, by), Vector2(cx, by - 112.0 * sc), Vector2(cx + 96.0 * sc, by)]), c)
	draw_colored_polygon(PackedVector2Array([Vector2(cx - 24.0 * sc, by), Vector2(cx, by - 112.0 * sc), Vector2(cx + 24.0 * sc, by)]), dk)
	draw_colored_polygon(PackedVector2Array([Vector2(cx - 13.0 * sc, by), Vector2(cx, by - 86.0 * sc), Vector2(cx + 13.0 * sc, by)]), Color(1.0, 0.80, 0.42, 0.9))
	draw_line(Vector2(cx, by - 112.0 * sc), Vector2(cx, by - 128.0 * sc), _trunk_c(e), 3.0 * sc)
	_halo(Vector2(cx, by - 40.0 * sc), 40.0 * sc, Color(1.0, 0.78, 0.4), 0.2)

func _p_yurt(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var c: Color = _adj(Color(0.92, 0.88, 0.80), float(e["light"]) * 1.05, 0.05, Color(1, 1, 1))
	draw_rect(Rect2(cx - 84.0 * sc, by - 70.0 * sc, 168.0 * sc, 70.0 * sc), c)
	_oval(Vector2(cx, by - 70.0 * sc), 86.0 * sc, 62.0 * sc, _col(c, 0.92))
	draw_rect(Rect2(cx - 84.0 * sc, by - 36.0 * sc, 168.0 * sc, 6.0 * sc), _col(c, 0.55))
	draw_rect(Rect2(cx - 20.0 * sc, by - 56.0 * sc, 40.0 * sc, 56.0 * sc), _adj(Color(0.72, 0.30, 0.20), float(e["light"]) * 1.1, 0.0, Color(1, 1, 1)))
	draw_circle(Vector2(cx, by - 126.0 * sc), 6.0 * sc, _col(c, 0.5))

func _roof_curved(cx: float, y: float, hw: float, h: float, c: Color, edge: Color) -> void:
	draw_colored_polygon(PackedVector2Array([Vector2(cx - hw, y - 6.0), Vector2(cx - hw * 0.5, y - h), Vector2(cx + hw * 0.5, y - h), Vector2(cx + hw, y - 6.0), Vector2(cx + hw * 0.62, y), Vector2(cx - hw * 0.62, y)]), c)
	draw_line(Vector2(cx - hw, y - 6.0), Vector2(cx + hw, y - 6.0), edge, 2.5)

func _p_shrine(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var wood := _adj(Color(0.56, 0.22, 0.16), float(e["light"]) * 1.1, 0.0, Color(1, 1, 1))
	var roof_c := _adj(Color(0.16, 0.15, 0.17), float(e["light"]) * 1.1, 0.0, Color(1, 1, 1))
	draw_rect(Rect2(cx - 74.0 * sc, by - 14.0 * sc, 148.0 * sc, 14.0 * sc), _col(e["m2"], 1.5))
	draw_rect(Rect2(cx - 56.0 * sc, by - 96.0 * sc, 112.0 * sc, 82.0 * sc), wood)
	draw_rect(Rect2(cx - 18.0 * sc, by - 70.0 * sc, 36.0 * sc, 56.0 * sc), Color(1.0, 0.82, 0.46, 0.85))
	_halo(Vector2(cx, by - 44.0 * sc), 30.0 * sc, Color(1.0, 0.82, 0.48), 0.2)
	_roof_curved(cx, by - 92.0 * sc, 104.0 * sc, 46.0 * sc, roof_c, _col(roof_c, 1.5))
	_roof_curved(cx, by - 122.0 * sc, 66.0 * sc, 30.0 * sc, _col(roof_c, 0.95), _col(roof_c, 1.5))
	draw_line(Vector2(cx - 50.0 * sc, by - 72.0 * sc), Vector2(cx + 50.0 * sc, by - 72.0 * sc), _adj(Color(0.95, 0.84, 0.52), float(e["light"]), 0.0, Color(1, 1, 1)), 3.0 * sc)

func _p_temple(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var body := _adj(Color(0.68, 0.30, 0.22), float(e["light"]) * 1.05, 0.0, Color(1, 1, 1))
	var roof_c := _adj(Color(0.16, 0.15, 0.18), float(e["light"]) * 1.1, 0.0, Color(1, 1, 1))
	var edge := _adj(Color(0.95, 0.80, 0.42), float(e["light"]), 0.0, Color(1, 1, 1))
	draw_rect(Rect2(cx - 96.0 * sc, by - 12.0 * sc, 192.0 * sc, 12.0 * sc), _col(e["m2"], 1.4))
	var bw := 78.0 * sc
	var y := by - 12.0 * sc
	for tier in 3:
		var bh := 44.0 * sc
		draw_rect(Rect2(cx - bw, y - bh, bw * 2.0, bh), body)
		draw_rect(Rect2(cx - bw * 0.32, y - bh * 0.72, bw * 0.64, bh * 0.72), Color(1.0, 0.82, 0.46, 0.8))
		_roof_curved(cx, y - bh + 2.0, bw + 34.0 * sc, 26.0 * sc, roof_c, edge)
		y -= bh + 18.0 * sc
		bw *= 0.76
	draw_line(Vector2(cx, y - 6.0), Vector2(cx, y - 34.0 * sc), edge, 4.0 * sc)
	draw_circle(Vector2(cx, y - 36.0 * sc), 5.0 * sc, edge)
	_halo(Vector2(cx, by - 80.0 * sc), 60.0 * sc, edge, 0.14)

func _p_spire(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var c := _adj(Color(0.92, 0.74, 0.46), float(e["light"]) * 1.02, 0.05, Color(1, 1, 1))
	var dk: Color = _col(c, 0.72)
	draw_rect(Rect2(cx - 70.0 * sc, by - 40.0 * sc, 140.0 * sc, 40.0 * sc), c)
	for i in 5:
		var w := (66.0 - float(i) * 9.0) * sc
		var yy := by - 40.0 * sc - float(i) * 38.0 * sc
		draw_rect(Rect2(cx - w, yy - 38.0 * sc, w * 2.0, 38.0 * sc), c if i % 2 == 0 else dk)
		draw_line(Vector2(cx - w, yy - 38.0 * sc), Vector2(cx + w, yy - 38.0 * sc), _col(dk, 0.6), 2.0)
	_oval(Vector2(cx, by - 236.0 * sc), 16.0 * sc, 20.0 * sc, _col(c, 1.15))
	draw_line(Vector2(cx, by - 256.0 * sc), Vector2(cx, by - 280.0 * sc), _col(c, 1.15), 3.0 * sc)

func _p_torii(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var c := _adj(Color(0.88, 0.26, 0.18), float(e["light"]) * 1.08, 0.0, Color(1, 1, 1))
	var dk := _adj(Color(0.14, 0.12, 0.13), float(e["light"]) * 1.1, 0.0, Color(1, 1, 1))
	draw_rect(Rect2(cx - 70.0 * sc, by - 150.0 * sc, 16.0 * sc, 150.0 * sc), c)
	draw_rect(Rect2(cx + 54.0 * sc, by - 150.0 * sc, 16.0 * sc, 150.0 * sc), c)
	draw_rect(Rect2(cx - 96.0 * sc, by - 166.0 * sc, 192.0 * sc, 16.0 * sc), c)
	draw_rect(Rect2(cx - 106.0 * sc, by - 178.0 * sc, 212.0 * sc, 14.0 * sc), dk)
	draw_rect(Rect2(cx - 78.0 * sc, by - 132.0 * sc, 156.0 * sc, 11.0 * sc), c)
	draw_rect(Rect2(cx - 8.0 * sc, by - 152.0 * sc, 16.0 * sc, 22.0 * sc), dk)

func _p_stone_lantern(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var st: Color = _adj(e["m1"], 1.15, 0.1, Color(1, 1, 1))
	draw_rect(Rect2(cx - 22.0 * sc, by - 12.0 * sc, 44.0 * sc, 12.0 * sc), st)
	draw_rect(Rect2(cx - 9.0 * sc, by - 66.0 * sc, 18.0 * sc, 54.0 * sc), st)
	draw_rect(Rect2(cx - 22.0 * sc, by - 96.0 * sc, 44.0 * sc, 30.0 * sc), _col(st, 0.85))
	draw_rect(Rect2(cx - 12.0 * sc, by - 90.0 * sc, 24.0 * sc, 20.0 * sc), Color(1.0, 0.84, 0.48, 0.92))
	_halo(Vector2(cx, by - 80.0 * sc), 28.0 * sc, Color(1.0, 0.82, 0.46), 0.26)
	draw_colored_polygon(PackedVector2Array([Vector2(cx - 32.0 * sc, by - 96.0 * sc), Vector2(cx, by - 122.0 * sc), Vector2(cx + 32.0 * sc, by - 96.0 * sc)]), st)

func _p_church(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var wall: Color = _adj(Color(0.48, 0.44, 0.42), float(e["light"]) * 1.05, 0.15, Color(1, 1, 1))
	var roof_c: Color = _col(wall, 0.62)
	draw_rect(Rect2(cx - 120.0 * sc, by - 110.0 * sc, 200.0 * sc, 110.0 * sc), wall)
	draw_colored_polygon(PackedVector2Array([Vector2(cx - 132.0 * sc, by - 110.0 * sc), Vector2(cx - 20.0 * sc, by - 176.0 * sc), Vector2(cx + 92.0 * sc, by - 110.0 * sc)]), roof_c)
	draw_rect(Rect2(cx + 46.0 * sc, by - 220.0 * sc, 44.0 * sc, 112.0 * sc), wall)
	draw_colored_polygon(PackedVector2Array([Vector2(cx + 42.0 * sc, by - 220.0 * sc), Vector2(cx + 68.0 * sc, by - 276.0 * sc), Vector2(cx + 94.0 * sc, by - 220.0 * sc)]), roof_c)
	draw_line(Vector2(cx + 68.0 * sc, by - 276.0 * sc), Vector2(cx + 68.0 * sc, by - 300.0 * sc), roof_c, 4.0 * sc)
	draw_line(Vector2(cx + 56.0 * sc, by - 292.0 * sc), Vector2(cx + 80.0 * sc, by - 292.0 * sc), roof_c, 4.0 * sc)
	# 圆花窗
	var rc := Vector2(cx - 34.0 * sc, by - 96.0 * sc)
	var gl := Color(1.0, 0.82, 0.50, 0.9)
	_halo(rc, 28.0 * sc, gl, 0.25)
	draw_circle(rc, 24.0 * sc, _col(gl, 0.85))
	for i in 6:
		var a := TAU * float(i) / 6.0
		draw_line(rc, rc + Vector2(cos(a), sin(a)) * 24.0 * sc, _col(wall, 0.6), 2.0)
	# 尖拱门
	draw_rect(Rect2(cx - 88.0 * sc, by - 70.0 * sc, 44.0 * sc, 70.0 * sc), _col(wall, 0.5))
	_oval(Vector2(cx - 66.0 * sc, by - 70.0 * sc), 22.0 * sc, 30.0 * sc, _col(wall, 0.5))

func _p_abbey(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var wall: Color = _adj(Color(0.46, 0.42, 0.40), float(e["light"]) * 1.05, 0.2, Color(1, 1, 1))
	for i in 3:
		var ax := cx - 92.0 * sc + float(i) * 92.0 * sc
		var h := (150.0 - float(i % 2) * 40.0) * sc
		draw_rect(Rect2(ax - 26.0 * sc, by - h, 52.0 * sc, h), wall)
		_oval(Vector2(ax, by - h), 26.0 * sc, 30.0 * sc, wall)
		draw_rect(Rect2(ax - 14.0 * sc, by - 90.0 * sc, 28.0 * sc, 90.0 * sc), _col(wall, 0.45))
		_oval(Vector2(ax, by - 90.0 * sc), 14.0 * sc, 22.0 * sc, _col(wall, 0.45))
	var rc := Vector2(cx + 130.0 * sc, by - 86.0 * sc)
	draw_circle(rc, 20.0 * sc, Color(1.0, 0.78, 0.46, 0.85))
	_halo(rc, 26.0 * sc, Color(1.0, 0.80, 0.48), 0.22)
	draw_rect(Rect2(cx - 130.0 * sc, by - 70.0 * sc, 260.0 * sc, 70.0 * sc), _col(wall, 0.72, 0.55))

func _p_tower(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var st: Color = _adj(Color(0.54, 0.52, 0.50), float(e["light"]) * 1.05, 0.15, Color(1, 1, 1))
	draw_rect(Rect2(cx - 52.0 * sc, by - 210.0 * sc, 104.0 * sc, 210.0 * sc), st)
	draw_rect(Rect2(cx - 52.0 * sc, by - 210.0 * sc, 34.0 * sc, 210.0 * sc), _col(st, 0.8))
	for i in 5:
		draw_rect(Rect2(cx - 60.0 * sc + float(i) * 26.0 * sc, by - 232.0 * sc, 16.0 * sc, 22.0 * sc), st)
	draw_rect(Rect2(cx - 10.0 * sc, by - 160.0 * sc, 20.0 * sc, 34.0 * sc), Color(1.0, 0.84, 0.5, 0.9))
	draw_rect(Rect2(cx - 16.0 * sc, by - 60.0 * sc, 32.0 * sc, 60.0 * sc), _col(st, 0.5))
	draw_line(Vector2(cx, by - 232.0 * sc), Vector2(cx, by - 276.0 * sc), _trunk_c(e), 4.0 * sc)
	draw_colored_polygon(PackedVector2Array([Vector2(cx, by - 276.0 * sc), Vector2(cx + 44.0 * sc * (0.6 + 0.4 * sin(t * 2.0)), by - 264.0 * sc), Vector2(cx, by - 252.0 * sc)]), e["accent"])

func _p_lighthouse(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var wc := Color(0.94, 0.94, 0.92)
	var rc: Color = _adj(Color(0.80, 0.24, 0.20), float(e["light"]) * 1.05, 0.0, Color(1, 1, 1))
	for i in 4:
		var w0 := (46.0 - float(i) * 4.0) * sc
		var w1 := (42.0 - float(i) * 4.0) * sc
		var yy := by - float(i) * 46.0 * sc
		draw_colored_polygon(PackedVector2Array([Vector2(cx - w0, yy), Vector2(cx - w1, yy - 46.0 * sc), Vector2(cx + w1, yy - 46.0 * sc), Vector2(cx + w0, yy)]), wc if i % 2 == 0 else rc)
	draw_rect(Rect2(cx - 30.0 * sc, by - 196.0 * sc, 60.0 * sc, 12.0 * sc), _col(e["m2"], 1.5))
	draw_rect(Rect2(cx - 20.0 * sc, by - 228.0 * sc, 40.0 * sc, 32.0 * sc), Color(1.0, 0.92, 0.6, 0.95))
	draw_colored_polygon(PackedVector2Array([Vector2(cx - 26.0 * sc, by - 228.0 * sc), Vector2(cx, by - 258.0 * sc), Vector2(cx + 26.0 * sc, by - 228.0 * sc)]), rc)
	_halo(Vector2(cx, by - 212.0 * sc), 40.0 * sc, Color(1.0, 0.92, 0.62), 0.3)
	var beam := sin(t * 1.4) * 0.5
	draw_colored_polygon(PackedVector2Array([Vector2(cx, by - 212.0 * sc), Vector2(cx + 280.0 * sc, by - 250.0 * sc + beam * 60.0), Vector2(cx + 280.0 * sc, by - 170.0 * sc + beam * 60.0)]), Color(1.0, 0.94, 0.66, 0.12))
	draw_colored_polygon(PackedVector2Array([Vector2(cx, by - 212.0 * sc), Vector2(cx - 280.0 * sc, by - 250.0 * sc - beam * 60.0), Vector2(cx - 280.0 * sc, by - 170.0 * sc - beam * 60.0)]), Color(1.0, 0.94, 0.66, 0.10))

func _p_mill(cx: float, by: float, sc: float, e: Dictionary) -> void:
	_p_house(cx - 30.0 * sc, by, sc * 0.9, e, false)
	var wc := _adj(Color(0.42, 0.30, 0.18), float(e["light"]) * 1.1, 0.0, Color(1, 1, 1))
	var wpos := Vector2(cx + 84.0 * sc, by - 52.0 * sc)
	draw_arc(wpos, 52.0 * sc, 0.0, TAU, 24, wc, 7.0 * sc)
	for i in 8:
		var a := t * 0.8 + TAU * float(i) / 8.0
		draw_line(wpos, wpos + Vector2(cos(a), sin(a)) * 50.0 * sc, wc, 4.0 * sc)
	draw_circle(wpos, 8.0 * sc, _col(wc, 1.4))

func _p_stall(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var wood := _adj(Color(0.52, 0.36, 0.22), float(e["light"]) * 1.1, 0.0, Color(1, 1, 1))
	var c1: Color = e["accent"]
	var c2 := Color(0.96, 0.94, 0.88)
	draw_rect(Rect2(cx - 72.0 * sc, by - 120.0 * sc, 8.0 * sc, 120.0 * sc), wood)
	draw_rect(Rect2(cx + 64.0 * sc, by - 120.0 * sc, 8.0 * sc, 120.0 * sc), wood)
	draw_rect(Rect2(cx - 78.0 * sc, by - 54.0 * sc, 156.0 * sc, 54.0 * sc), wood)
	for i in 8:
		var sc2 := c1 if i % 2 == 0 else c2
		var x0 := cx - 84.0 * sc + float(i) * 21.0 * sc
		draw_colored_polygon(PackedVector2Array([Vector2(x0, by - 122.0 * sc), Vector2(x0 + 21.0 * sc, by - 122.0 * sc), Vector2(x0 + 25.0 * sc, by - 148.0 * sc), Vector2(x0 - 4.0 * sc, by - 148.0 * sc)]), sc2)
	for i in 4:
		draw_circle(Vector2(cx - 48.0 * sc + float(i) * 32.0 * sc, by - 60.0 * sc), 8.0 * sc, _col(Color(1.0, 0.72, 0.36 + float(i) * 0.08), 1.0))

func _p_skyline(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var base: Color = _adj(e["m2"], 0.72, 0.2, Color(1, 1, 1))
	for i in 5:
		var bw := (40.0 + float((i * 23) % 26)) * sc
		var bh := (90.0 + float((i * 53) % 110)) * sc
		var bx := cx - 130.0 * sc + float(i) * 52.0 * sc
		draw_rect(Rect2(bx, by - bh, bw, bh), _col(base, 0.85 + 0.12 * float(i % 3)))
		for j in 5:
			for k in 2:
				if (i + j + k) % 3 != 0:
					draw_rect(Rect2(bx + 7.0 * sc + float(k) * (bw * 0.45), by - bh + 10.0 * sc + float(j) * 20.0 * sc, 8.0 * sc, 10.0 * sc), Color(1.0, 0.86, 0.52, 0.72))

func _p_factory(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var c: Color = _adj(Color(0.34, 0.30, 0.28), float(e["light"]) * 1.1, 0.1, Color(1, 1, 1))
	draw_rect(Rect2(cx - 120.0 * sc, by - 80.0 * sc, 240.0 * sc, 80.0 * sc), c)
	for i in 4:
		var x0 := cx - 120.0 * sc + float(i) * 60.0 * sc
		draw_colored_polygon(PackedVector2Array([Vector2(x0, by - 80.0 * sc), Vector2(x0 + 60.0 * sc, by - 110.0 * sc), Vector2(x0 + 60.0 * sc, by - 80.0 * sc)]), _col(c, 1.25))
	for i in 2:
		var chx := cx - 60.0 * sc + float(i) * 120.0 * sc
		draw_rect(Rect2(chx - 14.0 * sc, by - 200.0 * sc, 28.0 * sc, 100.0 * sc), _col(c, 0.85))
		draw_rect(Rect2(chx - 18.0 * sc, by - 208.0 * sc, 36.0 * sc, 10.0 * sc), _col(c, 0.65))
		for j in 4:
			var py := by - 222.0 * sc - float(j) * 24.0 * sc - fmod(t * 14.0, 24.0)
			_oval(Vector2(chx + sin(t * 0.7 + float(j)) * 12.0, py), 16.0 * sc, 13.0 * sc, Color(0.82, 0.80, 0.78, 0.26))
	for i in 4:
		draw_rect(Rect2(cx - 100.0 * sc + float(i) * 54.0 * sc, by - 56.0 * sc, 30.0 * sc, 26.0 * sc), Color(1.0, 0.72, 0.34, 0.85))

func _p_crane(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var c: Color = _adj(Color(0.90, 0.56, 0.20), float(e["light"]) * 1.05, 0.0, Color(1, 1, 1))
	draw_line(Vector2(cx - 40.0 * sc, by), Vector2(cx - 40.0 * sc, by - 230.0 * sc), c, 8.0 * sc)
	draw_line(Vector2(cx - 110.0 * sc, by - 220.0 * sc), Vector2(cx + 160.0 * sc, by - 220.0 * sc), c, 8.0 * sc)
	draw_line(Vector2(cx - 40.0 * sc, by - 230.0 * sc), Vector2(cx + 160.0 * sc, by - 220.0 * sc), c, 3.0 * sc)
	draw_line(Vector2(cx - 40.0 * sc, by - 230.0 * sc), Vector2(cx - 110.0 * sc, by - 220.0 * sc), c, 3.0 * sc)
	draw_line(Vector2(cx + 110.0 * sc, by - 218.0 * sc), Vector2(cx + 110.0 * sc, by - 150.0 * sc), _col(c, 0.6), 2.4 * sc)
	draw_rect(Rect2(cx + 92.0 * sc, by - 150.0 * sc, 36.0 * sc, 26.0 * sc), _col(c, 0.8))
	draw_rect(Rect2(cx - 56.0 * sc, by - 190.0 * sc, 30.0 * sc, 22.0 * sc), _col(c, 0.7, 0.9))

func _p_bridge(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var w: Color = _adj(Color(0.56, 0.38, 0.22), float(e["light"]) * 1.05, 0.0, Color(1, 1, 1))
	var y0 := by - 30.0 * sc
	draw_rect(Rect2(cx - 130.0 * sc, y0, 260.0 * sc, 14.0 * sc), w)
	for i in 9:
		draw_line(Vector2(cx - 126.0 * sc + float(i) * 31.0 * sc, y0), Vector2(cx - 126.0 * sc + float(i) * 31.0 * sc, y0 + 14.0 * sc), _col(w, 0.65), 2.0)
	for i in 2:
		var px := cx - 100.0 * sc + float(i) * 200.0 * sc
		draw_rect(Rect2(px - 5.0 * sc, y0 - 44.0 * sc, 10.0 * sc, 44.0 * sc), _col(w, 0.85))
	draw_line(Vector2(cx - 104.0 * sc, y0 - 40.0 * sc), Vector2(cx + 104.0 * sc, y0 - 40.0 * sc), _col(w, 0.95), 5.0 * sc)
	draw_colored_polygon(PackedVector2Array([Vector2(cx - 130.0 * sc, y0 + 14.0 * sc), Vector2(cx, y0 - 6.0 * sc), Vector2(cx + 130.0 * sc, y0 + 14.0 * sc)]), _col(w, 0.7))

func _p_pier(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var w: Color = _adj(Color(0.48, 0.34, 0.22), float(e["light"]) * 1.05, 0.0, Color(1, 1, 1))
	draw_rect(Rect2(cx - 140.0 * sc, by - 16.0 * sc, 280.0 * sc, 12.0 * sc), w)
	for i in 6:
		var px := cx - 130.0 * sc + float(i) * 52.0 * sc
		draw_rect(Rect2(px - 4.0 * sc, by - 16.0 * sc, 8.0 * sc, 34.0 * sc), _col(w, 0.65))
		if i % 2 == 0:
			draw_rect(Rect2(px - 4.0 * sc, by - 40.0 * sc, 8.0 * sc, 26.0 * sc), _col(w, 0.8))

func _p_rail(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var c: Color = _col(e["m2"], 1.5)
	for i in 11:
		var px := cx - 140.0 * sc + float(i) * 28.0 * sc
		draw_rect(Rect2(px, by - 8.0 * sc, 12.0 * sc, 8.0 * sc), _adj(Color(0.34, 0.24, 0.16), float(e["light"]) * 1.1, 0.0, Color(1, 1, 1)))
	draw_line(Vector2(cx - 150.0 * sc, by - 10.0 * sc), Vector2(cx + 150.0 * sc, by - 10.0 * sc), c, 3.0 * sc)
	draw_line(Vector2(cx - 150.0 * sc, by - 14.0 * sc), Vector2(cx + 150.0 * sc, by - 14.0 * sc), Color(0.80, 0.82, 0.86), 2.0 * sc)

func _p_signal(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var c: Color = _col(e["m2"], 1.4)
	draw_rect(Rect2(cx - 4.0 * sc, by - 150.0 * sc, 8.0 * sc, 150.0 * sc), c)
	draw_rect(Rect2(cx - 14.0 * sc, by - 200.0 * sc, 28.0 * sc, 54.0 * sc), _col(c, 0.65))
	var cols := [Color(1.0, 0.30, 0.22), Color(1.0, 0.80, 0.30), Color(0.36, 0.92, 0.50)]
	var lit := int(t * 0.7) % 3
	for i in 3:
		var bc: Color = cols[i]
		draw_circle(Vector2(cx, by - 186.0 * sc + float(i) * 16.0 * sc), 5.6 * sc, bc if i == lit else _col(bc, 0.3))
		if i == lit:
			_halo(Vector2(cx, by - 186.0 * sc + float(i) * 16.0 * sc), 12.0 * sc, bc, 0.35)

func _p_train(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var body: Color = _adj(Color(0.26, 0.28, 0.32), float(e["light"]) * 1.15, 0.0, Color(1, 1, 1))
	var acc: Color = e["accent"]
	draw_rect(Rect2(cx - 130.0 * sc, by - 96.0 * sc, 260.0 * sc, 76.0 * sc), body)
	draw_rect(Rect2(cx - 130.0 * sc, by - 52.0 * sc, 260.0 * sc, 8.0 * sc), acc)
	draw_rect(Rect2(cx - 60.0 * sc, by - 130.0 * sc, 120.0 * sc, 36.0 * sc), _col(body, 1.15))
	draw_rect(Rect2(cx + 60.0 * sc, by - 150.0 * sc, 26.0 * sc, 56.0 * sc), _col(body, 0.85))
	for i in 5:
		draw_rect(Rect2(cx - 110.0 * sc + float(i) * 46.0 * sc, by - 84.0 * sc, 28.0 * sc, 22.0 * sc), Color(1.0, 0.86, 0.52, 0.85))
	draw_circle(Vector2(cx - 108.0 * sc, by - 70.0 * sc), 7.0 * sc, Color(1.0, 0.94, 0.66, 0.95))
	_halo(Vector2(cx - 108.0 * sc, by - 70.0 * sc), 16.0 * sc, Color(1.0, 0.92, 0.6), 0.3)
	for i in 3:
		for j in 2:
			draw_circle(Vector2(cx - 78.0 * sc + float(i) * 78.0 * sc, by - 14.0 * sc + float(j) * 0.0), 13.0 * sc - 4.0, _col(body, 0.5))
	for i in 3:
		_oval(Vector2(cx + 90.0 * sc + float(i) * 16.0, by - 162.0 * sc - float(i) * 18.0 - fmod(t * 16.0, 18.0)), 12.0 * sc, 10.0 * sc, Color(0.9, 0.9, 0.92, 0.2))

func _p_car(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var body: Color = _adj(Color(0.26, 0.34, 0.48), float(e["light"]) * 1.1, 0.0, Color(1, 1, 1))
	draw_rect(Rect2(cx - 84.0 * sc, by - 46.0 * sc, 168.0 * sc, 34.0 * sc), body)
	draw_colored_polygon(PackedVector2Array([Vector2(cx - 54.0 * sc, by - 46.0 * sc), Vector2(cx - 32.0 * sc, by - 78.0 * sc), Vector2(cx + 36.0 * sc, by - 78.0 * sc), Vector2(cx + 56.0 * sc, by - 46.0 * sc)]), _col(body, 1.12))
	draw_colored_polygon(PackedVector2Array([Vector2(cx - 40.0 * sc, by - 50.0 * sc), Vector2(cx - 24.0 * sc, by - 72.0 * sc), Vector2(cx + 26.0 * sc, by - 72.0 * sc), Vector2(cx + 40.0 * sc, by - 50.0 * sc)]), Color(0.62, 0.78, 0.90, 0.75))
	for i in 2:
		draw_circle(Vector2(cx - 50.0 * sc + float(i) * 100.0 * sc, by - 12.0 * sc), 14.0 * sc, Color(0.08, 0.08, 0.10))
		draw_circle(Vector2(cx - 50.0 * sc + float(i) * 100.0 * sc, by - 12.0 * sc), 6.0 * sc, Color(0.55, 0.55, 0.60))
	draw_circle(Vector2(cx - 82.0 * sc, by - 32.0 * sc), 5.0 * sc, Color(1.0, 0.94, 0.66))
	draw_circle(Vector2(cx + 82.0 * sc, by - 32.0 * sc), 4.0 * sc, Color(1.0, 0.30, 0.24))
	_halo(Vector2(cx - 82.0 * sc, by - 32.0 * sc), 18.0 * sc, Color(1.0, 0.92, 0.62), 0.25)

func _p_sailboat(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var hull: Color = _adj(Color(0.42, 0.28, 0.18), float(e["light"]) * 1.05, 0.0, Color(1, 1, 1))
	var sail := Color(0.95, 0.94, 0.90, 0.95)
	var bob := sin(t * 1.4 + cx * 0.01) * 3.0 * sc
	var y0 := by + bob
	draw_colored_polygon(PackedVector2Array([Vector2(cx - 88.0 * sc, y0 - 26.0 * sc), Vector2(cx + 88.0 * sc, y0 - 26.0 * sc), Vector2(cx + 62.0 * sc, y0), Vector2(cx - 62.0 * sc, y0)]), hull)
	draw_line(Vector2(cx, y0 - 24.0 * sc), Vector2(cx, y0 - 200.0 * sc), _col(hull, 0.75), 5.0 * sc)
	draw_colored_polygon(PackedVector2Array([Vector2(cx + 6.0 * sc, y0 - 192.0 * sc), Vector2(cx + 78.0 * sc, y0 - 40.0 * sc), Vector2(cx + 6.0 * sc, y0 - 40.0 * sc)]), sail)
	draw_colored_polygon(PackedVector2Array([Vector2(cx - 6.0 * sc, y0 - 176.0 * sc), Vector2(cx - 62.0 * sc, y0 - 44.0 * sc), Vector2(cx - 6.0 * sc, y0 - 44.0 * sc)]), _col(sail, 0.86))
	draw_colored_polygon(PackedVector2Array([Vector2(cx - 5.0 * sc, y0 - 200.0 * sc), Vector2(cx + 30.0 * sc, y0 - 188.0 * sc), Vector2(cx - 5.0 * sc, y0 - 176.0 * sc)]), e["accent"])
	for i in 5:
		var wy := y0 + 6.0 * sc + float(i) * 5.0 * sc
		draw_line(Vector2(cx - 70.0 * sc + float(i) * 8.0 * sc, wy), Vector2(cx + 70.0 * sc - float(i) * 8.0 * sc, wy), Color(1, 1, 1, 0.18), 2.0)

func _p_whale(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var wc := Color(0.24, 0.38, 0.58, 0.82)
	var bob := sin(t * 0.6 + cx * 0.01) * 14.0 * sc
	var cy := by - 150.0 * sc + bob
	_oval(Vector2(cx, cy), 126.0 * sc, 44.0 * sc, wc)
	draw_colored_polygon(PackedVector2Array([Vector2(cx + 100.0 * sc, cy), Vector2(cx + 160.0 * sc, cy - 40.0 * sc), Vector2(cx + 150.0 * sc, cy + 4.0 * sc), Vector2(cx + 166.0 * sc, cy + 36.0 * sc)]), wc)
	_oval(Vector2(cx - 20.0 * sc, cy + 22.0 * sc), 70.0 * sc, 20.0 * sc, Color(0.56, 0.72, 0.88, 0.55))
	draw_line(Vector2(cx - 30.0 * sc, cy + 14.0 * sc), Vector2(cx + 30.0 * sc, cy + 30.0 * sc), Color(0.10, 0.16, 0.28, 0.55), 2.4)
	draw_circle(Vector2(cx - 86.0 * sc, cy - 8.0 * sc), 5.0 * sc, Color(0.04, 0.06, 0.12, 0.9))
	draw_line(Vector2(cx - 92.0 * sc, cy + 14.0 * sc), Vector2(cx - 116.0 * sc, cy + 18.0 * sc), Color(0.10, 0.16, 0.28, 0.55), 2.0)
	for i in 4:
		var bub := Vector2(cx - 104.0 * sc + float(i) * 9.0, cy - 30.0 * sc - float(i) * 18.0 * sc - fmod(t * 20.0, 18.0))
		draw_arc(bub, 4.0 + float(i) * 1.2, 0.0, TAU, 10, Color(0.85, 0.96, 1.0, 0.55), 1.4)

func _p_jelly(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var c: Color = e["accent"]
	var bob := sin(t * 1.1 + cx * 0.01) * 10.0 * sc
	var cy := by - 150.0 * sc + bob
	_halo(Vector2(cx, cy), 30.0 * sc, c, 0.22)
	_oval(Vector2(cx, cy), 34.0 * sc, 28.0 * sc, _col(c, 1.0, 0.72))
	_oval(Vector2(cx, cy - 6.0 * sc), 26.0 * sc, 16.0 * sc, Color(1, 1, 1, 0.25))
	for i in 5:
		var tx := cx - 22.0 * sc + float(i) * 11.0 * sc
		var pts := PackedVector2Array()
		for j in 6:
			pts.append(Vector2(tx + sin(t * 2.2 + float(i) + float(j) * 0.8) * 7.0 * sc, cy + 22.0 * sc + float(j) * 9.0 * sc))
		draw_polyline(pts, _col(c, 0.9, 0.7), 3.0 * sc)

func _p_nautilus(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var c := Color(0.92, 0.80, 0.66)
	var cy := by - 80.0 * sc
	var pts := PackedVector2Array()
	for i in 40:
		var a := float(i) * 0.28
		var r := 4.0 * sc + float(i) * 2.3 * sc
		pts.append(Vector2(cx + cos(a) * r, cy + sin(a) * r * 0.86))
	draw_polyline(pts, c, 11.0 * sc)
	draw_polyline(pts, _col(c, 1.2), 4.0 * sc)
	_halo(Vector2(cx, cy), 56.0 * sc, e["accent"], 0.12)

func _p_dragon(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var c: Color = _adj(Color(0.18, 0.32, 0.34), float(e["light"]) * 1.25, 0.0, Color(1, 1, 1))
	var br := 1.0 + 0.04 * sin(mt * 1.5)
	var pts := PackedVector2Array()
	for i in 15:
		var a := 3.14 + float(i) * 0.26
		pts.append(Vector2(cx + cos(a) * 110.0 * sc, by + sin(a) * 96.0 * sc * br))
	draw_polyline(pts, c, 34.0 * sc)
	draw_polyline(pts, _col(c, 0.72), 24.0 * sc)
	for i in range(2, 14, 2):
		draw_colored_polygon(PackedVector2Array([pts[i] + Vector2(-10.0 * sc, -16.0 * sc), pts[i] + Vector2(0, -34.0 * sc), pts[i] + Vector2(10.0 * sc, -16.0 * sc)]), _adj(Color(0.86, 0.70, 0.30), float(e["light"]) * 1.2, 0.0, Color(1, 1, 1)))
	# 头与角
	_oval(Vector2(cx - 112.0 * sc, by - 26.0 * sc), 34.0 * sc, 24.0 * sc, c)
	draw_line(Vector2(cx - 122.0 * sc, by - 44.0 * sc), Vector2(cx - 140.0 * sc, by - 78.0 * sc), _col(c, 1.2), 6.0 * sc)
	draw_line(Vector2(cx - 104.0 * sc, by - 46.0 * sc), Vector2(cx - 110.0 * sc, by - 82.0 * sc), _col(c, 1.2), 6.0 * sc)
	draw_line(Vector2(cx - 130.0 * sc, by - 24.0 * sc), Vector2(cx - 146.0 * sc, by - 20.0 * sc), _col(c, 1.2), 5.0 * sc)
	# 闭着的眼 + 鼻息光点
	draw_arc(Vector2(cx - 120.0 * sc, by - 30.0 * sc), 6.0 * sc, 0.2, 2.9, 8, _col(c, 1.5), 2.0)
	var na := 0.4 + 0.4 * absf(sin(mt * 1.5))
	_halo(Vector2(cx - 148.0 * sc, by - 20.0 * sc - float(fmod(mt * 8.0, 22.0))), 9.0 * sc, Color(1.0, 0.82, 0.5), 0.25 * na)

func _p_buddha(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var c: Color = _adj(Color(0.10, 0.14, 0.14), float(e["light"]) * 1.4, 0.1, Color(1, 1, 1))
	var br := 1.0 + 0.035 * sin(mt * 0.62)
	var ac: Color = e["accent"]
	_halo(Vector2(cx, by - 180.0 * sc), 120.0 * sc * br, ac, 0.14)
	_oval(Vector2(cx, by - 6.0 * sc), 130.0 * sc, 26.0 * sc, _col(c, 0.85))
	_oval(Vector2(cx, by - 78.0 * sc * br), 88.0 * sc, 74.0 * sc, _col(c, 0.95))
	_oval(Vector2(cx, by - 186.0 * sc), 40.0 * sc, 46.0 * sc, c)
	_oval(Vector2(cx, by - 236.0 * sc), 17.0 * sc, 15.0 * sc, c)
	draw_arc(Vector2(cx, by - 186.0 * sc), 52.0 * sc, 0.0, TAU, 26, _col(ac, 1.0, 0.6 + 0.3 * sin(mt * 0.62)), 3.0)
	draw_arc(Vector2(cx - 15.0 * sc, by - 188.0 * sc), 9.0 * sc, 0.3, 2.8, 8, Color(0.02, 0.03, 0.03, 0.9), 2.4)
	draw_arc(Vector2(cx + 15.0 * sc, by - 188.0 * sc), 9.0 * sc, 0.3, 2.8, 8, Color(0.02, 0.03, 0.03, 0.9), 2.4)

func _p_gong(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var bronze: Color = _adj(Color(0.76, 0.56, 0.24), float(e["light"]) * 1.15, 0.0, Color(1, 1, 1))
	var cy := by - 128.0 * sc
	draw_rect(Rect2(cx - 86.0 * sc, by - 104.0 * sc, 10.0 * sc, 104.0 * sc), _col(bronze, 0.5))
	draw_rect(Rect2(cx + 76.0 * sc, by - 104.0 * sc, 10.0 * sc, 104.0 * sc), _col(bronze, 0.5))
	draw_rect(Rect2(cx - 92.0 * sc, by - 110.0 * sc, 184.0 * sc, 12.0 * sc), _col(bronze, 0.55))
	draw_circle(Vector2(cx, cy), 58.0 * sc, bronze)
	draw_circle(Vector2(cx, cy), 44.0 * sc, _col(bronze, 0.82))
	draw_circle(Vector2(cx, cy), 16.0 * sc, _col(bronze, 1.28))
	var pulse := 0.5 + 0.5 * sin(mt * 2.2)
	draw_arc(Vector2(cx, cy), (72.0 + 26.0 * pulse) * sc, 0.0, TAU, 30, _col(bronze, 1.2, 0.35 * (1.0 - pulse)), 2.6)
	_halo(Vector2(cx, cy), 62.0 * sc, _col(bronze, 1.3), 0.12)

func _p_drum(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var w: Color = _adj(Color(0.52, 0.30, 0.18), float(e["light"]) * 1.1, 0.0, Color(1, 1, 1))
	var skin := Color(0.92, 0.86, 0.74)
	var cy := by - 84.0 * sc
	draw_colored_polygon(PackedVector2Array([Vector2(cx - 30.0 * sc, by), Vector2(cx - 14.0 * sc, cy), Vector2(cx + 20.0 * sc, cy), Vector2(cx + 34.0 * sc, by)]), _col(w, 0.7))
	_oval(Vector2(cx, cy), 68.0 * sc, 56.0 * sc, w)
	_oval(Vector2(cx, cy - 4.0 * sc), 58.0 * sc, 48.0 * sc, skin)
	for i in 6:
		var a := TAU * float(i) / 6.0
		draw_circle(Vector2(cx + cos(a) * 58.0 * sc, cy - 4.0 * sc + sin(a) * 48.0 * sc), 4.0 * sc, _col(w, 0.80))
	var beat := fmod(mt * 1.5, 1.0)
	draw_arc(Vector2(cx, cy - 4.0 * sc), (50.0 + 34.0 * beat) * sc, 0.0, TAU, 28, Color(1.0, 0.86, 0.6, 0.5 * (1.0 - beat)), 3.0)

func _p_totem(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var w: Color = _adj(Color(0.44, 0.28, 0.18), float(e["light"]) * 1.1, 0.0, Color(1, 1, 1))
	var ac: Color = e["accent"]
	draw_rect(Rect2(cx - 26.0 * sc, by - 190.0 * sc, 52.0 * sc, 190.0 * sc), w)
	for i in 4:
		var fy := by - 26.0 * sc - float(i) * 46.0 * sc
		draw_rect(Rect2(cx - 34.0 * sc, fy - 12.0 * sc, 68.0 * sc, 10.0 * sc), _col(w, 0.75))
		draw_circle(Vector2(cx - 12.0 * sc, fy - 30.0 * sc), 5.0 * sc, ac)
		draw_circle(Vector2(cx + 12.0 * sc, fy - 30.0 * sc), 5.0 * sc, ac)
		draw_line(Vector2(cx - 14.0 * sc, fy - 18.0 * sc), Vector2(cx + 14.0 * sc, fy - 18.0 * sc), _col(w, 0.55), 3.0 * sc)
	draw_colored_polygon(PackedVector2Array([Vector2(cx - 46.0 * sc, by - 186.0 * sc), Vector2(cx, by - 222.0 * sc), Vector2(cx + 46.0 * sc, by - 186.0 * sc)]), _col(ac, 0.8))

func _p_prayer_flags(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var cols := [Color(0.30, 0.52, 0.92), Color(0.94, 0.94, 0.92), Color(0.86, 0.28, 0.24), Color(0.36, 0.76, 0.42), Color(0.94, 0.80, 0.30)]
	var y0 := by - 196.0 * sc
	var y1 := by - 138.0 * sc
	draw_rect(Rect2(cx - 120.0 * sc, y0, 8.0 * sc, 196.0 * sc), _trunk_c(e))
	draw_rect(Rect2(cx + 112.0 * sc, y1, 8.0 * sc, 138.0 * sc), _trunk_c(e))
	var pts := PackedVector2Array()
	for i in 12:
		var f := float(i) / 11.0
		pts.append(Vector2(cx - 116.0 * sc + f * 232.0 * sc, lerpf(y0, y1, f) + sin(f * 3.14) * 22.0 * sc))
	for i in 11:
		var p0 := pts[i]
		var p1 := pts[i + 1]
		var fl := sin(t * 3.0 + float(i)) * 4.0 * sc
		draw_colored_polygon(PackedVector2Array([p0, p1, Vector2((p0.x + p1.x) * 0.5 + fl, (p0.y + p1.y) * 0.5 + 22.0 * sc)]), cols[i % cols.size()])
	draw_polyline(pts, Color(0.85, 0.82, 0.74), 1.8)

func _p_campfire(cx: float, by: float, sc: float, e: Dictionary) -> void:
	for i in 3:
		var a := -0.5 + float(i) * 0.5
		draw_line(Vector2(cx - cos(a) * 40.0 * sc, by - 4.0), Vector2(cx + cos(a) * 40.0 * sc, by - 18.0 * sc), _adj(Color(0.34, 0.22, 0.14), float(e["light"]) * 1.1, 0.0, Color(1, 1, 1)), 8.0 * sc)
	_halo(Vector2(cx, by - 40.0 * sc), 56.0 * sc, Color(1.0, 0.62, 0.28), 0.22)
	for i in 3:
		var fh := (56.0 - float(i) * 12.0) * sc * (0.9 + 0.1 * sin(mt * 9.0 + float(i)))
		var fx := cx + float(i - 1) * 16.0 * sc
		draw_colored_polygon(PackedVector2Array([Vector2(fx - 18.0 * sc, by - 12.0 * sc), Vector2(fx + sin(mt * 7.0 + float(i)) * 6.0, by - 12.0 * sc - fh), Vector2(fx + 18.0 * sc, by - 12.0 * sc)]), Color(1.0, 0.62 + float(i) * 0.1, 0.24, 0.9))
	for i in 3:
		_oval(Vector2(cx + sin(t * 0.9 + float(i)) * 20.0, by - 76.0 * sc - float(i) * 22.0 - fmod(t * 12.0, 22.0)), 10.0 * sc, 8.0 * sc, Color(0.8, 0.8, 0.82, 0.2))

func _p_lantern(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var ac: Color = e["accent"]
	var swing := sin(t * 1.2 + cx * 0.01) * 5.0 * sc
	draw_rect(Rect2(cx - 5.0 * sc, by - 170.0 * sc, 10.0 * sc, 170.0 * sc), _trunk_c(e))
	draw_rect(Rect2(cx - 40.0 * sc, by - 170.0 * sc, 80.0 * sc, 8.0 * sc), _trunk_c(e))
	var lx := cx + 34.0 * sc + swing
	var ly := by - 132.0 * sc
	draw_line(Vector2(cx + 34.0 * sc, by - 162.0 * sc), Vector2(lx, ly - 26.0 * sc), _trunk_c(e), 2.4 * sc)
	_halo(Vector2(lx, ly), 34.0 * sc, ac, 0.28)
	_oval(Vector2(lx, ly), 22.0 * sc, 28.0 * sc, _col(ac, 1.0, 0.95))
	draw_rect(Rect2(lx - 10.0 * sc, ly - 34.0 * sc, 20.0 * sc, 8.0 * sc), _col(ac, 0.45))
	draw_rect(Rect2(lx - 10.0 * sc, ly + 26.0 * sc, 20.0 * sc, 8.0 * sc), _col(ac, 0.45))
	draw_line(Vector2(lx, ly + 34.0 * sc), Vector2(lx, ly + 52.0 * sc), _col(ac, 0.6), 3.0 * sc)

func _p_streetlamp(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var c: Color = _adj(Color(0.22, 0.24, 0.28), float(e["light"]) * 1.1, 0.0, Color(1, 1, 1))
	draw_rect(Rect2(cx - 5.0 * sc, by - 240.0 * sc, 10.0 * sc, 240.0 * sc), c)
	draw_line(Vector2(cx, by - 240.0 * sc), Vector2(cx + 44.0 * sc, by - 228.0 * sc), c, 6.0 * sc)
	var lc := Vector2(cx + 46.0 * sc, by - 224.0 * sc)
	_oval(lc, 26.0 * sc, 10.0 * sc, c)
	_oval(lc + Vector2(0, 6.0 * sc), 16.0 * sc, 7.0 * sc, Color(1.0, 0.90, 0.62, 0.95))
	_halo(lc + Vector2(0, 8.0 * sc), 42.0 * sc, Color(1.0, 0.86, 0.56), 0.2)
	draw_colored_polygon(PackedVector2Array([lc + Vector2(-14.0 * sc, 8.0 * sc), lc + Vector2(14.0 * sc, 8.0 * sc), lc + Vector2(74.0 * sc, 230.0 * sc), lc + Vector2(-74.0 * sc, 230.0 * sc)]), Color(1.0, 0.90, 0.64, 0.07))

# ---------------- 室内道具 ----------------
func _p_bookshelf(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var w: Color = _adj(Color(0.32, 0.20, 0.12), float(e["light"]) * 1.1, 0.0, Color(1, 1, 1))
	draw_rect(Rect2(cx - 84.0 * sc, by - 196.0 * sc, 168.0 * sc, 196.0 * sc), w)
	var cols := [Color(0.72, 0.24, 0.20), Color(0.24, 0.42, 0.62), Color(0.82, 0.66, 0.28), Color(0.30, 0.52, 0.34), Color(0.62, 0.44, 0.62), Color(0.84, 0.80, 0.70)]
	for r in 4:
		var sy := by - 180.0 * sc + float(r) * 46.0 * sc
		draw_rect(Rect2(cx - 76.0 * sc, sy, 152.0 * sc, 38.0 * sc), _col(w, 0.45))
		var bx := cx - 74.0 * sc
		var k := 0
		while bx < cx + 70.0 * sc:
			var bw := (8.0 + float((k * 7 + r * 3) % 7)) * sc
			var bh := (26.0 + float((k * 11 + r) % 11)) * sc
			draw_rect(Rect2(bx, sy + 38.0 * sc - bh, bw, bh), _col(cols[(k + r) % cols.size()], 0.85))
			bx += bw + 2.0 * sc; k += 1
		draw_rect(Rect2(cx - 84.0 * sc, sy + 38.0 * sc, 168.0 * sc, 8.0 * sc), w)

func _p_fireplace(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var st: Color = _adj(Color(0.40, 0.32, 0.28), float(e["light"]) * 1.1, 0.1, Color(1, 1, 1))
	draw_rect(Rect2(cx - 110.0 * sc, by - 130.0 * sc, 220.0 * sc, 130.0 * sc), st)
	draw_rect(Rect2(cx - 124.0 * sc, by - 146.0 * sc, 248.0 * sc, 20.0 * sc), _col(st, 0.8))
	draw_rect(Rect2(cx - 66.0 * sc, by - 100.0 * sc, 132.0 * sc, 100.0 * sc), Color(0.06, 0.03, 0.02))
	_halo(Vector2(cx, by - 44.0 * sc), 62.0 * sc, Color(1.0, 0.58, 0.24), 0.26)
	for i in 3:
		var fh := (78.0 - float(i) * 16.0) * sc * (0.9 + 0.12 * sin(mt * 8.0 + float(i) * 1.7))
		var fx := cx + float(i - 1) * 22.0 * sc
		draw_colored_polygon(PackedVector2Array([Vector2(fx - 22.0 * sc, by - 12.0 * sc), Vector2(fx + sin(mt * 6.0 + float(i)) * 8.0, by - 12.0 * sc - fh), Vector2(fx + 22.0 * sc, by - 12.0 * sc)]), Color(1.0, 0.58 + float(i) * 0.1, 0.22, 0.92))
	for i in 2:
		draw_line(Vector2(cx - 40.0 * sc + float(i) * 34.0 * sc, by - 14.0 * sc), Vector2(cx + 24.0 * sc + float(i) * 12.0 * sc, by - 22.0 * sc), Color(0.30, 0.18, 0.10), 8.0 * sc)
	# 壁炉上的烛台
	for i in 3:
		var kx := cx - 70.0 * sc + float(i) * 26.0 * sc + 44.0 * sc
		draw_rect(Rect2(kx - 3.0 * sc, by - 166.0 * sc, 6.0 * sc, 22.0 * sc), Color(0.92, 0.88, 0.76))
		draw_circle(Vector2(kx, by - 172.0 * sc), 4.0 * sc, Color(1.0, 0.78, 0.36))

func _p_candle(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var w: Color = _adj(Color(0.50, 0.34, 0.20), float(e["light"]) * 1.1, 0.0, Color(1, 1, 1))
	draw_rect(Rect2(cx - 34.0 * sc, by - 12.0 * sc, 68.0 * sc, 12.0 * sc), w)
	draw_rect(Rect2(cx - 5.0 * sc, by - 96.0 * sc, 10.0 * sc, 84.0 * sc), _col(w, 0.8))
	for i in 3:
		var kx := cx - 26.0 * sc + float(i) * 26.0 * sc
		var kh := (26.0 + (10.0 if i == 1 else 0.0)) * sc
		draw_rect(Rect2(kx - 5.0 * sc, by - 96.0 * sc - kh, 10.0 * sc, kh), Color(0.94, 0.90, 0.78))
		var fy := by - 96.0 * sc - kh - 10.0 * sc
		_halo(Vector2(kx, fy), 22.0 * sc, Color(1.0, 0.74, 0.34), 0.28)
		_oval(Vector2(kx + sin(mt * 7.0 + i) * 2.0, fy), 5.0 * sc, 10.0 * sc, Color(1.0, 0.78, 0.36))

func _p_lamp(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var c: Color = _adj(Color(0.28, 0.22, 0.18), float(e["light"]) * 1.1, 0.0, Color(1, 1, 1))
	_oval(Vector2(cx, by - 2.0 * sc), 30.0 * sc, 7.0 * sc, c)
	draw_rect(Rect2(cx - 4.0 * sc, by - 170.0 * sc, 8.0 * sc, 170.0 * sc), c)
	_halo(Vector2(cx, by - 172.0 * sc), 52.0 * sc, Color(1.0, 0.82, 0.50), 0.24)
	draw_colored_polygon(PackedVector2Array([Vector2(cx - 42.0 * sc, by - 148.0 * sc), Vector2(cx - 26.0 * sc, by - 194.0 * sc), Vector2(cx + 26.0 * sc, by - 194.0 * sc), Vector2(cx + 42.0 * sc, by - 148.0 * sc)]), Color(1.0, 0.86, 0.56, 0.95))
	draw_line(Vector2(cx - 34.0 * sc, by - 160.0 * sc), Vector2(cx + 34.0 * sc, by - 160.0 * sc), _col(c, 1.2, 0.5), 2.0)

func _p_window(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var w: Color = _adj(Color(0.36, 0.24, 0.15), float(e["light"]) * 1.1, 0.0, Color(1, 1, 1))
	var x0 := cx - 74.0 * sc; var y0 := by - 206.0 * sc; var ww := 148.0 * sc; var hh := 150.0 * sc
	draw_rect(Rect2(x0 - 8.0 * sc, y0 - 8.0 * sc, ww + 16.0 * sc, hh + 16.0 * sc), w)
	var night := true
	var skyc := Color(0.10, 0.14, 0.30)
	draw_rect(Rect2(x0, y0, ww, hh), skyc)
	# 窗外：星星 / 月亮 / 雨
	if night:
		for i in 10:
			draw_circle(Vector2(x0 + float((i * 37) % 130) * sc + 8.0 * sc, y0 + float((i * 53) % 100) * sc + 8.0 * sc), 1.6 * sc, Color(0.92, 0.94, 1.0, 0.7))
		draw_circle(Vector2(x0 + ww * 0.72, y0 + hh * 0.24), 18.0 * sc, Color(0.94, 0.94, 0.86))
	var rainy := bool(theme.get("win_rain", false)) or (theme.get("ambient", []) as Array).has("rain")
	if rainy:
		for i in 16:
			var rx := x0 + float((i * 41) % int(ww / sc)) * sc
			var ry := y0 + fmod(float(i) * 37.0 + t * 150.0, hh / sc) * sc
			draw_line(Vector2(rx, ry), Vector2(rx - 3.0 * sc, ry + 14.0 * sc), Color(0.82, 0.88, 0.98, 0.5), 1.6)
	# 窗格
	draw_line(Vector2(cx, y0), Vector2(cx, y0 + hh), w, 6.0 * sc)
	draw_line(Vector2(x0, y0 + hh * 0.5), Vector2(x0 + ww, y0 + hh * 0.5), w, 6.0 * sc)
	# 窗台光
	draw_rect(Rect2(x0 - 16.0 * sc, y0 + hh + 6.0 * sc, ww + 32.0 * sc, 10.0 * sc), _col(w, 1.15))
	_oval(Vector2(cx, y0 + hh * 0.5), ww * 0.7, hh * 0.5, Color(0.7, 0.8, 1.0, 0.06))

func _p_clock(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var w: Color = _adj(Color(0.38, 0.24, 0.14), float(e["light"]) * 1.1, 0.0, Color(1, 1, 1))
	draw_rect(Rect2(cx - 46.0 * sc, by - 240.0 * sc, 92.0 * sc, 240.0 * sc), w)
	draw_rect(Rect2(cx - 52.0 * sc, by - 250.0 * sc, 104.0 * sc, 16.0 * sc), _col(w, 0.8))
	draw_rect(Rect2(cx - 54.0 * sc, by - 12.0 * sc, 108.0 * sc, 12.0 * sc), _col(w, 0.8))
	var fc := Vector2(cx, by - 196.0 * sc)
	draw_circle(fc, 34.0 * sc, Color(0.92, 0.88, 0.76))
	draw_arc(fc, 34.0 * sc, 0.0, TAU, 26, _col(w, 0.55), 4.0 * sc)
	var ma := mt * 0.5
	var ha := mt * 0.04
	draw_line(fc, fc + Vector2(cos(ma), sin(ma)) * 26.0 * sc, Color(0.12, 0.10, 0.08), 2.6 * sc)
	draw_line(fc, fc + Vector2(cos(ha), sin(ha)) * 16.0 * sc, Color(0.12, 0.10, 0.08), 3.6 * sc)
	draw_rect(Rect2(cx - 30.0 * sc, by - 140.0 * sc, 60.0 * sc, 84.0 * sc), _col(w, 0.42))
	var sw := sin(mt * 3.2) * 16.0 * sc
	draw_line(Vector2(cx, by - 136.0 * sc), Vector2(cx + sw, by - 72.0 * sc), Color(0.88, 0.76, 0.44), 3.0 * sc)
	draw_circle(Vector2(cx + sw, by - 68.0 * sc), 9.0 * sc, Color(0.90, 0.78, 0.44))

func _p_piano(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var blk := _adj(Color(0.08, 0.08, 0.10), float(e["light"]) * 1.5, 0.0, Color(1, 1, 1))
	var hi_c := _col(blk, 1.6)
	# 琴身
	draw_colored_polygon(PackedVector2Array([Vector2(cx - 120.0 * sc, by - 70.0 * sc), Vector2(cx - 120.0 * sc, by - 104.0 * sc), Vector2(cx + 40.0 * sc, by - 104.0 * sc), Vector2(cx + 130.0 * sc, by - 150.0 * sc), Vector2(cx + 140.0 * sc, by - 66.0 * sc), Vector2(cx + 60.0 * sc, by - 60.0 * sc), Vector2(cx + 60.0 * sc, by - 70.0 * sc)]), blk)
	# 掀起的琴盖
	draw_colored_polygon(PackedVector2Array([Vector2(cx - 116.0 * sc, by - 104.0 * sc), Vector2(cx + 30.0 * sc, by - 104.0 * sc), Vector2(cx + 118.0 * sc, by - 196.0 * sc), Vector2(cx - 30.0 * sc, by - 180.0 * sc)]), _col(blk, 1.25))
	draw_line(Vector2(cx - 34.0 * sc, by - 180.0 * sc), Vector2(cx + 30.0 * sc, by - 104.0 * sc), hi_c, 2.4 * sc)
	for i in 2:
		draw_rect(Rect2(cx - 100.0 * sc + float(i) * 140.0 * sc, by - 70.0 * sc, 12.0 * sc, 70.0 * sc), _col(blk, 0.9))
	draw_rect(Rect2(cx + 130.0 * sc, by - 66.0 * sc, 10.0 * sc, 66.0 * sc), _col(blk, 0.9))
	# 键盘
	draw_rect(Rect2(cx - 128.0 * sc, by - 84.0 * sc, 132.0 * sc, 16.0 * sc), Color(0.96, 0.95, 0.90))
	for i in 18:
		draw_line(Vector2(cx - 128.0 * sc + float(i) * 7.2 * sc, by - 84.0 * sc), Vector2(cx - 128.0 * sc + float(i) * 7.2 * sc, by - 68.0 * sc), Color(0.2, 0.2, 0.22, 0.6), 1.0)
	# 柔和光晕
	_halo(Vector2(cx + 20.0 * sc, by - 150.0 * sc), 70.0 * sc, Color(1.0, 0.86, 0.62), 0.10)

func _p_gramophone(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var w: Color = _adj(Color(0.40, 0.24, 0.14), float(e["light"]) * 1.1, 0.0, Color(1, 1, 1))
	var br: Color = _adj(Color(0.82, 0.60, 0.28), float(e["light"]) * 1.15, 0.0, Color(1, 1, 1))
	draw_rect(Rect2(cx - 58.0 * sc, by - 70.0 * sc, 116.0 * sc, 70.0 * sc), w)
	draw_rect(Rect2(cx - 66.0 * sc, by - 78.0 * sc, 132.0 * sc, 12.0 * sc), _col(w, 0.8))
	_oval(Vector2(cx - 14.0 * sc, by - 82.0 * sc), 40.0 * sc, 8.0 * sc, Color(0.06, 0.06, 0.08))
	draw_circle(Vector2(cx - 14.0 * sc, by - 82.0 * sc), 12.0 * sc, Color(0.72, 0.22, 0.20))
	draw_circle(Vector2(cx - 14.0 * sc, by - 82.0 * sc), 3.0 * sc, Color(0.9, 0.86, 0.78))
	# 喇叭口
	draw_colored_polygon(PackedVector2Array([Vector2(cx + 4.0 * sc, by - 92.0 * sc), Vector2(cx + 30.0 * sc, by - 140.0 * sc), Vector2(cx + 128.0 * sc, by - 196.0 * sc), Vector2(cx + 150.0 * sc, by - 156.0 * sc), Vector2(cx + 66.0 * sc, by - 108.0 * sc), Vector2(cx + 22.0 * sc, by - 90.0 * sc)]), br)
	draw_line(Vector2(cx + 22.0 * sc, by - 90.0 * sc), Vector2(cx + 140.0 * sc, by - 176.0 * sc), _col(br, 0.7), 4.0 * sc)
	_oval(Vector2(cx + 140.0 * sc, by - 176.0 * sc), 16.0 * sc, 30.0 * sc, _col(br, 1.2))

func _p_cassette(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var c: Color = _adj(Color(0.24, 0.22, 0.22), float(e["light"]) * 1.15, 0.0, Color(1, 1, 1))
	draw_rect(Rect2(cx - 90.0 * sc, by - 110.0 * sc, 180.0 * sc, 90.0 * sc), c)
	draw_rect(Rect2(cx - 84.0 * sc, by - 116.0 * sc, 168.0 * sc, 10.0 * sc), _col(c, 1.35))
	for i in 2:
		var rc := Vector2(cx - 40.0 * sc + float(i) * 80.0 * sc, by - 68.0 * sc)
		draw_circle(rc, 28.0 * sc, Color(0.86, 0.84, 0.80))
		draw_circle(rc, 19.0 * sc, Color(0.22, 0.20, 0.20))
		draw_circle(rc, 8.0 * sc, Color(0.92, 0.90, 0.86))
		var a := mt * (2.0 if i == 0 else 1.4)
		for k in 3:
			var aa := a + TAU * float(k) / 3.0
			draw_line(rc + Vector2(cos(aa), sin(aa)) * 9.0 * sc, rc + Vector2(cos(aa), sin(aa)) * 26.0 * sc, _col(c, 0.9), 3.0 * sc)
	draw_line(Vector2(cx - 50.0 * sc, by - 46.0 * sc), Vector2(cx + 50.0 * sc, by - 46.0 * sc), _col(c, 0.6), 12.0 * sc)
	for i in 2:
		draw_rect(Rect2(cx - 70.0 * sc + float(i) * 140.0 * sc, by - 30.0 * sc, 16.0 * sc, 12.0 * sc), _col(c, 0.6))

func _p_table(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var w: Color = _adj(Color(0.42, 0.28, 0.16), float(e["light"]) * 1.1, 0.0, Color(1, 1, 1))
	_oval(Vector2(cx, by - 84.0 * sc), 62.0 * sc, 15.0 * sc, _col(w, 1.1))
	draw_rect(Rect2(cx - 6.0 * sc, by - 84.0 * sc, 12.0 * sc, 76.0 * sc), _col(w, 0.75))
	_oval(Vector2(cx, by - 2.0 * sc), 34.0 * sc, 7.0 * sc, _col(w, 0.65))
	# 杯碟
	_oval(Vector2(cx + 8.0 * sc, by - 92.0 * sc), 16.0 * sc, 4.0 * sc, Color(0.94, 0.92, 0.86))
	draw_rect(Rect2(cx + 0.0 * sc, by - 106.0 * sc, 16.0 * sc, 13.0 * sc), Color(0.94, 0.92, 0.86))
	draw_arc(Vector2(cx + 18.0 * sc, by - 100.0 * sc), 5.0 * sc, -1.3, 1.3, 8, Color(0.94, 0.92, 0.86), 2.4 * sc)
	for i in 2:
		draw_line(Vector2(cx + 4.0 * sc + float(i) * 6.0 * sc, by - 110.0 * sc), Vector2(cx + 6.0 * sc + float(i) * 6.0 * sc + sin(t + i) * 3.0, by - 130.0 * sc), Color(1, 1, 1, 0.22), 2.0 * sc)

func _p_chair(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var w: Color = _adj(Color(0.46, 0.28, 0.22), float(e["light"]) * 1.1, 0.0, Color(1, 1, 1))
	draw_rect(Rect2(cx - 44.0 * sc, by - 126.0 * sc, 88.0 * sc, 62.0 * sc), w)
	draw_rect(Rect2(cx - 52.0 * sc, by - 84.0 * sc, 104.0 * sc, 32.0 * sc), _col(w, 1.15))
	draw_rect(Rect2(cx - 54.0 * sc, by - 100.0 * sc, 14.0 * sc, 46.0 * sc), _col(w, 0.85))
	draw_rect(Rect2(cx + 40.0 * sc, by - 100.0 * sc, 14.0 * sc, 46.0 * sc), _col(w, 0.85))
	for i in 2:
		draw_rect(Rect2(cx - 46.0 * sc + float(i) * 80.0 * sc, by - 52.0 * sc, 12.0 * sc, 52.0 * sc), _col(w, 0.55))
	_oval(Vector2(cx, by - 116.0 * sc), 30.0 * sc, 16.0 * sc, _col(w, 1.3))

func _p_sofa(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var w: Color = _adj(Color(0.36, 0.30, 0.46), float(e["light"]) * 1.1, 0.0, Color(1, 1, 1))
	draw_rect(Rect2(cx - 118.0 * sc, by - 92.0 * sc, 236.0 * sc, 56.0 * sc), w)
	draw_rect(Rect2(cx - 108.0 * sc, by - 126.0 * sc, 216.0 * sc, 40.0 * sc), _col(w, 1.12))
	draw_rect(Rect2(cx - 132.0 * sc, by - 106.0 * sc, 26.0 * sc, 70.0 * sc), _col(w, 0.84))
	draw_rect(Rect2(cx + 106.0 * sc, by - 106.0 * sc, 26.0 * sc, 70.0 * sc), _col(w, 0.84))
	for i in 2:
		draw_rect(Rect2(cx - 100.0 * sc + float(i) * 180.0 * sc, by - 36.0 * sc, 18.0 * sc, 36.0 * sc), _col(w, 0.5))
	draw_rect(Rect2(cx - 60.0 * sc, by - 84.0 * sc, 54.0 * sc, 42.0 * sc), _col(w, 1.35))
	draw_rect(Rect2(cx + 8.0 * sc, by - 84.0 * sc, 54.0 * sc, 42.0 * sc), _col(w, 1.25))

func _p_bed(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var w: Color = _adj(Color(0.40, 0.28, 0.18), float(e["light"]) * 1.1, 0.0, Color(1, 1, 1))
	draw_rect(Rect2(cx - 130.0 * sc, by - 96.0 * sc, 20.0 * sc, 96.0 * sc), w)
	draw_rect(Rect2(cx - 130.0 * sc, by - 58.0 * sc, 260.0 * sc, 26.0 * sc), _col(w, 0.82))
	draw_rect(Rect2(cx - 112.0 * sc, by - 78.0 * sc, 228.0 * sc, 20.0 * sc), Color(0.94, 0.92, 0.86))
	draw_rect(Rect2(cx - 40.0 * sc, by - 78.0 * sc, 158.0 * sc, 22.0 * sc), _adj(Color(0.32, 0.42, 0.66), float(e["light"]) * 1.1, 0.0, Color(1, 1, 1)))
	_oval(Vector2(cx - 92.0 * sc, by - 82.0 * sc), 26.0 * sc, 12.0 * sc, Color(0.98, 0.96, 0.92))
	draw_rect(Rect2(cx - 116.0 * sc, by - 36.0 * sc, 12.0 * sc, 36.0 * sc), _col(w, 0.6))
	draw_rect(Rect2(cx + 104.0 * sc, by - 36.0 * sc, 12.0 * sc, 36.0 * sc), _col(w, 0.6))
	# Zzz 慢慢升起
	for i in 3:
		var zf := fmod(t * 0.35 + float(i) * 0.33, 1.0)
		var zx := cx - 70.0 * sc + float(i) * 16.0 * sc + zf * 26.0 * sc
		var zy := by - 108.0 * sc - zf * 60.0 * sc
		draw_arc(Vector2(zx, zy), 6.0 * sc + zf * 4.0, -2.4, 2.4, 8, Color(0.85, 0.90, 1.0, 0.7 * (1.0 - zf)), 2.0)

func _p_cat(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var fur: Color = _adj(Color(0.86, 0.62, 0.36), float(e["light"]) * 1.1, 0.0, Color(1, 1, 1))
	var dk: Color = _col(fur, 0.72)
	_oval(Vector2(cx, by - 14.0 * sc), 82.0 * sc, 20.0 * sc, _adj(Color(0.52, 0.34, 0.56), float(e["light"]) * 1.05, 0.0, Color(1, 1, 1)))
	_oval(Vector2(cx + 6.0 * sc, by - 38.0 * sc), 58.0 * sc, 30.0 * sc, fur)
	draw_arc(Vector2(cx + 14.0 * sc, by - 36.0 * sc), 40.0 * sc, 0.2, 2.6, 14, dk, 6.0 * sc)
	var br := 1.0 + 0.02 * sin(mt * 1.2)
	_oval(Vector2(cx - 48.0 * sc, by - 50.0 * sc), 30.0 * sc, 24.0 * sc * br, fur)
	draw_colored_polygon(PackedVector2Array([Vector2(cx - 70.0 * sc, by - 62.0 * sc), Vector2(cx - 62.0 * sc, by - 94.0 * sc), Vector2(cx - 42.0 * sc, by - 68.0 * sc)]), fur)
	draw_colored_polygon(PackedVector2Array([Vector2(cx - 48.0 * sc, by - 68.0 * sc), Vector2(cx - 30.0 * sc, by - 92.0 * sc), Vector2(cx - 22.0 * sc, by - 58.0 * sc)]), fur)
	draw_arc(Vector2(cx - 58.0 * sc, by - 52.0 * sc), 6.0 * sc, 0.4, 2.7, 8, Color(0.20, 0.12, 0.08), 2.2 * sc)
	draw_arc(Vector2(cx - 38.0 * sc, by - 52.0 * sc), 6.0 * sc, 0.4, 2.7, 8, Color(0.20, 0.12, 0.08), 2.2 * sc)
	draw_circle(Vector2(cx - 48.0 * sc, by - 44.0 * sc), 3.4 * sc, Color(0.94, 0.68, 0.68))
	# 蜷着的尾巴
	draw_arc(Vector2(cx + 30.0 * sc, by - 34.0 * sc), 46.0 * sc, -0.4, 2.2, 16, dk, 9.0 * sc)
	# 飘起的 Zzz
	for i in 3:
		var zf := fmod(t * 0.3 + float(i) * 0.33, 1.0)
		draw_arc(Vector2(cx - 26.0 * sc + float(i) * 14.0 * sc + zf * 20.0 * sc, by - 100.0 * sc - zf * 52.0 * sc), 5.0 * sc + zf * 4.0, -2.4, 2.4, 8, Color(0.80, 0.86, 1.0, 0.65 * (1.0 - zf)), 2.0)
	_halo(Vector2(cx + 12.0 * sc, by - 40.0 * sc), 60.0 * sc, Color(1.0, 0.76, 0.44), 0.06)

func _p_plant(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var pot: Color = _adj(Color(0.68, 0.40, 0.28), float(e["light"]) * 1.05, 0.0, Color(1, 1, 1))
	var lf := _leaf_c(e, 1.05)
	draw_colored_polygon(PackedVector2Array([Vector2(cx - 24.0 * sc, by - 40.0 * sc), Vector2(cx + 24.0 * sc, by - 40.0 * sc), Vector2(cx + 18.0 * sc, by), Vector2(cx - 18.0 * sc, by)]), pot)
	for i in 6:
		var a := -2.4 + float(i) * 0.48
		var ex := cx + cos(a) * 52.0 * sc
		var ey := by - 44.0 * sc + sin(a) * 58.0 * sc
		draw_line(Vector2(cx, by - 42.0 * sc), Vector2(ex, ey), lf, 4.0 * sc)
		_oval(Vector2(ex, ey), 14.0 * sc, 9.0 * sc, lf)

func _p_desk(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var w: Color = _adj(Color(0.46, 0.32, 0.20), float(e["light"]) * 1.1, 0.0, Color(1, 1, 1))
	draw_rect(Rect2(cx - 100.0 * sc, by - 76.0 * sc, 200.0 * sc, 14.0 * sc), _col(w, 1.15))
	draw_rect(Rect2(cx - 92.0 * sc, by - 62.0 * sc, 14.0 * sc, 62.0 * sc), _col(w, 0.72))
	draw_rect(Rect2(cx + 78.0 * sc, by - 62.0 * sc, 14.0 * sc, 62.0 * sc), _col(w, 0.72))
	draw_rect(Rect2(cx + 30.0 * sc, by - 62.0 * sc, 48.0 * sc, 46.0 * sc), _col(w, 0.82))
	# 显示器
	draw_rect(Rect2(cx - 10.0 * sc, by - 104.0 * sc, 12.0 * sc, 28.0 * sc), Color(0.18, 0.18, 0.20))
	draw_rect(Rect2(cx - 52.0 * sc, by - 150.0 * sc, 96.0 * sc, 54.0 * sc), Color(0.10, 0.11, 0.14))
	draw_rect(Rect2(cx - 46.0 * sc, by - 144.0 * sc, 84.0 * sc, 42.0 * sc), Color(0.34, 0.62, 0.74, 0.9))
	for i in 3:
		draw_rect(Rect2(cx - 38.0 * sc, by - 136.0 * sc + float(i) * 10.0 * sc, (40.0 + float((int(mt * 1.5) + i * 17) % 30)) * sc, 5.0 * sc), Color(0.92, 0.98, 1.0, 0.72))
	_halo(Vector2(cx - 4.0 * sc, by - 122.0 * sc), 42.0 * sc, Color(0.52, 0.82, 0.96), 0.16)
	# 键盘和杯子
	draw_rect(Rect2(cx - 86.0 * sc, by - 82.0 * sc, 56.0 * sc, 6.0 * sc), Color(0.78, 0.78, 0.80))
	draw_rect(Rect2(cx + 50.0 * sc, by - 94.0 * sc, 14.0 * sc, 18.0 * sc), Color(0.92, 0.90, 0.84))

func _p_rack(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var c: Color = _adj(Color(0.12, 0.14, 0.18), float(e["light"]) * 1.3, 0.0, Color(1, 1, 1))
	var ac: Color = e["accent"]
	draw_rect(Rect2(cx - 56.0 * sc, by - 200.0 * sc, 112.0 * sc, 200.0 * sc), c)
	draw_rect(Rect2(cx - 50.0 * sc, by - 194.0 * sc, 100.0 * sc, 6.0 * sc), _col(c, 1.5))
	for r in 9:
		var ry := by - 180.0 * sc + float(r) * 19.0 * sc
		draw_rect(Rect2(cx - 48.0 * sc, ry, 96.0 * sc, 13.0 * sc), _col(c, 0.72))
		for k in 5:
			var on := sin(mt * (3.0 + float(r) * 0.7) + float(k + r * 2)) > 0.1
			var lc := ac if k % 3 != 0 else Color(0.4, 1.0, 0.55)
			if k == 4:
				lc = Color(1.0, 0.62, 0.3)
			draw_circle(Vector2(cx - 36.0 * sc + float(k) * 18.0 * sc, ry + 6.5 * sc), 3.0 * sc, _col(lc, 1.2 if on else 0.28, 0.95 if on else 0.6))
	_halo(Vector2(cx, by - 110.0 * sc), 60.0 * sc, ac, 0.08)

func _p_gear(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var c: Color = _adj(Color(0.58, 0.44, 0.26), float(e["light"]) * 1.15, 0.0, Color(1, 1, 1))
	var cy := by - 104.0 * sc
	_gear_wheel(Vector2(cx - 22.0 * sc, cy), 44.0 * sc, 10, mt * 0.9, c)
	_gear_wheel(Vector2(cx + 44.0 * sc, cy + 30.0 * sc), 30.0 * sc, 8, -mt * 1.3, _col(c, 0.85))
	_gear_wheel(Vector2(cx - 20.0 * sc, by - 30.0 * sc), 22.0 * sc, 7, mt * 1.6, _col(c, 0.72))

func _gear_wheel(center: Vector2, r: float, teeth: int, rot: float, col: Color) -> void:
	var pts := PackedVector2Array()
	var n := teeth * 4
	for i in n:
		var a := rot + TAU * float(i) / float(n)
		var rr := r if (i % 4) < 2 else r * 0.78
		pts.append(center + Vector2(cos(a), sin(a)) * rr)
	draw_colored_polygon(pts, col)
	draw_circle(center, r * 0.56, _col(col, 0.65))
	draw_circle(center, r * 0.24, Color(0.06, 0.06, 0.07))
	for i in 4:
		var a := rot + TAU * float(i) / 4.0 + 0.5
		draw_line(center + Vector2(cos(a), sin(a)) * r * 0.26, center + Vector2(cos(a), sin(a)) * r * 0.52, _col(col, 0.5), 4.0 * maxf(r * 0.03, 1.0))

func _p_fan(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var c: Color = _adj(Color(0.62, 0.66, 0.70), float(e["light"]) * 1.05, 0.0, Color(1, 1, 1))
	_oval(Vector2(cx, by - 2.0 * sc), 38.0 * sc, 8.0 * sc, _col(c, 0.7))
	draw_rect(Rect2(cx - 5.0 * sc, by - 130.0 * sc, 10.0 * sc, 130.0 * sc), _col(c, 0.82))
	var fc := Vector2(cx, by - 166.0 * sc)
	draw_circle(fc, 52.0 * sc, _col(c, 0.30, 0.9))
	draw_arc(fc, 52.0 * sc, 0.0, TAU, 28, _col(c, 1.2), 4.0 * sc)
	for i in 3:
		var a := mt * 5.0 + TAU * float(i) / 3.0
		draw_colored_polygon(PackedVector2Array([fc, fc + Vector2(cos(a - 0.35), sin(a - 0.35)) * 44.0 * sc, fc + Vector2(cos(a + 0.25), sin(a + 0.25)) * 44.0 * sc]), _col(c, 1.1, 0.75))
	draw_circle(fc, 10.0 * sc, _col(c, 1.25))

func _p_washer(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var c: Color = _adj(Color(0.86, 0.88, 0.90), float(e["light"]) * 1.02, 0.0, Color(1, 1, 1))
	draw_rect(Rect2(cx - 46.0 * sc, by - 120.0 * sc, 92.0 * sc, 120.0 * sc), c)
	draw_rect(Rect2(cx - 40.0 * sc, by - 114.0 * sc, 80.0 * sc, 12.0 * sc), _col(c, 0.72))
	var dc := Vector2(cx, by - 62.0 * sc)
	draw_circle(dc, 34.0 * sc, _col(c, 0.60))
	draw_circle(dc, 27.0 * sc, Color(0.30, 0.48, 0.62))
	draw_circle(dc, 27.0 * sc, Color(0.30, 0.48, 0.62, 0.6))
	for i in 3:
		var a := mt * 1.4 + TAU * float(i) / 3.0
		_oval(dc + Vector2(cos(a), sin(a)) * 12.0 * sc, 9.0 * sc, 6.0 * sc, Color(0.92, 0.94, 0.96, 0.55))
	draw_arc(dc, 27.0 * sc, 0.0, TAU, 22, _col(c, 1.15), 3.0 * sc)
	draw_circle(Vector2(cx + 30.0 * sc, by - 108.0 * sc), 3.0 * sc, Color(1.0, 0.5, 0.35))
	_halo(Vector2(cx, by - 62.0 * sc), 46.0 * sc, e["accent"], 0.10)

func _p_screen(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var c: Color = _adj(Color(0.24, 0.25, 0.30), float(e["light"]) * 1.2, 0.0, Color(1, 1, 1))
	draw_rect(Rect2(cx - 66.0 * sc, by - 16.0 * sc, 132.0 * sc, 16.0 * sc), _col(c, 0.8))
	draw_rect(Rect2(cx - 20.0 * sc, by - 36.0 * sc, 40.0 * sc, 22.0 * sc), c)
	draw_rect(Rect2(cx - 82.0 * sc, by - 144.0 * sc, 164.0 * sc, 112.0 * sc), c)
	var ac: Color = e["accent"]
	draw_rect(Rect2(cx - 72.0 * sc, by - 134.0 * sc, 144.0 * sc, 92.0 * sc), _col(ac, 0.28))
	var cells := 7
	for i in cells:
		var on := int(mt * 4.0) % cells >= i
		draw_rect(Rect2(cx - 64.0 * sc + float(i) * 18.0 * sc, by - 62.0 * sc, 14.0 * sc, 12.0 * sc), _col(ac, 1.25 if on else 0.28))
	for i in 3:
		draw_rect(Rect2(cx - 64.0 * sc, by - 124.0 * sc + float(i) * 14.0 * sc, (60.0 + float((i * 29) % 50)) * sc, 7.0 * sc), _col(ac, 0.95, 0.8))
	_halo(Vector2(cx, by - 90.0 * sc), 70.0 * sc, ac, 0.14)

func _p_speaker(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var c: Color = _adj(Color(0.10, 0.10, 0.13), float(e["light"]) * 1.5, 0.0, Color(1, 1, 1))
	var ac: Color = e["accent"]
	var pulse := 0.5 + 0.5 * sin(mt * 3.0)
	draw_rect(Rect2(cx - 72.0 * sc, by - 180.0 * sc, 144.0 * sc, 180.0 * sc), c)
	draw_rect(Rect2(cx - 62.0 * sc, by - 170.0 * sc, 124.0 * sc, 160.0 * sc), _col(c, 1.5))
	var cc := Vector2(cx, by - 96.0 * sc)
	draw_circle(cc, (50.0 + 6.0 * pulse) * sc, _col(c, 0.55))
	draw_circle(cc, (30.0 + 8.0 * pulse) * sc, _col(ac, 0.75))
	draw_circle(cc, 12.0 * sc, _col(c, 2.0))
	draw_circle(Vector2(cx, by - 156.0 * sc), 12.0 * sc, _col(c, 0.55))
	draw_circle(Vector2(cx, by - 156.0 * sc), 5.0 * sc, _col(ac, 1.2))
	for k in 2:
		draw_arc(cc, (72.0 + float(k) * 26.0 + 12.0 * pulse) * sc, -0.5, 0.5, 14, _col(ac, 1.0, 0.45 * (1.0 - pulse)), 3.0 * sc)
		draw_arc(cc, (72.0 + float(k) * 26.0 + 12.0 * pulse) * sc, 3.14 - 0.5, 3.14 + 0.5, 14, _col(ac, 1.0, 0.45 * (1.0 - pulse)), 3.0 * sc)

func _p_dumbbell(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var c: Color = _adj(Color(0.20, 0.22, 0.26), float(e["light"]) * 1.3, 0.0, Color(1, 1, 1))
	draw_rect(Rect2(cx - 70.0 * sc, by - 70.0 * sc, 140.0 * sc, 12.0 * sc), _col(c, 0.8))
	draw_rect(Rect2(cx - 60.0 * sc, by - 70.0 * sc, 10.0 * sc, 70.0 * sc), _col(c, 0.7))
	draw_rect(Rect2(cx + 50.0 * sc, by - 70.0 * sc, 10.0 * sc, 70.0 * sc), _col(c, 0.7))
	for i in 2:
		var y := by - 92.0 * sc - float(i) * 38.0 * sc
		var r := (26.0 + float(i) * 6.0) * sc
		draw_rect(Rect2(cx - 54.0 * sc, y - 5.0 * sc, 108.0 * sc, 10.0 * sc), Color(0.75, 0.76, 0.80))
		draw_circle(Vector2(cx - 54.0 * sc, y), r, _col(c, 1.1))
		draw_circle(Vector2(cx + 54.0 * sc, y), r, _col(c, 1.1))
		draw_circle(Vector2(cx - 54.0 * sc, y), r * 0.45, Color(0.70, 0.72, 0.78))
		draw_circle(Vector2(cx + 54.0 * sc, y), r * 0.45, Color(0.70, 0.72, 0.78))

func _p_bench(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var w: Color = _adj(Color(0.42, 0.28, 0.18), float(e["light"]) * 1.1, 0.0, Color(1, 1, 1))
	draw_rect(Rect2(cx - 90.0 * sc, by - 52.0 * sc, 180.0 * sc, 14.0 * sc), _col(w, 1.15))
	draw_rect(Rect2(cx - 90.0 * sc, by - 110.0 * sc, 180.0 * sc, 12.0 * sc), _col(w, 0.95))
	draw_rect(Rect2(cx - 90.0 * sc, by - 84.0 * sc, 180.0 * sc, 10.0 * sc), _col(w, 0.88))
	for i in 2:
		draw_rect(Rect2(cx - 84.0 * sc + float(i) * 158.0 * sc, by - 52.0 * sc, 14.0 * sc, 52.0 * sc), _col(w, 0.7))
		draw_rect(Rect2(cx - 84.0 * sc + float(i) * 158.0 * sc, by - 112.0 * sc, 14.0 * sc, 60.0 * sc), _col(w, 0.62))

func _p_fountain(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var st: Color = _adj(Color(0.62, 0.62, 0.64), float(e["light"]) * 1.05, 0.1, Color(1, 1, 1))
	_oval(Vector2(cx, by - 30.0 * sc), 96.0 * sc, 28.0 * sc, st)
	_oval(Vector2(cx, by - 36.0 * sc), 82.0 * sc, 22.0 * sc, Color(0.42, 0.66, 0.82))
	draw_rect(Rect2(cx - 10.0 * sc, by - 90.0 * sc, 20.0 * sc, 54.0 * sc), _col(st, 0.9))
	_oval(Vector2(cx, by - 92.0 * sc), 52.0 * sc, 12.0 * sc, _col(st, 1.1))
	_oval(Vector2(cx, by - 96.0 * sc), 42.0 * sc, 8.0 * sc, Color(0.50, 0.74, 0.88))
	for i in 8:
		var f := float(i) / 7.0
		var px := cx - 60.0 * sc + f * 120.0 * sc
		var ph := fmod(t * 0.9 + float(i) * 0.13, 1.0)
		draw_circle(Vector2(px, by - 120.0 * sc + ph * ph * 84.0 * sc), 2.6 * sc, Color(0.86, 0.94, 1.0, 0.65 * (1.0 - ph * 0.4)))
	draw_line(Vector2(cx, by - 98.0 * sc), Vector2(cx, by - 150.0 * sc), Color(0.82, 0.92, 1.0, 0.7), 4.0 * sc)

func _p_antenna(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var c: Color = _adj(Color(0.36, 0.38, 0.42), float(e["light"]) * 1.15, 0.0, Color(1, 1, 1))
	draw_colored_polygon(PackedVector2Array([Vector2(cx - 22.0 * sc, by), Vector2(cx - 4.0 * sc, by - 240.0 * sc), Vector2(cx + 4.0 * sc, by - 240.0 * sc), Vector2(cx + 22.0 * sc, by)]), _col(c, 0.6))
	draw_line(Vector2(cx, by - 40.0 * sc), Vector2(cx, by - 240.0 * sc), c, 7.0 * sc)
	for i in 5:
		var yy := by - (90.0 + float(i) * 30.0) * sc
		var hw := (34.0 - float(i) * 4.0) * sc
		draw_line(Vector2(cx - hw, yy), Vector2(cx + hw, yy), c, 4.0 * sc)
	var blink := 0.5 + 0.5 * sin(mt * 3.5)
	_halo(Vector2(cx, by - 244.0 * sc), 14.0 * sc, Color(1.0, 0.3, 0.24), 0.4 * blink)
	draw_circle(Vector2(cx, by - 244.0 * sc), 5.0 * sc, Color(1.0, 0.36, 0.28, 0.5 + 0.5 * blink))

func _p_planet(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var cy := 150.0
	var pc: Color = _adj(Color(0.78, 0.58, 0.86), float(e["light"]) * 1.3, 0.0, Color(1, 1, 1))
	var r := 62.0 * sc
	_halo(Vector2(cx, cy), r * 1.2, pc, 0.14)
	# 光环后半
	draw_set_transform(Vector2(cx, cy), -0.28, Vector2.ONE)
	draw_arc(Vector2.ZERO, r * 1.8, 0.0, TAU, 36, _col(pc, 0.85, 0.7), 7.0 * sc)
	draw_arc(Vector2.ZERO, r * 2.05, 0.0, TAU, 36, _col(pc, 1.1, 0.45), 3.0 * sc)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_oval(Vector2(cx, cy), r, r, pc)
	_oval(Vector2(cx - r * 0.25, cy - r * 0.2), r * 0.62, r * 0.62, _col(pc, 1.15, 0.85))
	draw_arc(Vector2(cx, cy), r * 0.62, 0.2, 2.0, 16, _col(pc, 0.8, 0.6), 4.0 * sc)
	draw_set_transform(Vector2(cx, cy), -0.28, Vector2.ONE)
	draw_arc(Vector2.ZERO, r * 1.8, 0.0, 3.14, 20, _col(pc, 0.95, 0.85), 7.0 * sc)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _p_eclipse(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var cy := 160.0
	var ac: Color = e["accent"]
	_halo(Vector2(cx, cy), 66.0 * sc, ac, 0.28)
	draw_circle(Vector2(cx, cy), 64.0 * sc, _col(ac, 1.25, 0.22))
	draw_circle(Vector2(cx, cy), 56.0 * sc, _col(ac, 1.2, 0.9))
	draw_circle(Vector2(cx, cy), 50.0 * sc, Color(0.03, 0.03, 0.06))
	draw_arc(Vector2(cx, cy), (72.0 + 10.0 * sin(mt * 1.4)) * sc, 0.0, TAU, 40, _col(ac, 1.3, 0.55), 3.0 * sc)
	for i in 8:
		var a := TAU * float(i) / 8.0 + mt * 0.2
		var p0 := Vector2(cx, cy) + Vector2(cos(a), sin(a)) * 74.0 * sc
		var p1 := Vector2(cx, cy) + Vector2(cos(a), sin(a)) * (92.0 + 12.0 * sin(mt * 2.0 + i)) * sc
		draw_line(p0, p1, _col(ac, 1.2, 0.5), 3.0 * sc)

func _p_rocket(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var c: Color = _adj(Color(0.86, 0.88, 0.92), float(e["light"]) * 1.1, 0.0, Color(1, 1, 1))
	var ac: Color = e["accent"]
	var hover := sin(t * 1.3 + cx * 0.01) * 6.0 * sc
	var y0 := by - 40.0 * sc + hover
	_halo(Vector2(cx, y0 + 16.0 * sc), 34.0 * sc, Color(1.0, 0.72, 0.36), 0.28)
	draw_colored_polygon(PackedVector2Array([Vector2(cx - 14.0 * sc, y0 + 6.0 * sc), Vector2(cx + sin(mt * 18.0) * 5.0, y0 + (42.0 + 10.0 * sin(mt * 14.0)) * sc), Vector2(cx + 14.0 * sc, y0 + 6.0 * sc)]), Color(1.0, 0.68, 0.30, 0.92))
	draw_colored_polygon(PackedVector2Array([Vector2(cx - 30.0 * sc, y0 - 40.0 * sc), Vector2(cx - 30.0 * sc, y0 + 6.0 * sc), Vector2(cx - 56.0 * sc, y0 + 20.0 * sc), Vector2(cx - 46.0 * sc, y0 - 34.0 * sc)]), _col(c, 0.8))
	draw_colored_polygon(PackedVector2Array([Vector2(cx + 30.0 * sc, y0 - 40.0 * sc), Vector2(cx + 30.0 * sc, y0 + 6.0 * sc), Vector2(cx + 56.0 * sc, y0 + 20.0 * sc), Vector2(cx + 46.0 * sc, y0 - 34.0 * sc)]), _col(c, 0.8))
	_oval(Vector2(cx, y0 - 60.0 * sc), 30.0 * sc, 92.0 * sc, c)
	_oval(Vector2(cx, y0 - 30.0 * sc), 30.0 * sc, 60.0 * sc, c)
	draw_circle(Vector2(cx, y0 - 88.0 * sc), 20.0 * sc, ac)
	draw_circle(Vector2(cx, y0 - 92.0 * sc), 9.0 * sc, Color(0.94, 0.97, 1.0, 0.9))
	draw_rect(Rect2(cx - 14.0 * sc, y0 + 2.0 * sc, 28.0 * sc, 8.0 * sc), _col(c, 0.6))

func _p_rings(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var ac: Color = e["accent"]
	var ac2: Color = _adj(Color(1.0, 0.62, 0.86), float(e["light"]) * 1.1, 0.0, Color(1, 1, 1))
	var cy := by - 150.0 * sc
	_halo(Vector2(cx, cy), 46.0 * sc, ac, 0.22)
	for i in 4:
		var r := (34.0 + float(i) * 22.0) * sc
		var c := ac if i % 2 == 0 else ac2
		for j in 3:
			var a0 := mt * (0.8 + 0.3 * float(i)) * (1.0 if i % 2 == 0 else -1.0) + TAU * float(j) / 3.0
			draw_arc(Vector2(cx, cy), r, a0, a0 + 1.15, 14, Color(c.r, c.g, c.b, 0.82), 4.0 * sc)
	draw_circle(Vector2(cx, cy), 12.0 * sc, Color(1, 1, 1, 0.85))
	for i in 3:
		var a := mt * 1.2 + TAU * float(i) / 3.0
		draw_circle(Vector2(cx, cy) + Vector2(cos(a), sin(a) * 0.55) * 100.0 * sc, 5.0 * sc, _col(ac2, 1.25))

func _p_monument(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var c: Color = _adj(Color(0.22, 0.24, 0.30), float(e["light"]) * 1.35, 0.0, Color(1, 1, 1))
	var ac: Color = e["accent"]
	draw_colored_polygon(PackedVector2Array([Vector2(cx - 40.0 * sc, by), Vector2(cx - 28.0 * sc, by - 52.0 * sc), Vector2(cx + 28.0 * sc, by - 52.0 * sc), Vector2(cx + 40.0 * sc, by)]), _col(c, 0.7))
	draw_colored_polygon(PackedVector2Array([Vector2(cx - 30.0 * sc, by - 52.0 * sc), Vector2(cx - 20.0 * sc, by - 220.0 * sc), Vector2(cx, by - 250.0 * sc), Vector2(cx + 20.0 * sc, by - 220.0 * sc), Vector2(cx + 30.0 * sc, by - 52.0 * sc)]), c)
	draw_colored_polygon(PackedVector2Array([Vector2(cx - 30.0 * sc, by - 52.0 * sc), Vector2(cx - 20.0 * sc, by - 220.0 * sc), Vector2(cx, by - 250.0 * sc), Vector2(cx - 2.0 * sc, by - 52.0 * sc)]), _col(c, 1.25))
	for i in 5:
		var gy := by - 80.0 * sc - float(i) * 28.0 * sc
		var gw := (12.0 - float(i) * 1.4) * sc
		var gl := 0.45 + 0.5 * absf(sin(mt * 1.6 + float(i) * 0.9))
		draw_line(Vector2(cx - gw, gy), Vector2(cx + gw, gy), Color(ac.r, ac.g, ac.b, 0.35 + 0.65 * gl), 3.0 * sc)
		draw_line(Vector2(cx, gy - 10.0 * sc), Vector2(cx, gy + 10.0 * sc), Color(ac.r, ac.g, ac.b, 0.35 + 0.6 * gl), 3.0 * sc)
	_halo(Vector2(cx, by - 150.0 * sc), 56.0 * sc, ac, 0.14)

func _p_ruin(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var c: Color = _adj(e["m1"], 1.2, 0.15, Color(1, 1, 1))
	for i in 3:
		var rx := cx - 70.0 * sc + float(i) * 70.0 * sc
		var h := (120.0 - float((i * 37) % 60)) * sc
		draw_rect(Rect2(rx - 16.0 * sc, by - h, 32.0 * sc, h), c)
		draw_rect(Rect2(rx - 22.0 * sc, by - 14.0 * sc, 44.0 * sc, 14.0 * sc), _col(c, 0.8))
		draw_line(Vector2(rx - 16.0 * sc, by - h + 6.0 * sc), Vector2(rx + 16.0 * sc, by - h + 6.0 * sc), _col(c, 0.7), 2.0)
		for j in 3:
			draw_line(Vector2(rx - 16.0 * sc, by - h + 14.0 * sc + float(j) * 8.0 * sc), Vector2(rx + 16.0 * sc, by - h + 14.0 * sc + float(j) * 8.0 * sc), _col(c, 0.62), 1.6)
	draw_rect(Rect2(cx + 30.0 * sc, by - 104.0 * sc, 84.0 * sc, 16.0 * sc), _col(c, 0.9))
	for i in 5:
		_oval(Vector2(cx - 80.0 * sc + float(i) * 42.0 * sc, by - 5.0 * sc), 16.0 * sc, 6.0 * sc, _col(c, 0.72))

func _p_marimba(cx: float, by: float, sc: float, e: Dictionary) -> void:
	var w: Color = _adj(Color(0.46, 0.28, 0.16), float(e["light"]) * 1.1, 0.0, Color(1, 1, 1))
	draw_rect(Rect2(cx - 96.0 * sc, by - 100.0 * sc, 12.0 * sc, 100.0 * sc), _col(w, 0.75))
	draw_rect(Rect2(cx + 84.0 * sc, by - 100.0 * sc, 12.0 * sc, 100.0 * sc), _col(w, 0.75))
	draw_colored_polygon(PackedVector2Array([Vector2(cx - 110.0 * sc, by - 132.0 * sc), Vector2(cx + 110.0 * sc, by - 132.0 * sc), Vector2(cx + 102.0 * sc, by - 96.0 * sc), Vector2(cx - 102.0 * sc, by - 96.0 * sc)]), _col(w, 0.5))
	for i in 9:
		var bx := cx - 92.0 * sc + float(i) * 21.0 * sc
		var ln := (118.0 - float(i) * 7.0) * sc
		var bright := 0.55 + 0.25 * absf(sin(mt * 2.2 - float(i) * 0.6))
		draw_rect(Rect2(bx, by - 120.0 * sc, 16.0 * sc, ln * 0.16), _col(e["accent"], 1.0 + 0.4 * bright))
		draw_rect(Rect2(bx + 3.0 * sc, by - 120.0 * sc + ln * 0.16, 10.0 * sc, ln * 0.86), _col(w, 1.1))
	_halo(Vector2(cx, by - 110.0 * sc), 70.0 * sc, e["accent"], 0.14)

func _p_birds(cx: float, by: float, sc: float, e: Dictionary) -> void:
	for i in 6:
		var f := float(i) / 5.0
		var bx := cx - 110.0 * sc + f * 200.0 * sc + sin(t * 0.9 + float(i)) * 18.0 * sc
		var byy := by - (210.0 + sin(float(i) * 1.7) * 40.0) * sc - t * 6.0 * sc
		byy = 150.0 + fmod(byy - 150.0, 220.0)
		var wing := sin(mt * 7.0 + float(i) * 1.4) * 7.0 * sc
		var c := Color(0.10, 0.10, 0.14, 0.85)
		draw_line(Vector2(bx, byy), Vector2(bx - 11.0 * sc, byy - wing), c, 2.4 * sc)
		draw_line(Vector2(bx, byy), Vector2(bx + 11.0 * sc, byy - wing), c, 2.4 * sc)