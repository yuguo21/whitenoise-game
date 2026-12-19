extends Control
## Flying Fortress · 飞行堡垒 的 HUD：左上段落 + 当前预设 + 手电筒状态

var seg := 0
var seg_total := 14
var preset_cn := ""
var preset_en := ""
var playing := true
var lamp_on := true
var visible_texts := 0
var total_texts := 0
var err := ""
var font: SystemFont

func _ready() -> void:
	font = SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei", "Noto Sans CJK SC", "SimHei", "Arial"])
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func update_state(p_seg: int, p_total: int, p_cn: String, p_en: String, p_playing: bool,
		p_lamp: bool = true, p_visible: int = 0, p_total_texts: int = 0, p_err: String = "") -> void:
	seg = p_seg
	seg_total = p_total
	preset_cn = p_cn
	preset_en = p_en
	playing = p_playing
	lamp_on = p_lamp
	visible_texts = p_visible
	total_texts = p_total_texts
	err = p_err
	queue_redraw()

func _draw() -> void:
	var white := Color(0.93, 0.93, 0.96, 0.95)
	var dim := Color(0.65, 0.70, 0.78, 0.85)
	# 段落用铝灰 → 铝黄（机舱内饰色），不随段号彩虹跳变
	var accent := Color(0.72, 0.80, 0.86).lerp(Color(0.90, 0.78, 0.46), float(seg) / float(maxi(seg_total - 1, 1)))

	draw_rect(Rect2(16, 16, 380, 118), Color(0.04, 0.05, 0.055, 0.68))
	draw_string(font, Vector2(30, 44), "Flying Fortress · 飞行堡垒", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, white)
	draw_string(font, Vector2(30, 70), "段落 %d/%d · %s" % [seg + 1, seg_total, preset_cn], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, accent)
	draw_string(font, Vector2(30, 94), "预设 %s · %s" % [preset_en, "播放中" if playing else "已暂停"], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, dim)
	var lamp_txt := "手电筒 开 · 光里 %d/%d 条字" % [visible_texts, total_texts] if lamp_on else "手电筒 关（F 打开）"
	var lamp_col := Color(0.90, 0.82, 0.62) if lamp_on else Color(0.85, 0.65, 0.45)
	draw_string(font, Vector2(30, 118), lamp_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, lamp_col)
	if err != "":
		draw_string(font, Vector2(30, 134), "数据：%s" % err, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.86, 0.48, 0.42))