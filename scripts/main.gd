extends Node2D

const Store := preload("res://scripts/text_store.gd")
## 主场景：把天气、音频、画面串起来
## 天气是连续量（雨强/风力），音频每个图层按 myNoise 预设插值实时算出来
## 人物手里有一支手电筒（固定朝前、F 开关），照到 user_content.json 里写的坐标就会显出别人留下的字

const WORLD_W := 3000.0
const WORLD_LEFT := -320.0
const GROUND_Y := 560.0
const DATA_PATH := "user_content.json"
const RELOAD_CHECK := 0.5   # 每隔多少秒看一眼 user_content.json 有没有被改过

var player: Node2D
var cam: Camera2D
var scenery: Node2D
var rain_field: Node2D
var hud: Control
var bar: Control
var noise: Node
var flash_rect: ColorRect
var flashlight: Node2D
var texts_layer: Node2D
var font: SystemFont

var rain := 0.0
var wind := 0.0
var flash := 0.0
var next_flash := 4.0
var state_name := "岩棚下 · 干燥"
var lamp_on := true
var load_error := ""
var messages: Array = []    # {x, y, text, who, date, a, lines, meta, w, h, bottom}（后几个由 texts.gd 排版算出来）
var msg_mtime := 0
var reload_timer := 0.0

# 天气档位：雨强 0 / 0.22 / 0.5 / 0.78 / 1.0 对应的 10 层取值
var keys: Array = []
var states: Array = []

func _ready() -> void:
	randomize()
	font = SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei", "Noto Sans CJK SC", "SimHei", "Arial"])
	msg_mtime = Store.data_mtime()
	messages = _load_texts()
	_build_world()
	if load_error == "":
		texts_layer.compute_layout(messages)
	_build_audio()
	_build_hud()
	var shot_arg := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot"):
			shot_arg = a
	if shot_arg != "":
		var px := 2050.0
		if ":" in shot_arg:
			px = float(shot_arg.split(":")[1])
		await get_tree().create_timer(1.0).timeout
		player.position.x = px
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--face:"):
				player.facing = float(a.split(":")[1])
			if a.begins_with("--lamp:"):
				lamp_on = a.split(":")[1] != "0"
			if a.begins_with("--press:"):
				bar.debug_press(a.split(":")[1])
		await get_tree().create_timer(3.5).timeout
		var img := get_viewport().get_texture().get_image()
		var out := "res://shot_%d.png" % int(px)
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--save:"):
				out = "res://" + a.split(":")[1]
		img.save_png(ProjectSettings.globalize_path(out))
		print("saved ", out, "  levels: ", noise.debug_state())
		get_tree().quit()
	if "--debug-audio" in OS.get_cmdline_user_args():
		player.position.x = 2200.0
		await get_tree().create_timer(30.0).timeout
		print("换流次数: ", noise.switches, "  层级: ", noise.debug_state())
		get_tree().quit()

func _build_world() -> void:
	scenery = Node2D.new()
	scenery.set_script(load("res://scripts/scenery.gd"))
	scenery.z_index = -5
	add_child(scenery)

	player = Node2D.new()
	player.set_script(load("res://scripts/player.gd"))
	player.position = Vector2(320, GROUND_Y)
	player.z_index = 1
	add_child(player)

	# 手电筒挂在人物身上，跟着人走、跟着朝向翻面
	flashlight = Node2D.new()
	flashlight.set_script(load("res://scripts/flashlight.gd"))
	player.add_child(flashlight)
	flashlight.facing = player.facing

	# 留言层：落在世界坐标上，叠在场景与人物之上、雨水之下
	texts_layer = Node2D.new()
	texts_layer.set_script(load("res://scripts/texts.gd"))
	texts_layer.z_index = 2
	add_child(texts_layer)
	texts_layer.font = font
	texts_layer.items = []

	cam = Camera2D.new()
	cam.position = Vector2(320, 360)
	cam.limit_left = int(WORLD_LEFT)
	cam.limit_right = int(WORLD_W)
	cam.limit_top = 0
	cam.limit_bottom = 720
	cam.position_smoothing_enabled = true
	cam.position_smoothing_speed = 6.0
	# 竖屏 720x1280：世界仍按 1280x720 的横向坐标绘制，相机放大 1280/720 让整幅 720 高的画面铺满竖屏
	cam.zoom = Vector2(1.7777778, 1.7777778)
	add_child(cam)
	cam.make_current()

	var rain_layer := CanvasLayer.new()
	rain_layer.layer = 5
	add_child(rain_layer)
	rain_field = Node2D.new()
	rain_field.set_script(load("res://scripts/rain_field.gd"))
	rain_layer.add_child(rain_field)

	# 闪电闪光
	var flash_layer := CanvasLayer.new()
	flash_layer.layer = 9
	add_child(flash_layer)
	flash_rect = ColorRect.new()
	flash_rect.color = Color(0.85, 0.90, 1.0, 0.0)
	flash_rect.size = Vector2(720, 1280)
	flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash_layer.add_child(flash_rect)

