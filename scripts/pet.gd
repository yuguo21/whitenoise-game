extends Node2D
## 场景宠物（小狗 / 小猫 / 小猪 / 小鹿）：由 control_bar.gd 自动挂到每个场景根节点，全部 125 个场景生效
## 宠物模块（本地模型组件）就绪后出现：
##   · 用户在底部输入框发消息，宠物用头顶对话框回复（淡入淡出，流式刷新），不再是弹幕
##   · 每只宠物按自己的间隔（小狗 15 / 小猫 30 / 小猪 45 / 小鹿 60 分钟）主动说一句话提醒玩家
##   · 行为习性各不相同，全部代码绘制（参考玩家/影子的画法）

const PetData := preload("res://scripts/pet_service.gd")
const BubbleScript := preload("res://scripts/pet_bubble.gd")
const AmbientScript := preload("res://scripts/ambient_say.gd")
const HEAD_Y := {"dog": -37.0, "cat": -29.0, "pig": -30.0, "deer": -72.0}
const NEAR_FOR_BUBBLE := 380.0
const DOG_RANGE := 140.0
const CAT_RANGE := 120.0
const PIG_RANGE := 320.0
const PIG_FAR := 360.0
const DEER_BOW_DIST := 118.0

var host: Node = null
var player: Node2D = null
var kind := "dog"
var bubble: Node2D = null
var _voice: AudioStreamPlayer = null
var _amb: Node = null

# 位置与姿态
var facing := 1.0
var phase := 0.0
var t := 0.0
var move_amt := 0.0
var state := "idle"
var state_t := 0.0
var target_x := 0.0
var _last_player_x := 0.0
var _player_moved_t := 0.0
var _spawned := false
var _moved := false
var _retarget_t := 0.0
var _alert_t := 0.0
var _bow_cd := 0.0

# 平滑后的姿态参数（供 _draw 使用）
var _sniff := 0.0
var _scan := 0.0
var _bow := 0.0
var _lying := 0.0
var _dim := 1.0
var _prance := 0.0
var _run := 0.0
# 本帧目标值
var _t_sniff := 0.0
var _t_scan := 0.0
var _t_bow := 0.0
var _t_lying := 0.0
var _t_dim := 1.0
var _t_prance := 0.0
var _t_run := 0.0

# 头顶气泡说话状态
var _msg_stream := false
var _msg_wait := false
var _msg_text := ""
var _msg_wait_t := 0.0

func _ready() -> void:
	add_to_group("pet")
	z_index = 1
	bubble = Node2D.new()
	bubble.set_script(BubbleScript)
	add_child(bubble)
	bubble.position = Vector2(0.0, float(HEAD_Y.get(kind, -36.0)))
	_voice = AudioStreamPlayer.new()
	_voice.name = "Voice"
	_voice.bus = "Master"
	add_child(_voice)
	PetService.changed.connect(_on_service_changed)
	PetService.remind_due.connect(_on_remind_due)
	_apply_kind(str(PetService.pet_id) if str(PetService.pet_id) != "" else "dog")
	visible = _active()
	call_deferred("_maybe_due")

func _active() -> bool:
	if str(PetService.pet_id) == "":
		return false
	return LlmService.is_component_ready() or bool(PetService.force_show)

func _apply_kind(id: String) -> void:
	kind = id if PetData.PETS.has(id) else "dog"
	_load_voice(kind)
	z_index = 0 if kind == "cat" else 1        # 小猫躲在背景一侧（玩家身后）观察
	if bubble != null:
		bubble.position = Vector2(0.0, float(HEAD_Y.get(kind, -36.0)))
		bubble.hide_now()
	state = "idle"
	state_t = 0.0
	target_x = 0.0
	phase = 0.0
	move_amt = 0.0
	_sniff = 0.0
	_scan = 0.0
	_bow = 0.0
	_lying = 0.0
	_dim = 1.0
	_prance = 0.0
	_run = 0.0
	_bow_cd = 0.0
	_alert_t = 0.0
	_retarget_t = 0.0
	_msg_stream = false
	_msg_wait = false
	_msg_text = ""
	_msg_wait_t = 0.0
	_spawned = false

func _on_service_changed() -> void:
	var pid := str(PetService.pet_id)
	if pid != "" and pid != kind:
		_apply_kind(pid)
	var on := _active()
	visible = on
	if not on and bubble != null:
		bubble.hide_now()

