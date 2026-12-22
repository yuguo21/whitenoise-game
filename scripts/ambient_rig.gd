extends Node
## 环境低语装配器（给 9 个手工场景用）
## 一次性建好「耳语文字 + 影子同伴」，场景每帧调 sync() 即可
## （宠物由 control_bar.gd 自动挂到场景根节点，提醒结果由本装配器转给宠物头顶气泡）
## 用法：
##   var _rig: Node
##   if _rig == null and player != null and not preset_vecs.is_empty():
##       _rig = preload("res://scripts/ambient_rig.gd").new()
##       add_child(_rig)
##       _rig.build(self, player, font, title_txt)
##   _rig.sync(seg, preset_vecs[seg], seg_label)

var player: Node2D = null
var whisper: Node2D = null
var companion: Node2D = null
var ambient: Node = null

var _scene := ""
var _built := false

func build(host: Node2D, p: Node2D, f: Font, scene_title: String) -> void:
	if _built or p == null:
		return
	_built = true
	player = p
	_scene = scene_title

	ambient = Node.new()
	ambient.set_script(load("res://scripts/ambient_say.gd"))
	host.add_child(ambient)
	ambient.said.connect(_on_said)

	whisper = Node2D.new()
	whisper.set_script(load("res://scripts/whisper.gd"))
	whisper.z_index = 4
	whisper.font = f
	host.add_child(whisper)

	companion = Node2D.new()
	companion.set_script(load("res://scripts/companion.gd"))
	host.add_child(companion)
	companion.setup(player, whisper, ambient, Callable(self, "_ctx"))

## 每帧同步：判断当前路段是否无声，影子跟上来；段名变了就更新上下文
func sync(seg: int, vec: Array, seg_label: String = "") -> void:
	if not _built:
		return
	_seg_label = seg_label
	var silent := vec.is_empty()
	if not silent:
		var total := 0.0
		for v in vec:
			total += absf(float(v))
		silent = total < 0.01
	if player != null:
		player.hide_shadow = silent
	companion.set_silent(silent, seg)

var _seg_label := ""

func _ctx() -> Dictionary:
	var t := Time.get_datetime_dict_from_system()
	return {
		"time": "%02d:%02d" % [int(t["hour"]), int(t["minute"])],
		"scene": _scene,
		"seg": _seg_label,
	}

func _on_said(text: String, kind: String) -> void:
	if kind == "shadow":
		if whisper == null or player == null:
			return
		var at: Vector2 = player.position + Vector2(0, -104)
		if companion != null and bool(companion.active):
			at = companion.position + Vector2(0, -100)
		whisper.show_at(at, text)
		return
	var pet := get_tree().get_first_node_in_group("pet")
	if pet != null and pet.has_method("say"):
		pet.say(text)
