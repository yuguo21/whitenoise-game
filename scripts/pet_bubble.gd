extends Node2D
## 宠物头顶对话框：贴在小猫/小狗/小猪/小鹿头顶，显示宠物回复玩家的内容
## 淡入淡出；支持流式更新（模型逐字生成时实时刷新，生成完再计时淡出）
## 本地原点 (0,0) = 气泡尾巴尖，正好落在宠物头顶

const FS := 16
const LINE_H := 22.0
const MAX_TEXT_W := 224.0
const PAD := Vector2(11.0, 8.0)
const TAIL_H := 11.0
const MAX_LINES := 5

var font: SystemFont
var text := ""
var alpha := 0.0

var _lines: Array = []
var _target := 0.0
var _hold := 0.0
var _sticky := false
var _sb: StyleBoxFlat

func _ready() -> void:
	font = SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei", "Noto Sans CJK SC", "SimHei", "Arial"])
	_sb = StyleBoxFlat.new()
	_sb.set_border_width_all(1)
	_sb.set_corner_radius_all(10)
	visible = false
	z_index = 6

## 开始流式回复：立刻淡入显示第一段文字，保持显示直到 finish
func begin_stream(t: String) -> void:
	_sticky = true
	_hold = 0.0
	_target = 1.0
	visible = true
	_set_text(t)

func set_stream(t: String) -> void:
	_sticky = true
	_target = 1.0
	visible = true
	_set_text(t)

## 一次性显示完整一句话，停留一会儿后自动淡出
func show_text(t: String) -> void:
	_sticky = false
	_hold = clampf(3.4 + float(t.length()) * 0.12, 3.4, 10.0)
	_target = 1.0
	visible = true
	_set_text(t)

func hide_now() -> void:
	_sticky = false
	_hold = 0.0
	_target = 0.0
	alpha = 0.0
	text = ""
	_lines = []
	visible = false
	queue_redraw()

func is_showing() -> bool:
	return visible and _target > 0.0

func _set_text(t: String) -> void:
	text = t
	_lines = _wrap(t)
	queue_redraw()

func _process(dt: float) -> void:
	if not visible:
		return
	if _target > alpha:
		alpha = minf(1.0, alpha + dt * 5.0)       # 约 0.2 秒淡入
	else:
		alpha = maxf(0.0, alpha - dt * 2.4)       # 约 0.4 秒淡出
	if not _sticky:
		_hold -= dt
		if _hold <= 0.0:
			_target = 0.0
	if alpha <= 0.005 and _target <= 0.0:
		visible = false
	queue_redraw()

func _wrap(s: String) -> Array:
	if font == null:
		font = SystemFont.new()
		font.font_names = PackedStringArray(["Microsoft YaHei", "Noto Sans CJK SC", "SimHei", "Arial"])
	var out: Array = []
	for para in s.split("\n"):
		var cur := ""
		for i in para.length():
			var ch := para.substr(i, 1)
			var cand := cur + ch
			if cur != "" and font.get_string_size(cand, HORIZONTAL_ALIGNMENT_LEFT, -1, FS).x > MAX_TEXT_W:
				# 标点不单独掉到下一行：允许标点悬挂在行尾
				if _is_punct(ch):
					cur = cand
					continue
				out.append(cur)
				cur = ch
			else:
				cur = cand
		if cur != "":
			out.append(cur)
	if out.is_empty():
		out.append("")
	if out.size() > MAX_LINES:
		out.resize(MAX_LINES)
	return out

func _is_punct(ch: String) -> bool:
	return ch in ["。", "，", "、", "；", "：", "！", "？", "…", "—", "～", "”", "’", "》", "」", "）", ".", ",", "!", "?", ";", ":", ")", "~"]

func _draw() -> void:
	if font == null or alpha <= 0.01:
		return
	var a := clampf(alpha, 0.0, 1.0)
	var maxw := 0.0
	for ln in _lines:
		maxw = maxf(maxw, font.get_string_size(str(ln), HORIZONTAL_ALIGNMENT_LEFT, -1, FS).x)
	var box_w := maxf(maxw + PAD.x * 2.0, 44.0)
	var box_h := float(_lines.size()) * LINE_H + PAD.y * 2.0
	var bx := -box_w * 0.5
	var by := -box_h - TAIL_H
	_sb.bg_color = Color(0.07, 0.09, 0.13, 0.92 * a)
	_sb.border_color = Color(0.56, 0.74, 0.96, 0.82 * a)
	draw_style_box(_sb, Rect2(bx, by, box_w, box_h))
	# 指向宠物的小尾巴
	draw_colored_polygon(PackedVector2Array([
		Vector2(-6.0, by + box_h - 1.0), Vector2(6.0, by + box_h - 1.0), Vector2(0.0, 0.0),
	]), Color(0.07, 0.09, 0.13, 0.92 * a))
	draw_line(Vector2(-5.5, by + box_h), Vector2(0.0, 0.0), Color(0.56, 0.74, 0.96, 0.82 * a), 1.0)
	draw_line(Vector2(5.5, by + box_h), Vector2(0.0, 0.0), Color(0.56, 0.74, 0.96, 0.82 * a), 1.0)
	draw_line(Vector2(-5.5, by + box_h), Vector2(5.5, by + box_h), Color(0.56, 0.74, 0.96, 0.82 * a), 1.0)
	# 文字
	var baseline := by + PAD.y + FS
	for i in _lines.size():
		var ln := str(_lines[i])
		var w := font.get_string_size(ln, HORIZONTAL_ALIGNMENT_LEFT, -1, FS).x
		draw_string(font, Vector2(-w * 0.5, baseline + float(i) * LINE_H), ln, HORIZONTAL_ALIGNMENT_LEFT, -1, FS, Color(0.93, 0.96, 1.0, a))