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
var top_box: VBoxContainer
var btn_quit: Button
var btn_lamp: Button
var btn_timer: Button
var btn_auto: Button
var btn_tune: Button
var btn_fav: Button
var btn_power: Button
var btn_ai: Button
var chat: Control
var touch_pad: Control
var tune_panel: Control
var dl_overlay: Control
var dl: Node

# 省电模式：只保留声音、调音台与静态提示，停止场景内全部动画与声音以外的处理
var _power_saving := false
var _power_bg: ColorRect
var _power_title: Label
var _power_sub: Label
var _power_foot: Label
var _power_exit: Button
var _power_state: Array = []
var _power_prev_root_mode := Node.PROCESS_MODE_INHERIT
var _power_prev_bar_mode := Node.PROCESS_MODE_INHERIT
var _power_prev_noise_mode := Node.PROCESS_MODE_INHERIT
var _power_prev_low := false
var _power_prev_sleep := 6900
var _power_prev_tune_visible := true
var _power_prev_pad_mode := Node.PROCESS_MODE_INHERIT
var _power_prev_chat_mode := Node.PROCESS_MODE_INHERIT
var _bar_layer: CanvasLayer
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
	if get_parent() is CanvasLayer:
		_bar_layer = get_parent()
	font = SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei", "Noto Sans CJK SC", "SimHei", "Arial"])
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	box = HBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)

	# 顶部功能条：省电 / 调音 / 收藏（竖屏时靠右上竖排，避开左上 HUD 与居中的调音面板）
	top_box = VBoxContainer.new()
	top_box.add_theme_constant_override("separation", 8)
	top_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top_box)

	# 手机端移动组件（左下 ◀ / 右下 ▶）：所有游戏共用，挂在这里自动生效
	touch_pad = Control.new()
	touch_pad.set_script(load("res://scripts/touch_pad.gd"))
	touch_pad.size = size
	add_child(touch_pad)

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
	btn_fav = _make_btn("收藏：☆")
	btn_fav.tooltip_text = "收藏 / 取消收藏当前场景"
	btn_fav.pressed.connect(_on_fav)
	btn_power = _make_btn("省电：关")
	btn_power.tooltip_text = "省电模式：只播放声音，显示调音台，停止所有动画"
	btn_power.pressed.connect(_on_power_pressed)
	btn_ai = _make_btn("宠物模块：下载")
	btn_ai.tooltip_text = "下载宠物模块 / 切换宠物（小狗→小猫→小猪→小鹿→关）"
	btn_ai.pressed.connect(_on_ai_pressed)
	for b in [btn_quit, btn_lamp, btn_timer, btn_auto, btn_ai]:
		box.add_child(b)
	for b in [btn_power, btn_tune, btn_fav]:
		top_box.add_child(b)
	_refresh_lamp()
	_refresh_auto()
	_refresh_timer()
	_refresh_fav()
	_refresh_power()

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

	# 公共调音面板（音频一 ~ 音频十）：默认收起，点「调音」按钮展开/收起（省电模式里固定显示）
	tune_panel = Control.new()
	tune_panel.set_script(load("res://scripts/audio_panel.gd"))
	tune_panel.size = size
	add_child(tune_panel)
	tune_panel.visible = false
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
	FavoritesService.changed.connect(_on_favorites_changed)
	_refresh_ai()
	_sync_module()

	# 省电模式界面（默认隐藏；暗色静音画布 + 居中调音台 + 退出省电）
	_build_power_ui()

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

func _scene_path() -> String:
	var root := _scene_root()
	if root != null and root.scene_file_path != "":
		return root.scene_file_path
	var cs := get_tree().current_scene
	if cs != null:
		return cs.scene_file_path
	return ""

func _find_noise(root: Node) -> Node:
	if root == null:
		return null
	var v = root.get("noise")
	if v != null and v is Node:
		return v
	for c in root.get_children():
		if c.name == "noise":
			return c
		var sc = c.get_script()
		if sc != null and str(sc.resource_path).ends_with("audio_engine.gd"):
			return c
	return null