## 加载当前宠物的真实叫声（四种宠物各一段 mp3，随包打进 APK）
func _load_voice(id: String) -> void:
	if _voice == null:
		return
	_voice.stop()
	var path := "res://assets/pet/%s.mp3" % id
	var st: AudioStream = null
	if ResourceLoader.exists(path):
		var res = load(path)
		if res is AudioStream:
			st = res
	# 开发环境尚未走资源导入时直接按文件读
	if st == null and FileAccess.file_exists(path):
		var mp3 := AudioStreamMP3.new()
		mp3.data = FileAccess.get_file_as_bytes(path)
		st = mp3
	_voice.stream = st
	var info: Dictionary = PetData.PETS.get(id, {})
	_voice.volume_db = float(info.get("cry_db", 0.0))

## 让宠物真实地叫一声：玩家发消息时由 AI 根据内容决定是否调用；定时提醒到点也一定调用
func play_cry() -> void:
	if not _active() or _voice == null or _voice.stream == null:
		return
	_voice.stop()
	_voice.play()
	if "--debug-pet" in OS.get_cmdline_user_args():
		print("[pet] 叫声触发：%s" % kind)

func _min_x() -> float:
	if player == null:
		return 0.0
	return float(player.min_x) + 18.0

func _max_x() -> float:
	if player == null:
		return 0.0
	return float(player.max_x) - 18.0

func _near_player() -> bool:
	return player != null and absf(player.position.x - position.x) <= NEAR_FOR_BUBBLE

# ---------- 说话（头顶气泡） ----------

## 用户发消息、模型开始思考：先清掉旧气泡显示“…”，等模型返回
func chat_reset() -> void:
	if not _active():
		return
	_msg_stream = true
	_msg_text = "…"
	if _near_player():
		_msg_wait = false
		bubble.begin_stream("…")
	else:
		bubble.hide_now()
		_begin_wait()

func chat_stream(txt: String) -> void:
	if not _active():
		return
	if not _msg_stream:
		_msg_stream = true
		_msg_text = txt
		if _near_player():
			_msg_wait = false
			bubble.begin_stream(txt)
		else:
			_begin_wait()
		return
	_msg_text = txt
	if not _msg_wait:
		bubble.set_stream(txt)

func chat_finish(txt: String) -> void:
	if not _active():
		return
	_msg_stream = false
	_msg_text = txt
	if _near_player():
		_msg_wait = false
		bubble.show_text(txt)
	else:
		_begin_wait()

## 主动说一句（进场景打招呼 / 定时提醒 / 环境低语）
func say(txt: String) -> void:
	if not _active() or txt.strip_edges() == "":
		return
	_msg_stream = false
	_msg_text = txt.strip_edges()
	if _near_player():
		_msg_wait = false
		bubble.show_text(_msg_text)
	else:
		_begin_wait()

func cancel_speech() -> void:
	_msg_stream = false
	_msg_wait = false
	if bubble != null:
		bubble.hide_now()

## 头顶是否正在显示 / 等待显示一句话（避免打招呼盖掉正在回复的内容）
func is_speaking() -> bool:
	return _msg_wait or _msg_stream or (bubble != null and bubble.is_showing())

func _begin_wait() -> void:
	_msg_wait = true
	_msg_wait_t = 0.0
	if kind == "deer":
		state = "come"

# ---------- 提醒 ----------

func _maybe_due() -> void:
	await get_tree().create_timer(1.4).timeout
	if not is_inside_tree() or not _active():
		return
	if PetService.is_due() and str(PetService.pet_id) == kind:
		_on_remind_due(kind)

func _on_remind_due(id: String) -> void:
	if not is_inside_tree() or not _active() or id != kind:
		return
	PetService.mark_reminded()
	# 到了定时提醒的时间，宠物先叫一声，再开口提醒玩家
	play_cry()
	_ensure_ambient()
	if _amb != null and bool(_amb.ask(kind, _ctx())):
		return
	# 低语引擎正忙：直接用本地兜底话术
	var tm := Time.get_datetime_dict_from_system()
	say(str(_amb.call("_pick_fallback", kind, "%02d:%02d" % [int(tm["hour"]), int(tm["minute"])])))

