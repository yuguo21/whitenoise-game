extends Control
## 开始菜单里的列表区：柔和圆角卡片，只画可视范围内的项，超出部分由 clip_contents 裁掉
## sel / hover / scroll 由 menu.gd 写入

const AudioStore := preload("res://scripts/audio_store.gd")

var items: Array = []
var sel := 0
var hover := -1
var scroll := 0.0
var font: SystemFont
var anim_t := 0.0

const ITEM_X := 40.0
const ITEM_W := 620.0
const ITEM_H := 92.0
const ITEM_GAP := 104.0

## 把说明按宽度折成最多 max_lines 行（竖屏卡片窄，长说明折两行，超出加省略号）
func _wrap_lines(text: String, max_w: float, fs: int, max_lines: int) -> Array:
	var out: Array = []
	var cur := ""
	var truncated := false
	for i in text.length():
		var ch := text.substr(i, 1)
		var cand := cur + ch
		if cur != "" and font.get_string_size(cand, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > max_w:
			out.append(cur)
			if out.size() >= max_lines:
				truncated = true
				break
			cur = ch
		else:
			cur = cand
	if not truncated and cur != "":
		if out.size() >= max_lines:
			truncated = true
		else:
			out.append(cur)
	if truncated and not out.is_empty():
		var last := str(out[out.size() - 1])
		while last.length() > 1 and font.get_string_size(last + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > max_w:
			last = last.substr(0, last.length() - 1)
		out[out.size() - 1] = last + "…"
	return out

var _style_norm: StyleBoxFlat
var _style_hover: StyleBoxFlat
var _style_act: StyleBoxFlat
var _style_bar: StyleBoxFlat

func _ready() -> void:
	var mk := func(bg: Color, border: Color, shadow: int) -> StyleBoxFlat:
		var sb := StyleBoxFlat.new()
		sb.bg_color = bg
		sb.border_color = border
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(14)
		sb.anti_aliasing = true
		if shadow > 0:
			sb.shadow_size = shadow
			sb.shadow_color = Color(0.0, 0.0, 0.0, 0.22)
			sb.shadow_offset = Vector2(0.0, 3.0)
		return sb
	_style_norm = mk.call(Color(0.072, 0.098, 0.140, 0.62), Color(0.68, 0.78, 0.92, 0.055), 0)
	_style_hover = mk.call(Color(0.094, 0.126, 0.180, 0.76), Color(0.78, 0.85, 0.95, 0.12), 0)
	_style_act = mk.call(Color(0.145, 0.184, 0.244, 0.94), Color(0.96, 0.80, 0.56, 0.42), 6)
	_style_bar = StyleBoxFlat.new()
	_style_bar.bg_color = Color(0.96, 0.80, 0.55, 0.86)
	_style_bar.set_corner_radius_all(3)
	_style_bar.anti_aliasing = true

func _process(delta: float) -> void:
	anim_t += delta
	queue_redraw()

func _draw() -> void:
	if font == null:
		return
	var pulse := 0.5 + 0.5 * sin(anim_t * 1.9)
	if _style_act != null:
		_style_act.border_color = Color(0.97, 0.81, 0.57, 0.34 + 0.18 * pulse)
		_style_bar.bg_color = Color(0.97, 0.82, 0.58, 0.72 + 0.22 * pulse)

	for i in items.size():
		var y := float(i) * ITEM_GAP - scroll
		if y + ITEM_H < 0.0 or y > size.y:
			continue
		var r := Rect2(ITEM_X, y, ITEM_W, ITEM_H)
		var act := (i == sel)
		var hov := (i == hover) and not act
		if act:
			draw_style_box(_style_act, r)
		elif hov:
			draw_style_box(_style_hover, r)
		else:
			draw_style_box(_style_norm, r)

		# 选中卡片左侧的暖色小竖条
		if act:
			draw_style_box(_style_bar, Rect2(r.position.x + 1.0, r.position.y + 18.0, 4.0, r.size.y - 36.0))

		# 序号圆牌
		var badge_c := Vector2(r.position.x + 36.0, r.position.y + r.size.y * 0.5)
		var badge_bg := Color(0.97, 0.81, 0.56, 0.16) if act else Color(0.62, 0.72, 0.86, 0.085)
		draw_circle(badge_c, 14.5, badge_bg)
		var num_str := str(i + 1)
		var nw := font.get_string_size(num_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		var ncol := Color(0.98, 0.85, 0.62, 0.96) if act else Color(0.62, 0.71, 0.83, 0.82)
		draw_string(font, Vector2(badge_c.x - nw * 0.5, badge_c.y + 4.6), num_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, ncol)

		# 标题与说明（说明最多两行，超出省略）
		var tcol := Color(0.98, 0.95, 0.89) if act else Color(0.78, 0.84, 0.91)
		draw_string(font, Vector2(r.position.x + 66.0, r.position.y + 32.0), str(items[i]["title"]),
			HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 66.0 - 160.0, 20, tcol)
		var dcol := Color(0.72, 0.79, 0.88) if act else Color(0.50, 0.58, 0.68)
		var dlines := _wrap_lines(str(items[i]["desc"]), r.size.x - 66.0 - 96.0, 13, 2)
		for li in dlines.size():
			draw_string(font, Vector2(r.position.x + 66.0, r.position.y + 55.0 + float(li) * 20.0), str(dlines[li]),
				HORIZONTAL_ALIGNMENT_LEFT, -1, 13, dcol)

		# 未内置音频的场景：右侧显示“需下载 / 已下载”
		var sc := str(items[i]["scene"])
		var dir := AudioStore.dir_for_scene(sc)
		if dir != "" and not AudioStore.is_bundled(dir):
			if AudioStore.is_ready(dir):
				draw_string(font, Vector2(r.position.x + r.size.x - 150.0, r.position.y + 79.0), "已下载",
					HORIZONTAL_ALIGNMENT_RIGHT, 66, 12, Color(0.57, 0.82, 0.66, 0.92))
			else:
				draw_string(font, Vector2(r.position.x + r.size.x - 150.0, r.position.y + 79.0), "需下载",
					HORIZONTAL_ALIGNMENT_RIGHT, 66, 12, Color(0.62, 0.76, 0.93, 0.88))

		# 收藏星标（点星标只切换收藏，不会进入场景）
		var fav := FavoritesService.is_fav(sc)
		var star := "★" if fav else "☆"
		var star_sz := 24
		var sw := font.get_string_size(star, HORIZONTAL_ALIGNMENT_LEFT, -1, star_sz).x
		var star_cx := r.position.x + r.size.x - 52.0
		var star_col := Color(0.98, 0.83, 0.55, 0.95) if fav else Color(0.62, 0.71, 0.83, 0.55)
		if hov or act:
			star_col.a = minf(1.0, star_col.a + 0.25)
		draw_string(font, Vector2(star_cx - sw * 0.5, r.position.y + 55.0), star,
			HORIZONTAL_ALIGNMENT_LEFT, -1, star_sz, star_col)

		# 选中时的柔和右箭头
		if act:
			draw_string(font, Vector2(r.position.x + r.size.x - 24.0, r.position.y + 56.0), "›",
				HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(0.97, 0.83, 0.60, 0.55 + 0.28 * pulse))

	# 上下渐隐，提示列表还能继续滑动
	var content_h := 0.0 if items.is_empty() else float(items.size() - 1) * ITEM_GAP + ITEM_H
	var max_s := maxf(0.0, content_h - size.y)
	var fade_col := Color(0.041, 0.054, 0.088)
	var fade_h := 38.0
	var steps := 10
	if scroll > 0.5:
		var top_a := clampf(1.0 - scroll / 26.0, 0.0, 1.0)
		for k in steps:
			var f := 1.0 - float(k) / float(steps)
			var a := 0.94 * top_a * pow(f, 1.45)
			draw_rect(Rect2(ITEM_X - 14.0, fade_h * float(k) / float(steps), ITEM_W + 28.0, fade_h / float(steps) + 1.0),
				Color(fade_col.r, fade_col.g, fade_col.b, a))
	if scroll < max_s - 0.5:
		var bot_a := clampf(1.0 - (max_s - scroll) / 26.0, 0.0, 1.0)
		for k in steps:
			var f := float(k + 1) / float(steps)
			var a := 0.96 * bot_a * pow(f, 1.45)
			draw_rect(Rect2(ITEM_X - 14.0, size.y - fade_h + fade_h * float(k) / float(steps), ITEM_W + 28.0, fade_h / float(steps) + 1.0),
				Color(fade_col.r, fade_col.g, fade_col.b, a))
