extends Control
## Symbio · 开始菜单：夜色、月光与缓慢流动的萤火，选一个声音世界走进去
## 手机端：轻点两下进入，按住列表上下滑动；桌面端仍兼容键盘与鼠标操作
## 轻量版 APK：未内置音频的场景在进入前先自动下载该场景的音频包（显示进度遮罩，可取消/重试）

const AudioStore := preload("res://scripts/audio_store.gd")

const ITEMS := [
	{
		"title": "Distant Thunder · 雨天漫步",
		"desc": "从岩棚下走进瓢泼大雨，声音跟着雨势变；手电筒照出别人留在坐标上的字",
		"scene": "res://main.tscn",
	},
	{
		"title": "Black Hole · 夜路",
		"desc": "夜晚的公路上，天上有一只巨大的眼睛盯着你；越往前走，声音越深",
		"scene": "res://blackhole.tscn",
	},
	{
		"title": "Isochronic Tones · 星空",
		"desc": "夜空里有十颗彩色的星，路分十三段，走进哪一段就换成哪一段的脑波预设，星星也跟着重新排列",
		"scene": "res://isochronic.tscn",
	},
	{
		"title": "Buddhist Ceremony · 天上那张嘴",
		"desc": "暮色天空里有一张巨大的嘴一直说着话；路分十二段，走进哪一段就换成哪一段的祭典之声",
		"scene": "res://ceremony.tscn",
	},
	{
		"title": "Fireworks · 夜晚的烟花",
		"desc": "深夜的天空里烟花不停升空炸开；路分十段，走进哪一段就换成哪一段的烟花声，烟花颜色也跟着换",
		"scene": "res://fireworks.tscn",
	},
	{
		"title": "Dark Dungeon · 蓝鲸",
		"desc": "幽暗的地牢上空，一只半透明的蓝鲸在游荡、不时张开嘴；路分十二段，走进哪一段就换成哪一段的地牢声",
		"scene": "res://dungeon.tscn",
	},
	{
		"title": "Berber Tent · 月下帐篷",
		"desc": "撒哈拉夜晚的柏柏尔帐篷：大月亮、骆驼商队剪影挂在星空上；路分十二段，从帐外走进睡铺、炉茶与厨房",
		"scene": "res://berber.tscn",
	},
	{
		"title": "Autumn Walk · 秋日漫步",
		"desc": "深秋霜后的枯林小径：残叶、乌鸦、会唱歌的树，走到尽头雷雨散开；路分十二段，一段一景一声音",
		"scene": "res://autumn.tscn",
	},
	{
		"title": "Flying Fortress · 飞行堡垒",
		"desc": "B-17 机舱里的铝制通道，舷窗外云海、编队、探照灯与高炮火；路分十四段，从熄灯怠速一路走到震耳欲聋",
		"scene": "res://flying.tscn",
	},
	{
		"title": "Dark Seas · 暗夜之海",
		"desc": "深夜的海边：月亮、层叠海浪、停泊的帆船、幽灵船与风暴；路分九段，从无风夜海一路走到风暴与死寂",
		"scene": "res://darkseas.tscn",
	},
	{
		"title": "Cinematic East · 东方电影",
		"desc": "山门、雪原、桃林、战鼓城关、鸟居、灯笼宫墙、巨佛、东方帝国与天灯；路分十四段，一段一景一声",
		"scene": "res://cinematic.tscn",
	},
]

## 竖屏基准 720x1280，实际 W/H 在 _ready 里按当前视口读取（长屏手机自动加高）
var W := 720.0
var H := 1280.0
const ITEM_X := 40.0
const ITEM_W := 620.0
const ITEM_H := 92.0
const ITEM_GAP := 104.0
const LIST_TOP := 360.0
var LIST_H := 760.0
const DRAG_THRESH := 8.0
const TAP_MS := 500
const FAV_CHIP := Rect2(44.0, 42.0, 190.0, 42.0)

var sel := 0
var scroll := 0.0
var max_scroll := 0.0
var font: SystemFont
var title_font: SystemFont
var _bg_tex: GradientTexture2D
var _glow_tex: GradientTexture2D
var _stars: Array = []
var _fireflies: Array = []
var _hint_style: StyleBoxFlat
var _track_style: StyleBoxFlat
var _thumb_style: StyleBoxFlat
var _fav_chip_style: StyleBoxFlat
var _fav_chip_act_style: StyleBoxFlat
var anim_t := 0.0
var list_view: Control
var _hover := -1
var all_items: Array = []
var items: Array = []
var favorites_only := false

