extends Control
## 底部功能按钮条（两个游戏共用）：退出 / 打开手电 / 定时退出 / 自动走路 / 调音
## 按键只认鼠标点击（focus_mode 关掉），不会抢走 空格 暂停、方向键 走路
## 同时负责「切到下一个场景」：摇杆下指 1.5 秒触发；轻量版 APK 里下一个场景音频没下载时先弹下载进度框

signal lamp_toggled(on: bool)
signal auto_toggled(on: bool)

const AudioStore := preload("res://scripts/audio_store.gd")
const PetData := preload("res://scripts/pet_service.gd")
const PetScript := preload("res://scripts/pet.gd")
const SponsorScript := preload("res://scripts/sponsor_stand.gd")

const TIMER_STEPS := [0, 5, 15, 30, 60]   # 分钟；0 = 关
const BTN_H := 34.0
const MARGIN_X := 24.0
const MARGIN_BOTTOM := 16.0

var font: SystemFont
var box: HBoxContainer
var btn_quit: Button
var btn_lamp: Button
var btn_timer: Button
var btn_auto: Button
var btn_tune: Button
var btn_ai: Button
var chat: Control
var tune_panel: Control
var dl_overlay: Control
var dl: Node
var _dl_mode := "audio"      # audio / component
var _dl_target := ""
var _dl_selected := false
var _dl_token := 0

var lamp_on := true
var auto_on := false
var timer_idx := 0
var remain := 0.0
var _shown_sec := -1

func _ready() -> void:
	font = SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei", "Noto Sans CJK SC", "SimHei", "Arial"])
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	box = HBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)

	# 手机端移动组件（左下 ◀ / 右下 ▶）：所有游戏共用，挂在这里自动生效
	var pad := Control.new()
	pad.set_script(load("res://scripts/touch_pad.gd"))
	pad.size = size
	add_child(pad)

	btn_quit = _make_btn("返回开始")
	btn_quit.pressed.connect(_on_back)
	btn_lamp = _make_btn("手电：开")
	btn_lamp.pressed.connect(_on_lamp)
	btn_timer = _make_btn("定时退出：关")
	btn_timer.pressed.connect(_on_timer)
	btn_auto = _make_btn("自动走路：关")
	btn_auto.pressed.connect(_on_auto)
	btn_tune = _make_btn("调音：开")
	btn_tune.pressed.connect(_on_tune)
	btn_ai = _make_btn("宠物模块：下载")
	btn_ai.tooltip_text = "下载宠物模块 / 切换宠物（小狗→小猫→小猪→小鹿→关）"
	btn_ai.pressed.connect(_on_ai_pressed)
	for b in [btn_quit, btn_lamp, btn_timer, btn_auto, btn_tune, btn_ai]:
		box.add_child(b)
	_refresh_lamp()
	_refresh_auto()
	_refresh_timer()

	# 宠物对话层（玩家输入消息、宠物头顶气泡回复）：放在调音面板之前
	chat = Control.new()
	chat.set_script(load("res://scripts/npc_chat.gd"))
	chat.size = size
	add_child(chat)

	# 场景宠物：挂到当前场景根节点（世界坐标层），125 个场景自动生效
	_spawn_pet()
	PetService.changed.connect(_on_pet_changed)

	# 路尽头赞助立牌（手电照到显形）：同样挂到场景根节点，125 个场景自动生效
	_spawn_sponsor()

	# 每次进入场景都重新获取一次最新 user_content.json；有变化时场景 0.5 秒内自动重读重排
	ContentService.refresh()

	# 公共调音面板（音频一 ~ 音频十）：默认展开，点「调音」按钮收起/展开
	tune_panel = Control.new()
	tune_panel.set_script(load("res://scripts/audio_panel.gd"))
	tune_panel.size = size
	add_child(tune_panel)
	_refresh_tune()

	# 切场景时的音频下载遮罩 + 下载器（轻量版 APK 用；完整版音频都在包里，不会弹）
	dl_overlay = Control.new()
	dl_overlay.set_script(load("res://scripts/download_overlay.gd"))
	dl_overlay.size = size
	dl_overlay.visible = false
	dl_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dl_overlay)
	dl_overlay.font = font
	dl = Node.new()
	dl.set_script(load("res://scripts/audio_downloader.gd"))
	add_child(dl)
	dl.progress.connect(_on_dl_progress)
	dl.finished.connect(_on_dl_finished)

	# 宠物模块（本地模型组件）：按需下载 / 宠物切换状态
	LlmService.component_changed.connect(_on_component_changed)
	LlmService.component_progress.connect(_on_component_progress)
	LlmService.component_finished.connect(_on_component_finished)
	_refresh_ai()
	_sync_module()

