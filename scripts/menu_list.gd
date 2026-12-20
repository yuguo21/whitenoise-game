extends Control
## 开始菜单里的列表区：只画可视范围内的项，超出部分由 clip_contents 裁掉
## sel / hover / scroll 由 menu.gd 写入

const AudioStore := preload("res://scripts/audio_store.gd")

var items: Array = []
var sel := 0
var hover := -1
var scroll := 0.0
var font: SystemFont

const ITEM_X := 300.0
const ITEM_W := 680.0
const ITEM_H := 48.0
const ITEM_GAP := 50.0

func _draw() -> void:
	if font == null:
		return
	for i in items.size():
		var y := float(i) * ITEM_GAP - scroll
		if y + ITEM_H < 0.0 or y > size.y:
			continue
		var r := Rect2(ITEM_X, y, ITEM_W, ITEM_H)
		var act := (i == sel)
		var hov := (i == hover) and not act
		if act:
			draw_rect(r, Color(0.075, 0.10, 0.135, 0.95))
			draw_rect(Rect2(r.position.x, r.position.y, 4, r.size.y), Color(0.42, 0.72, 0.95))
		elif hov:
			draw_rect(r, Color(0.050, 0.065, 0.090, 0.80))
		# 序号
		draw_string(font, Vector2(r.position.x + 26, r.position.y + 31), "%d" % (i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 17,
			Color(0.42, 0.72, 0.95) if act else Color(0.34, 0.40, 0.48))
		# 标题
		var tcol := Color(0.94, 0.97, 1.0) if act else Color(0.62, 0.69, 0.78)
		draw_string(font, Vector2(r.position.x + 66, r.position.y + 23), str(items[i]["title"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 19, tcol)
		# 说明
		var dcol := Color(0.56, 0.64, 0.72) if act else Color(0.38, 0.44, 0.52)
		draw_string(font, Vector2(r.position.x + 66, r.position.y + 41), str(items[i]["desc"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, dcol)
		# 未内置音频的场景：右侧显示“需下载 / 已下载”
		var sc := str(items[i]["scene"])
		var dir := AudioStore.dir_for_scene(sc)
		if dir != "" and not AudioStore.is_bundled(dir):
			if AudioStore.is_ready(dir):
				draw_string(font, Vector2(r.position.x + r.size.x - 130, r.position.y + 30), "已下载", HORIZONTAL_ALIGNMENT_RIGHT, 76, 12, Color(0.40, 0.70, 0.52))
			else:
				draw_string(font, Vector2(r.position.x + r.size.x - 130, r.position.y + 30), "需下载", HORIZONTAL_ALIGNMENT_RIGHT, 76, 12, Color(0.46, 0.62, 0.78))
		# 选中标记
		if act:
			draw_string(font, Vector2(r.position.x + r.size.x - 42, r.position.y + 30), "▸", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.42, 0.72, 0.95))