func _ctx() -> Dictionary:
	var tm := Time.get_datetime_dict_from_system()
	return {
		"time": "%02d:%02d" % [int(tm["hour"]), int(tm["minute"])],
		"scene": PetService.current_scene_title(),
		"seg": "",
	}

func _ensure_ambient() -> void:
	if _amb != null and is_instance_valid(_amb):
		return
	_amb = Node.new()
	_amb.set_script(AmbientScript)
	add_child(_amb)
	_amb.said.connect(_on_amb_said)

func _on_amb_said(text: String, k: String) -> void:
	if k == kind and _active():
		say(text)

# ---------- 每帧更新 ----------

func _spawn() -> void:
	_spawned = true
	var px: float = player.position.x
	var f: float = signf(player.facing) if absf(player.facing) > 0.1 else 1.0
	var off := -64.0
	if kind == "cat":
		off = -88.0
	elif kind == "pig":
		off = 90.0
	elif kind == "deer":
		off = 100.0
	position = Vector2(clampf(px + f * off, _min_x(), _max_x()), player.position.y)
	facing = -f if kind == "dog" or kind == "cat" else f
	_last_player_x = px
	_player_moved_t = 10.0
	state_t = 0.0
	_retarget_t = 0.0
	if kind == "dog":
		state = "idle"
	elif kind == "cat":
		state = "follow"
	elif kind == "pig":
		state = "eat"
		_pick_food_target()
	elif kind == "deer":
		state = "wander"
		_pick_deer_target()
	else:
		state = "idle"

func _process(dt: float) -> void:
	if not _active():
		if visible:
			visible = false
		return
	if host == null or not is_instance_valid(host):
		return
	if player == null or not is_instance_valid(player):
		var p = host.get("player")
		if p is Node2D:
			player = p
		if player == null:
			return
	if not visible:
		visible = true
	if not _spawned:
		_spawn()
	t += dt
	var px: float = player.position.x
	if absf(px - _last_player_x) > 0.05:
		_player_moved_t = 0.0
	else:
		_player_moved_t += dt
	_last_player_x = px
	position.y = player.position.y

	_moved = false
	_t_sniff = 0.0
	_t_scan = 0.0
	_t_bow = 0.0
	_t_lying = 0.0
	_t_dim = 1.0
	_t_prance = 0.0
	_t_run = 0.0
	match kind:
		"dog": _update_dog(dt)
		"cat": _update_cat(dt)
		"pig": _update_pig(dt)
		_: _update_deer(dt)

	# 小鹿离得远时先跑过来，靠近了再显示气泡
	if _msg_wait:
		_msg_wait_t += dt
		if _near_player() or _msg_wait_t > 6.0:
			_msg_wait = false
			if _msg_stream:
				bubble.begin_stream(_msg_text)
			else:
				bubble.show_text(_msg_text)

	# 平滑姿态
	var k := 1.0 - exp(-dt * 7.0)
	_sniff = lerpf(_sniff, _t_sniff, k)
	_scan = lerpf(_scan, _t_scan, k)
	_bow = lerpf(_bow, _t_bow, k)
	_lying = lerpf(_lying, _t_lying, 1.0 - exp(-dt * 6.0))
	_dim = lerpf(_dim, _t_dim, 1.0 - exp(-dt * 5.0))
	_prance = lerpf(_prance, _t_prance, 1.0 - exp(-dt * 8.0))
	_run = lerpf(_run, _t_run, 1.0 - exp(-dt * 6.0))
	move_amt = lerpf(move_amt, 1.0 if _moved else 0.0, 1.0 - exp(-dt * 8.0))
	queue_redraw()

func _walk_toward(tx: float, spd: float, dt: float) -> float:
	var dx := tx - position.x
	if absf(dx) <= 1.5:
		return 0.0
	var step := minf(absf(dx), spd * dt)
	position.x = clampf(position.x + signf(dx) * step, _min_x(), _max_x())
	facing = signf(dx)
	_moved = true
	phase += dt * (4.0 + spd * 0.035)
	return absf(tx - position.x)

func _face(x: float) -> void:
	var dx := x - position.x
	if absf(dx) > 3.0:
		facing = signf(dx)

# ---------- 小狗：范围小、以玩家为中心、警惕、跟随、东张西望/闻气味 ----------