## 当前场景的顶层节点（场景根 Node2D），宠物挂在这里才能跟场景一起移动/销毁
func _scene_root() -> Node:
	var n: Node = self
	while n != null and n.get_parent() != null and n.get_parent() != get_tree().root:
		n = n.get_parent()
	return n

func _spawn_pet() -> void:
	var root := _scene_root()
	if root == null or not (root is Node2D):
		return
	if root.get_node_or_null("Pet") != null:
		return
	var pt := Node2D.new()
	pt.name = "Pet"
	pt.set_script(PetScript)
	pt.set("host", root)
	root.add_child(pt)

func _spawn_sponsor() -> void:
	var root := _scene_root()
	if root == null or not (root is Node2D):
		return
	if root.get_node_or_null("SponsorStand") != null:
		return
	var st := Node2D.new()
	st.name = "SponsorStand"
	st.set_script(SponsorScript)
	st.set("host", root)
	root.add_child(st)

func _make_btn(txt: String) -> Button:
	var b := Button.new()
	b.text = txt
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.custom_minimum_size = Vector2(0, BTN_H)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.add_theme_font_override("font", font)
	b.add_theme_font_size_override("font_size", 14)
	b.add_theme_stylebox_override("normal", _sb(Color(0.06, 0.075, 0.10, 0.82), Color(0.24, 0.30, 0.38, 0.9)))
	b.add_theme_stylebox_override("hover", _sb(Color(0.10, 0.13, 0.17, 0.92), Color(0.42, 0.68, 0.92, 0.95)))
	b.add_theme_stylebox_override("pressed", _sb(Color(0.12, 0.16, 0.21, 0.95), Color(0.42, 0.72, 0.95)))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_color_override("font_color", Color(0.86, 0.90, 0.96))
	b.add_theme_color_override("font_hover_color", Color(0.96, 0.98, 1.0))
	b.add_theme_color_override("font_pressed_color", Color(1.0, 1.0, 1.0))
	return b

