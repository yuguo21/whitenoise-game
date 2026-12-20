extends Control
## 手机端虚拟摇杆：屏幕任意位置（底部按钮条以上）按下就出现摇杆，左右拖动控制角色走，松手即停
## 没按时摇杆停在左下角做提示；按下时摇杆底盘跟着手指走，摇杆头偏移量 → 方向（-1..+1）
## 摇杆指向下并保持 1.5 秒：按开始菜单的顺序切换到下一个场景（最后一个的下一个回到第一个）
## 摇杆指向上并保持 1.5 秒：按开始菜单的顺序切换到上一个场景（第一个的上一个回到最后一个）
## 支持多指：谁先按下谁控制摇杆，别的手指照样能点底部按钮；PC 上用鼠标按住拖动也行
## 由 control_bar.gd 自动挂到每个游戏场景上

const SceneOrder := preload("res://scripts/scene_order.gd")
const BASE_R := 54.0        # 底盘半径
const KNOB_R := 26.0        # 摇杆头半径
const MAX_DRAG := 46.0      # 摇杆头最大偏移
const DEAD_X := 8.0         # 左右死区（像素）
const IGNORE_BOTTOM := 58.0 # 底部按钮条区域不触发摇杆
const DOWN_MIN_Y := 26.0    # 下指判定：摇杆头向下偏移超过这个像素
const UP_MIN_Y := 26.0      # 上指判定：摇杆头向上偏移超过这个像素
const HOLD_SWITCH := 1.5    # 上/下指保持多少秒后切换场景

var dir := 0.0
var active := false
var _pointer := -99         # 正在推摇杆的触点索引（-1 = 鼠标，>=0 = 手指）
var _base := Vector2(100.0, 560.0)
var _knob := Vector2.ZERO
var _down_t := 0.0          # 下指累计时长
var _up_t := 0.0            # 上指累计时长
var _switching := false     # 已触发切换，避免重复切场景

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_base = _idle_pos()
	# 调试：--touch:L / --touch:R 自动推住摇杆 1.2 秒再松开，打印角色走了多远
	#       --touch:D 自动向下推住 1.5 秒切下一个场景；--touch:U 自动向上推住 1.5 秒切上一个场景
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--touch:"):
			var t := a.split(":")[1].to_lower()
			if t == "d":
				_debug_hold_vertical(1.0)
			elif t == "u":
				_debug_hold_vertical(-1.0)
			else:
				_debug_hold(-1.0 if t == "l" else 1.0)

func _debug_hold_vertical(dy: float) -> void:
	await get_tree().create_timer(0.5).timeout
	active = true
	_pointer = 99
	_base = _idle_pos()
	_knob = Vector2(0.0, dy * MAX_DRAG)
	_refresh()
	await get_tree().create_timer(1.6).timeout
	# 正常情况下 1.5 秒时已经切场景、本节点已被释放；若没有切走则松开摇杆
	_release()

func _debug_hold(d: float) -> void:
	await get_tree().create_timer(0.5).timeout
	var p = _player()
	var x0: float = p.position.x if p != null else 0.0
	active = true
	_pointer = 99
	_base = _idle_pos()
	_knob = Vector2(d * MAX_DRAG, 0.0)
	_refresh()
	await get_tree().create_timer(1.2).timeout
	_release()
	if p != null:
		print("touch_pad 调试：摇杆推 %s 1.2 秒，角色 x 变化 %.1f" % ["左" if d < 0.0 else "右", p.position.x - x0])

func _idle_pos() -> Vector2:
	return Vector2(100.0, size.y - 160.0)

## 底部按钮条那块让给按钮；调音面板展开时面板区域也让给滑块，不抢
func _blocked(pos: Vector2) -> bool:
	if pos.y >= size.y - IGNORE_BOTTOM:
		return true
	var cb := get_parent()
	if cb != null and cb.has_method("blocks_touch") and cb.blocks_touch(pos):
		return true
	return false

func _press(pos: Vector2, pointer: int) -> void:
	active = true
	_pointer = pointer
	_base = pos
	_knob = Vector2.ZERO
	_refresh()

func _move(pos: Vector2) -> void:
	if not active:
		return
	var rel := pos - _base
	if rel.length() > MAX_DRAG:
		rel = rel.normalized() * MAX_DRAG
	_knob = rel
	_refresh()

func _release() -> void:
	active = false
	_pointer = -99
	_knob = Vector2.ZERO
	_base = _idle_pos()
	_down_t = 0.0
	_up_t = 0.0
	_refresh()

func _pointing_down() -> bool:
	# 摇杆头指向下方 ±45° 且推得够远
	return active and _knob.y >= DOWN_MIN_Y and absf(_knob.x) <= _knob.y

func _pointing_up() -> bool:
	# 摇杆头指向上方 ±45° 且推得够远
	return active and _knob.y <= -UP_MIN_Y and absf(_knob.x) <= -_knob.y

func _process(dt: float) -> void:
	if _switching:
		return
	var changed := false
	if _pointing_down():
		_down_t += dt
		changed = true
		if _down_t >= HOLD_SWITCH:
			_switching = true
			_switch_by(1)
			return
	elif _down_t > 0.0:
		_down_t = 0.0
		changed = true
	if _pointing_up():
		_up_t += dt
		changed = true
		if _up_t >= HOLD_SWITCH:
			_switching = true
			_switch_by(-1)
			return
	elif _up_t > 0.0:
		_up_t = 0.0
		changed = true
	if changed:
		queue_redraw()

