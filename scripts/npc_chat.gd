extends Control
## 宠物对话模块（原 AI 弹幕模块，与宠物模块整合为一个功能）
## 玩家在底部输入框发消息，本地组件模型（Qwen3-0.6B，LlmService）生成回复，
## 由场景里的宠物用头顶对话框回复玩家（淡入淡出，见 pet.gd / pet_bubble.gd），不再是弹幕飘过
## 挂在公共 control_bar.gd 上，125 个场景自动生效；输入框区域让给键盘/按钮，其余不挡触摸
## 模型能力：prompt_format = "qwen3"，能读中文，中文直连模型不翻译，
## 回复语言跟随玩家（说中文回中文、说英文回英文），兜底话术分中英两套

const PetData := preload("res://scripts/pet_service.gd")
const BTN_H := 34.0
const MARGIN_X := 24.0
const MARGIN_BOTTOM := 16.0
## 推理模式：模型先写一段 <think> 思考再给正文，输出上限要给思考留够空间
const MAX_TOKENS := 320
## 最近保留几轮对话（每轮一问一答），小模型靠这个才接得住上下文
const HIST_KEEP := 2
## 历史部分的字数预算（n_ctx=1024；推理模式要给思考和回答留 320 token，历史相应收窄）
const HIST_CHAR_BUDGET := 360
## 等模型回复的最长时间（秒）：推理模式比直答慢，60 秒还没出就换本地话术
const AI_WAIT_SEC := 60.0
const PLACEHOLDER := "和宠物说点什么…"

const FALLBACKS_EN := {
	"tired": [
		"You have walked far. Take a slow breath and rest a while.",
		"Let the sound carry you for a moment. You can slow down.",
	],
	"sleep": [
		"Let the gentle noise rock you to sleep. Sweet dreams.",
		"Close your eyes and let your thoughts drift away.",
	],
	"comfort": [
		"I am right here with you. Take your time.",
		"It is okay to feel this way. Be kind to yourself tonight.",
	],
	"hello": [
		"Hi there, welcome to this quiet world.",
		"Hello, I am here with you. Want to listen for a while?",
	],
	"thanks": [
		"You are welcome. I am glad to keep you company.",
		"No need to thank me. I am happy you are here.",
	],
	"pretty": [
		"It is beautiful here, isn't it? Stay a little longer.",
		"You found its loveliest side. Keep this moment.",
	],
	"encourage": [
		"Keep going. You are stronger than you think.",
		"One step at a time. You are doing great.",
	],
	"sound": [
		"Set the volume to where it feels most comfortable.",
		"Every path sounds a little different. Listen slowly.",
	],
	"generic": [
		"Walk slowly. The sound will stay with you.",
		"The night wind is soft. Let your mind rest here.",
		"I am listening. Say a little more if you like.",
		"Step by step, the noise inside grows quieter.",
		"May this quiet sound treat you gently tonight.",
	],
}

## 中文兜底话术：仅"能读中文"的模型（prompt_format=qwen3）+ 玩家说中文时使用
const FALLBACKS_ZH := {
	"tired": [
		"走了这么远，慢一点呼吸，歇一会儿吧。",
		"让声音托着你，今天可以放松一点。",
	],
	"sleep": [
		"让这点声音轻轻摇着你，好好睡一觉。",
		"闭上眼睛，让念头慢慢飘走。",
	],
	"comfort": [
		"我就在这儿陪着你，不用急。",
		"这样难受也没关系，对自己温柔一点。",
	],
	"hello": [
		"你好呀，欢迎来到这个安静的世界。",
		"在的，我陪你听一会儿，好吗？",
	],
	"thanks": [
		"不用谢，能陪着你就好。",
		"不客气，你愿意来我就很高兴。",
	],
	"pretty": [
		"这里确实很美，再多待一会儿吧。",
		"你发现了它最好看的一面，记住这一刻。",
	],
	"encourage": [
		"继续走吧，你比自己以为的更强。",
		"一步一步来，你已经做得很好了。",
	],
	"sound": [
		"把音量调到你觉得最舒服的位置。",
		"每条路的声音都不太一样，慢慢听。",
	],
	"generic": [
		"慢慢走，声音会一直陪着你。",
		"夜里的风很轻，让心在这儿歇一歇。",
		"我在听，想说什么都可以。",
		"一步一步，心里的噪音会安静下来。",
		"愿这点声音今晚对你温柔一点。",
	],
}

var font: SystemFont
var _edit: LineEdit
var _btn: Button
var _input_row: HBoxContainer

var _enabled := false
var _greeted := false
var _user_text := ""
var _model_text := ""  # 实际喂给模型的文本（qwen3 下就是玩家原文）
var _ai_active := false
var _ai_elapsed := 0.0
var _ai_buf := ""
var _ai_token := 0
var _status_hold := 0.0

var _hist: Array = []   # 最近几轮对话：[{"u": 玩家原话, "a": 宠物回复}]

var _last_fallback := ""
var _cry_emitted := false
var _cry_from_ai := false

# “越用越聪明”：上一轮模型回复（供赞/踩与隐式反馈使用）与记忆面板
var _last_turn: Dictionary = {}   # {"u": 喂给模型的玩家原话, "a": 宠物回复, "pet": 宠物 id}
var _like_btn: Button
var _dislike_btn: Button
var _mem_btn: Button
var _mem_panel: PanelContainer
var _mem_label: Label
var _mem_clear_btn: Button
var _mem_open := false
var _mem_clear_armed := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	font = SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei", "Noto Sans CJK SC", "SimHei", "Arial"])

	_build_input_row()
	LlmService.chunk.connect(_on_chunk)
	LlmService.finished.connect(_on_finished)
	LlmService.failed.connect(_on_failed)
	PetService.changed.connect(_on_pet_changed)

	# 宠物模块模式：没下载模型组件（或宠物被关闭）时整个输入行隐藏，不影响正常游戏
	_enabled = _want_enabled()
	visible = _enabled
	# 调试：--chat:你好 自动发一条消息并走完整回复流程
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--chat:") and _enabled:
			_debug_auto_send(a.substr("--chat:".length()))
	# 进场景后宠物先打个招呼
	call_deferred("_greet")