func _sb(bg: Color, border: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(4)
	s.content_margin_left = 14.0
	s.content_margin_right = 14.0
	s.content_margin_top = 4.0
	s.content_margin_bottom = 4.0
	return s

func _process(dt: float) -> void:
	# 跟着窗口底部走（按钮文字变长变短时也重新对齐）
	box.position = Vector2(MARGIN_X, size.y - MARGIN_BOTTOM - box.size.y)
	if tune_panel != null:
		tune_panel.size = size
		# 面板放右上角：右边距 20，上边距 20
		tune_panel.place(Vector2(size.x - 20.0, 20.0 + tune_panel.panel_size().y))
	if dl_overlay != null:
		dl_overlay.size = size
	if chat != null:
		chat.size = size

	# 定时退出倒计时
	if timer_idx > 0:
		remain -= dt
		if remain <= 0.0:
			remain = 0.0
			get_tree().quit()
			return
		var sec := int(ceil(remain))
		if sec != _shown_sec:
			_shown_sec = sec
			_refresh_timer()

## 返回开始场景（开始菜单 menu.tscn）
func _on_back() -> void:
	get_tree().change_scene_to_file("res://menu.tscn")

## 切换场景入口：音频已就绪直接切；轻量版 APK 里未下载的外部音频先弹进度框下载，完成后再切
func go_scene(path: String) -> void:
	if _dl_selected or path == "" or not ResourceLoader.exists(path):
		return
	var dir := AudioStore.dir_for_scene(path)
	if dir != "" and not AudioStore.is_ready(dir):
		_start_download_for(path, dir)
		return
	get_tree().change_scene_to_file(path)

func _start_download_for(path: String, dir: String) -> void:
	_dl_token += 1
	_dl_mode = "audio"
	_dl_selected = true
	_dl_target = path
	dl_overlay.visible = true
	dl_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	dl_overlay.show_download("下一个场景", dir)
	dl.start(dir)

func _cancel_download() -> void:
	_dl_token += 1
	if _dl_mode == "component":
		LlmService.cancel_component_download()
		dl_overlay.hide_overlay()
		dl_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_dl_mode = "audio"
		_refresh_ai()
		return
	_dl_selected = false
	_dl_target = ""
	dl.cancel()
	dl_overlay.hide_overlay()
	dl_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _retry_download() -> void:
	if _dl_mode == "component":
		_start_component_download()
		return
	if not _dl_selected or _dl_target == "":
		return
	_dl_token += 1
	var dir: String = str(dl_overlay.dir_name)
	dl_overlay.show_download("下一个场景", dir)
	dl.start(dir)

# ---------- 宠物模块：按钮 / 按需下载 / 宠物切换 ----------

func _module_ready() -> bool:
	return LlmService.is_component_ready() or bool(PetService.force_show)

func _refresh_ai() -> void:
	if btn_ai == null:
		return
	var pid := str(PetService.pet_id)
	if LlmService.is_component_downloading():
		btn_ai.text = "宠物模块：下载中"
		btn_ai.add_theme_color_override("font_color", Color(1.0, 0.78, 0.50))
	elif not _module_ready():
		btn_ai.text = "宠物模块：下载"
		btn_ai.add_theme_color_override("font_color", Color(0.68, 0.82, 0.96))
	elif pid == "":
		btn_ai.text = "宠物：关"
		btn_ai.add_theme_color_override("font_color", Color(0.62, 0.68, 0.76))
	else:
		btn_ai.text = "宠物：" + str(PetData.PETS.get(pid, {}).get("name", "宠物"))
		btn_ai.add_theme_color_override("font_color", Color(0.60, 0.86, 1.0))

## 让对话输入行的可用状态跟宠物模块 / 当前宠物保持一致
func _sync_module() -> void:
	if chat != null:
		var on := _module_ready() and str(PetService.pet_id) != ""
		chat.set_enabled(on)

func _on_pet_changed() -> void:
	_sync_module()
	_refresh_ai()

func _on_ai_pressed() -> void:
	if _module_ready():
		# 已启用：小狗 → 小猫 → 小猪 → 小鹿 → 关 循环切换
		PetService.cycle()
		_sync_module()
		_refresh_ai()
		return
	_dl_mode = "component"
	_dl_selected = false
	_dl_target = ""
	dl_overlay.visible = true
	dl_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	if LlmService.is_component_downloading():
		dl_overlay.show_component_download(LlmService.component_model_name(), LlmService.component_size_text())
		dl_overlay.set_progress(0, LlmService.component_size(), 0, 1)
	else:
		dl_overlay.show_component_confirm(LlmService.component_model_name(), LlmService.component_size_text())

func _start_component_download() -> void:
	_dl_token += 1
	_dl_mode = "component"
	_dl_selected = false
	_dl_target = ""
	dl_overlay.visible = true
	dl_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	dl_overlay.show_component_download(LlmService.component_model_name(), LlmService.component_size_text())
	dl_overlay.set_progress(0, LlmService.component_size(), 0, 1)
	LlmService.start_component_download()
	_refresh_ai()

func _on_component_changed() -> void:
	_sync_module()
	_refresh_ai()

func _on_component_progress(done_b: int, total_b: int) -> void:
	if _dl_mode != "component" or dl_overlay == null or not dl_overlay.visible:
		return
	if dl_overlay.state != "downloading":
		return
	var done_f := 1 if total_b > 0 and done_b >= total_b else 0
	dl_overlay.set_progress(done_b, total_b, done_f, 1)

func _on_component_finished(ok: bool, msg: String) -> void:
	if _dl_mode != "component":
		return
	if ok:
		dl_overlay.set_done()
		_refresh_ai()
		var token := _dl_token
		await get_tree().create_timer(0.45).timeout
		if token != _dl_token or not is_inside_tree():
			return
		dl_overlay.hide_overlay()
		dl_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_dl_mode = "audio"
		if str(PetService.pet_id) == "":
			PetService.set_pet("dog")
		_sync_module()
		_refresh_ai()
	else:
		if dl_overlay.visible:
			dl_overlay.set_error(msg)
		_refresh_ai()

func _on_dl_progress(done_b: int, total_b: int, done_f: int, total_f: int) -> void:
	if not _dl_selected:
		return
	dl_overlay.set_progress(done_b, total_b, done_f, total_f)

func _on_dl_finished(ok: bool, msg: String) -> void:
	if not _dl_selected:
		return
	if "--debug-dl" in OS.get_cmdline_user_args():
		print("[dl] scene finished ok=%s msg=%s files=%d/%d bytes=%d/%d" % [str(ok), msg, int(dl_overlay.files_done), int(dl_overlay.files_total), int(dl_overlay.done_bytes), int(dl_overlay.total_bytes)])
	if ok:
		dl_overlay.set_done()
		var token := _dl_token
		var target := _dl_target
		await get_tree().create_timer(0.35).timeout
		if token != _dl_token or not _dl_selected:
			return
		_dl_selected = false
		_dl_target = ""
		if target != "" and ResourceLoader.exists(target):
			get_tree().change_scene_to_file(target)
	else:
		dl_overlay.set_error(msg)

func _input(event: InputEvent) -> void:
	if dl_overlay == null or not dl_overlay.visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			_cancel_download()
			get_viewport().set_input_as_handled()
		elif (event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER or event.keycode == KEY_SPACE) and dl_overlay.state == "error":
			_retry_download()
			get_viewport().set_input_as_handled()
		return
	var pos := Vector2.ZERO
	var pressed := false
	if event is InputEventScreenTouch and event.pressed:
		pos = event.position
		pressed = true
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if DisplayServer.is_touchscreen_available():
			return
		pos = event.position
		pressed = true
	if not pressed:
		return
	var hit: String = str(dl_overlay.hit(pos))
	if hit == "cancel":
		_cancel_download()
		get_viewport().set_input_as_handled()
	elif hit == "download":
		_start_component_download()
		get_viewport().set_input_as_handled()
	elif hit == "retry":
		_retry_download()
		get_viewport().set_input_as_handled()

func _on_lamp() -> void:
	lamp_on = not lamp_on
	_refresh_lamp()
	lamp_toggled.emit(lamp_on)

func _on_auto() -> void:
	auto_on = not auto_on
	_refresh_auto()
	auto_toggled.emit(auto_on)

func _on_timer() -> void:
	timer_idx = (timer_idx + 1) % TIMER_STEPS.size()
	var m: int = TIMER_STEPS[timer_idx]
	remain = float(m) * 60.0
	_shown_sec = -1
	_refresh_timer()

func _on_tune() -> void:
	if tune_panel == null:
		return
	tune_panel.visible = not tune_panel.visible
	_refresh_tune()

func _refresh_tune() -> void:
	var on := tune_panel != null and tune_panel.visible
	btn_tune.text = "调音：开" if on else "调音：关"
	btn_tune.add_theme_color_override("font_color", Color(0.92, 0.88, 0.60) if on else Color(0.62, 0.68, 0.76))

## 给 touch_pad 用：触点落在调音面板/弹幕输入框上、正在打字、或下载遮罩显示时不触发摇杆
func blocks_touch(pos: Vector2) -> bool:
	if LlmService.typing:
		return true
	if _dl_selected or (dl_overlay != null and dl_overlay.visible):
		return true
	if chat != null and chat.has_method("blocks") and bool(chat.blocks(pos)):
		return true
	return tune_panel != null and tune_panel.visible and tune_panel.contains_point(pos)

# ---------- 调试：--press:auto / lamp / timer（等同于用鼠标点一下按钮） ----------

func debug_press(which: String) -> void:
	match which:
		"lamp": _on_lamp()
		"auto": _on_auto()
		"timer": _on_timer()
		"tune": _on_tune()
		"ai": _on_ai_pressed()
		"back": _on_back()

# ---------- 外部同步（快捷键改了状态时调用） ----------

func set_lamp(on: bool) -> void:
	if lamp_on == on:
		return
	lamp_on = on
	_refresh_lamp()

func set_auto(on: bool) -> void:
	if auto_on == on:
		return
	auto_on = on
	_refresh_auto()

func _refresh_lamp() -> void:
	btn_lamp.text = "手电：开" if lamp_on else "手电：关"
	btn_lamp.add_theme_color_override("font_color", Color(0.92, 0.88, 0.60) if lamp_on else Color(0.62, 0.68, 0.76))

func _refresh_auto() -> void:
	btn_auto.text = "自动走路：开" if auto_on else "自动走路：关"
	btn_auto.add_theme_color_override("font_color", Color(0.60, 0.86, 1.0) if auto_on else Color(0.62, 0.68, 0.76))

func _refresh_timer() -> void:
	if timer_idx <= 0:
		btn_timer.text = "定时退出：关"
		btn_timer.add_theme_color_override("font_color", Color(0.62, 0.68, 0.76))
		return
	var sec := int(ceil(remain))
	btn_timer.text = "定时退出 %02d:%02d" % [sec / 60, sec % 60]
	btn_timer.add_theme_color_override("font_color", Color(1.0, 0.66, 0.50))