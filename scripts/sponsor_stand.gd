extends Node2D
## 路尽头赞助立牌（125 个场景通用，由 control_bar.gd 自动挂到场景根节点）
## 路的尽头左右并排两块立牌：平时只是暗色立牌轮廓，手电光柱照到才显形：
##   · 每块牌子照出对应的收款码图片（来自 data/sponsor.json，图片放 assets/sponsor/）
##   · 牌子上方照出「感谢赞助」和「赞助满 299 元」的权益说明
## 坐标全部相对路的尽头 player.max_x 计算（右牌在路尽头内侧 420px，左牌再往左 130px；窄屏自动收窄）
## 支持命令行 --sponsor-cfg:<路径> 临时换一份配置（调试预览用）

const CONFIG_PATH := "res://data/sponsor.json"
const GROUND_Y := 560.0
const PANEL_W := 112.0
const PANEL_H := 104.0
const LEG_H := 18.0
const QR_SIZE := 84.0
const INSET_RIGHT := 420.0   # 右立牌中心距路尽头（= 玩家 max_x）；宽屏下在 120 基础上再左移 300（累计比最初左移 350），窄屏自动收窄避免出画
const GAP := 130.0           # 两块立牌中心间距
const FADE_SPEED := 7.0
const HEAD_FONT_SIZE := 12
const HEAD_LINE_H := 17.0
const HEAD_MAX_W := 300.0
const HEAD_BOTTOM := 412.0   # 最下面一行文字的基线（在牌面上方）

const TEXT_COLOR := Color(0.95, 0.92, 0.82)
const GLOW_COLOR := Color(0.95, 0.86, 0.62, 0.22)
const DARK_PANEL := Color(0.075, 0.085, 0.105)
const DARK_EDGE := Color(0.17, 0.20, 0.25)
const DARK_POST := Color(0.10, 0.11, 0.13)

var host: Node = null
var player: Node2D = null
var flashlight: Node2D = null
var font: SystemFont
var enabled := true
var thanks := ""
var perk := ""
var boards: Array = []       # 每块: {label, tex, missing, a}

func _ready() -> void:
	z_index = 0
	font = SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei", "Noto Sans CJK SC", "SimHei", "Arial"])
	font.font_weight = 500
	_load_config()

func _load_config() -> void:
	var cfg_path := CONFIG_PATH
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--sponsor-cfg:"):
			cfg_path = a.substr("--sponsor-cfg:".length())
	if not FileAccess.file_exists(cfg_path):
		enabled = false
		visible = false
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(cfg_path))
	if typeof(parsed) != TYPE_DICTIONARY:
		enabled = false
		visible = false
		return
	enabled = bool(parsed.get("enabled", true))
	thanks = str(parsed.get("thanks", ""))
	perk = str(parsed.get("perk", ""))
	var arr = parsed.get("boards", [])
	if typeof(arr) != TYPE_ARRAY:
		arr = []
	for i in 2:
		var b: Dictionary = {}
		if i < arr.size() and typeof(arr[i]) == TYPE_DICTIONARY:
			b = arr[i]
		boards.append({
			"label": str(b.get("label", "")),
			"missing": str(b.get("missing", "收款码\n待放置")),
			"tex": _load_tex(str(b.get("qr", ""))),
			"a": 0.0,
		})
	if not enabled:
		visible = false

func _load_tex(path: String) -> Texture2D:
	if path == "":
		return null
	if ResourceLoader.exists(path):
		var res = load(path)
		if res is Texture2D:
			return res
	# 开发环境里还没走导入的图片：直接按文件读（打包后走上面的 ResourceLoader 分支）
	if FileAccess.file_exists(path):
		var img := Image.load_from_file(ProjectSettings.globalize_path(path))
		if img != null:
			return ImageTexture.create_from_image(img)
	return null

## 当前可见的世界宽度（竖屏越高、相机放大越多，可见宽度越窄）
func _view_world_width() -> float:
	var z := get_viewport().get_canvas_transform().get_scale().x
	if z <= 0.001:
		return 405.0
	return get_viewport_rect().size.x / z

## 宽屏保持左移 300 后的 INSET_RIGHT；窄屏按可见宽度收窄，保证两块立牌都在屏内（左侧留 10px 余量）
static func _inset_for_width(vw: float) -> float:
	var wanted := maxf(30.0, INSET_RIGHT - maxf(0.0, 405.0 - vw) * 0.62)
	var keep_visible := maxf(30.0, vw - 256.0)
	return minf(wanted, keep_visible)

func _inset() -> float:
	return _inset_for_width(_view_world_width())