# ---------- 读 user_content.json ----------

func _load_texts() -> Array:
	var r: Dictionary = Store.load_texts(DATA_PATH, scene_file_path.get_file().get_basename())
	load_error = str(r["error"])
	return r["items"]
# ---------- 光照判定 ----------

## 留言所在的坐标点是否在手电筒光锥里：在就返回 0~1 的亮度，锥外/超出射程/关灯都是 0
func _illum(pos: Vector2, o: Vector2, beam_d: Vector2, half: float, beam_range: float) -> float:
	if not lamp_on:
		return 0.0
	var d: Vector2 = pos - o
	var dist := d.length()
	if dist > beam_range or dist < 0.001:
		return 0.0
	var ang := absf(beam_d.angle_to(d))
	if ang > half:
		return 0.0
	var fa := 1.0 - ang / half
	var fd := clampf(1.0 - dist / beam_range, 0.0, 1.0)
	return clampf(pow(fa, 0.72) * (0.45 + 0.55 * fd) * 1.9, 0.0, 1.0)

func _build_audio() -> void:
	noise = Node.new()
	noise.set_script(load("res://scripts/audio_engine.gd"))
	add_child(noise)
	if not noise.load_generator("res://data/thunder.json"):
		push_error("音频配置加载失败")
		return

	# 用原站预设作为天气档位，0→1 之间线性插值
	keys = [0.0, 0.22, 0.5, 0.78, 1.0]
	var dry: Array = noise.preset_vec("Still Dry")
	var drops: Array = noise.preset_vec("First Drops")
	var wet: Array = noise.preset_vec("Getting Wet")
	var calm: Array = noise.preset_vec("Calm Storm")
	# 最右端：在 Calm Storm 基础上把雷和雨都推满
	var storm: Array = calm.duplicate()
	for i in storm.size():
		storm[i] = clampf(float(calm[i]) * 1.35 + 0.05, 0.0, 1.0)
	storm[0] = 0.62
	storm[1] = 0.55
	storm[2] = 0.62
	storm[3] = 0.55
	states = [dry, drops, wet, calm, storm]

	noise.start()

func _build_hud() -> void:
	var hud_layer := CanvasLayer.new()
	hud_layer.layer = 10
	add_child(hud_layer)
	hud = Control.new()
	hud.set_script(load("res://scripts/hud.gd"))
	hud.size = Vector2(720, 1280)
	hud_layer.add_child(hud)
	_build_bar()

func _build_bar() -> void:
	var bar_layer := CanvasLayer.new()
	bar_layer.layer = 11
	add_child(bar_layer)
	bar = Control.new()
	bar.set_script(load("res://scripts/control_bar.gd"))
	bar.size = Vector2(720, 1280)
	bar_layer.add_child(bar)
	bar.lamp_toggled.connect(_on_bar_lamp)
	bar.auto_toggled.connect(_on_bar_auto)
	player.auto_stopped.connect(func() -> void: bar.set_auto(false))

func _on_bar_lamp(on: bool) -> void:
	lamp_on = on

func _on_bar_auto(on: bool) -> void:
	player.auto_walk = on
	if on:
		player.auto_dir = player.facing

func _weather_at(x: float) -> float:
	# 岩棚下（x<620）几乎没雨，往右逐步进入暴雨
	return smoothstep(600.0, 2400.0, x)

func _input(event: InputEvent) -> void:
	if LlmService.typing:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F:
			lamp_on = not lamp_on
			bar.set_lamp(lamp_on)
		elif event.keycode == KEY_ESCAPE:
			get_tree().change_scene_to_file("res://menu.tscn")

