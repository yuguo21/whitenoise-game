extends Node2D
## 屏幕空间雨水：雨线 + 地面溅射，强度由 main.gd 的 rain 控制
## 手电筒光锥扫到的那部分雨丝会被照亮（main.gd 每帧写入 beam_* 参数）

const MAX_DROPS := 700

## 当前画布尺寸与地面高度都按实际视口算（世界 y=560 线性映射到屏幕 560/720 处）
func _screen() -> Vector2:
	return get_viewport_rect().size

func _ground_y() -> float:
	return get_viewport_rect().size.y * (560.0 / 720.0)

var intensity := 0.0
var wind := 0.0

# 手电筒光束（都在屏幕坐标系里）
var beam_on := false
var beam_origin := Vector2.ZERO
var beam_dir := Vector2.RIGHT
var beam_half := 0.0
var beam_range := 0.0

var _drops: Array = []      # {p, len, spd}
var _splashes: Array = []   # {p, life}

func _ready() -> void:
	set_process(true)

## 某个屏幕点被手电筒照亮的程度 0~1
func _lit(p: Vector2) -> float:
	if not beam_on:
		return 0.0
	var d := p - beam_origin
	var dist := d.length()
	if dist > beam_range or dist < 0.001:
		return 0.0
	var ang := absf(beam_dir.angle_to(d))
	if ang > beam_half:
		return 0.0
	var fa := 1.0 - ang / beam_half
	var fd := 1.0 - dist / beam_range
	return clampf(pow(fa, 0.8) * (0.35 + 0.65 * fd) * 1.35, 0.0, 1.0)

func _process(dt: float) -> void:
	var want := int(intensity * MAX_DROPS)
	while _drops.size() < want:
		_drops.append(_new_drop(true))
	while _drops.size() > want and _drops.size() > 0:
		_drops.remove_at(_drops.size() - 1)

	var slant := wind * 340.0
	var scr := _screen()
	var gy := _ground_y()
	for d in _drops:
		var p: Vector2 = d["p"] + Vector2(slant * dt, float(d["spd"]) * dt)
		if p.y > gy or p.x < -200.0 or p.x > scr.x + 200.0:
			if p.y > gy and _splashes.size() < 160 and randf() < 0.35:
				_splashes.append({"p": Vector2(p.x, gy - randf_range(0.0, 6.0)), "life": 0.22})
			d["p"] = _new_drop(false)["p"]
		else:
			d["p"] = p

	for i in range(_splashes.size() - 1, -1, -1):
		_splashes[i]["life"] = float(_splashes[i]["life"]) - dt
		if float(_splashes[i]["life"]) <= 0.0:
			_splashes.remove_at(i)

	queue_redraw()

func _new_drop(anywhere: bool) -> Dictionary:
	var scr := _screen()
	var gy := _ground_y()
	var y := randf_range(-60.0, gy) if anywhere else randf_range(-80.0, -10.0)
	return {
		"p": Vector2(randf_range(-120.0, scr.x + 120.0), y),
		"len": randf_range(12.0, 30.0),
		"spd": randf_range(900.0, 1500.0),
	}

func _draw() -> void:
	if intensity <= 0.001:
		return
	var slant := wind * 340.0
	var c := Color(0.72, 0.80, 0.92, 0.18 + 0.28 * intensity)
	var hot := Color(1.0, 0.97, 0.86, 1.0)
	for d in _drops:
		var p: Vector2 = d["p"]
		var ln: float = d["len"]
		# 雨丝方向 = 实际速度方向，斜度跟风走
		var dir := Vector2(slant, float(d["spd"])).normalized()
		var lit := _lit(p)
		# 光锥里的雨丝变亮、变粗
		var col := c.lerp(hot, lit * 0.85)
		col.a = clampf(c.a + lit * 0.50, 0.0, 1.0)
		draw_line(p, p + dir * ln, col, 1.2 + lit * 0.85)

	var sc := Color(0.75, 0.85, 0.95, 0.30)
	for s in _splashes:
		var life: float = s["life"]
		var r := (1.0 - life / 0.22) * 7.0 + 1.0
		var lit2 := _lit(s["p"])
		var sc2 := sc.lerp(hot, lit2 * 0.7)
		draw_arc(s["p"], r, PI, TAU, 8, Color(sc2.r, sc2.g, sc2.b, clampf(sc2.a + lit2 * 0.4, 0.0, 1.0) * (life / 0.22)), 1.2)