## 主场景相机跟随目标：玩家从左侧走近并面向立牌、开着手电时，
## 把镜头往右带一点，保证被照亮的收款码连同白底完整留在屏幕内（玩家也不会被推出左边界）。
static func camera_target_x(host: Node, desired_x: float) -> float:
	var cam = host.get("cam")
	var player = host.get("player")
	if not (cam is Camera2D) or player == null or not is_instance_valid(player):
		return desired_x
	var host2d := host as Node2D
	if host2d == null:
		return desired_x
	var zoom_x := float(cam.zoom.x)
	if zoom_x <= 0.001:
		return desired_x
	var vw := host2d.get_viewport_rect().size.x / zoom_x
	if vw <= 1.0:
		return desired_x
	if not bool(host.get("lamp_on")):
		return desired_x
	var end_x := float(player.max_x)
	var px := float(player.position.x)
	if float(player.facing) <= 0.0 or px <= end_x - 620.0:
		return desired_x
	var right_card_right := end_x - _inset_for_width(vw) + QR_SIZE * 0.5 + 8.0
	if px >= right_card_right:
		return desired_x
	var margin := 14.0
	var need := right_card_right + margin - vw * 0.5
	if need <= desired_x:
		return desired_x
	# 玩家左侧至少保留 28 世界像素（身体半宽约 10 + 安全边距）
	var max_center := px + vw * 0.5 - 28.0
	if max_center < desired_x:
		return desired_x
	return minf(need, max_center)

func _head_max_w() -> float:
	return minf(HEAD_MAX_W, maxf(200.0, _view_world_width() - 90.0))

## i=0 左牌，i=1 右牌；都贴在路的尽头内侧
func _board_x(i: int, end_x: float) -> float:
	return end_x - _inset() - float(1 - i) * GAP

## 光照判定（和 12 个场景主脚本里照字的规则完全一致）
func _illum(pos: Vector2, o: Vector2, beam_d: Vector2, half: float, beam_range: float) -> float:
	var d: Vector2 = pos - o
	var dist := d.length()
	if dist > beam_range or dist < 0.001:
		return 0.0
	var ang := absf(beam_d.angle_to(d))
	if ang > half:
		return 0.0
	# 光照范围内直接显示清晰内容，不做边缘渐变/半透明模糊
	return 1.0

## 当前实际可见的世界矩形（按相机最终显示位置计算，包含边界限制与平滑结果）
func _visible_world_rect() -> Rect2:
	var host2d := host as Node2D
	var cam = host.get("cam")
	if host2d == null or not (cam is Camera2D):
		return Rect2(-1e9, -1e9, 2e9, 2e9)
	var center: Vector2 = cam.get_screen_center_position()
	var vp := host2d.get_viewport_rect().size
	var z: Vector2 = cam.zoom
	var sz := Vector2(vp.x / maxf(z.x, 0.001), vp.y / maxf(z.y, 0.001))
	return Rect2(center - sz * 0.5, sz)

## 二维码白底（含 8 像素静区）在世界坐标中的矩形
func _card_rect(cx: float) -> Rect2:
	var top := GROUND_Y - LEG_H - PANEL_H
	var qr_y := top + (PANEL_H - QR_SIZE) * 0.5
	return Rect2(cx - QR_SIZE * 0.5 - 8.0, qr_y - 8.0, QR_SIZE + 16.0, QR_SIZE + 16.0)

## 手电光锥是否照到二维码区域（中心、四角、四边中点任一落在光锥内就算照到）
func _qr_in_beam(cx: float, o: Vector2, beam_d: Vector2, half: float, beam_range: float) -> bool:
	var top := GROUND_Y - LEG_H - PANEL_H
	var qx := cx - QR_SIZE * 0.5
	var qy := top + (PANEL_H - QR_SIZE) * 0.5
	var pts: Array[Vector2] = [
		Vector2(cx, qy + QR_SIZE * 0.5),
		Vector2(qx, qy), Vector2(qx + QR_SIZE, qy),
		Vector2(qx, qy + QR_SIZE), Vector2(qx + QR_SIZE, qy + QR_SIZE),
		Vector2(cx, qy), Vector2(cx, qy + QR_SIZE),
		Vector2(qx, qy + QR_SIZE * 0.5), Vector2(qx + QR_SIZE, qy + QR_SIZE * 0.5),
	]
	for pt in pts:
		if _illum(pt, o, beam_d, half, beam_range) > 0.5:
			return true
	return false

func _process(dt: float) -> void:
	if not enabled or host == null or not is_instance_valid(host):
		return
	if player == null or not is_instance_valid(player):
		player = host.get("player")
		flashlight = host.get("flashlight")
	if player == null or flashlight == null:
		return
	var end_x := float(player.max_x)
	var px := float(player.position.x)
	# 玩家离路尽头很远（立牌不在视野里）就不算光照，零开销
	if absf(px - end_x) > 1200.0:
		return
	var o: Vector2 = flashlight.beam_origin()
	var beam_d: Vector2 = flashlight.beam_dir()
	var beam_half: float = flashlight.beam_half
	var beam_range: float = flashlight.beam_range
	var lamp_on := bool(host.get("lamp_on"))
	# 只有白底二维码完整落在屏幕内才照亮，避免二维码被屏幕边缘切掉一半
	var vis := _visible_world_rect().grow(-2.0)
	for i in boards.size():
		var b: Dictionary = boards[i]
		var target := 0.0
		if lamp_on:
			var cx := _board_x(i, end_x)
			if vis.encloses(_card_rect(cx)) and _qr_in_beam(cx, o, beam_d, beam_half, beam_range):
				target = 1.0
		b["a"] = target
	queue_redraw()

