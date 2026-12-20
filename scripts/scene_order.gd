extends RefCounted
## 全局场景顺序：与开始菜单的 125 项完全一致（11 个手工场景 + data/nw_index.json 的 114 个通用场景）
## 给「摇杆下指 1.5 秒切换下一个场景」用；最后一个场景的下一个回到第一个

const MenuScript := preload("res://scripts/menu.gd")
const NW_INDEX := "res://data/nw_index.json"

static func scenes() -> Array:
	var out: Array = []
	for it in MenuScript.ITEMS:
		out.append(str(it["scene"]))
	if FileAccess.file_exists(NW_INDEX):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(NW_INDEX))
		if typeof(parsed) == TYPE_ARRAY:
			for it in parsed:
				if typeof(it) == TYPE_DICTIONARY:
					var s := str(it.get("scene", ""))
					if s != "":
						out.append(s)
	return out

static func index_of(scene_path: String) -> int:
	return scenes().find(scene_path)

## 当前场景的下一个场景（按菜单顺序循环）；找不到当前场景时返回空串
static func next_scene(scene_path: String) -> String:
	var arr := scenes()
	if arr.is_empty():
		return ""
	var i := arr.find(scene_path)
	if i < 0:
		return ""
	return str(arr[(i + 1) % arr.size()])

## 当前场景的上一个场景（按菜单顺序循环）；找不到当前场景时返回空串
static func prev_scene(scene_path: String) -> String:
	var arr := scenes()
	if arr.is_empty():
		return ""
	var i := arr.find(scene_path)
	if i < 0:
		return ""
	return str(arr[(i - 1 + arr.size()) % arr.size()])