func _pick_dog_idle() -> void:
	var r := randf()
	if r < 0.45:
		state = "look"
		state_t = randf_range(1.6, 2.8)
	elif r < 0.8:
		state = "sniff"
		state_t = randf_range(2.2, 3.8)
		_retarget_t = 0.0
	else:
		state = "trot"
		state_t = randf_range(1.2, 2.2)
		_retarget_t = 0.0

func _update_dog(dt: float) -> void:
	var px: float = player.position.x
	var goal: float = clampf(px - float(player.facing) * 64.0, _min_x(), _max_x())
	if state == "alert":
		# 原地站定，竖起耳朵观察周围
		state_t -= dt
		_t_scan = sin(t * 3.2)
		_face(px)
		if state_t <= 0.0:
			state = "follow"
		return
	if state == "follow":
		var d := goal - position.x
		if absf(d) > 12.0:
			var spd := 320.0 if absf(d) > 110.0 else 240.0
			_walk_toward(goal, spd, dt)
		else:
			_face(px)
		if _player_moved_t < 0.5:
			_alert_t += dt
			if _alert_t > 5.0 and absf(px - position.x) < 95.0:
				_alert_t = 0.0
				state = "alert"
				state_t = 0.85
		elif _player_moved_t > 0.8 and absf(d) <= 26.0:
			_pick_dog_idle()
		return
	if state == "look":
		if _player_moved_t < 0.55:
			state = "follow"
			return
		state_t -= dt
		_t_scan = sin(t * 2.4)
		_face(px + _t_scan * 90.0)
		if state_t <= 0.0:
			_pick_dog_idle()
		return
	if state == "sniff":
		if _player_moved_t < 0.55:
			state = "follow"
			return
		state_t -= dt
		_t_sniff = 1.0
		_retarget_t -= dt
		if _retarget_t <= 0.0:
			_retarget_t = randf_range(1.0, 1.8)
			target_x = clampf(px + randf_range(-DOG_RANGE + 16.0, DOG_RANGE - 16.0), _min_x(), _max_x())
		_walk_toward(target_x, 50.0, dt)
		if state_t <= 0.0:
			_pick_dog_idle()
		return
	if state == "trot":
		if _player_moved_t < 0.55:
			state = "follow"
			return
		state_t -= dt
		_retarget_t -= dt
		if _retarget_t <= 0.0:
			_retarget_t = randf_range(0.8, 1.5)
			target_x = clampf(px + randf_range(-DOG_RANGE + 20.0, DOG_RANGE - 20.0), _min_x(), _max_x())
		_walk_toward(target_x, 112.0, dt)
		if state_t <= 0.0:
			_pick_dog_idle()
		return
	_pick_dog_idle()

# ---------- 小猫：范围小、躲在暗处观察、跟随、玩家停下主动靠近趴下 ----------

func _update_cat(dt: float) -> void:
	var px: float = player.position.x
	var hide_goal: float = clampf(px - float(player.facing) * 88.0, _min_x(), _max_x())
	if _player_moved_t < 0.45 and (state == "approach" or state == "lie" or state == "follow"):
		state = "follow_walk"
	if state == "follow" or state == "follow_walk":
		_t_dim = 0.80
		if state == "follow_walk" or absf(hide_goal - position.x) > 14.0:
			state = "follow_walk"
			if _walk_toward(hide_goal, 258.0, dt) > 8.0:
				return
			state = "follow"
		_face(px)
		_t_scan = sin(t * 1.1)
		state_t += dt
		if _player_moved_t > 1.5:
			state = "approach"
			state_t = 0.0
		return
	if state == "approach":
		_t_scan = sin(t * 1.6)
		if _player_moved_t < 0.45:
			state = "follow_walk"
			return
		target_x = clampf(px + float(player.facing) * 46.0, _min_x(), _max_x())
		if _walk_toward(target_x, 72.0, dt) > 6.0:
			return
		_face(px)
		state = "lie"
		state_t = 0.0
		return
	if state == "lie":
		_t_lying = 1.0
		_t_scan = sin(t * 0.8)
		_face(px)
		state_t += dt
		if _player_moved_t < 0.45:
			state = "follow_walk"
			state_t = 0.0
		return
	state = "follow_walk"

# ---------- 小猪：中等范围低头找吃的，玩家走远才跑过来 ----------

