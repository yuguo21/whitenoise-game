extends Node2D
## 通用叙事场景（方案 B）：一个 myNoise 生成器 = 一个场景
## 场景根节点 metadata/cfg 指向 res://data/nw_<id>.json：
##   里面同时有 segs（预设顺序 + 中文名）、world（画面主题）、audio（标准 myNoise 配置）
## 走一段 = 一个预设，场景随段落变色/换景；手电筒 + user_content.json 照字与其他游戏同一套

const Store := preload("res://scripts/text_store.gd")

const START_X := 120.0
const SEG_W := 560.0
const WORLD_LEFT := -320.0
const GROUND_Y := 560.0
const DATA_PATH := "user_content.json"
const RELOAD_CHECK := 0.5

var cfg: Dictionary = {}
var title_txt := ""
var seg_n := 1
var world_w := 0.0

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
var cam_base_x := 0.0

var ambient: Node
var whisper: Node2D
var companion: Node2D

var preset_vecs: Array = []
var preset_en: Array = []
var preset_cn: Array = []

func _ready() -> void:
	randomize()
	font = SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei", "Noto Sans CJK SC", "SimHei", "Arial"])
	var path := str(get_meta("cfg", ""))
	var f := FileAccess.open(path, FileAccess.READ)
	if f != null:
		var parsed = JSON.parse_string(f.get_as_text())
		f.close()
		if typeof(parsed) == TYPE_DICTIONARY:
			cfg = parsed
	if cfg.is_empty():
		push_error("读不到场景配置：" + path)
		set_process(false)
		return
	title_txt = "%s · %s" % [str(cfg.get("title", "")), str(cfg.get("title_cn", ""))]
	seg_n = maxi(1, cfg.get("segs", []).size())
	world_w = START_X + SEG_W * float(seg_n)
	msg_mtime = Store.data_mtime()
	messages = _load_texts()
	_build_world()
	if load_error == "":
		texts_layer.compute_layout(messages)
	_build_audio()
	_build_hud()
	seg = _seg_at(player.position.x)
	world.seg = seg
	noise.set_levels(preset_vecs[seg])

	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot"):
			var px := 700.0
			if ":" in a:
				px = float(a.split(":")[1])
			await get_tree().create_timer(1.0).timeout
			player.position.x = clampf(px, player.min_x, player.max_x)
			for b in OS.get_cmdline_user_args():
				if b.begins_with("--face:"):
					player.facing = float(b.split(":")[1])
				if b.begins_with("--lamp:"):
					lamp_on = b.split(":")[1] != "0"
				if b.begins_with("--press:"):
					bar.debug_press(b.split(":")[1])
			var wait_sec := 2.2
			for b in OS.get_cmdline_user_args():
				if b.begins_with("--wait:"):
					wait_sec = float(b.split(":")[1])
			await get_tree().create_timer(wait_sec).timeout
			var img := get_viewport().get_texture().get_image()
			var out := "res://shot_%s_%d.png" % [str(cfg.get("id", "nw")), int(px)]
			for b in OS.get_cmdline_user_args():
				if b.begins_with("--save:"):
					out = "res://" + b.split(":")[1]
			img.save_png(ProjectSettings.globalize_path(out))
			print("saved ", out, "  seg=", seg, "  preset=", preset_en[seg], "  levels=", noise.levels)
			get_tree().quit()