## delta = 1：下一个场景；delta = -1：上一个场景
func _switch_by(delta: int) -> void:
	var sc := get_tree().current_scene
	var cur := ""
	if sc != null:
		cur = sc.scene_file_path
	var nxt := SceneOrder.next_scene(cur) if delta > 0 else SceneOrder.prev_scene(cur)
	if "--debug-nav" in OS.get_cmdline_user_args():
		print("[nav] 摇杆%s指 1.5s：%s → %s" % ["下" if delta > 0 else "上", cur, nxt])
	if nxt == "" or not ResourceLoader.exists(nxt):
		_switching = false
		_down_t = 0.0
		_up_t = 0.0
		return
	# 优先走底部控制栏的 go_scene（轻量版 APK 会先检查/下载下一个场景的音频）
	var cb := get_parent()
	if cb != null and cb.has_method("go_scene"):
		cb.go_scene(nxt)
	else:
		get_tree().change_scene_to_file(nxt)

func _calc_dir() -> float:
	var dx := _knob.x
	if absf(dx) <= DEAD_X:
		return 0.0
	var mag := clampf((absf(dx) - DEAD_X) / (MAX_DRAG - DEAD_X), 0.0, 1.0)
	return signf(dx) * mag

func _refresh() -> void:
	dir = _calc_dir() if active else 0.0
	var p = _player()
	if p != null:
		p.set("touch_dir", dir)
	queue_redraw()

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			if not active and not _blocked(event.position):
				_press(event.position, event.index)
		elif event.index == _pointer:
			_release()
	elif event is InputEventScreenDrag:
		if event.index == _pointer:
			_move(event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			if not active and not _blocked(event.position):
				_press(event.position, -1)
		elif _pointer == -1:
			_release()
	elif event is InputEventMouseMotion and _pointer == -1:
		if (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
			_move(event.position)

func _player():
	var sc := get_tree().current_scene
	if sc != null:
		var p = sc.get("player")
		if p != null:
			return p
	return null

func _draw() -> void:
	var c := _base + _knob
	# 底盘
	draw_circle(_base, BASE_R, Color(0.07, 0.10, 0.15, 0.55 if active else 0.30))
	draw_arc(_base, BASE_R, 0.0, TAU, 48, Color(0.62, 0.78, 0.98, 0.9 if active else 0.5), 2.6, true)
	# 左右方向提示小三角（推动时对应一侧变亮）
	var l_on := active and dir < -0.01
	var r_on := active and dir > 0.01
	var dim := Color(0.80, 0.88, 1.0, 0.45)
	var lit := Color(0.95, 0.98, 1.0, 0.95)
	_arrow(_base + Vector2(-BASE_R + 16.0, 0.0), -1.0, lit if l_on else dim)
	_arrow(_base + Vector2(BASE_R - 16.0, 0.0), 1.0, lit if r_on else dim)
	# 下指/上指提示小三角 + 1.5 秒进度环
	var d_on := _pointing_down()
	var dcol := lit if d_on else dim
	draw_colored_polygon(PackedVector2Array([
		_base + Vector2(0.0, BASE_R - 14.0),
		_base + Vector2(-8.0, BASE_R - 24.0),
		_base + Vector2(8.0, BASE_R - 24.0),
	]), dcol)
	var u_on := _pointing_up()
	var ucol := lit if u_on else dim
	draw_colored_polygon(PackedVector2Array([
		_base + Vector2(0.0, -BASE_R + 14.0),
		_base + Vector2(-8.0, -BASE_R + 24.0),
		_base + Vector2(8.0, -BASE_R + 24.0),
	]), ucol)
	if _down_t > 0.0:
		var d_ratio := clampf(_down_t / HOLD_SWITCH, 0.0, 1.0)
		draw_arc(_base, BASE_R + 7.0, -PI * 0.5, -PI * 0.5 + TAU * d_ratio, 40, Color(0.95, 0.80, 0.42, 0.95), 3.2, true)
	if _up_t > 0.0:
		var u_ratio := clampf(_up_t / HOLD_SWITCH, 0.0, 1.0)
		draw_arc(_base, BASE_R + 7.0, -PI * 0.5, -PI * 0.5 + TAU * u_ratio, 40, Color(0.55, 0.82, 1.0, 0.95), 3.2, true)
	# 摇杆头
	draw_circle(c, KNOB_R, Color(0.30, 0.42, 0.58, 0.92 if active else 0.55))
	draw_circle(c, KNOB_R - 4.0, Color(0.62, 0.76, 0.95, 0.95 if active else 0.6))
	draw_arc(c, KNOB_R, 0.0, TAU, 32, Color(0.90, 0.95, 1.0, 0.9 if active else 0.55), 2.2, true)
	draw_circle(c + Vector2(-6.0, -7.0), 6.0, Color(1.0, 1.0, 1.0, 0.35))

func _arrow(p: Vector2, d: float, col: Color) -> void:
	draw_colored_polygon(PackedVector2Array([
		p + Vector2(d * 9.0, 0.0), p + Vector2(-d * 6.0, -8.0), p + Vector2(-d * 6.0, 8.0),
	]), col)