var _pressed := false
var _drag := false
var _kind := ""
var _touch_index := -1
var _press_pos := Vector2.ZERO
var _last_pos := Vector2.ZERO
var _press_scroll := 0.0
var _last_move_msec := 0
var _vscroll := 0.0
var _last_click_msec := -1000000
var _last_click_pos := Vector2.ZERO
var _entered := false

var overlay: Control
var dl: Node
var _dl_token := 0
var _dl_selected := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	font = SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei", "Noto Sans CJK SC", "SimHei", "Arial"])
	title_font = SystemFont.new()
	title_font.font_names = PackedStringArray(["Microsoft YaHei", "Noto Sans CJK SC", "SimHei", "Arial"])
	title_font.font_weight = 600
	var vs := get_viewport_rect().size
	W = vs.x
	H = vs.y
	LIST_H = maxf(360.0, H - LIST_TOP - 160.0)
	_build_ambient()

	# 列表区：独立子 Control，负责裁剪，自带裁剪绘制脚本
	list_view = Control.new()
	list_view.set_script(load("res://scripts/menu_list.gd"))
	list_view.position = Vector2(0, LIST_TOP)
	list_view.size = Vector2(W, LIST_H)
	list_view.clip_contents = true
	list_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	list_view.modulate.a = 0.0
	add_child(list_view)
	list_view.font = font
	# 手工做的 11 个 + data/nw_index.json 里其余全部生成器（每个生成器一个场景）
	all_items = ITEMS.duplicate()
	if FileAccess.file_exists("res://data/nw_index.json"):
		var fj = JSON.parse_string(FileAccess.get_file_as_string("res://data/nw_index.json"))
		if typeof(fj) == TYPE_ARRAY:
			all_items.append_array(fj)

	# 收藏夹筛选状态：从场景返回菜单时仍然保留
	favorites_only = FavoritesService.filter_on
	for a in OS.get_cmdline_user_args():
		if a == "--fav-only":
			favorites_only = true
		elif a == "--fav-clear":
			for it in all_items:
				FavoritesService.set_fav(str(it.get("scene", "")), false)
		elif a.begins_with("--fav-idx:"):
			var fi := int(a.split(":")[1])
			if fi >= 0 and fi < all_items.size():
				FavoritesService.set_fav(str(all_items[fi].get("scene", "")), true)
	FavoritesService.filter_on = favorites_only
	_rebuild_items("", true)

	# 下载遮罩（盖在列表之上）
	overlay = Control.new()
	overlay.set_script(load("res://scripts/download_overlay.gd"))
	overlay.position = Vector2.ZERO
	overlay.size = Vector2(W, H)
	overlay.visible = false
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(overlay)
	overlay.font = font

	# 外部音频下载器
	dl = Node.new()
	dl.set_script(load("res://scripts/audio_downloader.gd"))
	add_child(dl)
	dl.progress.connect(_on_dl_progress)
	dl.finished.connect(_on_dl_finished)

	# 调试截图：-- --save:menu.png（可选 --sel:1、--scroll:40、--fav-only、--fav-idx:0）
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--sel:") and not items.is_empty():
			sel = clampi(int(a.split(":")[1]), 0, items.size() - 1)
			scroll = clampf(float(sel) * ITEM_GAP, 0.0, max_scroll)
		if a.begins_with("--scroll:"):
			scroll = clampf(float(a.split(":")[1]), 0.0, max_scroll)
	_sync()
	_debug_auto()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--save:"):
			var shot_wait := 0.6
			for b in OS.get_cmdline_user_args():
				if b.begins_with("--wait:"):
					shot_wait = float(b.split(":")[1])
			await get_tree().create_timer(shot_wait).timeout
			var img := get_viewport().get_texture().get_image()
			img.save_png(ProjectSettings.globalize_path("res://" + a.split(":")[1]))
			get_tree().quit()