func _build_world() -> void:
	world = Node2D.new()
	world.set_script(load("res://scripts/nw_world.gd"))
	world.z_index = -5
	add_child(world)
	world.setup(cfg.get("world", {}), seg_n, preset_en)

	player = Node2D.new()
	player.set_script(load("res://scripts/player.gd"))
	player.position = Vector2(START_X + 90.0, GROUND_Y)
	player.min_x = START_X - 40.0
	player.max_x = world_w - 60.0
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

	# 环境低语：影子同伴与宠物提醒共用（影子不依赖宠物模块，组件没下载也能显示）
	ambient = Node.new()
	ambient.set_script(load("res://scripts/ambient_say.gd"))
	add_child(ambient)
	ambient.said.connect(_on_ambient_said)

	whisper = Node2D.new()
	whisper.set_script(load("res://scripts/whisper.gd"))
	whisper.z_index = 4
	whisper.font = font
	add_child(whisper)

	companion = Node2D.new()
	companion.set_script(load("res://scripts/companion.gd"))
	add_child(companion)
	companion.setup(player, whisper, ambient, Callable(self, "_ambient_ctx"))

	cam = Camera2D.new()
	cam.position = Vector2(player.position.x, 360)
	cam.limit_left = int(WORLD_LEFT)
	cam.limit_right = int(world_w)
	cam.limit_top = 0
	cam.limit_bottom = 720
	cam_base_x = player.position.x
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
	if not noise.load_cfg(cfg.get("audio", {})):
		push_error("音频配置加载失败")
		return
	var all_names: Array = noise.preset_names()
	var segs: Array = cfg.get("segs", [])
	for i in seg_n:
		var sd: Dictionary = segs[i]
		var want: String = str(sd.get("en", ""))
		var vec: Array = noise.preset_vec(want)
		if vec.is_empty():
			want = str(all_names[clampi(i, 0, all_names.size() - 1)])
			vec = noise.preset_vec(want)
		preset_vecs.append(vec)
		preset_en.append(want)
		preset_cn.append(str(sd.get("cn", want)))
	noise.start()

func _build_hud() -> void:
	var hud_layer := CanvasLayer.new()
	hud_layer.layer = 10
	add_child(hud_layer)
	hud = Control.new()
	hud.set_script(load("res://scripts/nw_hud.gd"))
	hud.size = Vector2(720, 1280)
	hud_layer.add_child(hud)
	hud.title = title_txt
	hud.accent = Color(str(cfg.get("world", {}).get("accent", "#b8c8e8")))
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
	return clampi(int(floor((x - START_X) / SEG_W)), 0, seg_n - 1)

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

	var s := _seg_at(player.position.x)
	if s != seg:
		seg = s
		world.seg = seg
	noise.set_levels(preset_vecs[seg])

	# 无声路段：影子化成人形跟上来，说一句话
	var silent := _is_silent(seg)
	player.hide_shadow = silent
	if companion != null:
		companion.set_silent(silent, seg)

	cam_base_x = lerpf(cam_base_x, player.position.x, 1.0 - exp(-dt * 8.0))
	cam.position.x = cam_base_x + float(world.shake_x)
	cam.position.y = 360.0 + float(world.shake_y)
	world.cam_x = cam.get_screen_center_position().x
	if texts_layer != null:
		texts_layer.set("cam_x", world.cam_x)
	world.player_x = player.position.x

	flashlight.facing = player.facing
	flashlight.on = lamp_on
	player.lamp_on = lamp_on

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

	hud.update_state(seg, seg_n, preset_cn[seg], str(preset_en[seg]),
		noise.playing, lamp_on, visible_count, messages.size(), load_error)

	if Input.is_key_pressed(KEY_SPACE) and not LlmService.typing:
		if not space_locked:
			space_locked = true
			noise.toggle()
	else:
		space_locked = false
## 无声路段判定：该路段的十条音频电平全为 0（myNoise 的静音预设）
func _is_silent(i: int) -> bool:
	if i < 0 or i >= preset_vecs.size():
		return false
	var vec: Array = preset_vecs[i]
	var total := 0.0
	for v in vec:
		total += absf(float(v))
	return total < 0.01

## 低语的上下文：当前时间 + 场景名 + 路段名
func _ambient_ctx() -> Dictionary:
	var t := Time.get_datetime_dict_from_system()
	return {
		"time": "%02d:%02d" % [int(t["hour"]), int(t["minute"])],
		"scene": str(cfg.get("title_cn", cfg.get("title", ""))),
		"seg": str(preset_cn[clampi(seg, 0, preset_cn.size() - 1)]) if not preset_cn.is_empty() else "",
	}

## 低语结果：影子的话用耳语文字显示在身后；宠物提醒的话走宠物头顶气泡
func _on_ambient_said(text: String, kind: String) -> void:
	if kind == "shadow":
		if whisper == null or player == null:
			return
		var at: Vector2 = player.position + Vector2(0, -104)
		if companion != null and bool(companion.active):
			at = companion.position + Vector2(0, -100)
		whisper.show_at(at, text)
	else:
		var pet := get_tree().get_first_node_in_group("pet")
		if pet != null and pet.has_method("say"):
			pet.say(text)