func _pick_food_target() -> void:
	var span := PIG_RANGE
	if randf() < 0.55:
		span = PIG_RANGE * 0.45
	target_x = clampf(player.position.x + randf_range(-span, span), _min_x(), _max_x())
	state_t = randf_range(2.5, 6.0)
	_retarget_t = randf_range(1.4, 2.8)

func _update_pig(dt: float) -> void:
	var px: float = player.position.x
	var d := absf(px - position.x)
	if state != "run" and d > PIG_FAR:
		state = "run"
		state_t = 0.0
	if state == "run":
		_t_run = 1.0
		_t_sniff = 0.3
		var goal := clampf(px - float(player.facing) * 120.0, _min_x(), _max_x())
		_walk_toward(goal, 288.0, dt)
		if d <= 168.0 or absf(goal - position.x) <= 8.0:
			state = "eat"
			state_t = 0.0
			_pick_food_target()
		return
	if state == "root":
		# 停下拱地
		state_t -= dt
		_t_sniff = 1.0
		if state_t <= 0.0:
			state = "eat"
			state_t = 0.0
			_pick_food_target()
		return
	# eat：一直低头找东西吃
	_t_sniff = 1.0
	if state != "eat":
		state = "eat"
		_pick_food_target()
	if state_t <= 0.0:
		_pick_food_target()
	state_t -= dt
	_retarget_t -= dt
	if _retarget_t <= 0.0:
		state = "root"
		state_t = randf_range(1.0, 2.0)
		target_x = position.x
		return
	if _walk_toward(target_x, 46.0, dt) <= 4.0:
		state = "root"
		state_t = randf_range(0.9, 1.8)
		target_x = position.x

# ---------- 小鹿：整个场景自由奔跑、活泼、玩家靠近鞠躬 ----------

func _pick_deer_target() -> void:
	if randf() < 0.45:
		target_x = clampf(player.position.x + randf_range(-480.0, 480.0), _min_x(), _max_x())
	else:
		target_x = randf_range(_min_x(), _max_x())
	state_t = randf_range(5.0, 10.0)

func _update_deer(dt: float) -> void:
	var px: float = player.position.x
	_bow_cd = maxf(0.0, _bow_cd - dt)
	if state == "come":
		# 被叫来说话 / 来提醒：小跑靠近玩家
		var goal := clampf(px - float(player.facing) * 190.0, _min_x(), _max_x())
		_walk_toward(goal, 320.0, dt)
		if absf(px - position.x) <= 330.0:
			state = "pause"
			state_t = 3.8
			target_x = position.x
		return
	if _msg_wait:
		state = "come"
		return
	if state != "bow" and _bow_cd <= 0.0 and absf(px - position.x) < DEER_BOW_DIST:
		state = "bow"
		state_t = 1.7
		_face(px)
		_bow_cd = 10.0
	if state == "bow":
		_t_bow = 1.0
		_face(px)
		state_t -= dt
		if state_t <= 0.0:
			state = "pause"
			state_t = randf_range(0.5, 1.0)
		return
	if state == "pause":
		_t_scan = sin(t * 1.7) * 0.7
		state_t -= dt
		if state_t <= 0.0:
			state = "wander"
			_pick_deer_target()
		return
	if state == "prance":
		_t_prance = 1.0
		state_t -= dt
		_walk_toward(target_x, 205.0, dt)
		if state_t <= 0.0 or absf(target_x - position.x) <= 8.0:
			state = "pause"
			state_t = randf_range(0.7, 1.9)
		return
	if state != "wander":
		state = "wander"
		_pick_deer_target()
	var left := _walk_toward(target_x, 88.0, dt)
	state_t -= dt
	if left <= 3.0 or state_t <= 0.0:
		if randf() < 0.35:
			state = "prance"
			state_t = randf_range(0.7, 1.3)
			_pick_deer_target()
		else:
			state = "pause"
			state_t = randf_range(0.7, 2.2)
	elif randf() < dt * 0.10:
		state = "prance"
		state_t = randf_range(0.6, 1.1)
		_pick_deer_target()

# ---------- 绘制 ----------

