extends Control
## 开始菜单：黑底纯文字列表，选一个声音世界进去
## ↑ ↓ / W S 选择，Enter 或 空格 进入，Esc 退出；也可以鼠标点

const ITEMS := [
	{
		"title": "Distant Thunder · 雨天漫步",
		"desc": "从岩棚下走进瓢泼大雨，声音跟着雨势变；手电筒照出别人留在坐标上的字",
		"scene": "res://main.tscn",
	},
	{
		"title": "Black Hole · 夜路",
		"desc": "夜晚的公路上，天上有一只巨大的眼睛盯着你；越往前走，声音越深",
		"scene": "res://blackhole.tscn",
	},
	{
		"title": "Isochronic Tones · 星空",
		"desc": "夜空里有十颗彩色的星，路分十三段，走进哪一段就换成哪一段的脑波预设，星星也跟着重新排列",
		"scene": "res://isochronic.tscn",
	},
	{
		"title": "Buddhist Ceremony · 天上那张嘴",
		"desc": "暮色天空里有一张巨大的嘴一直说着话；路分十二段，走进哪一段就换成哪一段的祭典之声",
		"scene": "res://ceremony.tscn",
	},
	{
		"title": "Fireworks · 夜晚的烟花",
		"desc": "深夜的天空里烟花不停升空炸开；路分十段，走进哪一段就换成哪一段的烟花声，烟花颜色也跟着换",
		"scene": "res://fireworks.tscn",
	},
	{
		"title": "Dark Dungeon · 蓝鲸",
		"desc": "幽暗的地牢上空，一只半透明的蓝鲸在游荡、不时张开嘴；路分十二段，走进哪一段就换成哪一段的地牢声",
		"scene": "res://dungeon.tscn",
	},
	{
		"title": "Berber Tent · 月下帐篷",
		"desc": "撒哈拉夜晚的柏柏尔帐篷：大月亮、骆驼商队剪影挂在星空上；路分十二段，从帐外走进睡铺、炉茶与厨房",
		"scene": "res://berber.tscn",
	},
	{
		"title": "Autumn Walk · 秋日漫步",
		"desc": "深秋霜后的枯林小径：残叶、乌鸦、会唱歌的树，走到尽头雷雨散开；路分十二段，一段一景一声音",
		"scene": "res://autumn.tscn",
	},
	{
		"title": "Flying Fortress · 飞行堡垒",
		"desc": "B-17 机舱里的铝制通道，舷窗外云海、编队、探照灯与高炮火；路分十四段，从熄灯怠速一路走到震耳欲聋",
		"scene": "res://flying.tscn",
	},
]

const ITEM_X := 300.0
const ITEM_W := 680.0
const ITEM_H := 44.0
const ITEM_Y0 := 230.0
const ITEM_GAP := 45.0

var sel := 0
var font: SystemFont
var _hover := -1

func _ready() -> void:
	font = SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei", "Noto Sans CJK SC", "SimHei", "Arial"])
	set_process(false)
	queue_redraw()
	# 调试截图：-- --save:menu.png（可选 --sel:1 先切到第二项）
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--sel:"):
			sel = clampi(int(a.split(":")[1]), 0, ITEMS.size() - 1)
			queue_redraw()
		if a.begins_with("--save:"):
			await get_tree().create_timer(0.6).timeout
			var img := get_viewport().get_texture().get_image()
			img.save_png(ProjectSettings.globalize_path("res://" + a.split(":")[1]))
			get_tree().quit()

func _item_rect(i: int) -> Rect2:
	return Rect2(ITEM_X, ITEM_Y0 + i * ITEM_GAP, ITEM_W, ITEM_H)

func _go() -> void:
	var s := str(ITEMS[sel]["scene"])
	if ResourceLoader.exists(s):
		get_tree().change_scene_to_file(s)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_UP, KEY_W:
				sel = (sel + ITEMS.size() - 1) % ITEMS.size()
				queue_redraw()
			KEY_DOWN, KEY_S:
				sel = (sel + 1) % ITEMS.size()
				queue_redraw()
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				_go()
			KEY_ESCAPE:
				get_tree().quit()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var h := -1
		for i in ITEMS.size():
			if _item_rect(i).has_point(event.position):
				h = i
		if h != _hover:
			_hover = h
			if h >= 0:
				sel = h
			queue_redraw()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		for i in ITEMS.size():
			if _item_rect(i).has_point(event.position):
				sel = i
				_go()
				return

func _draw() -> void:
	# 底色：近黑，微微偏蓝
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.024, 0.028, 0.040))

	# 标题
	var tw := font.get_string_size("白噪音 · 小游戏", HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
	draw_string(font, Vector2((1280.0 - tw) * 0.5, 170.0), "白噪音 · 小游戏", HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Color(0.90, 0.94, 0.98))
	var sub := "声音都是白噪音的切片 —— 选一个世界走进去"
	var sw := font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	draw_string(font, Vector2((1280.0 - sw) * 0.5, 204.0), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.45, 0.52, 0.60))

	# 分割线
	draw_line(Vector2(400, 222), Vector2(880, 222), Color(0.18, 0.22, 0.28), 1.0)

	# 列表
	for i in ITEMS.size():
		var r := _item_rect(i)
		var act := (i == sel)
		if act:
			draw_rect(r, Color(0.075, 0.10, 0.135, 0.95))
			draw_rect(Rect2(r.position.x, r.position.y, 4, r.size.y), Color(0.42, 0.72, 0.95))
		# 序号
		draw_string(font, Vector2(r.position.x + 26, r.position.y + 29), "%d" % (i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 17,
			Color(0.42, 0.72, 0.95) if act else Color(0.34, 0.40, 0.48))
		# 标题
		var tcol := Color(0.94, 0.97, 1.0) if act else Color(0.62, 0.69, 0.78)
		draw_string(font, Vector2(r.position.x + 66, r.position.y + 21), str(ITEMS[i]["title"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 19, tcol)
		# 说明
		var dcol := Color(0.56, 0.64, 0.72) if act else Color(0.38, 0.44, 0.52)
		draw_string(font, Vector2(r.position.x + 66, r.position.y + 38), str(ITEMS[i]["desc"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, dcol)
		# 选中标记
		if act:
			draw_string(font, Vector2(r.position.x + r.size.x - 42, r.position.y + 28), "▸", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.42, 0.72, 0.95))

	# 底部操作提示
	var hint := "↑ ↓ 或 W/S 选择     Enter / 空格 进入     Esc 退出     （也可以鼠标点）"
	var hw := font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	draw_string(font, Vector2((1280.0 - hw) * 0.5, 676.0), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.45, 0.52, 0.60))