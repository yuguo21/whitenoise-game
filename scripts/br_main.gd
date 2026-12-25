extends Node2D

const Store := preload("res://scripts/text_store.gd")
## Berber Tent · 月下帐篷
## 撒哈拉沙漠的夜晚：星空 + 大月亮 + 天上慢慢走过的骆驼商队剪影
## 12 段路按「帐外 → 帐内 → 睡 → 茶 → 厨房」排列，每段对应 myNoise 的一个预设
## 走进哪一段就切到那一段的预设（10 个图层：Wind Gusts → Cooking），并点亮那一段的灯
## 手电筒 + user_content.json 照字 与其他游戏同一套

const START_X := 120.0
const SEG_W := 560.0
const SEG_N := 12
const WORLD_W := START_X + SEG_W * SEG_N
const WORLD_LEFT := -320.0
const GROUND_Y := 560.0
const DATA_PATH := "user_content.json"
const RELOAD_CHECK := 0.5

# 段落顺序：帐外（静夜沙丘 → 沙漠的风 → 风吹帐篷）→ 帐内（白色 → 粉色 → 棕色 → 熄炉）
# → 睡（午睡 → 深睡）→ 茶（下午茶）→ 厨房（柏柏尔厨房 → 慢食）
const ORDER_EN := ["Meditation Room", "Desert Wind", "Wind on a Tent", "White", "Pink", "Brown", "Zeroed", "Nap Time", "Deep Sleep", "Tea Time", "Berber Kitchen", "Slow Food"]
const PRESET_CN := ["冥想室", "沙漠的风", "风吹帐篷", "白色", "粉色", "棕色", "专注状态", "午睡时间", "深度睡眠", "下午茶时间", "柏柏尔厨房", "慢食时光"]

var player: Node2D
var cam: Camera2D
var world: Node2D
var hud: Control
var bar: Control
var noise: Node
var flashlight: Node2D
var texts_layer: Node2D
var font: SystemFont

var seg := 0
var lamp_on := true
var load_error := ""
var messages: Array = []
var msg_mtime := 0
var reload_timer := 0.0
var space_locked := false

var preset_vecs: Array = []
var _rig: Node
var preset_en: Array = []
var preset_cn: Array = []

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
	# 初始段落
	seg = _seg_at(player.position.x)
	world.seg = seg
	noise.set_levels(preset_vecs[seg])

	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot"):
			var px := 700.0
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
			# 调试：--wait:X 覆盖 3.5 秒的等待（看骆驼走过月亮、蒸汽等不同时刻）
			var wait_sec := 3.5
			for b in OS.get_cmdline_user_args():
				if b.begins_with("--wait:"):
					wait_sec = float(b.split(":")[1])
			await get_tree().create_timer(wait_sec).timeout
			var img := get_viewport().get_texture().get_image()
			var out := "res://shot_br_%d.png" % int(px)
			for b in OS.get_cmdline_user_args():
				if b.begins_with("--save:"):
					out = "res://" + b.split(":")[1]
			img.save_png(ProjectSettings.globalize_path(out))
			print("saved ", out, "  seg=", seg, "  preset=", preset_en[seg], "  levels=", noise.levels)
			get_tree().quit()

func _build_world() -> void:
	world = Node2D.new()
	world.set_script(load("res://scripts/br_world.gd"))
	world.z_index = -5
	add_child(world)

	player = Node2D.new()
	player.set_script(load("res://scripts/player.gd"))
	player.position = Vector2(START_X + 90.0, GROUND_Y)
	player.min_x = START_X - 40.0
	player.max_x = WORLD_W - 60.0
	player.z_index = 1
	add_child(player)

	flashlight = Node2D.new()
	flashlight.set_script(load("res://scripts/flashlight.gd"))
	player.add_child(flashlight)
	flashlight.facing = player.facing

	texts_layer = Node2D.new()
	texts_layer.set_script(load("res://scripts/texts.gd"))
	texts_layer.z_index = 2
	add_child(texts_layer)
	texts_layer.font = font
	texts_layer.items = []

	cam = Camera2D.new()
	cam.position = Vector2(player.position.x, 360)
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

func _load_texts() -> Array:
	var r: Dictionary = Store.load_texts(DATA_PATH, scene_file_path.get_file().get_basename())
	load_error = str(r["error"])
	return r["items"]

func _build_audio() -> void:
	noise = Node.new()
	noise.set_script(load("res://scripts/audio_engine.gd"))
	add_child(noise)
	if not noise.load_generator("res://data/berber.json"):
		push_error("音频配置加载失败")
		return
	# 12 个预设按场景叙事顺序取：ORDER_EN 里的名字 → 对应向量
	var all_names: Array = noise.preset_names()
	for i in SEG_N:
		var want: String = ORDER_EN[i]
		var vec: Array = noise.preset_vec(want)
		if vec.is_empty():
			# 名字对不上就退回页面顺序
			want = str(all_names[clampi(i, 0, all_names.size() - 1)])
			vec = noise.preset_vec(want)
		preset_vecs.append(vec)
		preset_en.append(want)
		preset_cn.append(PRESET_CN[i])
	noise.start()

func _build_hud() -> void:
	var hud_layer := CanvasLayer.new()
	hud_layer.layer = 10
	add_child(hud_layer)
	hud = Control.new()
	hud.set_script(load("res://scripts/br_hud.gd"))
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

func _seg_at(x: float) -> int:
	return clampi(int(floor((x - START_X) / SEG_W)), 0, SEG_N - 1)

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

func _process(dt: float) -> void:
	if player == null or noise == null:
		return

	# user_content.json 被改过就自动重新读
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

	# 走到新段落 → 切换预设，那一段的灯亮起
	var s := _seg_at(player.position.x)
	if s != seg:
		seg = s
		noise.set_levels(preset_vecs[seg])
	_ensure_ambient()
	if _rig != null:
		_rig.sync(seg, preset_vecs[seg], preset_cn[clampi(seg, 0, preset_cn.size() - 1)])
		world.seg = seg
	noise.set_levels(preset_vecs[seg])

	# 相机跟随
	cam.position.x = lerpf(cam.position.x, player.position.x, 1.0 - exp(-dt * 8.0))
	cam.position.y = 360.0
	# 月亮、骆驼商队跟着相机（在 br_world 里按 cam_x 算位置）
	world.cam_x = cam.get_screen_center_position().x
	if texts_layer != null:
		texts_layer.set("cam_x", world.cam_x)

	# 手电筒
	flashlight.facing = player.facing
	flashlight.on = lamp_on
	player.lamp_on = lamp_on

	# 留言：被光锥扫到才显形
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

	# HUD
	hud.update_state(seg, SEG_N, preset_cn[seg], str(preset_en[seg]) if seg < preset_en.size() else "",
		noise.playing, lamp_on, visible_count, messages.size(), load_error)

	# 空格暂停
	if Input.is_key_pressed(KEY_SPACE) and not LlmService.typing:
		if not space_locked:
			space_locked = true
			noise.toggle()
	else:
		space_locked = false
## 环境低语：影子同伴（懒加载，玩家与音频就绪后装配）
func _ensure_ambient() -> void:
	if _rig != null or player == null or preset_vecs.is_empty():
		return
	_rig = preload("res://scripts/ambient_rig.gd").new()
	add_child(_rig)
	_rig.build(self, player, font, "Berber Tent · 月下帐篷")
