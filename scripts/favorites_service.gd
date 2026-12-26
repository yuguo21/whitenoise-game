extends Node
## Symbio 的收藏夹：跨场景持久化保存用户收藏的场景路径（user://favorites.json）
## 菜单里按场景路径判断是否已收藏；场景内控制栏的「收藏」按钮直接读写这里
## filter_on 只在本次运行中记住「收藏夹筛选」是否开启，从场景返回菜单时仍然停在收藏夹

signal changed

const SAVE_PATH := "user://favorites.json"

var favs: Array = []
var filter_on := false
var _loading := false

func _ready() -> void:
	_load()

func _load() -> void:
	_loading = true
	favs.clear()
	if FileAccess.file_exists(SAVE_PATH):
		var txt := FileAccess.get_file_as_string(SAVE_PATH)
		var data = JSON.parse_string(txt)
		if typeof(data) == TYPE_ARRAY:
			for v in data:
				var s := str(v)
				if s != "" and not favs.has(s):
					favs.append(s)
	_loading = false

func _save() -> void:
	if _loading:
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(favs))

func is_fav(scene_path: String) -> bool:
	return scene_path != "" and favs.has(scene_path)

func count() -> int:
	return favs.size()

func set_fav(scene_path: String, on: bool) -> void:
	if scene_path == "":
		return
	var had := favs.has(scene_path)
	if on and not had:
		favs.append(scene_path)
	elif not on and had:
		favs.erase(scene_path)
	else:
		return
	_save()
	changed.emit()

func toggle(scene_path: String) -> bool:
	if scene_path == "":
		return false
	var now := not favs.has(scene_path)
	set_fav(scene_path, now)
	return now