func _build_ambient() -> void:
	# 柔和的竖向夜色渐变（上蓝下暖），比纯黑底更有呼吸感
	var grad := Gradient.new()
	grad.colors = PackedColorArray([
		Color(0.052, 0.086, 0.149),
		Color(0.040, 0.063, 0.110),
		Color(0.043, 0.047, 0.078),
	])
	grad.offsets = PackedFloat32Array([0.0, 0.56, 1.0])
	_bg_tex = GradientTexture2D.new()
	_bg_tex.gradient = grad
	_bg_tex.width = 8
	_bg_tex.height = 256
	_bg_tex.fill_from = Vector2(0.0, 0.0)
	_bg_tex.fill_to = Vector2(0.0, 1.0)

	# 柔和的径向光晕，避免一圈圈透明圆叠加产生色带
	var gg := Gradient.new()
	gg.offsets = PackedFloat32Array([0.0, 0.22, 0.55, 0.82, 1.0])
	gg.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 1.0),
		Color(1.0, 1.0, 1.0, 0.46),
		Color(1.0, 1.0, 1.0, 0.15),
		Color(1.0, 1.0, 1.0, 0.035),
		Color(1.0, 1.0, 1.0, 0.0),
	])
	_glow_tex = GradientTexture2D.new()
	_glow_tex.gradient = gg
	_glow_tex.width = 256
	_glow_tex.height = 256
	_glow_tex.fill = GradientTexture2D.FILL_RADIAL
	_glow_tex.fill_from = Vector2(0.5, 0.5)
	_glow_tex.fill_to = Vector2(1.0, 0.5)

	# 固定种子：每次打开都是同一片夜空，不会闪烁跳位
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261222
	for i in 46:
		_stars.append({
			"pos": Vector2(rng.randf_range(24.0, W - 24.0), rng.randf_range(20.0, H * 0.86)),
			"r": rng.randf_range(0.7, 1.9),
			"base": rng.randf_range(0.10, 0.30),
			"amp": rng.randf_range(0.08, 0.24),
			"speed": rng.randf_range(0.35, 1.1),
			"phase": rng.randf_range(0.0, TAU),
			"warm": rng.randf() < 0.3,
		})
	for i in 13:
		var left := i % 2 == 0
		_fireflies.append({
			"pos": Vector2(
				rng.randf_range(26.0, 170.0) if left else rng.randf_range(W - 170.0, W - 26.0),
				rng.randf_range(220.0, H * 0.94)
			),
			"rx": rng.randf_range(10.0, 26.0),
			"ry": rng.randf_range(8.0, 20.0),
			"speed": rng.randf_range(0.22, 0.48),
			"phase": rng.randf_range(0.0, TAU),
			"size": rng.randf_range(2.2, 3.8),
		})

	_hint_style = StyleBoxFlat.new()
	_hint_style.bg_color = Color(0.08, 0.11, 0.17, 0.0)
	_hint_style.border_color = Color(0.96, 0.86, 0.70, 0.0)
	_hint_style.set_border_width_all(1)
	_hint_style.set_corner_radius_all(17)
	_hint_style.anti_aliasing = true
	_track_style = StyleBoxFlat.new()
	_track_style.bg_color = Color(0.55, 0.66, 0.82, 0.0)
	_track_style.set_corner_radius_all(3)
	_thumb_style = StyleBoxFlat.new()
	_thumb_style.bg_color = Color(0.95, 0.81, 0.58, 0.0)
	_thumb_style.set_corner_radius_all(3)
	_fav_chip_style = StyleBoxFlat.new()
	_fav_chip_style.bg_color = Color(0.075, 0.10, 0.15, 0.72)
	_fav_chip_style.border_color = Color(0.70, 0.80, 0.93, 0.20)
	_fav_chip_style.set_border_width_all(1)
	_fav_chip_style.set_corner_radius_all(20)
	_fav_chip_style.anti_aliasing = true
	_fav_chip_act_style = StyleBoxFlat.new()
	_fav_chip_act_style.bg_color = Color(0.20, 0.16, 0.105, 0.88)
	_fav_chip_act_style.border_color = Color(0.97, 0.82, 0.58, 0.68)
	_fav_chip_act_style.set_border_width_all(1)
	_fav_chip_act_style.set_corner_radius_all(20)
	_fav_chip_act_style.anti_aliasing = true

