extends Control
## HUD：左上天气状态与手电筒状态，底部操作提示

var rain := 0.0
var wind := 0.0
var state_name := ""
var lamp_on := true
var visible_texts := 0
var total_texts := 0
var err := ""
var font: SystemFont

func _ready() -> void:
	font = SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei", "Noto Sans CJK SC", "SimHei", "Arial"])
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func update_state(p_rain: float, p_wind: float, p_name: String,
		p_lamp: bool = true, p_visible: int = 0, p_total: int = 0, p_err: String = "") -> void:
	rain = p_rain
	wind = p_wind
	state_name = p_name
	lamp_on = p_lamp
	visible_texts = p_visible
	total_texts = p_total
	err = p_err
	queue_redraw()

func _draw() -> void:
	var white := Color(0.90, 0.94, 1.0, 0.95)
	var dim := Color(0.62, 0.70, 0.80, 0.85)

	# 左上：标题与天气
	draw_rect(Rect2(16, 16, 330, 118), Color(0.04, 0.05, 0.07, 0.62))
	draw_string(font, Vector2(30, 44), "Distant Thunder · 天气漫步", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, white)
	draw_string(font, Vector2(30, 70), "雨强 %d%%   风力 %d%%" % [int(rain * 100.0), int(wind * 100.0)], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, dim)
	draw_string(font, Vector2(30, 94), state_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.55, 0.78, 1.0))
	var lamp_txt := "手电筒 开 · 光里 %d/%d 条字" % [visible_texts, total_texts] if lamp_on else "手电筒 关（F 打开）"
	var lamp_col := Color(0.86, 0.85, 0.62) if lamp_on else Color(0.85, 0.65, 0.45)
	draw_string(font, Vector2(30, 118), lamp_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, lamp_col)
	if err != "":
		draw_string(font, Vector2(30, 134), "数据：%s" % err, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.86, 0.48, 0.42))