func _build_power_ui() -> void:
	_power_bg = ColorRect.new()
	_power_bg.color = Color(0.016, 0.022, 0.038, 1.0)
	_power_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_power_bg.visible = false
	add_child(_power_bg)
	move_child(_power_bg, 0)

	_power_title = Label.new()
	_power_title.text = "Symbio · 省电播放"
	_power_title.add_theme_font_override("font", font)
	_power_title.add_theme_font_size_override("font_size", 26)
	_power_title.add_theme_color_override("font_color", Color(0.96, 0.91, 0.82, 0.96))
	_power_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_power_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_power_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_power_title.visible = false
	add_child(_power_title)

	_power_sub = Label.new()
	_power_sub.text = "只播放声音，画面动画已停止"
	_power_sub.add_theme_font_override("font", font)
	_power_sub.add_theme_font_size_override("font_size", 14)
	_power_sub.add_theme_color_override("font_color", Color(0.66, 0.74, 0.86, 0.86))
	_power_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_power_sub.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_power_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_power_sub.visible = false
	add_child(_power_sub)

	_power_foot = Label.new()
	_power_foot.text = "夜色很轻，声音会一直陪着你。"
	_power_foot.add_theme_font_override("font", font)
	_power_foot.add_theme_font_size_override("font_size", 12)
	_power_foot.add_theme_color_override("font_color", Color(0.58, 0.65, 0.77, 0.65))
	_power_foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_power_foot.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_power_foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_power_foot.visible = false
	add_child(_power_foot)

	_power_exit = _make_btn("退出省电")
	_power_exit.focus_mode = Control.FOCUS_NONE
	_power_exit.custom_minimum_size = Vector2(112, 38)
	_power_exit.size = Vector2(112, 38)
	_power_exit.position = Vector2(24, 20)
	for st in ["normal", "hover", "pressed"]:
		var sb: StyleBoxFlat = _power_exit.get_theme_stylebox(st)
		if sb != null:
			sb.set_corner_radius_all(19)
	_power_exit.visible = false
	_power_exit.pressed.connect(_on_power_exit)
	add_child(_power_exit)

func _layout_power() -> void:
	if _power_bg == null:
		return
	var w := size.x
	var h := size.y
	_power_bg.position = Vector2.ZERO
	_power_bg.size = size
	_power_foot.position = Vector2(0.0, h - 40.0)
	_power_foot.size = Vector2(w, 22.0)
	_power_exit.position = Vector2(24.0, 20.0)
	var title_y := h * 0.5 - 258.0
	if tune_panel != null:
		tune_panel.size = size
		var ps: Vector2 = tune_panel.panel_size()
		# 面板在竖屏中间居中，标题与副标题贴在面板上方
		var cy := h * 0.5 + ps.y * 0.5 - 8.0
		var ptop := cy - ps.y
		title_y = ptop - 112.0
		tune_panel.place(Vector2((w + ps.x) * 0.5, cy))
	_power_title.position = Vector2(0.0, title_y)
	_power_title.size = Vector2(w, 38.0)
	_power_sub.position = Vector2(0.0, title_y + 44.0)
	_power_sub.size = Vector2(w, 24.0)

