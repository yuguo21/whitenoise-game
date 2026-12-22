extends Node
## 宠物服务（Autoload：PetService）
## 宠物模块与 AI 模块合并后的全局状态：当前选择哪只宠物（小狗 / 小猫 / 小猪 / 小鹿 / 关）、
## 选择持久化到 user://pet.cfg、以及按宠物各自间隔（15 / 30 / 45 / 60 分钟）发出提醒
## 调试命令行：--pet:cat 指定宠物并强制显示（云主机没有原生模型时也能看到宠物）；
##             --pet:off 关闭；--pet-remind:5 把提醒间隔改成 5 秒；--pet-nosave 不写配置文件

signal changed()
signal remind_due(id: String)

const ORDER := ["dog", "cat", "pig", "deer"]
const PETS := {
	"dog": {
		"name": "小狗",
		"name_en": "little dog",
		"interval_min": 15,
		"range": 140,
		"traits": "机警热情，总是以玩家为中心小范围跟着，时不时停下东张西望、低头闻气味",
		"greet": "汪！我是小狗，我会一直跟着你。",
		"prompt_zh": "你是陪着玩家散步的小狗，机警热情、寸步不离，说话直率可爱",
		"prompt_en": "You are a loyal little dog trotting beside the player, alert, cheerful and straightforward.",
	},
	"cat": {
		"name": "小猫",
		"name_en": "little cat",
		"interval_min": 30,
		"range": 120,
		"traits": "安静傲娇，喜欢躲在暗处观察玩家，玩家停下时会悄悄凑近静静趴下",
		"greet": "喵～我是小猫，我一直在暗处看着你。",
		"prompt_zh": "你是陪着玩家的小猫，喜欢躲在暗处观察玩家，安静、傲娇又温柔",
		"prompt_en": "You are a quiet, aloof but gentle little cat who hides in the shadows and watches the player.",
	},
	"pig": {
		"name": "小猪",
		"name_en": "little pig",
		"interval_min": 45,
		"range": 320,
		"traits": "憨厚贪吃，总低着头在中等范围里找东西吃，只有玩家走远了才小跑着追上来",
		"greet": "哼唧～我是小猪，你带吃的了吗？",
		"prompt_zh": "你是陪着玩家的小猪，憨厚贪吃，总在低头找东西吃，说话憨憨的",
		"prompt_en": "You are a chubby, food-loving little pig who keeps sniffing for snacks, simple and sweet.",
	},
	"deer": {
		"name": "小鹿",
		"name_en": "little deer",
		"interval_min": 60,
		"range": -1,
		"traits": "活泼好动，在整个场景里自由奔跑，玩家靠近时会礼貌地对玩家鞠躬",
		"greet": "你好呀，我是小鹿，我在林子里跑来跑去。",
		"prompt_zh": "你是陪着玩家的小鹿，活泼有礼貌，喜欢在场景里奔跑，说话轻快",
		"prompt_en": "You are a lively, polite little deer who loves roaming the whole scene, light-hearted and friendly.",
	},
}

const CFG_PATH := "user://pet.cfg"
const MenuScript := preload("res://scripts/menu.gd")
const NW_INDEX := "res://data/nw_index.json"

var pet_id := "dog"        # "" 表示关闭宠物（同时关闭对话输入行）
var force_show := false    # 调试：没有下载模型组件也把宠物显示出来
var elapsed := 0.0
var _override_sec := 0.0
var _due := false
var _can_save := true
var _title_cache := ""
var _title_scene := ""
var _title_value := ""

func _ready() -> void:
	_load_cfg()
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a == "--pet-nosave":
			_can_save = false
		elif a.begins_with("--pet-remind:"):
			var v := a.substr("--pet-remind:".length()).strip_edges()
			if v.is_valid_float():
				_override_sec = maxf(1.0, float(v))
		elif a.begins_with("--pet:"):
			var id := a.substr("--pet:".length()).strip_edges()
			if id == "off":
				pet_id = ""
			elif PETS.has(id):
				pet_id = id
				force_show = true
		elif a == "--pet-force":
			force_show = true
	elapsed = 0.0
	_due = false

func pet_name(id: String = "") -> String:
	var k := id if id != "" else pet_id
	if PETS.has(k):
		return str(PETS[k]["name"])
	return ""

func interval_min() -> float:
	if PETS.has(pet_id):
		return float(PETS[pet_id]["interval_min"])
	return 15.0

func interval_sec() -> float:
	if _override_sec > 0.0:
		return _override_sec
	return interval_min() * 60.0

## 底部按钮点击：小狗 → 小猫 → 小猪 → 小鹿 → 关 → 小狗
func cycle() -> void:
	var states: Array = ORDER + [""]
	var idx := states.find(pet_id)
	pet_id = str(states[(idx + 1) % states.size()])
	reset_timer()
	_save_cfg()
	changed.emit()

func set_pet(id: String) -> void:
	if id != "" and not PETS.has(id):
		id = "dog"
	if id == pet_id:
		return
	pet_id = id
	reset_timer()
	_save_cfg()
	changed.emit()

func reset_timer() -> void:
	elapsed = 0.0
	_due = false

func is_due() -> bool:
	return _due and pet_id != ""

func mark_reminded() -> void:
	elapsed = 0.0
	_due = false

func _process(dt: float) -> void:
	if pet_id == "" or _due:
		return
	if not (LlmService.is_component_ready() or force_show):
		return
	elapsed += dt
	if elapsed >= interval_sec():
		_due = true
		remind_due.emit(pet_id)

func _load_cfg() -> void:
	var cf := ConfigFile.new()
	if cf.load(CFG_PATH) != OK:
		return
	var id := str(cf.get_value("pet", "id", "dog"))
	if id == "" or PETS.has(id):
		pet_id = id

func _save_cfg() -> void:
	if not _can_save:
		return
	var cf := ConfigFile.new()
	cf.set_value("pet", "id", pet_id)
	cf.save(CFG_PATH)

## 场景标题查询（与 npc_chat 原先共用同一套菜单/通用场景标题表）
func scene_title_for(path: String) -> String:
	if path != "" and path == _title_scene:
		return _title_value
	var found := ""
	for it in MenuScript.ITEMS:
		if str(it.get("scene", "")) == path:
			found = str(it.get("title", ""))
			break
	if found == "" and FileAccess.file_exists(NW_INDEX):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(NW_INDEX))
		if typeof(parsed) == TYPE_ARRAY:
			for it in parsed:
				if typeof(it) == TYPE_DICTIONARY and str(it.get("scene", "")) == path:
					found = str(it.get("title", ""))
					break
	if found == "":
		found = path.get_file().get_basename().replace("_", " ")
	_title_scene = path
	_title_value = found
	return found

func current_scene_title() -> String:
	if not is_inside_tree():
		return ""
	var sc := get_tree().current_scene
	var path := ""
	if sc != null:
		path = sc.scene_file_path
	return scene_title_for(path)