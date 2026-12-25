extends Node2D

const Store := preload("res://scripts/text_store.gd")
## Black Hole · 夜路
## 一个人走在夜晚的公路边，天上有一只巨大的眼睛一直盯着他
## 音频逻辑与「Distant Thunder 雨天漫步」完全一样（myNoise 10 图层 A/B 双流 + 预设插值），由走的距离（深度）驱动
## 手电筒、user_content.json 照字 也和雨天漫步一样

const WORLD_W := 3600.0
const WORLD_LEFT := -320.0
const GROUND_Y := 560.0
const DATA_PATH := "user_content.json"
const RELOAD_CHECK := 0.5
const DEPTH_FROM := 260.0    # 从这里开始算“深入”
const DEPTH_TO := 3300.0     # 走到这里最深处

var player: Node2D
var cam: Camera2D
var world: Node2D
var hud: Control
var bar: Control
var noise: Node
var flashlight: Node2D
var texts_layer: Node2D
var font: SystemFont

var depth := 0.0
var state_name := "公路入口 · 安静"
var lamp_on := true
var load_error := ""
var messages: Array = []
var msg_mtime := 0
var reload_timer := 0.0
var space_locked := false

# 深度档位：0 / 0.32 / 0.62 / 1.0 对应的 10 层取值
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

	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot"):
			var px := 500.0
			if ":" in a:
				px = float(a.split(":")[1])
			await get_tree().create_timer(1.0).timeout
			player.position.x = px
			for b in OS.get_cmdline_user_args():
				if b.begins_with("--face:"):
					player.facing = float(b.split(":")[1])
				if b.begins_with("--lamp:"):
					lamp_on = b.split(":")[1] != "0"
				if b.begins_with("--press:"):
					bar.debug_press(b.split(":")[1])
			await get_tree().create_timer(3.5).timeout
			var img := get_viewport().get_texture().get_image()
			var out := "res://shot_bh_%d.png" % int(px)
			for b in OS.get_cmdline_user_args():
				if b.begins_with("--save:"):
					out = "res://" + b.split(":")[1]
			img.save_png(ProjectSettings.globalize_path(out))
			print("saved ", out, "  levels: ", noise.debug_state())
			get_tree().quit()
	if "--debug-audio" in OS.get_cmdline_user_args():
		player.position.x = 3300.0
		await get_tree().create_timer(30.0).timeout
		print("换流次数: ", noise.switches, "  深度: ", depth, "  档位: ", noise.levels, "  音量: ", noise.debug_state())
		get_tree().quit()

func _build_world() -> void:
	world = Node2D.new()
	world.set_script(load("res://scripts/bh_world.gd"))
	world.z_index = -5
	add_child(world)

	player = Node2D.new()
	player.set_script(load("res://scripts/player.gd"))
	player.position = Vector2(220, GROUND_Y)
	player.min_x = 60.0
	player.max_x = WORLD_W - 60.0
	player.z_index = 1
	add_child(player)

	# 手电筒挂在人物身上，跟着人走、跟着朝向翻面
	flashlight = Node2D.new()
	flashlight.set_script(load("res://scripts/flashlight.gd"))
	player.add_child(flashlight)
	flashlight.facing = player.facing

	# 留言层：落在世界坐标上，叠在场景与人物之上
	texts_layer = Node2D.new()
	texts_layer.set_script(load("res://scripts/texts.gd"))
	texts_layer.z_index = 2
	add_child(texts_layer)
	texts_layer.font = font
	texts_layer.items = []

	cam = Camera2D.new()
	cam.position = Vector2(220, 360)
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

# ---------- 读 user_content.json ----------

func _load_texts() -> Array:
	var r: Dictionary = Store.load_texts(DATA_PATH, scene_file_path.get_file().get_basename())
	load_error = str(r["error"])
	return r["items"]

# ---------- 光照判定（和雨天漫步同一套） ----------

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
	if not noise.load_generator("res://data/blackhole.json"):
		push_error("音频配置加载失败")
		return

	# 用 Black Hole 原站预设当挡位，0→1 之间插值：越往深处走，声音越沉
	keys = [0.0, 0.32, 0.62, 1.0]
	var calm: Array = noise.preset_vec("Serenity")
	var voices: Array = noise.preset_vec("Inner Voices")
	var cosmic: Array = noise.preset_vec("Cosmic Work In Progress")
	# 最深处：自定义，把 10 层都推起来（引擎、爆炸、低语、Haunting…）
	var deep: Array = [0.62, 0.58, 0.46, 0.44, 0.36, 0.42, 0.50, 0.40, 0.48, 0.34]
	states = [calm, voices, cosmic, deep]

	noise.start()

func _build_hud() -> void:
	var hud_layer := CanvasLayer.new()
	hud_layer.layer = 10
	add_child(hud_layer)
	hud = Control.new()
	hud.set_script(load("res://scripts/bh_hud.gd"))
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

	# 走的距离 → 深度 0~1
	depth = smoothstep(DEPTH_FROM, DEPTH_TO, player.position.x)

	# 相机跟随
	cam.position.x = lerpf(cam.position.x, player.position.x, 1.0 - exp(-dt * 8.0))
	cam.position.y = 360.0

	# 夜路世界：深度、相机位置（眼睛一直在画面天上）、人物位置（眼珠盯着他）
	world.depth = depth
	world.cam_x = cam.get_screen_center_position().x
	if texts_layer != null:
		texts_layer.set("cam_x", world.cam_x)
	world.player_pos = player.position

	# 手电筒：固定朝前，位置/朝向跟着人物走
	flashlight.facing = player.facing
	flashlight.on = lamp_on
	player.lamp_on = lamp_on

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
		var base := Vector2(float(m["x"]), GROUND_Y - 64.0 - float(m["y"]))
		var target := _illum(base, beam_o, beam_d, beam_half, beam_range)
		m["a"] = lerpf(float(m["a"]), target, fade_k)
		if float(m["a"]) > 0.15:
			visible_count += 1
	texts_layer.items = messages
	texts_layer.queue_redraw()

	# 深度 → 10 个图层（预设插值）
	noise.set_levels(_levels_from_depth(depth))

	# HUD
	state_name = _state_name(depth)
	hud.update_state(depth, "%s · %s" % [state_name, "播放中" if noise.playing else "已暂停"], lamp_on, visible_count, messages.size(), load_error)

	# 空格暂停
	if Input.is_key_pressed(KEY_SPACE) and not LlmService.typing:
		if not space_locked:
			space_locked = true
			noise.toggle()
	else:
		space_locked = false

func _levels_from_depth(d: float) -> Array:
	var seg := 0
	for i in range(keys.size() - 1):
		if d >= keys[i]:
			seg = i
	var a: Array = states[seg]
	var b: Array = states[mini(seg + 1, states.size() - 1)]
	var span: float = keys[mini(seg + 1, keys.size() - 1)] - keys[seg]
	var t: float = 0.0 if span <= 0.0 else clampf((d - keys[seg]) / span, 0.0, 1.0)
	t = smoothstep(0.0, 1.0, t)
	var out: Array = []
	for i in a.size():
		out.append(lerpf(float(a[i]), float(b[i]), t))
	return out

func _state_name(d: float) -> String:
	if d < 0.08:
		return "公路入口 · 安静"
	if d < 0.35:
		return "夜路 · 被注视"
	if d < 0.62:
		return "声音开始下沉"
	if d < 0.85:
		return "黑洞在靠近"
	return "夜路尽头 · 深处"