func _ellipse(c: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 20:
		var ang := TAU * float(i) / 20.0
		pts.append(c + Vector2(cos(ang) * rx, sin(ang) * ry))
	draw_colored_polygon(pts, col)

func _draw() -> void:
	if player == null:
		return
	_ellipse(Vector2(0, 0), _shadow_rx(), 4.2, Color(0, 0, 0, 0.26 * clampf(_dim, 0.0, 1.0)))
	var f := facing if absf(facing) > 0.1 else 1.0
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(signf(f), 1.0))
	match kind:
		"dog": _draw_dog()
		"cat": _draw_cat()
		"pig": _draw_pig()
		_: _draw_deer()

func _shadow_rx() -> float:
	match kind:
		"dog": return 16.0
		"cat": return 15.0
		"pig": return 20.0
		_: return 17.0

func _draw_dog() -> void:
	var a := clampf(_dim, 0.0, 1.0)
	var fur := Color(0.79, 0.58, 0.36, a)
	var fur_d := Color(0.60, 0.42, 0.25, a)
	var cream := Color(0.94, 0.86, 0.72, a)
	var dark := Color(0.12, 0.10, 0.09, a)
	var sw := sin(phase) * 4.5 * move_amt
	# 四条腿
	draw_line(Vector2(9, -12), Vector2(9 + sw, -1), fur_d, 4.0)
	draw_line(Vector2(4, -12), Vector2(4 - sw, -1), fur_d, 4.0)
	draw_line(Vector2(-9, -12), Vector2(-9 - sw, -1), fur_d, 4.0)
	draw_line(Vector2(-14, -12), Vector2(-14 + sw, -1), fur_d, 4.0)
	# 尾巴（开心地摇）
	var wag := sin(t * 8.0) * 0.55 + sin(phase) * 0.35 * move_amt
	var tail_a := Vector2(-15, -19)
	var tail_b := tail_a + Vector2(-9.0 * cos(wag), -9.0 - 4.0 * sin(wag))
	draw_line(tail_a, tail_b, fur, 4.5)
	# 身体
	_ellipse(Vector2(0, -16), 16.0, 9.0, fur)
	_ellipse(Vector2(4, -13), 10.0, 5.0, cream)
	# 红项圈
	draw_line(Vector2(9, -20), Vector2(11, -11), Color(0.86, 0.28, 0.26, a), 3.0)
	# 头：闻气味时低下，东张西望时左右转
	var hdy := 9.0 * _sniff - (1.0 - _sniff)
	var hdx := 3.0 * _sniff + 2.0 * _scan
	var head := Vector2(15.0 + hdx, -25.0 + hdy)
	var ear_up := clampf(absf(_scan) * 1.4 + 0.35, 0.0, 1.0)
	draw_line(head + Vector2(-4, -5), head + Vector2(-7 - 2.0 * (1.0 - ear_up), -3.0 - 8.0 * ear_up), fur_d, 4.0)
	_ellipse(head, 8.5, 8.0, fur)
	_ellipse(head + Vector2(5.5, 1.5 + 1.5 * _sniff), 5.0, 4.0, cream)
	draw_circle(head + Vector2(8.8, 1.0 + 2.0 * _sniff), 1.8, dark)
	draw_circle(head + Vector2(2.5 + 1.4 * _scan, -1.5), 1.5, dark)
	# 闻气味时的波纹
	if _sniff > 0.3:
		var n := head + Vector2(11.0, 5.0 + 2.0 * _sniff)
		for k in 2:
			draw_arc(n + Vector2(3.0 + float(k) * 4.5, 1.5), 3.0 + float(k) * 2.0, -0.6, 0.6, 6, Color(0.95, 0.95, 0.80, 0.55 * _sniff * a), 1.4)