func _process(dt: float) -> void:
	anim_t += dt
	var rv := clampf(anim_t / 0.9, 0.0, 1.0)
	rv = rv * rv * (3.0 - 2.0 * rv)
	if list_view != null:
		list_view.modulate.a = rv
	queue_redraw()
	# 松手后的惯性滑动
	if not _pressed and absf(_vscroll) > 4.0:
		var before := scroll
		scroll = clampf(scroll + _vscroll * dt, 0.0, max_scroll)
		_vscroll *= exp(-dt * 5.5)
		if scroll <= 0.0 or scroll >= max_scroll:
			_vscroll = 0.0
		if not is_equal_approx(before, scroll):
			_sync()

func _rebuild_items(keep_scene := "", reset_scroll := false) -> void:
	var target := keep_scene
	if target == "" and not items.is_empty() and sel >= 0 and sel < items.size():
		target = str(items[sel].get("scene", ""))
	if favorites_only:
		var out: Array = []
		for it in all_items:
			if FavoritesService.is_fav(str(it.get("scene", ""))):
				out.append(it)
		items = out
	else:
		items = all_items.duplicate()
	list_view.items = items
	var content_h := 0.0 if items.is_empty() else float(items.size() - 1) * ITEM_GAP + ITEM_H
	max_scroll = maxf(0.0, content_h - LIST_H)
	_vscroll = 0.0
	if items.is_empty():
		sel = 0
		scroll = 0.0
		_sync()
		return
	var found := -1
	if target != "":
		for i in items.size():
			if str(items[i].get("scene", "")) == target:
				found = i
				break
	if found >= 0:
		sel = found
	elif reset_scroll:
		sel = 0
	else:
		sel = clampi(sel, 0, items.size() - 1)
	if reset_scroll:
		scroll = 0.0
	scroll = clampf(scroll, 0.0, max_scroll)
	_ensure_visible()
	_sync()

func _set_fav_only(on: bool) -> void:
	if favorites_only == on:
		return
	var cur := ""
	if not items.is_empty() and sel >= 0 and sel < items.size():
		cur = str(items[sel].get("scene", ""))
	favorites_only = on
	FavoritesService.filter_on = on
	_rebuild_items(cur, true)
	queue_redraw()

func toggle_favorite_index(i: int) -> void:
	if i < 0 or i >= items.size():
		return
	var sc := str(items[i].get("scene", ""))
	if sc == "":
		return
	FavoritesService.toggle(sc)
	_rebuild_items("", false)

func _item_rect(i: int) -> Rect2:
	return Rect2(ITEM_X, LIST_TOP + float(i) * ITEM_GAP - scroll, ITEM_W, ITEM_H)

func _star_rect(i: int) -> Rect2:
	var r := _item_rect(i)
	return Rect2(r.position.x + r.size.x - 80.0, r.position.y + 7.0, 48.0, 44.0)

func _star_at(p: Vector2) -> int:
	if p.y < LIST_TOP or p.y > LIST_TOP + LIST_H:
		return -1
	if p.x < ITEM_X or p.x > ITEM_X + ITEM_W:
		return -1
	var i := _item_at(p)
	if i < 0:
		return -1
	if _star_rect(i).has_point(p):
		return i
	return -1

func _item_at(p: Vector2) -> int:
	if p.y < LIST_TOP or p.y > LIST_TOP + LIST_H:
		return -1
	if p.x < ITEM_X or p.x > ITEM_X + ITEM_W:
		return -1
	var rel := p.y - LIST_TOP + scroll
	if rel < 0.0:
		return -1
	var i := int(floor(rel / ITEM_GAP))
	if i < 0 or i >= items.size():
		return -1
	if rel - float(i) * ITEM_GAP > ITEM_H:
		return -1
	return i

func _ensure_visible() -> void:
	var top := float(sel) * ITEM_GAP
	var bottom := top + ITEM_H
	if top < scroll:
		scroll = top
	elif bottom > scroll + LIST_H:
		scroll = bottom - LIST_H
	scroll = clampf(scroll, 0.0, max_scroll)

func _sync() -> void:
	list_view.sel = sel
	list_view.hover = _hover
	list_view.scroll = scroll
	list_view.queue_redraw()
	queue_redraw()

func _go() -> void:
	if _entered or _dl_selected or items.is_empty() or sel < 0 or sel >= items.size():
		return
	var s := str(items[sel]["scene"])
	if ResourceLoader.exists(s):
		var dir := AudioStore.dir_for_scene(s)
		if "--debug-dl" in OS.get_cmdline_user_args():
			print("[dl] go scene=%s dir=%s ready=%s bundled=%s" % [s, dir, str(AudioStore.is_ready(dir)), str(AudioStore.is_bundled(dir))])
		if dir != "" and not AudioStore.is_ready(dir):
			_start_download(dir)
		else:
			_enter_scene(s)
	else:
		_entered = false

