extends Node2D
## 影子同伴：走进「无声路段」时，玩家脚下的影子化成人形，跟在身后走一段，并说一句话
## 影子由代码绘制，跟着玩家平移（带滞后），离开无声路段时淡出

const SILHOUETTE := Color(0.05, 0.06, 0.09, 0.62)
const GLOW := Color(0.55, 0.62, 0.80, 0.20)
const BEHIND := 54.0
const MAX_ALPHA := 1.0

var player: Node2D = null
var whisper: Node2D = null
var ambient: Node = null
var ctx_provider: Callable = Callable()

var active := false
var alpha := 0.0
var phase := 0.0
var _last_seg := -999
var _spoke := false

func setup(p: Node2D, w: Node2D, a: Node, provider: Callable) -> void:
	player = p
	whisper = w
	ambient = a
	ctx_provider = provider
	z_index = player.z_index - 1
	position = player.position
	visible = false

## 进入/离开无声路段；seg_id 用来保证「一段路只开口一次」
func set_silent(on: bool, seg_id: int) -> void:
	if on and not active:
		active = true
		visible = true
		if seg_id != _last_seg:
			_last_seg = seg_id
			_spoke = false
		if not _spoke:
			_spoke = true
			_speak()
	elif not on and active:
		active = false

func _speak() -> void:
	if ambient == null:
		return
	var ctx := {"time": "", "scene": "", "seg": ""}
	if ctx_provider.is_valid():
		ctx = ctx_provider.call()
	ambient.ask("shadow", ctx)

func _process(dt: float) -> void:
	if player == null:
		return
	var want := MAX_ALPHA if active else 0.0
	alpha = lerpf(alpha, want, 1.0 - exp(-dt * 4.0))
	visible = alpha > 0.02
	if not visible:
		return
	var behind: float = player.position.x - float(player.facing) * BEHIND
	position.x = lerpf(position.x, behind, 1.0 - exp(-dt * 3.2))
	position.y = lerpf(position.y, player.position.y, 1.0 - exp(-dt * 8.0))
	if player.walking:
		phase += dt * 7.0
	else:
		phase = lerpf(phase, 0.0, 1.0 - exp(-dt * 5.0))
	queue_redraw()

func _draw() -> void:
	var a := clampf(alpha, 0.0, 1.0)
	var body := Color(0.03, 0.03, 0.06, 0.80 * a)
	var rim := Color(0.66, 0.74, 1.0, 0.50 * a)
	var swing := sin(phase) * 7.0
	var f := 1.0
	if player != null:
		f = float(player.facing)
	# 地面一圈很淡的月光，突出"影子成了人"
	draw_circle(Vector2(0, 0), 20.0, Color(0.55, 0.62, 0.80, 0.10 * a))
	# 腿（中间留缝，看得出是两条腿）
	draw_line(Vector2(-5, -22), Vector2(-7 + swing, -1), body, 6.0)
	draw_line(Vector2(5, -22), Vector2(7 - swing, -1), body, 6.0)
	# 躯干：肩宽腰窄
	var torso := PackedVector2Array([
		Vector2(-11, -22), Vector2(11, -22), Vector2(9, -44), Vector2(-9, -44),
	])
	draw_colored_polygon(torso, body)
	# 手臂
	draw_line(Vector2(-9, -42), Vector2(-12 - swing * 0.3, -24), body, 4.5)
	draw_line(Vector2(9, -42), Vector2(11 + f * 6.0, -26 - swing * 0.3), body, 4.5)
	# 脖子 + 头
	draw_rect(Rect2(-3.5, -49, 7, 7), body)
	draw_circle(Vector2(0, -55), 9.5, body)
	# 月光边缘（只有轮廓的一侧亮，才有"影子立起来"的错觉）
	draw_arc(Vector2(0, -55), 9.5, PI * 0.55, PI * 1.55, 18, rim, 1.6)
	draw_line(Vector2(-11, -22), Vector2(-9, -44), rim, 1.4)
	draw_line(Vector2(-9, -44), Vector2(9, -44), rim, 1.2)