func _draw_cat() -> void:
	var a := clampf(_dim, 0.0, 1.0)
	var fur := Color(0.62, 0.66, 0.76, a)
	var fur_d := Color(0.45, 0.49, 0.61, a)
	var light := Color(0.82, 0.85, 0.92, a)
	var dark := Color(0.10, 0.12, 0.16, a)
	var pink := Color(0.90, 0.62, 0.68, a)
	var ly := clampf(_lying, 0.0, 1.0)
	var sw := sin(phase) * 3.5 * move_amt
	# 尾巴
	var tail_a := Vector2(-13, -12 + 4.0 * ly)
	if ly > 0.5:
		draw_arc(Vector2(-12, -4), 8.0, -1.9, 0.9, 10, fur_d, 3.6)
	else:
		var sway := sin(t * 1.8) * 5.0
		var mid := tail_a + Vector2(-10, -4)
		var tip := tail_a + Vector2(-15 + sway * 0.4, -14 + sway)
		draw_line(tail_a, mid, fur_d, 3.8)
		draw_line(mid, tip, fur_d, 3.8)
	# 腿（趴下时收起）
	if ly < 0.8:
		var lw := 3.2 * (1.0 - ly * 0.5)
		draw_line(Vector2(8, -11 + 4.0 * ly), Vector2(8 + sw, -1 - 3.0 * ly), fur_d, lw)
		draw_line(Vector2(-9, -11 + 4.0 * ly), Vector2(-9 - sw, -1 - 3.0 * ly), fur_d, lw)
	# 身体
	var body_c := Vector2(0, lerpf(-13.0, -6.5, ly))
	_ellipse(body_c, lerpf(14.0, 17.0, ly), lerpf(8.5, 5.4, ly), fur)
	_ellipse(body_c + Vector2(2, 2.0 + ly * 2.0), 8.0, lerpf(4.5, 2.4, ly), light)
	# 头
	var head := Vector2(13.0, lerpf(-19.0, -9.5, ly) + sin(t * 1.4) * 0.4 * ly)
	var look := _scan * 1.6
	# 耳朵
	for sx in [-1.0, 1.0]:
		var e0 := head + Vector2(sx * 5.0 - 3.0, -6.0)
		draw_colored_polygon(PackedVector2Array([e0, e0 + Vector2(3.5, -6.5), e0 + Vector2(6.5, -1.5)]), fur)
		draw_colored_polygon(PackedVector2Array([e0 + Vector2(2.2, -2.0), e0 + Vector2(3.8, -4.8), e0 + Vector2(5.0, -2.0)]), pink)
	_ellipse(head, 7.5, 6.8, fur)
	_ellipse(head + Vector2(1.5, 2.2), 4.6, 3.0, light)
	# 细长猫眼 + 竖瞳
	var eye_y := head.y - 0.8
	draw_line(Vector2(head.x - 1.0 + look, eye_y), Vector2(head.x + 4.4 + look, eye_y), dark, 2.0)
	draw_line(Vector2(head.x + 0.8 + look, eye_y - 1.5), Vector2(head.x + 0.8 + look, eye_y + 1.5), Color(0.82, 0.95, 0.70, a), 1.2)
	# 鼻子与胡须
	draw_circle(head + Vector2(6.2, 1.4), 1.0, pink)
	draw_line(head + Vector2(6, 2), head + Vector2(14, 1), Color(0.9, 0.92, 0.96, 0.55 * a), 1.0)
	draw_line(head + Vector2(6, 3), head + Vector2(13, 5), Color(0.9, 0.92, 0.96, 0.55 * a), 1.0)

func _draw_pig() -> void:
	var a := clampf(_dim, 0.0, 1.0)
	var skin := Color(0.95, 0.68, 0.74, a)
	var skin_d := Color(0.82, 0.53, 0.60, a)
	var snout_c := Color(0.99, 0.80, 0.84, a)
	var dark := Color(0.16, 0.10, 0.12, a)
	var sw := sin(phase * (1.0 + _run)) * (4.0 + 4.0 * _run) * move_amt
	var bounce := -absf(sin(phase)) * 3.5 * _run
	# 四条短腿
	var lw := 5.0
	draw_line(Vector2(11, -9 + bounce), Vector2(11 + sw, -1), skin_d, lw)
	draw_line(Vector2(6, -9 + bounce), Vector2(6 - sw, -1), skin_d, lw)
	draw_line(Vector2(-10, -9 + bounce), Vector2(-10 - sw, -1), skin_d, lw)
	draw_line(Vector2(-15, -9 + bounce), Vector2(-15 + sw, -1), skin_d, lw)
	# 卷尾巴
	draw_arc(Vector2(-19, -20 + bounce), 4.0, 0.5, 5.2, 12, skin_d, 2.2)
	# 圆滚滚的身体
	_ellipse(Vector2(-1, -17 + bounce), 18.0, 11.5, skin)
	_ellipse(Vector2(-2, -13 + bounce), 12.0, 6.5, Color(0.98, 0.78, 0.82, a))
	# 头：一直低着找吃的（跑动时抬一点）
	var hdy := lerpf(9.0, 3.0, _run)
	var root_bob := sin(t * 9.0) * 2.0 if state == "root" else 0.0
	var head := Vector2(14.0, -15.0 + hdy + root_bob + bounce)
	# 耳朵
	draw_colored_polygon(PackedVector2Array([head + Vector2(-4, -7), head + Vector2(1, -12), head + Vector2(4, -5)]), skin_d)
	draw_colored_polygon(PackedVector2Array([head + Vector2(-8, -5), head + Vector2(-3, -11), head + Vector2(0, -4)]), skin_d)
	_ellipse(head, 9.5, 8.5, skin)
	# 猪鼻子
	var sn := head + Vector2(8.5, 2.5)
	_ellipse(sn, 4.5, 3.6, snout_c)
	draw_circle(sn + Vector2(-1.2, 0), 0.9, skin_d)
	draw_circle(sn + Vector2(1.4, 0), 0.9, skin_d)
	draw_circle(head + Vector2(2.5, -2.0), 1.4, dark)
	# 拱地时溅起的小土点
	if state == "root":
		draw_circle(sn + Vector2(5.0, 5.0 + sin(t * 12.0) * 1.5), 1.4, Color(0.55, 0.44, 0.32, 0.7 * a))
		draw_circle(sn + Vector2(9.0, 3.5 + cos(t * 10.0) * 1.5), 1.1, Color(0.55, 0.44, 0.32, 0.6 * a))