func _want_enabled() -> bool:
	if str(PetService.pet_id) == "":
		return false
	return LlmService.is_component_ready() or bool(PetService.force_show)

func is_enabled() -> bool:
	return _enabled

func set_enabled(on: bool) -> void:
	if _enabled == on:
		return
	_enabled = on
	visible = on
	if not on:
		_close_memory_panel()
		if _edit != null and _edit.has_focus():
			_edit.release_focus()
		LlmService.typing = false
		DisplayServer.virtual_keyboard_hide()
		_ai_token += 1
		if _ai_active:
			_ai_active = false
			LlmService.cancel()
		var pet := _pet()
		if pet != null and pet.has_method("cancel_speech"):
			pet.cancel_speech()
		_set_status("")
	else:
		if not _greeted:
			_greet()

func _on_pet_changed() -> void:
	_hist.clear()
	_last_turn.clear()
	_close_memory_panel()
	var on := _want_enabled()
	set_enabled(on)
	if on:
		_announce()

func _exit_tree() -> void:
	LlmService.typing = false
	if _ai_active:
		_ai_active = false
		LlmService.cancel()

func _build_input_row() -> void:
	_input_row = HBoxContainer.new()
	_input_row.add_theme_constant_override("separation", 8)
	_input_row.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_input_row)

	_edit = LineEdit.new()
	_edit.placeholder_text = PLACEHOLDER
	_edit.max_length = 60
	_edit.custom_minimum_size = Vector2(0.0, BTN_H)
	_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_edit.focus_mode = Control.FOCUS_ALL
	_edit.mouse_default_cursor_shape = Control.CURSOR_IBEAM
	_edit.add_theme_font_override("font", font)
	_edit.add_theme_font_size_override("font_size", 14)
	_edit.add_theme_color_override("font_color", Color(0.92, 0.95, 1.0))
	_edit.add_theme_color_override("font_placeholder_color", Color(0.55, 0.63, 0.74, 0.95))
	_edit.add_theme_color_override("caret_color", Color(0.62, 0.84, 1.0))
	_edit.add_theme_stylebox_override("normal", _sb(Color(0.06, 0.075, 0.10, 0.84), Color(0.24, 0.30, 0.38, 0.90), 10.0, 4.0))
	_edit.add_theme_stylebox_override("focus", _sb(Color(0.07, 0.09, 0.125, 0.92), Color(0.42, 0.72, 0.96, 0.95), 10.0, 4.0))
	_edit.text_submitted.connect(_on_text_submitted)
	_edit.focus_entered.connect(_on_edit_focus)
	_edit.focus_exited.connect(_on_edit_blur)
	_input_row.add_child(_edit)

	_btn = Button.new()
	_btn.text = "发送"
	_btn.focus_mode = Control.FOCUS_NONE
	_btn.custom_minimum_size = Vector2(68.0, BTN_H)
	_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_btn.add_theme_font_override("font", font)
	_btn.add_theme_font_size_override("font_size", 14)
	_btn.add_theme_stylebox_override("normal", _sb(Color(0.10, 0.20, 0.30, 0.86), Color(0.35, 0.62, 0.90, 0.92), 12.0, 4.0))
	_btn.add_theme_stylebox_override("hover", _sb(Color(0.13, 0.26, 0.38, 0.94), Color(0.52, 0.78, 1.0, 0.95), 12.0, 4.0))
	_btn.add_theme_stylebox_override("pressed", _sb(Color(0.16, 0.32, 0.46, 0.96), Color(0.62, 0.86, 1.0), 12.0, 4.0))
	_btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_btn.add_theme_color_override("font_color", Color(0.90, 0.96, 1.0))
	_btn.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	_btn.pressed.connect(_on_send_pressed)
	_input_row.add_child(_btn)

	# 赞 / 踩 / 记：越用越聪明的反馈入口，放在发送按钮左边
	_like_btn = _make_mini_btn("赞", "这句说得好，记下来")
	_like_btn.pressed.connect(_on_like_pressed)
	_input_row.add_child(_like_btn)
	_dislike_btn = _make_mini_btn("踩", "这句不喜欢，以后别这么说")
	_dislike_btn.pressed.connect(_on_dislike_pressed)
	_input_row.add_child(_dislike_btn)
	# 把赞/踩挪到发送按钮前面，保持 [输入框][赞][踩][记][发送] 的顺序
	_input_row.move_child(_like_btn, 1)
	_input_row.move_child(_dislike_btn, 2)
	_mem_btn = _make_mini_btn("记", "看看宠物记住了什么")
	_mem_btn.pressed.connect(_on_mem_pressed)
	_input_row.add_child(_mem_btn)
	_input_row.move_child(_mem_btn, 3)
	_input_row.move_child(_btn, 4)

	_build_memory_panel()