func _enter_power_saving() -> void:
	if _power_saving:
		return
	_power_saving = true
	# 后台下载/输入键盘先收掉，避免后台继续改场景或占着输入焦点
	if dl_overlay != null and dl_overlay.visible:
		_cancel_download()
	if chat != null and LlmService.typing:
		var ed = chat.get("_edit")
		if ed != null and ed.has_method("release_focus"):
			ed.release_focus()
		LlmService.typing = false
		DisplayServer.virtual_keyboard_hide()

	_power_prev_tune_visible = tune_panel != null and tune_panel.visible
	var root := _scene_root()
	var nz := _find_noise(root)
	_power_state.clear()
	if root != null:
		_power_prev_root_mode = root.process_mode
		for c in root.get_children():
			if c == _bar_layer or c == nz:
				continue
			# 场景里的画面、HUD、留言层、雨/闪电场、宠物、立牌等全部隐藏并停掉处理
			var vis = c.get("visible")
			_power_state.append([c, vis, c.process_mode])
			if vis != null:
				c.set("visible", false)
			c.process_mode = Node.PROCESS_MODE_DISABLED
		if _bar_layer != null:
			_power_prev_bar_mode = _bar_layer.process_mode
			_bar_layer.process_mode = Node.PROCESS_MODE_ALWAYS
		if nz != null:
			_power_prev_noise_mode = nz.process_mode
			nz.process_mode = Node.PROCESS_MODE_ALWAYS
		root.process_mode = Node.PROCESS_MODE_DISABLED

	if touch_pad != null:
		_power_prev_pad_mode = touch_pad.process_mode
		touch_pad.process_mode = Node.PROCESS_MODE_DISABLED
		touch_pad.visible = false
	if chat != null:
		_power_prev_chat_mode = chat.process_mode
		# 用 set_enabled(false) 收起输入框，退出省电时 _sync_module() 才会重新显示
		chat.set_enabled(false)
		chat.process_mode = Node.PROCESS_MODE_DISABLED
		chat.visible = false
	box.visible = false
	if top_box != null:
		top_box.visible = false
	if dl_overlay != null:
		dl_overlay.visible = false
		dl_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if tune_panel != null:
		tune_panel.visible = true
	if _power_bg != null:
		_power_bg.visible = true
		_power_title.visible = true
		_power_sub.visible = true
		_power_foot.visible = true
		_power_exit.visible = true
	_layout_power()
	_update_power_sub()

	# 降低引擎空转占用，并允许屏幕按系统超时熄灭
	_power_prev_low = OS.low_processor_usage_mode
	_power_prev_sleep = OS.low_processor_usage_mode_sleep_usec
	OS.low_processor_usage_mode = true
	OS.low_processor_usage_mode_sleep_usec = 33000
	if DisplayServer.has_method("screen_set_keep_on"):
		DisplayServer.screen_set_keep_on(false)
	_refresh_power()
	_refresh_tune()

func _exit_power_saving() -> void:
	if not _power_saving:
		return
	for rec in _power_state:
		var c = rec[0]
		if not is_instance_valid(c):
			continue
		if rec[1] != null:
			c.set("visible", rec[1])
		c.process_mode = rec[2]
	_power_state.clear()
	var root := _scene_root()
	if root != null:
		root.process_mode = _power_prev_root_mode
		var nz := _find_noise(root)
		if nz != null:
			nz.process_mode = _power_prev_noise_mode
	if _bar_layer != null:
		_bar_layer.process_mode = _power_prev_bar_mode
	if touch_pad != null:
		touch_pad.process_mode = _power_prev_pad_mode
		touch_pad.visible = true
	if chat != null:
		chat.process_mode = _power_prev_chat_mode
		_sync_module()
	if tune_panel != null:
		tune_panel.visible = _power_prev_tune_visible
	box.visible = true
	if top_box != null:
		top_box.visible = true
	if _power_bg != null:
		_power_bg.visible = false
		_power_title.visible = false
		_power_sub.visible = false
		_power_foot.visible = false
		_power_exit.visible = false
	_power_saving = false
	OS.low_processor_usage_mode = _power_prev_low
	OS.low_processor_usage_mode_sleep_usec = _power_prev_sleep
	if DisplayServer.has_method("screen_set_keep_on"):
		DisplayServer.screen_set_keep_on(bool(ProjectSettings.get_setting("display/window/energy_saving/keep_screen_on", true)))
	_refresh_power()
	_refresh_tune()

func set_power_saving(on: bool) -> void:
	if on == _power_saving:
		return
	if on:
		_enter_power_saving()
	else:
		_exit_power_saving()

func is_power_saving() -> bool:
	return _power_saving

func _on_app_background() -> void:
	if _power_saving:
		return
	# 后台自动进入省电：停动画、只留声音与调音台
	set_power_saving(true)

func _on_favorites_changed() -> void:
	_refresh_fav()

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
	if _power_saving:
		_layout_power()
		_tick_timer(dt)
		return
	# 底部按钮条贴左下；顶部功能条（省电/调音/收藏）靠右上竖排
	box.position = Vector2(MARGIN_X, size.y - MARGIN_BOTTOM - box.size.y)
	if top_box != null:
		top_box.position = Vector2(size.x - 16.0 - top_box.size.x, 16.0)
	if tune_panel != null:
		tune_panel.size = size
		# 竖屏：面板放右侧、HUD 与顶部按钮下方（顶边 y=172），默认收起
		tune_panel.place(Vector2(size.x - 20.0, 172.0 + tune_panel.panel_size().y))
	if dl_overlay != null:
		dl_overlay.size = size
	if chat != null:
		chat.size = size
	_tick_timer(dt)

