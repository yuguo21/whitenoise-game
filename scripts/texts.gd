extends Node2D
## 留言层：字挂在世界坐标上（写的人站的那个坐标上方），只把被手电筒照到的字画出来
## 排版在这里做：先按最大宽度折行算出每条留言的方框，再从上往下放；
## 同一个坐标或 x 相近的框只要重叠，就把后来的那一条往上抬，保证永远不叠字

const GROUND_Y := 560.0
const FONT_SIZE := 12     # 竖屏相机放大 1.78 倍后≈21 像素，和原来横屏的观感接近
const META_SIZE := 9
const LINE_H := 17.0
const META_H := 13.0
const MAX_TEXT_W := 240.0     # 单行文字的最大宽度（竖屏相机放大后 240 世界单位≈427 像素，不会被屏幕边缘裁掉）
const PAD_X := 12.0           # 两个框之间横向至少留这么多
const PAD_Y := 8.0            # 纵向至少留这么多

var items: Array = []         # 每条: {x, y, text, who, date, a, lines, meta, w, h, bottom}
var font: SystemFont
## 相机中心世界 x（各场景主脚本每帧写入）：竖屏可见世界宽度只有约 405，字框贴到屏幕边缘时往屏内挪，避免被裁掉
var cam_x := 0.0

func _meta_of(m: Dictionary) -> String:
	var who := str(m.get("who", ""))
	var date := str(m.get("date", ""))
	if who != "" and date != "":
		return "%s · %s" % [who, date]
	if who != "":
		return who
	return date

## 按最大宽度逐字折行（中文没有空格，按字符折最稳）
func _wrap(text: String) -> Array:
	var lines: Array = []
	var cur := ""
	for i in text.length():
		var ch := text[i]
		if ch == "\n":
			lines.append(cur)
			cur = ""
			continue
		var trial := cur + ch
		if cur != "" and font.get_string_size(trial, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x > MAX_TEXT_W:
			lines.append(cur)
			cur = ch
		else:
			cur = trial
	if cur != "" or lines.is_empty():
		lines.append(cur)
	return lines

## 重新排版：每条留言按自己的文字量出方框，重叠就往上抬
func compute_layout(list: Array) -> void:
	for m in list:
		var lines := _wrap(str(m["text"]))
		var meta := _meta_of(m)
		var w := 0.0
		for ln in lines:
			w = maxf(w, font.get_string_size(str(ln), HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x)
		if meta != "":
			w = maxf(w, font.get_string_size(meta, HORIZONTAL_ALIGNMENT_LEFT, -1, META_SIZE).x)
		w = maxf(w, 24.0)
		m["lines"] = lines
		m["meta"] = meta
		m["w"] = w
		m["h"] = lines.size() * LINE_H + (META_H if meta != "" else 0.0)

	# 按 x 从左到右依次落位（同 x 的保持文件里的先后顺序）
	var order: Array = list.duplicate()
	order.sort_custom(func(a, b): return float(a["x"]) < float(b["x"]))
	var placed: Array = []
	for m in order:
		var w := float(m["w"])
		var h := float(m["h"])
		var x := float(m["x"])
		var bottom := GROUND_Y - 72.0 - float(m["y"])    # 方框底边（字的锚点高度）
		var guard := 0
		var clear := false
		while not clear and guard < 500:
			guard += 1
			clear = true
			var l := x - PAD_X
			var r := x + w + PAD_X
			var t := bottom - h - PAD_Y
			var b := bottom + PAD_Y
			for p in placed:
				var pl := float(p["x"]) - PAD_X
				var pr := float(p["x"]) + float(p["w"]) + PAD_X
				var pt := float(p["bottom"]) - float(p["h"]) - PAD_Y
				var pb := float(p["bottom"]) + PAD_Y
				if l < pr and r > pl and t < pb and b > pt:
					# 和已放好的某条撞了：整条抬到它的上边（再留一点空）
					bottom = pt - PAD_Y
					clear = false
		m["bottom"] = bottom
		placed.append(m)

func _draw() -> void:
	if font == null:
		return
	for m in items:
		var a: float = m["a"]
		if a <= 0.01:
			continue
		var x: float = m["x"]
		var w: float = m["w"]
		var bottom: float = m["bottom"]
		var top: float = bottom - float(m["h"])
		var col := Color(0.90, 0.96, 0.84, a)
		var glow := Color(0.72, 0.86, 0.62, a * 0.25)
		var lines: Array = m["lines"]

		# 正文左边缘落在坐标 x 上；若字框会超出竖屏可见范围，就整体往屏内挪
		var draw_x: float = x
		if cam_x != 0.0:
			var half := 204.0
			if draw_x + w > cam_x + half:
				draw_x = cam_x + half - w
			if draw_x < cam_x - half:
				draw_x = cam_x - half
		var y := top + float(FONT_SIZE)
		for ln in lines:
			draw_string(font, Vector2(draw_x + 1.0, y + 1.0), str(ln),
				HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, glow)
			draw_string(font, Vector2(draw_x, y), str(ln),
				HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, col)
			y += LINE_H

		# 名字 · 时间，小一号，压在正文下面
		var meta := str(m["meta"])
		if meta != "":
			draw_string(font, Vector2(draw_x, top + lines.size() * LINE_H + 12.0), meta,
				HORIZONTAL_ALIGNMENT_LEFT, -1, META_SIZE, Color(0.64, 0.76, 0.64, a * 0.78))

		# 一条极细的竖线，把字和地面上的坐标连起来
		draw_line(Vector2(x, bottom + 2.0), Vector2(x, GROUND_Y - 6.0),
			Color(0.58, 0.72, 0.58, a * 0.16), 1.0)