func _make_mini_btn(label: String, tip: String) -> Button:
	var b := Button.new()
	b.text = label
	b.tooltip_text = tip
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(36.0, BTN_H)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", font)
	b.add_theme_font_size_override("font_size", 13)
	b.add_theme_stylebox_override("normal", _sb(Color(0.08, 0.12, 0.17, 0.84), Color(0.28, 0.38, 0.50, 0.90), 6.0, 6.0))
	b.add_theme_stylebox_override("hover", _sb(Color(0.12, 0.20, 0.28, 0.94), Color(0.45, 0.68, 0.92, 0.95), 6.0, 6.0))
	b.add_theme_stylebox_override("pressed", _sb(Color(0.16, 0.30, 0.44, 0.96), Color(0.62, 0.86, 1.0), 6.0, 6.0))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_color_override("font_color", Color(0.80, 0.88, 0.96))
	b.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	b.add_theme_color_override("font_pressed_color", Color(1, 1, 1))
	return b

func _build_memory_panel() -> void:
	_mem_panel = PanelContainer.new()
	_mem_panel.visible = false
	_mem_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.07, 0.10, 0.95)
	sb.border_color = Color(0.30, 0.44, 0.60, 0.90)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 14.0
	sb.content_margin_right = 14.0
	sb.content_margin_top = 10.0
	sb.content_margin_bottom = 10.0
	_mem_panel.add_theme_stylebox_override("panel", sb)
	add_child(_mem_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	_mem_panel.add_child(vb)

	var title := Label.new()
	title.text = "宠物记住的事"
	title.add_theme_font_override("font", font)
	title.add_theme_font_size_override("font_size", 14)
	title.add_theme_color_override("font_color", Color(0.62, 0.84, 1.0))
	vb.add_child(title)

	_mem_label = Label.new()
	_mem_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mem_label.add_theme_font_override("font", font)
	_mem_label.add_theme_font_size_override("font_size", 13)
	_mem_label.add_theme_color_override("font_color", Color(0.86, 0.90, 0.96))
	vb.add_child(_mem_label)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	vb.add_child(row)
	_mem_clear_btn = _make_mini_btn("清空记忆", "点两次清空宠物记住的全部内容")
	_mem_clear_btn.custom_minimum_size = Vector2(92.0, BTN_H)
	_mem_clear_btn.pressed.connect(_on_mem_clear_pressed)
	row.add_child(_mem_clear_btn)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(spacer)
	var close_btn := _make_mini_btn("关闭", "")
	close_btn.custom_minimum_size = Vector2(56.0, BTN_H)
	close_btn.pressed.connect(_on_mem_close_pressed)
	row.add_child(close_btn)

func _sb(bg: Color, border: Color, mlr: float, radius: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(radius)
	s.content_margin_left = mlr
	s.content_margin_right = mlr
	s.content_margin_top = 4.0
	s.content_margin_bottom = 4.0
	return s

func _process(dt: float) -> void:
	if not _enabled:
		return
	_layout_row()
	# 生成超时兜底：模型/线程异常卡住时不让玩家一直等，超时后改用本地话术
	if _ai_active:
		_ai_elapsed += dt
		if _ai_elapsed > AI_WAIT_SEC:
			_ai_active = false
			LlmService.cancel()
			LlmService._log("生成超时（>%ds），改用本地话术" % int(AI_WAIT_SEC))
			_finish_with_fallback(_user_text, "超时")
	if _status_hold > 0.0:
		_status_hold -= dt
		if _status_hold <= 0.0 and not _ai_active:
			_set_status("")
	if _mem_clear_armed > 0.0:
		_mem_clear_armed -= dt
		if _mem_clear_armed <= 0.0 and _mem_clear_btn != null:
			_mem_clear_btn.text = "清空记忆"

func _layout_row() -> void:
	var w := clampf(size.x * 0.40, 320.0, 520.0)
	# 窄屏时别压住左边那排功能按钮
	w = minf(w, maxf(260.0, size.x - 700.0))
	# 手机端软键盘弹出后把输入框顶到键盘上方，避免输入时看不见自己打的字
	var kb := 0.0
	if LlmService.typing:
		kb = float(DisplayServer.virtual_keyboard_get_height())
		# 键盘高度是屏幕物理像素，换算成 Control 所在画布坐标
		var screen_h := float(DisplayServer.window_get_size().y)
		if screen_h > 0.0 and size.y > 0.0 and absf(screen_h - size.y) > 1.0:
			kb *= size.y / screen_h
	var y := maxf(8.0, size.y - MARGIN_BOTTOM - BTN_H - kb)
	# 键盘上方右侧被调音面板占着，输入行临时挪到左侧空白处，避免被面板挡住
	var x := MARGIN_X if kb > 0.0 else size.x - MARGIN_X - w
	_input_row.size = Vector2(w, BTN_H)
	_input_row.position = Vector2(x, y)
	# 记忆面板贴着输入行上方，宽度跟输入行一致
	if _mem_panel != null and _mem_open:
		_mem_label.custom_minimum_size = Vector2(maxf(180.0, w - 32.0), 0.0)
		_mem_panel.size.x = w
		var h := _mem_panel.get_combined_minimum_size().y
		_mem_panel.size = Vector2(w, h)
		_mem_panel.position = Vector2(x, maxf(8.0, y - h - 8.0))

## 给 touch_pad / control_bar 判断触点是否落在输入框/发送按钮/记忆面板上
func blocks(pos: Vector2) -> bool:
	if not _enabled or _input_row == null:
		return false
	if _mem_panel != null and _mem_open and _mem_panel.get_global_rect().has_point(pos):
		return true
	return _input_row.get_global_rect().grow(4.0).has_point(pos)

func _on_edit_focus() -> void:
	if _enabled:
		LlmService.typing = true

func _on_edit_blur() -> void:
	LlmService.typing = false

func _input(event: InputEvent) -> void:
	# 手机端：点输入框以外的地方收起键盘并释放焦点（这一次触摸继续交给摇杆/按钮）
	if not _enabled or not LlmService.typing:
		return
	if event is InputEventScreenTouch and event.pressed:
		if _input_row != null and not _input_row.get_global_rect().grow(6.0).has_point(event.position):
			if _edit != null:
				_edit.release_focus()
			LlmService.typing = false
			DisplayServer.virtual_keyboard_hide()
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		if _edit != null:
			_edit.release_focus()
		LlmService.typing = false
		DisplayServer.virtual_keyboard_hide()
		get_viewport().set_input_as_handled()

func _on_send_pressed() -> void:
	_submit()

func _on_text_submitted(_t: String) -> void:
	_submit()

func _submit() -> void:
	if _edit == null:
		return
	var text := _edit.text.strip_edges()
	if text == "":
		return
	_edit.clear()
	_edit.release_focus()
	LlmService.typing = false
	DisplayServer.virtual_keyboard_hide()
	_send_text(text)

func _send_text(text: String) -> void:
	# 先把这句话当作对上一轮回复的反馈（明显在夸就记下，明显在嫌就不再这么说）
	_eval_implicit_feedback(text)
	_user_text = text
	_model_text = ""
	_cry_emitted = false
	_cry_from_ai = false
	# 上一轮还在生成就先停掉，按最新一条消息回复
	if LlmService.is_busy():
		LlmService.cancel()
	_ai_token += 1
	_ai_active = false
	_ai_elapsed = 0.0
	_ai_buf = ""
	# 中文消息原样直连模型，不做翻译
	var raw := _clean_input(text)
	if raw == "":
		_set_status("")
		return
	# 先从玩家这句话里记下值得长期保存的信息（称呼 / 喜欢 / 讨厌 / “记住…”）
	MemoryService.observe_user(raw, str(PetService.pet_id))
	_start_generation(raw, text)

func _start_generation(model_input: String, original_text: String) -> void:
	_user_text = original_text
	_model_text = model_input
	_ai_active = true
	_ai_elapsed = 0.0
	_ai_buf = ""
	_set_status("宠物正在想…", AI_WAIT_SEC)
	var pet := _pet()
	if pet != null and pet.has_method("chat_reset"):
		pet.chat_reset()
	var prompt := _build_prompt(model_input)
	if "--debug-llm" in OS.get_cmdline_user_args():
		print("[chat] 发送给模型：%s" % model_input)
	var ok := LlmService.start(prompt, MAX_TOKENS, 0.7, 0.9, 40, 1.12)
	# start 失败时 LlmService 已同步发出 failed 信号并走过 _on_failed 兜底，这里不要重复回复
	if not ok and _ai_active:
		_finish_with_fallback(original_text, "启动失败")

func _build_prompt(user_text: String) -> String:
	var short_title := PetService.scene_title_for(_scene_path()).split("·")[0].strip_edges()
	# 场景标题、玩家原话都原样喂进去，不做翻译
	if short_title == "":
		short_title = "白噪音"
	var info: Dictionary = PetData.PETS.get(str(PetService.pet_id), PetData.PETS["dog"])
	var pname := str(info.get("name", "宠物"))
	# 越用越聪明：取与这句话相关的记忆 + 最多一条优质回复示例（仅中文输入注入）
	var mem: Dictionary = {"note": "", "ex_u": "", "ex_a": ""}
	if _has_chinese(user_text):
		mem = MemoryService.recall(user_text, str(PetService.pet_id))
	# 0.6B 小模型的回复语言主要跟着 system 提示词的语言走，不跟着玩家输入走：
	# 英文 system + 中文提问 会回英文，所以按输入语种切换 system，语言才对得上
	var sys_prompt := ""
	var user_part := ""
	if _has_chinese(user_text):
		sys_prompt = (
			str(info.get("prompt_zh", "你是白噪音小游戏里陪着玩家的宠物"))
			+ "。用中文说一句话，10 到 16 个字，像人随口应的一句。"
			+ "就着玩家刚说的那件事回应，别用比喻，别描写景色，别喊口号，别复述玩家的话，"
			+ "别加引号，别自称名字，别用表情符号。"
			+ "不要用这些套话：愿你…／希望你能…／记住这一刻／相信你／你很勇敢／路还很长／一切都会好起来。"
		)
		# 叫声规则：由模型根据玩家这句话的内容决定叫不叫；想叫就在回复开头写出叫声词
		var cry_rule := str(info.get("cry_rule", ""))
		if cry_rule != "":
			sys_prompt += "\n规则：" + cry_rule + "\n"
			var examples = info.get("cry_examples", [])
			if typeof(examples) == TYPE_ARRAY:
				var idx := 1
				for ex in examples:
					if typeof(ex) == TYPE_ARRAY and ex.size() >= 2:
						sys_prompt += "例%d 玩家：%s → %s\n" % [idx, str(ex[0]), str(ex[1])]
						idx += 1
		var note := str(mem.get("note", ""))
		if note != "":
			sys_prompt += "\n下面“你记得”里是玩家以前告诉过你的事：能对上就顺着用（是称呼就直接叫出名字，是喜欢、讨厌或过敏的事就顺着提一句），别忽略，也别生硬复述。"
			user_part = "场景：" + short_title + "\n你记得：" + note + "\n玩家对" + pname + "说：" + user_text
		else:
			user_part = "场景：" + short_title + "\n玩家对" + pname + "说：" + user_text
	else:
		sys_prompt = (
			str(info.get("prompt_en", "You are a gentle pet in a white noise game, walking with the player."))
			+ " Reply with one short warm English sentence of 8 to 14 words, answering the thing the player just said. "
			+ "Stay in character. No metaphors about the scenery, no slogans, no quotes, no name, no emoji. "
			+ "Do not repeat the player's words. "
			+ "Avoid stock phrases like 'may your night be gentle', 'remember this moment', 'stay strong', 'you are brave', 'everything will be fine'."
		)
		var en_rule := str(info.get("cry_rule_en", ""))
		if en_rule != "":
			sys_prompt += " Sound rule: " + en_rule + " If you call, start with '" + str(info.get("cry_word_en", "")) + "' then your sentence."
		user_part = "Scene: " + short_title + "\nPlayer says to the " + str(info.get("name_en", "pet")) + ": " + user_text
	var ex_u := str(mem.get("ex_u", ""))
	var ex_a := str(mem.get("ex_a", ""))
	if ex_u != "" and ex_a != "":
		sys_prompt += "\n下面先放一轮以前玩家夸过的对话，只学它的语气和长短，别照抄原句。"
	# Qwen3 官方 ChatML 模板；assistant 后不预填空 think 块 = 开启思考模式（enable_thinking=true）
	var out := "<|im_start|>system\n" + sys_prompt + "<|im_end|>\n"
	# 优质回复示例：把玩家赞过的一问一答放在历史最前面，让 0.6B 照着那个口吻和长度说
	if ex_u != "" and ex_a != "":
		out += ("<|im_start|>user\n场景：" + short_title + "\n玩家对" + pname + "说：" + ex_u + "<|im_end|>\n"
			+ "<|im_start|>assistant\n" + ex_a + "<|im_end|>\n")
	# 最近几轮对话：按字数预算从新到旧取，超了就丢最老的，保证当前提问一定塞得进 1024 上下文
	if _hist.size() > 0:
		var hist_block := ""
		var budget := HIST_CHAR_BUDGET
		var i := _hist.size() - 1
		var rounds := 0
		while i >= 0 and rounds < HIST_KEEP:
			var h: Dictionary = _hist[i]
			var hu := str(h.get("u", ""))
			var ha := str(h.get("a", ""))
			if hu == "" or ha == "":
				i -= 1
				continue
			var cost := hu.length() + ha.length() + 48
			if cost > budget:
				break
			budget -= cost
			if _has_chinese(hu):
				hist_block = ("<|im_start|>user\n场景：" + short_title + "\n玩家对" + pname + "说：" + hu + "<|im_end|>\n"
					+ "<|im_start|>assistant\n" + ha + "<|im_end|>\n") + hist_block
			else:
				hist_block = ("<|im_start|>user\nScene: " + short_title + "\nPlayer says to the " + str(info.get("name_en", "pet")) + ": " + hu + "<|im_end|>\n"
					+ "<|im_start|>assistant\n" + ha + "<|im_end|>\n") + hist_block
			rounds += 1
			i -= 1
		out += hist_block
	# 推理模式：只写到 assistant 开头，让模型自己先输出 <think>…</think> 再回答
	out += "<|im_start|>user\n" + user_part + "<|im_end|>\n<|im_start|>assistant\n"
	return out

## 记一轮对话；只保留最近 HIST_KEEP 轮，避免提示词无限长
func _push_history(user_text: String, reply: String) -> void:
	if user_text.strip_edges() == "" or reply.strip_edges() == "":
		return
	_hist.append({"u": user_text.strip_edges(), "a": reply.strip_edges()})
	while _hist.size() > HIST_KEEP:
		_hist.pop_front()

func _on_chunk(text: String) -> void:
	if not _enabled or not _ai_active or text == "":
		return
	_ai_buf += text
	# 推理模式下先出来的 <think>…</think> 只给模型自己用：思考没结束前气泡不显示任何东西
	var vis := _visible_text(_ai_buf)
	if vis == "":
		return
	_check_ai_cry(vis)
	# 不限语种，只挡控制符与对话模板标记（只看正文，思考内容里出现这些字符不影响）
	for i in vis.length():
		if vis.unicode_at(i) < 32:
			return
	if vis.contains("<|") or vis.contains("im_start") or vis.contains("im_end"):
		return
	var pet := _pet()
	if pet != null and pet.has_method("chat_stream"):
		pet.chat_stream(vis.strip_edges())

func _on_finished(text: String) -> void:
	if not _enabled or not _ai_active or text == "":
		return
	# 思考块只用于模型自己推理，最终回复只取 </think> 后面的正文
	var raw_text := text.strip_edges()
	_check_ai_cry(_visible_text(raw_text))
	var final_text := _normalize_reply(_visible_text(raw_text).strip_edges())
	_ai_active = false
	_set_status("")
	if _is_valid_reply(final_text, _model_text) and not MemoryService.is_bad_reply(final_text):
		_push_history(_model_text, final_text)
		_last_turn = {"u": _model_text, "a": final_text, "pet": str(PetService.pet_id)}
		LlmService._log("模型回复通过校验：%s" % final_text)
		if "--debug-llm" in OS.get_cmdline_user_args():
			print("[chat] 模型回复：%s" % final_text)
		var pet := _pet()
		if pet != null and pet.has_method("chat_finish"):
			pet.chat_finish(final_text)
	else:
		LlmService._log("模型回复未通过校验：%s（改用本地话术）" % final_text)
		if "--debug-llm" in OS.get_cmdline_user_args():
			print("[chat] 模型回复未通过校验（%s），使用本地话术兜底" % final_text)
		_finish_with_fallback(_user_text, "校验未通过")

func _on_failed(reason: String) -> void:
	if not _enabled or not _ai_active:
		return
	_ai_active = false
	LlmService._log("模型调用失败：%s（改用本地话术）" % reason)
	if "--debug-llm" in OS.get_cmdline_user_args():
		print("[chat] 模型失败：%s" % reason)
	_finish_with_fallback(_user_text, reason)

func _finish_with_fallback(text: String, _reason: String) -> void:
	_ai_active = false
	_hist.clear()
	# 兜底话术不是模型说的，不参与赞/踩
	_last_turn.clear()
	if not _cry_emitted and (_cry_from_ai or _fallback_wants_cry(text)):
		_emit_cry()
	var reply := _pick_fallback(text)
	var pet := _pet()
	if pet != null and pet.has_method("chat_finish"):
		pet.chat_finish(reply)
	_set_status("")

## 回复质量校验：不限语种，只挡复读、模板标记、照抄提示词、连字乱码、残缺标点
func _is_valid_reply(s: String, user_text: String) -> bool:
	return _is_valid_reply_any(s, user_text)

func _clean_input(text: String) -> String:
	var s := ""
	for i in text.length():
		var c := text.unicode_at(i)
		if c == 9 or c == 10 or c == 13:
			s += " "
		elif c >= 32:
			s += char(c)
	s = _collapse_same_punct(s)
	if s.length() > 120:
		s = s.substr(0, 120)
	return s.strip_edges()

## 连续同一个标点（「，，，，」「。。。」「????」）只留一个，避免异常符号把模型带偏
func _collapse_same_punct(s: String) -> String:
	var out := ""
	var prev := -1
	var run := 0
	for i in s.length():
		var c := s.unicode_at(i)
		var is_p := _is_punct_char(c)
		if is_p and c == prev:
			run += 1
			if run > 1:
				continue
		else:
			run = 1 if is_p else 0
		out += char(c)
		prev = c
	return out

## 中英文标点判定
func _is_punct_char(c: int) -> bool:
	if c >= 33 and c <= 126:
		return not ((c >= 48 and c <= 57) or (c >= 65 and c <= 90) or (c >= 97 and c <= 122))
	return c in [0x3002, 0xff0c, 0x3001, 0xff1b, 0xff1a, 0xff01, 0xff1f, 0x2026, 0x2014, 0xff5e, 0x00b7,
		0x300c, 0x300d, 0x300e, 0x300f, 0x201c, 0x201d, 0x2018, 0x2019]

## 多语言回复校验：不限语种，只挡复读、模板标记、照抄提示词、连字乱码、残缺标点
func _is_valid_reply_any(s: String, user_text: String) -> bool:
	if s.length() < 2 or s.length() > 96:
		return false
	var lower := s.to_lower().strip_edges()
	var u_lower := user_text.to_lower().strip_edges()
	if u_lower != "" and lower == u_lower:
		return false
	if lower.contains("<|") or lower.contains("<think") or lower.contains("im_start") or lower.contains("im_end"):
		return false
	for label in ["user:", "user：", "player:", "player：", "guide:", "guide：", "assistant:", "assistant：",
			"用户：", "用户:", "玩家：", "玩家:", "向导：", "向导:", "助手：", "助手:", "场景：", "场景:",
			"小狗：", "小狗:", "小猫：", "小猫:", "小猪：", "小猪:", "小鹿：", "小鹿:"]:
		if lower.begins_with(str(label).to_lower()):
			return false
	if s.ends_with("：") or s.ends_with(":") or s.ends_with("，") or s.ends_with(","):
		return false
	var han := 0
	var letters := 0
	var run := 1
	var prev := -1
	for i in s.length():
		var c := s.unicode_at(i)
		if c >= 0x4e00 and c <= 0x9fff:
			han += 1
		elif (c >= 65 and c <= 90) or (c >= 97 and c <= 122):
			letters += 1
		if c == prev:
			run += 1
			if run >= 4:
				return false  # 同一个字/符号连刷 4 次以上，基本是退化输出
		else:
			run = 1
		prev = c
	# 至少要有 2 个汉字或 2 个英文字母，纯标点/纯符号判废
	if han < 2 and letters < 2:
		return false
	return true

## 多语言回复规范化：保留中文，去掉控制符与模板标记，合并重复标点
func _normalize_reply_any(s: String) -> String:
	var out := ""
	for i in s.length():
		var c := s.unicode_at(i)
		if c < 32:
			if c == 9 or c == 10 or c == 13:
				out += " "
			continue
		out += char(c)
	out = out.replace("<|im_start|>", "").replace("<|im_end|>", "")
	out = out.replace("<think>", "").replace("</think>", "")
	return _collapse_same_punct(out).strip_edges()

func _has_chinese(text: String) -> bool:
	for i in text.length():
		var c := text.unicode_at(i)
		if (c >= 0x4e00 and c <= 0x9fff) or (c >= 0x3400 and c <= 0x4dbf):
			return true
	return false

func _normalize_reply(s: String) -> String:
	return _normalize_reply_any(s)

## 本地兜底话术：玩家说中文用中文话术，说英文用英文话术
func _pick_fallback(user_text: String) -> String:
	var key := _fallback_key(user_text)
	if key == "generic" and _model_text != "" and _model_text != user_text:
		key = _fallback_key(_model_text)
	var src: Dictionary = FALLBACKS_ZH if _has_chinese(user_text) else FALLBACKS_EN
	var pool: Array = src.get(key, src["generic"])
	var line := ""
	for attempt in 4:
		var cand: String = str(pool[randi() % pool.size()])
		if cand != _last_fallback:
			line = cand
			break
	if line == "":
		line = str(pool[0])
	_last_fallback = line
	return line

func _fallback_key(user_text: String) -> String:
	var key := "generic"
	var t := user_text.to_lower()
	if _has_word(t, ["tired", "sleepy", "exhausted", "weary", "rest", "tiring"]):
		key = "tired"
	elif _has_word(t, ["sleep", "insomnia", "night", "dream", "bed", "awake"]):
		key = "sleep"
	elif _has_word(t, ["sad", "worry", "worried", "anxious", "anxiety", "stress", "stressed", "afraid", "scared", "lonely", "cry", "upset", "lost"]):
		key = "comfort"
	elif _has_word(t, ["hello", "hi", "hey", "morning", "evening", "there"]):
		key = "hello"
	elif _has_word(t, ["thank", "thanks", "thx"]):
		key = "thanks"
	elif _has_word(t, ["beautiful", "pretty", "nice", "love", "like", "amazing", "lovely", "cool"]):
		key = "pretty"
	elif _has_word(t, ["exam", "work", "try", "hard", "cheer", "encourage", "fighting"]) or t.contains("keep going"):
		key = "encourage"
	elif _has_word(t, ["sound", "music", "audio", "listen", "volume", "preset", "noise", "song"]):
		key = "sound"
	elif _has_any(t, ["累", "困", "疲", "辛苦", "乏"]):
		key = "tired"
	elif _has_any(t, ["睡", "失眠", "晚安", "夜", "梦"]):
		key = "sleep"
	elif _has_any(t, ["难过", "伤心", "害怕", "怕", "焦虑", "烦", "压力", "哭", "孤单", "孤独"]):
		key = "comfort"
	elif _has_any(t, ["你好", "嗨", "在吗", "哈喽"]):
		key = "hello"
	elif _has_any(t, ["谢谢", "感谢", "多谢"]):
		key = "thanks"
	elif _has_any(t, ["好看", "漂亮", "美", "喜欢", "好听"]):
		key = "pretty"
	elif _has_any(t, ["加油", "考试", "工作", "努力", "坚持", "打气"]):
		key = "encourage"
	elif _has_any(t, ["声音", "音乐", "听", "预设", "调音", "音量", "白噪音"]):
		key = "sound"
	return key

func _has_any(text: String, words: Array) -> bool:
	var lower := text.to_lower()
	for w in words:
		if lower.contains(str(w)):
			return true
	return false

## 英文按整词匹配，避免 hi 命中 this / which 之类
func _has_word(text_lower: String, words: Array) -> bool:
	var cleaned := ""
	for i in text_lower.length():
		var c := text_lower.unicode_at(i)
		if (c >= 97 and c <= 122) or (c >= 48 and c <= 57) or c == 39:
			cleaned += char(c)
		else:
			cleaned += " "
	var tokens := cleaned.split(" ", false)
	for w in words:
		if tokens.has(str(w).to_lower()):
			return true
	return false

## 当前场景里的宠物节点（由 control_bar.gd 创建，加入 "pet" 组）
func _pet() -> Node:
	if not is_inside_tree():
		return null
	var n := get_tree().get_first_node_in_group("pet")
	if n != null and is_instance_valid(n):
		return n
	return null

func _scene_path() -> String:
	var sc := get_tree().current_scene
	if sc != null:
		return sc.scene_file_path
	return ""

## 进场景后宠物打个招呼（头顶气泡，淡入淡出）
func _greet() -> void:
	if not _enabled or _greeted:
		return
	_greeted = true
	_hist.clear()
	await get_tree().create_timer(1.0).timeout
	if not is_inside_tree() or not _enabled:
		return
	_announce()

func _announce() -> void:
	var pet := _pet()
	if pet == null or not pet.has_method("say") or not _enabled:
		return
	if pet.has_method("is_speaking") and bool(pet.is_speaking()):
		return
	var info: Dictionary = PetData.PETS.get(str(PetService.pet_id), {})
	var msg := str(info.get("greet", "你好呀，有什么想说的吗？"))
	if "--debug-llm" in OS.get_cmdline_user_args():
		print("[chat] 场景标题：%s，宠物：%s" % [PetService.scene_title_for(_scene_path()), str(PetService.pet_id)])
	pet.say(msg)

func _debug_auto_send(text: String) -> void:
	await get_tree().create_timer(1.0).timeout
	if not is_inside_tree() or not _enabled:
		return
	if _edit != null:
		_edit.text = text
	_submit()

func _set_status(text: String, hold: float = 0.0) -> void:
	_status_hold = hold
	if _edit != null:
		_edit.placeholder_text = text if text != "" else PLACEHOLDER
	if _btn != null:
		_btn.text = "…" if text != "" else "发送"

# ---------- 越用越聪明：赞 / 踩 / 记忆面板 ----------

func _on_like_pressed() -> void:
	if _last_turn.is_empty():
		_set_status("先和宠物聊一句吧", 2.0)
		return
	MemoryService.like(str(_last_turn.get("u", "")), str(_last_turn.get("a", "")), str(_last_turn.get("pet", "")))
	_last_turn["rated"] = 1
	_set_status("记住这句了", 2.0)

func _on_dislike_pressed() -> void:
	if _last_turn.is_empty():
		_set_status("先和宠物聊一句吧", 2.0)
		return
	MemoryService.dislike(str(_last_turn.get("u", "")), str(_last_turn.get("a", "")), str(_last_turn.get("pet", "")))
	_last_turn["rated"] = -1
	_set_status("好，以后不这么说", 2.0)

## 玩家下一句话如果是明显在夸 / 在嫌，就当作对上一轮回复的隐式反馈（手动赞踩过的不重复计）
func _eval_implicit_feedback(text: String) -> void:
	if _last_turn.is_empty():
		return
	if int(_last_turn.get("rated", 0)) != 0:
		return
	var u := str(_last_turn.get("u", ""))
	var a := str(_last_turn.get("a", ""))
	var pet := str(_last_turn.get("pet", ""))
	if MemoryService.is_negative_feedback(text):
		MemoryService.dislike(u, a, pet)
		_last_turn["rated"] = -1
	elif MemoryService.is_positive_feedback(text):
		MemoryService.like(u, a, pet)
		_last_turn["rated"] = 1

func _on_mem_pressed() -> void:
	if _mem_open:
		_close_memory_panel()
	else:
		_mem_open = true
		_refresh_memory_panel()

func _refresh_memory_panel() -> void:
	if _mem_panel == null:
		return
	_mem_label.text = MemoryService.summary()
	_mem_panel.visible = _mem_open
	_mem_clear_armed = 0.0
	if _mem_clear_btn != null:
		_mem_clear_btn.text = "清空记忆"

func _close_memory_panel() -> void:
	_mem_open = false
	_mem_clear_armed = 0.0
	if _mem_panel != null:
		_mem_panel.visible = false
	if _mem_clear_btn != null:
		_mem_clear_btn.text = "清空记忆"

func _on_mem_clear_pressed() -> void:
	if _mem_clear_armed <= 0.0:
		# 第一次点先变成确认态，3 秒内再点一次才真的清空
		_mem_clear_armed = 3.0
		if _mem_clear_btn != null:
			_mem_clear_btn.text = "再点一次清空"
		return
	_mem_clear_armed = 0.0
	MemoryService.clear_all()
	_last_turn.erase("rated")
	_refresh_memory_panel()
	_set_status("都忘掉了", 2.0)

func _on_mem_close_pressed() -> void:
	_close_memory_panel()

# ---------- 宠物叫声：AI 决定是否叫 + 真实录音回放 ----------

## 去掉模型输出里的思考块，只保留玩家能看到/用于判定的正文
func _visible_text(text: String) -> String:
	var close_tag := "<" + "/think>"
	var pos := text.rfind(close_tag)
	if pos >= 0:
		return text.substr(pos + close_tag.length())
	var t := text.strip_edges()
	# 思考块还没结束（含刚流出的半个 "<thi…"）都算不可见
	if t.begins_with("<"):
		return ""
	return text

## 模型回复开头是否带了该宠物的叫声词（如 汪！/喵～/哼唧！/呦呦～）
func _starts_with_cry(text: String, info: Dictionary) -> bool:
	var starts = info.get("cry_starts", [])
	if typeof(starts) != TYPE_ARRAY:
		return false
	var s := _trim_lead_deco(text).to_lower()
	if s == "":
		return false
	for w in starts:
		var ws := str(w).to_lower()
		if ws != "" and s.begins_with(ws):
			return true
	return false

func _trim_lead_deco(text: String) -> String:
	var s := text.strip_edges()
	while s.length() > 0:
		var c := s.unicode_at(0)
		var ch := s.substr(0, 1)
		if c <= 32 or c == 0x3000 or ch in ["“", "”", "\"", "'", "‘", "’", "「", "」", "『", "』", "【", "】", "(", ")", "（", "）", "[", "]", "，", "。", "！", "？", ",", ".", "!", "?", ":", "：", ";", "；", "~", "～", "-", "—", "…"]:
			s = s.substr(1)
		else:
			break
	return s

func _check_ai_cry(visible_text: String) -> void:
	if _cry_emitted or not _enabled:
		return
	var info: Dictionary = PetData.PETS.get(str(PetService.pet_id), {})
	if _starts_with_cry(visible_text, info):
		_cry_from_ai = true
		_cry_emitted = true
		if "--debug-pet" in OS.get_cmdline_user_args():
			print("[chat] AI 决定让%s叫一声" % str(info.get("name", "宠物")))
		_emit_cry()

func _emit_cry() -> void:
	var pet := _pet()
	if pet != null and pet.has_method("play_cry"):
		pet.play_cry()

## 模型不可用/回复校验失败时的本地兜底：玩家明确让它叫，或命中各自的叫点关键词
func _fallback_wants_cry(user_text: String) -> bool:
	var t := user_text.to_lower()
	if _has_any(t, ["叫一声", "叫一下", "叫叫", "来一声", "学叫", "叫声", "汪", "喵", "哼唧", "呦"]):
		return true
	if _has_any(t, ["累", "困", "难过", "伤心", "失眠", "压力", "哭", "烦", "害怕", "孤单"]):
		return false
	match str(PetService.pet_id):
		"dog":
			return _has_any(t, ["小狗", "你好", "嗨", "哈喽", "在吗", "早安", "早上好", "晚上好", "晚安", "谢谢", "可爱", "乖", "棒", "开心", "高兴", "喜欢"]) \
				or _has_word(t, ["hi", "hello", "hey", "good", "great", "happy", "thanks", "thank"])
		"cat":
			return _has_any(t, ["可爱", "乖", "漂亮", "好看", "喜欢", "爱你", "在吗"]) \
				or _has_word(t, ["cute", "pretty", "love", "like", "meow"])
		"pig":
			return _has_any(t, ["吃", "饿", "饭", "零食", "夜宵", "好吃", "肚子"]) \
				or _has_word(t, ["eat", "food", "hungry", "snack", "dinner", "lunch"])
		"deer":
			return _has_any(t, ["你好", "嗨", "在吗", "谢谢", "晚安", "再见", "早安", "早上好", "辛苦"]) \
				or _has_word(t, ["hello", "hi", "hey", "thanks", "thank", "goodnight", "bye", "morning"])
	return false