func _enter_scene(s: String) -> void:
	if _entered:
		return
	_entered = true
	_dl_selected = false
	overlay.hide_overlay()
	get_tree().change_scene_to_file(s)

func _start_download(dir: String) -> void:
	_dl_token += 1
	_dl_selected = true
	overlay.show_download(str(items[sel]["title"]), dir)
	dl.start(dir)

func _cancel_download() -> void:
	_dl_token += 1
	_dl_selected = false
	dl.cancel()
	overlay.hide_overlay()

func _retry_download() -> void:
	if not _dl_selected:
		return
	_dl_token += 1
	var dir: String = str(overlay.dir_name)
	overlay.show_download(str(items[sel]["title"]), dir)
	dl.start(dir)

func _on_dl_progress(done_b: int, total_b: int, done_f: int, total_f: int) -> void:
	if not _dl_selected:
		return
	overlay.set_progress(done_b, total_b, done_f, total_f)

func _on_dl_finished(ok: bool, msg: String) -> void:
	if not _dl_selected:
		return
	if "--debug-dl" in OS.get_cmdline_user_args():
		print("[dl] finished dir=%s ok=%s msg=%s files=%d/%d bytes=%d/%d" % [str(overlay.dir_name), str(ok), msg, overlay.files_done, overlay.files_total, overlay.done_bytes, overlay.total_bytes])
	if ok:
		overlay.set_done()
		var token := _dl_token
		await get_tree().create_timer(0.35).timeout
		if token != _dl_token or not _dl_selected:
			return
		var s := str(items[sel]["scene"])
		if "--debug-dl" in OS.get_cmdline_user_args():
			print("[dl] enter scene ", s)
		if ResourceLoader.exists(s):
			_enter_scene(s)
	else:
		overlay.set_error(msg)

func _overlay_input(event: InputEvent) -> bool:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			_cancel_download()
			return true
		if (event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER or event.keycode == KEY_SPACE) and overlay.state == "error":
			_retry_download()
			return true
		return false
	var pos := Vector2.ZERO
	var pressed := false
	if event is InputEventScreenTouch and event.pressed:
		pos = event.position
		pressed = true
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if _mouse_from_touch():
			return false
		pos = event.position
		pressed = true
	if not pressed:
		return false
	var hit: String = str(overlay.hit(pos))
	if hit == "cancel":
		_cancel_download()
		return true
	if hit == "retry":
		_retry_download()
		return true
	return false

func _debug_auto():
	# 调试：--go:<序号> 自动打开第 N 项；--batch:<毫秒> 每隔一段时间截图/退出不在此处理
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--go:"):
			if items.is_empty():
				return
			sel = clampi(int(a.split(":")[1]), 0, items.size() - 1)
			scroll = clampf(float(sel) * ITEM_GAP, 0.0, max_scroll)
			_sync()
			await get_tree().create_timer(0.4).timeout
			_go()

func _begin(kind: String, pos: Vector2, idx: int) -> void:
	_pressed = true
	_drag = false
	_kind = kind
	_touch_index = idx
	_press_pos = pos
	_last_pos = pos
	_press_scroll = scroll
	_vscroll = 0.0
	_last_move_msec = Time.get_ticks_msec()
	# 顶部「收藏夹」筛选按钮与卡片右侧星标：按下时记录专属手势，松手时切换，不会进入场景
	if FAV_CHIP.has_point(pos):
		_kind = "favchip"
		return
	var si := _star_at(pos)
	if si >= 0:
		_kind = "favstar"
		return
	var hit := _item_at(pos)
	if hit >= 0:
		sel = hit
		_hover = hit
	_sync()

func _move(pos: Vector2) -> void:
	var now := Time.get_ticks_msec()
	var dt := maxf(float(now - _last_move_msec) / 1000.0, 0.001)
	_last_move_msec = now
	if not _drag and pos.distance_to(_press_pos) > DRAG_THRESH:
		_drag = true
		_hover = -1
	if _drag:
		var ns := clampf(_press_scroll - (pos.y - _press_pos.y), 0.0, max_scroll)
		var applied := ns - scroll
		scroll = ns
		_vscroll = lerpf(_vscroll, applied / dt, 0.5)
		_last_pos = pos
		_sync()