func _process(dt: float) -> void:
	if player == null or noise == null:
		return

	# user_content.json 被改过（存盘）就自动重新读，不用重启游戏
	reload_timer -= dt
	if reload_timer <= 0.0:
		reload_timer = RELOAD_CHECK
		var mt := Store.data_mtime()
		if mt != msg_mtime:
			msg_mtime = mt
			var fresh := _load_texts()
			if load_error == "":
				messages = fresh
				texts_layer.compute_layout(messages)
			# 解析失败（可能正写到一半）就保留上一次的内容，HUD 里会提示错误

	rain = _weather_at(player.position.x)
	wind = 0.22 + 0.68 * rain

	# 相机跟随
	cam.position.x = lerpf(cam.position.x, player.position.x, 1.0 - exp(-dt * 8.0))

	# 场景与雨
	scenery.rain = rain
	scenery.wind = wind
	rain_field.intensity = rain
	rain_field.wind = wind

	# 手电筒：固定朝前，位置/朝向跟着人物走
	flashlight.facing = player.facing
	flashlight.on = lamp_on
	player.lamp_on = lamp_on

	# 把光锥换算到屏幕坐标，交给雨水：光锥里的雨丝会被照亮
	var center := cam.get_screen_center_position()
	if texts_layer != null:
		texts_layer.set("cam_x", center.x)
	# 竖屏：相机放大 1280/720 倍，世界坐标映到 720x1280 画布坐标要乘缩放系数（屏幕中心仍是 (360, 640)）
	var zf := 1280.0 / 720.0
	rain_field.beam_origin = (flashlight.beam_origin() - center) * zf + Vector2(360.0, 640.0)
	rain_field.beam_dir = flashlight.beam_dir()
	rain_field.beam_half = flashlight.beam_half
	rain_field.beam_range = flashlight.beam_range * zf
	rain_field.beam_on = lamp_on

	# 留言：被光锥扫到才显形，离开就慢慢暗下去
	var visible_count := 0
	# 插值系数每帧只算一次；items 就是 messages 本身（同一批字典引用、同一顺序），
	# 去掉每帧新建数组 + 逐条 append（画面与行为完全一致）。
	var fade_k := 1.0 - exp(-dt * 7.0)
	# 光束几何每帧固定，提到循环外只算一次（原来每条留言都重复取 origin/dir/range/half）
	var beam_o: Vector2 = flashlight.beam_origin()
	var beam_d: Vector2 = flashlight.beam_dir()
	var beam_half: float = flashlight.beam_half
	var beam_range: float = flashlight.beam_range
	for m in messages:
		# 光照判定认「那个人站的坐标」这一个点：同坐标的多条字一起亮
		var base := Vector2(float(m["x"]), GROUND_Y - 64.0 - float(m["y"]))
		var target := _illum(base, beam_o, beam_d, beam_half, beam_range)
		m["a"] = lerpf(float(m["a"]), target, fade_k)
		if float(m["a"]) > 0.15:
			visible_count += 1
	texts_layer.items = messages
	texts_layer.queue_redraw()

	# 天气 → 10 个图层（预设插值）
	var levels := _levels_from_rain(rain)
	noise.set_levels(levels)

	# 闪电
	next_flash -= dt
	if next_flash <= 0.0:
		next_flash = randf_range(6.0, 16.0) * (1.15 - rain * 0.5)
		if rain > 0.35:
			flash = 1.0
	flash = maxf(0.0, flash - dt * 2.6)
	flash_rect.color.a = flash * 0.55

	# HUD
	state_name = _state_name(rain)
	hud.update_state(rain, wind, "%s · %s" % [state_name, "播放中" if noise.playing else "已暂停"], lamp_on, visible_count, messages.size(), load_error)

	# 空格暂停
	if Input.is_key_pressed(KEY_SPACE) and not LlmService.typing:
		if not space_locked:
			space_locked = true
			noise.toggle()
	else:
		space_locked = false

var space_locked := false

func _levels_from_rain(r: float) -> Array:
	var seg := 0
	for i in range(keys.size() - 1):
		if r >= keys[i]:
			seg = i
	var a: Array = states[seg]
	var b: Array = states[mini(seg + 1, states.size() - 1)]
	var span: float = keys[mini(seg + 1, keys.size() - 1)] - keys[seg]
	var t: float = 0.0 if span <= 0.0 else clampf((r - keys[seg]) / span, 0.0, 1.0)
	t = smoothstep(0.0, 1.0, t)
	var out: Array = []
	for i in a.size():
		out.append(lerpf(float(a[i]), float(b[i]), t))
	return out

func _state_name(r: float) -> String:
	if r < 0.06:
		return "岩棚下 · 干燥"
	if r < 0.25:
		return "零星落雨"
	if r < 0.55:
		return "雨势渐起"
	if r < 0.85:
		return "风雨交加"
	return "暴雨如注"