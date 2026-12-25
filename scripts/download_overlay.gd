extends Control
## 公共下载遮罩：场景音频按需下载 / 宠物模块（本地模型组件）按需下载 共用
## 显示进度条、下载确认、取消/重试按钮；由 control_bar.gd 控制显示与填充数据

## 面板按实际屏幕尺寸居中（竖屏 720x1280 时仍是 Rect2(40, 430, 640, 380)）
func _panel() -> Rect2:
	var w := minf(640.0, maxf(280.0, size.x - 80.0))
	return Rect2((size.x - w) * 0.5, maxf(80.0, (size.y - 380.0) * 0.5 - 20.0), w, 380.0)
const BTN_W := 180.0
const BTN_H := 48.0

var kind := "audio"          # audio / component
var state := "downloading"   # confirm / downloading / error / done
var title := ""
var dir_name := ""
var done_bytes := 0
var total_bytes := 0
var files_done := 0
var files_total := 0
var message := ""
var head_text := "正在下载场景音频…"
var desc_text := ""
var done_text := "下载完成，正在进入场景…"
var font: SystemFont

func _reset_common() -> void:
	done_bytes = 0
	total_bytes = 0
	files_done = 0
	files_total = 0
	message = ""
	visible = true
	queue_redraw()

func show_download(item_title: String, dir: String) -> void:
	kind = "audio"
	state = "downloading"
	title = item_title
	dir_name = dir
	head_text = "正在下载场景音频…"
	desc_text = "音频包：" + dir + "  ·  仅首次进入下载，之后离线可用"
	done_text = "下载完成，正在进入场景…"
	_reset_common()

func show_component_confirm(model_name: String, size_text: String) -> void:
	kind = "component"
	state = "confirm"
	title = "宠物模块"
	dir_name = ""
	head_text = "下载宠物模块？"
	desc_text = "本地小模型 " + model_name + " · " + size_text + " · 下载后宠物陪伴与对话可离线使用，不需要可不下载"
	done_text = "下载完成，正在启用宠物模块…"
	_reset_common()

func show_component_download(model_name: String, size_text: String) -> void:
	kind = "component"
	state = "downloading"
	title = "宠物模块"
	dir_name = ""
	head_text = "正在下载宠物模块…"
	desc_text = "本地小模型 " + model_name + " · " + size_text + " · 只需下载一次，之后离线可用"
	done_text = "下载完成，正在启用宠物模块…"
	_reset_common()

func set_progress(done_b: int, total_b: int, done_f: int, total_f: int) -> void:
	done_bytes = done_b
	total_bytes = total_b
	files_done = done_f
	files_total = total_f
	queue_redraw()

func set_error(msg: String) -> void:
	state = "error"
	message = msg
	queue_redraw()

func set_done(msg: String = "") -> void:
	state = "done"
	message = msg if msg != "" else done_text
	queue_redraw()

func hide_overlay() -> void:
	visible = false
	state = "downloading"
	message = ""
	queue_redraw()

func _buttons() -> Array:
	var out: Array = []
	var pr := _panel()
	var cy := pr.position.y + pr.size.y - 76.0
	if state == "confirm":
		var gap := 32.0
		var x0 := pr.position.x + (pr.size.x - BTN_W * 2.0 - gap) * 0.5
		out.append({"id": "download", "label": "下载", "rect": Rect2(x0, cy, BTN_W, BTN_H)})
		out.append({"id": "cancel", "label": "取消", "rect": Rect2(x0 + BTN_W + gap, cy, BTN_W, BTN_H)})
	elif state == "downloading":
		out.append({"id": "cancel", "label": "取消", "rect": Rect2(pr.position.x + (pr.size.x - BTN_W) * 0.5, cy, BTN_W, BTN_H)})
	elif state == "error":
		var gap := 32.0
		var x0 := pr.position.x + (pr.size.x - BTN_W * 2.0 - gap) * 0.5
		out.append({"id": "retry", "label": "重试", "rect": Rect2(x0, cy, BTN_W, BTN_H)})
		out.append({"id": "cancel", "label": "返回", "rect": Rect2(x0 + BTN_W + gap, cy, BTN_W, BTN_H)})
	return out