func _end(pos: Vector2) -> void:
	_pressed = false
	_touch_index = -1
	if _drag:
		_drag = false
		_kind = ""
		return
	if _kind == "favchip":
		_kind = ""
		_last_click_msec = -1000000
		if FAV_CHIP.has_point(pos):
			_set_fav_only(not favorites_only)
		return
	if _kind == "favstar":
		_kind = ""
		_last_click_msec = -1000000
		var si := _star_at(pos)
		if si >= 0:
			toggle_favorite_index(si)
		return
	_kind = ""
	var hit := _item_at(pos)
	if hit >= 0:
		sel = hit
		var now := Time.get_ticks_msec()
		if now - _last_click_msec < TAP_MS and pos.distance_to(_last_click_pos) < 48.0:
			_last_click_msec = -1000000
			_vscroll = 0.0
			_sync()
			_go()
			return
		_last_click_msec = now
		_last_click_pos = pos
	_sync()

func _wheel(dy: float) -> void:
	_vscroll = 0.0
	scroll = clampf(scroll + dy, 0.0, max_scroll)
	_sync()

func _mouse_from_touch() -> bool:
	# 触摸屏上系统会模拟一份鼠标事件（而且它比触摸事件先到），整个忽略鼠标、只认触摸；
	# 桌面（没有触摸屏）才走鼠标分支
	return DisplayServer.is_touchscreen_available()

