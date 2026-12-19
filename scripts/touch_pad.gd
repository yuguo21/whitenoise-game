extends Control
## 手机端虚拟摇杆：屏幕任意位置（底部按钮条以上）按下就出现摇杆，左右拖动控制角色走，松手即停
## 没按时摇杆停在左下角做提示；按下时摇杆底盘跟着手指走，摇杆头偏移量 → 方向（-1..+1）
## 支持多指：谁先按下谁控制摇杆，别的手指照样能点底部按钮；PC 上用鼠标按住拖动也行
## 由 control_bar.gd 自动挂到每个游戏场景上

const BASE_R := 54.0        # 底盘半径
const KNOB_R := 26.0        # 摇杆头半径
const MAX_DRAG := 46.0      # 摇杆头最大偏移
const DEAD_X := 8.0         # 左右死区（像素）
const IGNORE_BOTTOM := 58.0 # 底部按钮条区域不触发摇杆

var dir := 0.0
var active := false
var _pointer := -99         # 正在推摇杆的触点索引（-1 = 鼠标，>=0 = 手指）
var _base := Vector2(100.0, 560.0)
var _knob := Vector2.ZERO

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_base = _idle_pos()
	# 调试：--touch:L / --touch:R 自动推住摇杆 1.2 秒再松开，打印角色走了多远
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--touch:"):
			_debug_hold(-1.0 if a.split(":")[1].to_lower() == "l" else 1.0)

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
	_refresh()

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
	# 摇杆头
	draw_circle(c, KNOB_R, Color(0.30, 0.42, 0.58, 0.92 if active else 0.55))
	draw_circle(c, KNOB_R - 4.0, Color(0.62, 0.76, 0.95, 0.95 if active else 0.6))
	draw_arc(c, KNOB_R, 0.0, TAU, 32, Color(0.90, 0.95, 1.0, 0.9 if active else 0.55), 2.2, true)
	draw_circle(c + Vector2(-6.0, -7.0), 6.0, Color(1.0, 1.0, 1.0, 0.35))

func _arrow(p: Vector2, d: float, col: Color) -> void:
	draw_colored_polygon(PackedVector2Array([
		p + Vector2(d * 9.0, 0.0), p + Vector2(-d * 6.0, -8.0), p + Vector2(-d * 6.0, 8.0),
	]), col)