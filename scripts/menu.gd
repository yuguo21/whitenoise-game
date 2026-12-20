extends Control
## 开始菜单：黑底纯文字列表，选一个声音世界进去
## 双击（或双击屏幕 / Enter / 空格）进入；单击后按住上下拖动可以滑动列表（鼠标 / 单指触摸都行）
## ↑ ↓ / W S 选择，Esc 退出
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

const ITEM_X := 300.0
const ITEM_W := 680.0
const ITEM_H := 48.0
const ITEM_GAP := 50.0
const LIST_TOP := 228.0
const LIST_H := 400.0
const DRAG_THRESH := 8.0
const TAP_MS := 500

var sel := 0
var scroll := 0.0
var max_scroll := 0.0
var font: SystemFont
var list_view: Control
var _hover := -1
var items: Array = []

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

	# 列表区：独立子 Control，负责裁剪，自带裁剪绘制脚本
	list_view = Control.new()
	list_view.set_script(load("res://scripts/menu_list.gd"))
	list_view.position = Vector2(0, LIST_TOP)
	list_view.size = Vector2(1280, LIST_H)
	list_view.clip_contents = true
	list_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(list_view)
	list_view.font = font
	# 手工做的 11 个 + data/nw_index.json 里其余全部生成器（每个生成器一个场景）
	items = ITEMS.duplicate()
	if FileAccess.file_exists("res://data/nw_index.json"):
		var fj = JSON.parse_string(FileAccess.get_file_as_string("res://data/nw_index.json"))
		if typeof(fj) == TYPE_ARRAY:
			items.append_array(fj)
	list_view.items = items

	# 下载遮罩（盖在列表之上）
	overlay = Control.new()
	overlay.set_script(load("res://scripts/download_overlay.gd"))
	overlay.position = Vector2.ZERO
	overlay.size = Vector2(1280, 720)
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

	var content_h := float(items.size() - 1) * ITEM_GAP + ITEM_H
	max_scroll = maxf(0.0, content_h - LIST_H)

	# 调试截图：-- --save:menu.png（可选 --sel:1、--scroll:40）
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--sel:"):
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

func _process(dt: float) -> void:
	# 松手后的惯性滑动
	if not _pressed and absf(_vscroll) > 4.0:
		var before := scroll
		scroll = clampf(scroll + _vscroll * dt, 0.0, max_scroll)
		_vscroll *= exp(-dt * 5.5)
		if scroll <= 0.0 or scroll >= max_scroll:
			_vscroll = 0.0
		if not is_equal_approx(before, scroll):
			_sync()

func _item_rect(i: int) -> Rect2:
	return Rect2(ITEM_X, LIST_TOP + float(i) * ITEM_GAP - scroll, ITEM_W, ITEM_H)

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
	if _entered or _dl_selected:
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
			KEY_UP, KEY_W:
				sel = (sel + items.size() - 1) % items.size()
				_vscroll = 0.0
				_ensure_visible()
				_sync()
			KEY_DOWN, KEY_S:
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
			if _pressed and _kind == "touch" and event.index == _touch_index:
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
					var hit := _item_at(event.position)
					if hit >= 0:
						sel = hit
						_sync()
						_go()
						return
				if not _pressed:
					_begin("mouse", event.position, -1)
			else:
				if _pressed and _kind == "mouse":
					_end(event.position)
	elif event is InputEventMouseMotion:
		if _mouse_from_touch():
			return
		if _pressed and _kind == "mouse":
			if (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
				_move(event.position)
		else:
			var hit := _item_at(event.position)
			if hit != _hover:
				_hover = hit
				if hit >= 0:
					sel = hit
				_sync()

func _draw() -> void:
	# 底色：近黑，微微偏蓝
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.024, 0.028, 0.040))

	# 标题
	var tw := font.get_string_size("白噪音 · 小游戏", HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
	draw_string(font, Vector2((1280.0 - tw) * 0.5, 170.0), "白噪音 · 小游戏", HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Color(0.90, 0.94, 0.98))
	var sub := "声音都是白噪音的切片 —— 选一个世界走进去"
	var sw := font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	draw_string(font, Vector2((1280.0 - sw) * 0.5, 204.0), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.45, 0.52, 0.60))

	# 分割线
	draw_line(Vector2(400, 222), Vector2(880, 222), Color(0.18, 0.22, 0.28), 1.0)

	# 列表上下渐隐，提示还有更多
	var top_a := clampf(1.0 - scroll / 20.0, 0.0, 1.0)
	var bot_a := clampf(1.0 - (max_scroll - scroll) / 20.0, 0.0, 1.0)
	if top_a < 1.0:
		draw_rect(Rect2(0, LIST_TOP, 1280, 30), Color(0.024, 0.028, 0.040, 0.55 * top_a))
	if bot_a < 1.0:
		draw_rect(Rect2(0, LIST_TOP + LIST_H - 30, 1280, 30), Color(0.024, 0.028, 0.040, 0.55 * bot_a))

	# 右侧滚动条
	if max_scroll > 0.0:
		var sx := ITEM_X + ITEM_W + 16.0
		draw_rect(Rect2(sx, LIST_TOP, 4, LIST_H), Color(0.12, 0.15, 0.19, 0.9))
		var thumb_h := maxf(40.0, LIST_H * LIST_H / (LIST_H + max_scroll))
		var thumb_y := LIST_TOP + (scroll / max_scroll) * (LIST_H - thumb_h)
		draw_rect(Rect2(sx, thumb_y, 4, thumb_h), Color(0.42, 0.72, 0.95, 0.85))
		var up_a := 0.9 if scroll > 1.0 else 0.25
		var dn_a := 0.9 if scroll < max_scroll - 1.0 else 0.25
		draw_string(font, Vector2(sx - 6, LIST_TOP - 8), "▲", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.42, 0.72, 0.95, up_a))
		draw_string(font, Vector2(sx - 6, LIST_TOP + LIST_H + 16), "▼", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.42, 0.72, 0.95, dn_a))

	# 底部操作提示
	var hint := "双击进入    按住上下拖动可滑动列表    ↑ ↓ 或 W/S 选择    Enter / 空格 进入    Esc 退出"
	var hw := font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	draw_string(font, Vector2((1280.0 - hw) * 0.5, 680.0), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.45, 0.52, 0.60))