func hit(pos: Vector2) -> String:
	for b in _buttons():
		var r: Rect2 = b["rect"]
		if r.has_point(pos):
			return str(b["id"])
	return ""

func _draw() -> void:
	if font == null:
		return
	draw_rect(Rect2(0, 0, size.x, size.y), Color(0.01, 0.012, 0.018, 0.88))
	var pr := _panel()
	draw_rect(pr, Color(0.055, 0.07, 0.095, 0.98))
	draw_rect(pr, Color(0.20, 0.26, 0.34), false, 1.5)
	var cx := pr.position.x + pr.size.x * 0.5
	var x0 := pr.position.x + 50.0

	var head := head_text
	if state == "done":
		head = "下载完成"
	elif state == "error":
		head = "下载失败"
	var hw := font.get_string_size(head, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	draw_string(font, Vector2(cx - hw * 0.5, pr.position.y + 48.0), head, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(0.90, 0.94, 0.98))
	draw_string(font, Vector2(x0, pr.position.y + 82.0), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(0.62, 0.72, 0.84))
	draw_multiline_string(font, Vector2(x0, pr.position.y + 108.0), desc_text, HORIZONTAL_ALIGNMENT_LEFT, pr.size.x - 100.0, 13, 2, Color(0.42, 0.50, 0.60))

	if state == "confirm":
		draw_multiline_string(font, Vector2(x0, pr.position.y + 190.0), "点击「下载」开始，下载过程中可随时取消；不下载不影响正常游玩。", HORIZONTAL_ALIGNMENT_LEFT, pr.size.x - 100.0, 15, 3, Color(0.72, 0.80, 0.90))
	else:
		# 进度条
		var bar := Rect2(x0, pr.position.y + 164.0, pr.size.x - 100.0, 16.0)
		draw_rect(bar, Color(0.12, 0.15, 0.20))
		var ratio := 0.0
		if total_bytes > 0:
			ratio = clampf(float(done_bytes) / float(total_bytes), 0.0, 1.0)
		elif state == "done":
			ratio = 1.0
		if ratio > 0.0:
			draw_rect(Rect2(bar.position.x, bar.position.y, maxf(4.0, bar.size.x * ratio), bar.size.y), Color(0.30, 0.66, 0.94))

		var mb_done := float(done_bytes) / 1048576.0
		var mb_total := float(total_bytes) / 1048576.0
		var line := "%.1f / %.1f MB    文件 %d / %d    %d%%" % [mb_done, mb_total, files_done, files_total, int(ratio * 100.0)]
		draw_string(font, Vector2(x0, pr.position.y + 210.0), line, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.78, 0.85, 0.92))

	if message != "":
		var mcol := Color(0.92, 0.46, 0.42) if state == "error" else Color(0.46, 0.84, 0.62)
		draw_multiline_string(font, Vector2(x0, pr.position.y + 246.0), message, HORIZONTAL_ALIGNMENT_LEFT, pr.size.x - 100.0, 14, 2, mcol)

	for b in _buttons():
		var r: Rect2 = b["rect"]
		var hot := str(b["id"]) == "retry" or str(b["id"]) == "download"
		draw_rect(r, Color(0.10, 0.14, 0.19) if not hot else Color(0.13, 0.20, 0.28))
		draw_rect(r, Color(0.30, 0.66, 0.94) if hot else Color(0.28, 0.34, 0.42), false, 1.5)
		var lbl := str(b["label"])
		var tw := font.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
		draw_string(font, Vector2(r.position.x + (r.size.x - tw) * 0.5, r.position.y + 31.0), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(0.92, 0.95, 0.99))