func _draw_deer() -> void:
	var a := clampf(_dim, 0.0, 1.0)
	var fur := Color(0.78, 0.60, 0.40, a)
	var fur_d := Color(0.58, 0.42, 0.26, a)
	var belly := Color(0.94, 0.86, 0.72, a)
	var dark := Color(0.16, 0.11, 0.08, a)
	var antler := Color(0.88, 0.80, 0.64, a)
	var sw := sin(phase) * (4.0 + 3.0 * _prance) * move_amt
	var hop := -absf(sin(phase * 1.2)) * 7.0 * _prance
	# 四条细长腿
	draw_line(Vector2(11, -32 + hop), Vector2(11 + sw, -1), fur_d, 3.0)
	draw_line(Vector2(7, -32 + hop), Vector2(7 - sw, -1), fur_d, 3.0)
	draw_line(Vector2(-10, -32 + hop), Vector2(-10 - sw, -1), fur_d, 3.0)
	draw_line(Vector2(-14, -32 + hop), Vector2(-14 + sw, -1), fur_d, 3.0)
	# 小尾巴
	_ellipse(Vector2(-16, -43 + hop), 3.5, 4.5, belly)
	# 身体 + 白肚皮
	_ellipse(Vector2(0, -41 + hop), 16.0, 9.5, fur)
	_ellipse(Vector2(1, -37 + hop), 11.0, 4.5, belly)
	# 白色斑点
	for sp in [Vector2(-8, -46), Vector2(-3, -49), Vector2(2, -46), Vector2(-6, -42), Vector2(6, -49)]:
		draw_circle(sp + Vector2(0, hop), 1.3, Color(0.98, 0.94, 0.86, 0.9 * a))
	# 脖子 + 头（鞠躬时低头向前）
	var neck_base := Vector2(11, -45 + hop)
	var head := Vector2(17, -57 + hop) + Vector2(9.0, 14.0) * _bow
	draw_line(neck_base, head + Vector2(-2, 3), fur, 7.0)
	# 耳朵
	_ellipse(head + Vector2(-4, -5), 4.5, 2.4, fur_d)
	_ellipse(head + Vector2(-7, -2), 3.5, 2.0, fur_d)
	# 小鹿角
	for k in 2:
		var ax := -1.0 + float(k) * 2.0
		draw_line(head + Vector2(ax * 1.5, -6), head + Vector2(ax * 6.0, -17), antler, 2.2)
		draw_line(head + Vector2(ax * 4.0, -12), head + Vector2(ax * 8.5, -13), antler, 1.8)
		draw_line(head + Vector2(ax * 3.0, -9), head + Vector2(ax * 2.0, -13), antler, 1.6)
	# 头
	_ellipse(head, 6.5, 4.8, fur)
	_ellipse(head + Vector2(3.2, 1.2), 3.5, 2.6, belly)
	draw_circle(head + Vector2(6.2, 1.0), 1.3, dark)
	draw_circle(head + Vector2(1.8, -0.8), 1.3, dark)