func _draw() -> void:
	if not enabled or player == null or not is_instance_valid(player) or font == null:
		return
	var end_x := float(player.max_x)
	var max_a := 0.0
	for i in boards.size():
		var b: Dictionary = boards[i]
		var a := clampf(float(b["a"]), 0.0, 1.0)
		max_a = maxf(max_a, a)
		_draw_board(_board_x(i, end_x), b, a)
	if max_a <= 0.01:
		return
	var lines: Array = []
	if thanks != "":
		lines.append_array(_wrap(thanks))
	if perk != "":
		lines.append_array(_wrap(perk))
	if lines.is_empty():
		return
	var cx_mid := end_x - _inset() - GAP * 0.5
	var y := HEAD_BOTTOM - float(lines.size() - 1) * HEAD_LINE_H
	for ln in lines:
		var w := font.get_string_size(ln, HORIZONTAL_ALIGNMENT_LEFT, -1, HEAD_FONT_SIZE).x
		var pos := Vector2(cx_mid - w * 0.5, y)
		draw_string(font, pos, ln, HORIZONTAL_ALIGNMENT_LEFT, -1, HEAD_FONT_SIZE,
			Color(TEXT_COLOR.r, TEXT_COLOR.g, TEXT_COLOR.b, 0.92 * max_a))
		y += HEAD_LINE_H

func _draw_board(cx: float, b: Dictionary, a: float) -> void:
	var top := GROUND_Y - LEG_H - PANEL_H
	var left := cx - PANEL_W * 0.5
	# 两条支撑腿 + 牌面剪影：没照到光时只看到暗色立牌，不显示收款码
	draw_line(Vector2(cx - 34.0, top + PANEL_H - 2.0), Vector2(cx - 38.0, GROUND_Y), DARK_POST, 5.0)
	draw_line(Vector2(cx + 34.0, top + PANEL_H - 2.0), Vector2(cx + 38.0, GROUND_Y), DARK_POST, 5.0)
	draw_rect(Rect2(left, top, PANEL_W, PANEL_H), DARK_PANEL, true)
	draw_rect(Rect2(left, top, PANEL_W, PANEL_H), DARK_EDGE, false, 2.0)
	if a <= 0.01:
		return
	# 照到光：牌面泛暖光 + 收款码白底
	draw_rect(Rect2(left + 2.0, top + 2.0, PANEL_W - 4.0, PANEL_H - 4.0), Color(0.90, 0.82, 0.60, 0.14 * a), true)
	var qr_x := cx - QR_SIZE * 0.5
	var qr_y := top + (PANEL_H - QR_SIZE) * 0.5
	# 白底在二维码四周各留 8 世界像素（约 4 个模块宽）作静区，保证手机能稳定扫码
	draw_rect(Rect2(qr_x - 8.0, qr_y - 8.0, QR_SIZE + 16.0, QR_SIZE + 16.0), Color(1.0, 1.0, 1.0, 0.97 * a), true)
	var tex = b.get("tex")
	if tex != null:
		draw_texture_rect(tex, Rect2(qr_x, qr_y, QR_SIZE, QR_SIZE), false, Color(1.0, 1.0, 1.0, a))
	else:
		# 还没放收款码图片：给明确占位提示，不伪造二维码
		var miss_lines := str(b.get("missing", "收款码\n待放置")).split("\n")
		var my := qr_y + QR_SIZE * 0.5 - float(miss_lines.size() - 1) * 8.0
		for ml in miss_lines:
			var mw := font.get_string_size(ml, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
			draw_string(font, Vector2(cx - mw * 0.5, my), ml, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.18, 0.18, 0.20, a))
			my += 16.0
	# 牌子名称（写在牌面上方）
	var label := str(b.get("label", ""))
	if label != "":
		var lw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		draw_string(font, Vector2(cx - lw * 0.5, top - 6.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12,
			Color(0.92, 0.85, 0.66, 0.95 * a))

## 按最大宽度逐字折行（中文没有空格）
func _wrap(text: String) -> Array:
	var lines: Array = []
	for para in text.replace("\r", "").split("\n"):
		var cur := ""
		for i in para.length():
			var ch := para[i]
			var trial := cur + ch
			if cur != "" and font.get_string_size(trial, HORIZONTAL_ALIGNMENT_LEFT, -1, HEAD_FONT_SIZE).x > _head_max_w():
				lines.append(cur)
				cur = ch
			else:
				cur = trial
		if cur != "":
			lines.append(cur)
	return lines