func _input(event: InputEvent) -> void:
	# 下载遮罩显示时，输入都交给遮罩处理，菜单本身不响应
	if overlay != null and overlay.visible:
		_overlay_input(event)
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_TAB, KEY_C:
				_set_fav_only(not favorites_only)
			KEY_F:
				if not items.is_empty():
					toggle_favorite_index(sel)
			KEY_UP, KEY_W:
				if not items.is_empty():
					sel = (sel + items.size() - 1) % items.size()
					_vscroll = 0.0
					_ensure_visible()
					_sync()
			KEY_DOWN, KEY_S:
				if not items.is_empty():
					sel = (sel + 1) % items.size()
					_vscroll = 0.0
					_ensure_visible()
					_sync()
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				_go()
			KEY_ESCAPE:
				get_tree().quit()
	elif event is InputEventScreenTouch:
		if event.pressed:
			if not _pressed:
				_begin("touch", event.position, event.index)
		else:
			if _pressed and _kind in ["touch", "favchip", "favstar"] and event.index == _touch_index:
				_end(event.position)
	elif event is InputEventScreenDrag:
		if _pressed and _kind == "touch" and event.index == _touch_index:
			_move(event.position)
	elif event is InputEventMouseButton:
		if _mouse_from_touch():
			return
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			_wheel(-50.0)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			_wheel(50.0)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_vscroll = 0.0
				if event.double_click:
					if FAV_CHIP.has_point(event.position) or _star_at(event.position) >= 0:
						if not _pressed:
							_begin("mouse", event.position, -1)
						return
					var hit := _item_at(event.position)
					if hit >= 0:
						sel = hit
						_sync()
						_go()
						return
				if not _pressed:
					_begin("mouse", event.position, -1)
			else:
				if _pressed and _kind in ["mouse", "favchip", "favstar"]:
					_end(event.position)
	elif event is InputEventMouseMotion:
		if _mouse_from_touch():
			return
		if _pressed and _kind in ["mouse", "favchip", "favstar"]:
			if (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
				_move(event.position)
		else:
			var hit := _item_at(event.position)
			if hit != _hover:
				_hover = hit
				if hit >= 0:
					sel = hit
				_sync()

func _draw_glow(center: Vector2, radius: float, color: Color) -> void:
	if _glow_tex != null:
		draw_texture_rect(_glow_tex, Rect2(center.x - radius, center.y - radius, radius * 2.0, radius * 2.0), false, color)

func _draw_sky(rv: float, t: float) -> void:
	# 月亮与柔和光晕
	var moon := Vector2(592.0, 126.0)
	_draw_glow(moon, 190.0, Color(0.96, 0.89, 0.76, 0.20 * rv))
	_draw_glow(moon, 86.0, Color(0.97, 0.90, 0.76, 0.25 * rv))
	draw_circle(moon, 30.0, Color(0.94, 0.90, 0.80, 0.88 * rv))
	draw_circle(moon + Vector2(-9.0, -8.0), 11.0, Color(1.0, 0.97, 0.90, 0.20 * rv))

	# 缓慢明灭的星点
	for st in _stars:
		var tw := sin(t * float(st["speed"]) + float(st["phase"]))
		var a := clampf(float(st["base"]) + tw * float(st["amp"]), 0.03, 0.62) * rv
		var col := Color(0.96, 0.88, 0.72, a) if bool(st["warm"]) else Color(0.80, 0.88, 0.99, a)
		draw_circle(st["pos"], float(st["r"]), col)

	# 标题背后缓慢呼吸的暖光
	var breath := 0.82 + 0.18 * sin(t * 0.75)
	_draw_glow(Vector2(W * 0.5, 252.0), 420.0, Color(0.95, 0.78, 0.54, 0.22 * rv * breath))

func _draw_hills(rv: float) -> void:
	var far := PackedVector2Array()
	far.append(Vector2(0.0, H))
	for x in range(0, int(W) + 1, 24):
		var y := (H - 150.0) + sin(float(x) * 0.013 + 0.4) * 16.0 + sin(float(x) * 0.034) * 5.0
		far.append(Vector2(float(x), y))
	far.append(Vector2(W, H))
	draw_colored_polygon(far, Color(0.062, 0.090, 0.132, 0.55 * rv))

	var near := PackedVector2Array()
	near.append(Vector2(0.0, H))
	for x in range(0, int(W) + 1, 24):
		var y := (H - 84.0) + sin(float(x) * 0.011 + 2.2) * 12.0 + sin(float(x) * 0.028 + 1.0) * 4.0
		near.append(Vector2(float(x), y))
	near.append(Vector2(W, H))
	draw_colored_polygon(near, Color(0.038, 0.055, 0.086, 0.80 * rv))

func _draw_fireflies(rv: float, t: float) -> void:
	for ff in _fireflies:
		var sp := float(ff["speed"])
		var ph := float(ff["phase"])
		var pos: Vector2 = ff["pos"] + Vector2(
			sin(t * sp + ph) * float(ff["rx"]),
			cos(t * sp * 0.82 + ph * 1.4) * float(ff["ry"])
		)
		var pulse := 0.55 + 0.45 * sin(t * sp * 2.1 + ph)
		var size := float(ff["size"])
		var warm := Color(0.99, 0.86, 0.58)
		draw_circle(pos, size * 4.2, Color(warm.r, warm.g, warm.b, (0.030 + 0.030 * pulse) * rv))
		draw_circle(pos, size * 2.0, Color(warm.r, warm.g, warm.b, (0.09 + 0.06 * pulse) * rv))
		draw_circle(pos, size, Color(1.0, 0.92, 0.72, (0.46 + 0.34 * pulse) * rv))

func _draw_title(rv: float, t: float) -> void:
	var chars: Array = []
	var total_w := 0.0
	var size := 90
	var spacing := 10.0
	for ch in "Symbio":
		var w := title_font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		chars.append([ch, w])
		total_w += w
	total_w += spacing * float(chars.size() - 1)
	var x := (W - total_w) * 0.5
	var y := 254.0 + sin(t * 0.72) * 1.5
	for cd in chars:
		for off in [Vector2(-1.5, 0.0), Vector2(1.5, 0.0), Vector2(0.0, 2.5)]:
			draw_string(title_font, Vector2(x + off.x, y + off.y), str(cd[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, size,
				Color(0.97, 0.82, 0.58, 0.075 * rv))
		draw_string(title_font, Vector2(x, y), str(cd[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, size,
			Color(0.97, 0.945, 0.88, rv))
		x += float(cd[1]) + spacing

	# 标题下的细线与小光点
	var shimmer := 0.78 + 0.22 * sin(t * 0.9 + 0.8)
	var orn := Color(0.95, 0.80, 0.56, 0.30 * rv * shimmer)
	draw_line(Vector2(W * 0.5 - 126.0, 294.0), Vector2(W * 0.5 - 28.0, 294.0), orn, 1.0, true)
	draw_line(Vector2(W * 0.5 + 28.0, 294.0), Vector2(W * 0.5 + 126.0, 294.0), orn, 1.0, true)
	draw_circle(Vector2(W * 0.5, 294.0), 2.6, Color(0.98, 0.85, 0.61, 0.55 * rv * shimmer))

	# 温柔的一句
	var sub := "夜色很轻，选一处想去的地方，让声音陪你慢慢走。"
	var sfs := 17
	var sw := font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, sfs).x
	var s_alpha := rv * (0.78 + 0.06 * sin(t * 0.85 + 0.4))
	draw_string(font, Vector2((W - sw) * 0.5, 332.0), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, sfs,
		Color(0.72, 0.80, 0.90, s_alpha))

func _draw_fav_chip(rv: float) -> void:
	var sb: StyleBoxFlat = _fav_chip_act_style if favorites_only else _fav_chip_style
	var r := FAV_CHIP
	# 淡入时同步透明度
	var bg := sb.bg_color
	var bd := sb.border_color
	sb.bg_color = Color(bg.r, bg.g, bg.b, bg.a * rv)
	sb.border_color = Color(bd.r, bd.g, bd.b, bd.a * rv)
	draw_style_box(sb, r)
	sb.bg_color = bg
	sb.border_color = bd
	var label := "★ 收藏夹 %d" % FavoritesService.count()
	if not favorites_only:
		label = "☆ 收藏夹 %d" % FavoritesService.count()
	var col := Color(0.98, 0.86, 0.64, 0.95 * rv) if favorites_only else Color(0.78, 0.84, 0.93, 0.88 * rv)
	var fs := 15
	var lw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(font, Vector2(r.position.x + (r.size.x - lw) * 0.5, r.position.y + 27.0), label,
		HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)

func _draw() -> void:
	var rv := clampf(anim_t / 0.9, 0.0, 1.0)
	rv = rv * rv * (3.0 - 2.0 * rv)
	var t := anim_t

	if _bg_tex != null:
		draw_texture_rect(_bg_tex, Rect2(0.0, 0.0, W, H), false)
	else:
		draw_rect(Rect2(0.0, 0.0, W, H), Color(0.04, 0.06, 0.10, 1.0))

	_draw_sky(rv, t)
	_draw_hills(rv)
	_draw_fireflies(rv, t)
	_draw_title(rv, t)
	_draw_fav_chip(rv)

	if items.is_empty():
		var e1 := "收藏夹还是空的"
		var e2 := "在场景里点「☆ 收藏」，或在这里点亮星标"
		var w1 := font.get_string_size(e1, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		var w2 := font.get_string_size(e2, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		draw_string(font, Vector2((W - w1) * 0.5, LIST_TOP + 290.0), e1,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.95, 0.88, 0.74, 0.88 * rv))
		draw_string(font, Vector2((W - w2) * 0.5, LIST_TOP + 326.0), e2,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.62, 0.70, 0.82, 0.82 * rv))

	# 右侧细滚动条
	if max_scroll > 0.0:
		var sx := ITEM_X + ITEM_W + 14.0
		var track_y := LIST_TOP + 6.0
		var track_h := LIST_H - 12.0
		_track_style.bg_color.a = 0.09 * rv
		_thumb_style.bg_color.a = 0.58 * rv
		draw_style_box(_track_style, Rect2(sx, track_y, 4.0, track_h))
		var thumb_h := maxf(44.0, track_h * LIST_H / (LIST_H + max_scroll))
		var thumb_y := track_y + (scroll / max_scroll) * (track_h - thumb_h)
		draw_style_box(_thumb_style, Rect2(sx, thumb_y, 4.0, thumb_h))

	# 底部操作提示：以手机 App 为主
	var hint := "轻点两下进入   ·   按住上下滑动   ·   点 ☆ 收藏"
	var hw := font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	var pw := hw + 44.0
	var ph := 34.0
	var px := (W - pw) * 0.5
	var py := H - 92.0
	_hint_style.bg_color = Color(0.08, 0.11, 0.17, 0.66 * rv)
	_hint_style.border_color = Color(0.96, 0.86, 0.70, 0.14 * rv)
	draw_style_box(_hint_style, Rect2(px, py, pw, ph))
	var hint_a := rv * (0.82 + 0.05 * sin(t * 0.8 + 1.2))
	draw_string(font, Vector2(px + 22.0, py + 22.0), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 14,
		Color(0.73, 0.78, 0.86, hint_a))