func _tick_timer(dt: float) -> void:
	# 定时退出倒计时（省电模式也照常生效）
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
	if _power_saving:
		tune_panel.visible = true
		_refresh_tune()
		return
	tune_panel.visible = not tune_panel.visible
	_refresh_tune()

func _refresh_tune() -> void:
	var on := tune_panel != null and tune_panel.visible
	btn_tune.text = "调音：开" if on else "调音：关"
	btn_tune.add_theme_color_override("font_color", Color(0.92, 0.88, 0.60) if on else Color(0.62, 0.68, 0.76))

func _on_fav() -> void:
	var sc := _scene_path()
	if sc == "":
		return
	FavoritesService.toggle(sc)
	_refresh_fav()

func _refresh_fav() -> void:
	if btn_fav == null:
		return
	var on := FavoritesService.is_fav(_scene_path())
	btn_fav.text = "收藏：★" if on else "收藏：☆"
	btn_fav.add_theme_color_override("font_color", Color(0.98, 0.84, 0.56) if on else Color(0.62, 0.68, 0.76))

func _on_power_pressed() -> void:
	set_power_saving(not _power_saving)

func _on_power_exit() -> void:
	set_power_saving(false)

func _refresh_power() -> void:
	if btn_power == null:
		return
	btn_power.text = "省电：开" if _power_saving else "省电：关"
	btn_power.add_theme_color_override("font_color", Color(0.62, 0.90, 0.72) if _power_saving else Color(0.62, 0.68, 0.76))

func _update_power_sub() -> void:
	if _power_sub == null:
		return
	var t := "只播放声音，画面动画已停止"
	if timer_idx > 0:
		var sec := int(ceil(remain))
		t += "  ·  定时退出 %02d:%02d" % [sec / 60, sec % 60]
	_power_sub.text = t

## 给 touch_pad 用：触点落在调音面板/弹幕输入框上、正在打字、或下载遮罩显示时不触发摇杆
func blocks_touch(pos: Vector2) -> bool:
	if _power_saving:
		return true
	# 顶部功能条区域让给按钮，不触发摇杆
	if top_box != null and top_box.visible and top_box.get_global_rect().grow(6.0).has_point(pos):
		return true
	if LlmService.typing:
		return true
	if _dl_selected or (dl_overlay != null and dl_overlay.visible):
		return true
	if chat != null and chat.has_method("blocks") and bool(chat.blocks(pos)):
		return true
	return tune_panel != null and tune_panel.visible and tune_panel.contains_point(pos)

# ---------- 应用生命周期：切到后台自动进入省电模式，保持后台放音 ----------

func _notification(what: int) -> void:
	if what == Node.NOTIFICATION_APPLICATION_PAUSED:
		_on_app_background()
	elif what == Node.NOTIFICATION_APPLICATION_FOCUS_OUT and OS.has_feature("mobile"):
		_on_app_background()

func _exit_tree() -> void:
	if _power_saving:
		OS.low_processor_usage_mode = _power_prev_low
		OS.low_processor_usage_mode_sleep_usec = _power_prev_sleep
		if DisplayServer.has_method("screen_set_keep_on"):
			DisplayServer.screen_set_keep_on(bool(ProjectSettings.get_setting("display/window/energy_saving/keep_screen_on", true)))

# ---------- 调试：--press:auto / lamp / timer（等同于用鼠标点一下按钮） ----------

func debug_press(which: String) -> void:
	match which:
		"lamp": _on_lamp()
		"auto": _on_auto()
		"timer": _on_timer()
		"tune": _on_tune()
		"fav": _on_fav()
		"power": _on_power_pressed()
		"bg": _on_app_background()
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
		_update_power_sub()
		return
	var sec := int(ceil(remain))
	btn_timer.text = "定时退出 %02d:%02d" % [sec / 60, sec % 60]
	btn_timer.add_theme_color_override("font_color", Color(1.0, 0.66, 0.50))
	_update_power_sub()