extends RefCounted
## user_content.json 的读取（全部 125 个场景共用）
## 数据来源优先级：网络拉取后写下的本地缓存 user://user_content.json → APK 内置 res://user_content.json → 旧文件 res://user_text.json
## 每次进入场景时 ContentService 会重新请求一次 user_content.json，成功且有变化就写入缓存并通知场景重读
## 支持扁平格式 [{"name":..,"position":"x,y","content":..,"date":..,"scene":可选}] 和旧的嵌套格式 [{"名字":{...}}]
## "scene" 可选字段：不写或 "*" = 所有场景都显示；写场景名（如 "autumn"、"nw_rain"）或数组 = 只在对应场景显示

const BUNDLED := "res://user_content.json"
const CACHE := "user://user_content.json"
const LEGACY := "res://user_text.json"
const DATA_KEY := "user_content.json"

# 远程内容校验上限：防止异常/被篡改的内容撑爆排版或内存
const MAX_ITEMS := 400
const MAX_TEXT_LEN := 200
const MAX_NAME_LEN := 40
const MAX_DATE_LEN := 40
const X_MIN := -400.0
const X_MAX := 20000.0
const Y_MIN := -200.0
const Y_MAX := 1500.0

static var _token := 0

## 远程内容写入缓存后调用，让各场景的 0.5 秒轮询立刻发现变化
static func touch() -> void:
	_token += 1

## 当前生效的数据文件：有网络缓存用缓存，否则用 APK 内置内容
static func data_path() -> String:
	if FileAccess.file_exists(CACHE):
		return CACHE
	if FileAccess.file_exists(BUNDLED):
		return BUNDLED
	return LEGACY

## 场景轮询用：缓存/内置文件或远程刷新任一处变化都会返回不同的值
static func data_mtime() -> int:
	return int(FileAccess.get_modified_time(CACHE)) + int(FileAccess.get_modified_time(BUNDLED)) + _token * 1000000007

## 把 json 结构里常见的手写标点修一下（全角逗号会把整份文件判成非法）
## 只在字符串外面替换，字符串里面的内容（比如正文里的「，」）一个字都不动
static func sanitize(raw: String) -> String:
	var t := raw.replace("\ufeff", "")
	var out := ""
	var in_str := false
	for i in t.length():
		var ch := t[i]
		if ch == "\"":
			in_str = not in_str
			out += ch
		elif in_str:
			out += ch
		else:
			match ch:
				"，": out += ","
				"：": out += ":"
				"；": out += ";"
				"［": out += "["
				"］": out += "]"
				"｛": out += "{"
				"｝": out += "}"
				"“":
					out += "\""
					in_str = true
				"”":
					out += "\""
					in_str = false
				_: out += ch
	return out

static func parse_pos(pos: String) -> Vector2:
	var parts := pos.split(",")
	var mx := 0.0
	var my := 0.0
	if parts.size() >= 1 and parts[0].strip_edges() != "":
		mx = parts[0].strip_edges().to_float()
	if parts.size() >= 2 and parts[1].strip_edges() != "":
		my = parts[1].strip_edges().to_float()
	return Vector2(mx, my)

## 清洗单条文本：统一换行、去掉控制字符、限制长度
static func _clean_text(s: String, max_len: int) -> String:
	var t := s.replace("\r\n", "\n").replace("\r", "\n").replace("\t", " ")
	var out := ""
	for i in t.length():
		var c := t.unicode_at(i)
		if c == 10 or c >= 32:
			out += t[i]
	out = out.strip_edges()
	if out.length() > max_len:
		out = out.substr(0, max_len).strip_edges()
	return out

## 可选 "scene" 字段匹配：不写 / "*" / 空串 = 所有场景；字符串或数组 = 指定场景
static func _scene_matches(entry: Dictionary, scene_id: String) -> bool:
	if scene_id == "":
		return true
	var sc = entry.get("scene", null)
	if sc == null:
		return true
	if typeof(sc) == TYPE_ARRAY:
		for v in sc:
			var sv := str(v).strip_edges()
			if sv == "" or sv == "*" or sv == scene_id:
				return true
		return false
	var s := str(sc).strip_edges()
	return s == "" or s == "*" or s == scene_id

## 解析文本（不碰磁盘），返回 {"items": Array, "error": String}
## scene_id 为空表示不过滤场景；远程内容校验时用空串校验整份文件
static func parse_text(raw: String, scene_id: String = "") -> Dictionary:
	var out: Array = []
	var txt := sanitize(raw)
	if txt.strip_edges() == "":
		return {"items": out, "error": "user_content.json 为空"}
	var data = JSON.parse_string(txt)
	if data == null:
		return {"items": out, "error": "user_content.json 解析失败，请检查括号与逗号"}
	if typeof(data) != TYPE_ARRAY:
		if typeof(data) == TYPE_DICTIONARY:
			# 允许 {"items":[...]} 包装，或旧的嵌套单对象格式
			if typeof(data.get("items")) == TYPE_ARRAY:
				data = data["items"]
			else:
				data = [data]
		else:
			return {"items": out, "error": "user_content.json 格式不正确"}

	for entry in data:
		if out.size() >= MAX_ITEMS:
			break
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		# 扁平格式：{"name":"徐平平","position":"30,0","content":"…","date":"…","scene":"可选"}
		if entry.has("content") or entry.has("position"):
			if not _scene_matches(entry, scene_id):
				continue
			var content := _clean_text(str(entry.get("content", "")), MAX_TEXT_LEN)
			if content == "":
				continue
			var p := parse_pos(str(entry.get("position", "0,0")))
			out.append({
				"x": clampf(p.x, X_MIN, X_MAX), "y": clampf(p.y, Y_MIN, Y_MAX),
				"text": content,
				"who": _clean_text(str(entry.get("name", "")), MAX_NAME_LEN),
				"date": _clean_text(str(entry.get("date", "")), MAX_DATE_LEN),
				"a": 0.0,
			})
			continue
		# 嵌套格式：{"李大力":{"position":"30,0","content":"…","date":"…"}}
		for who in entry.keys():
			var info = entry[who]
			if typeof(info) != TYPE_DICTIONARY or not _scene_matches(info, scene_id):
				continue
			var content2 := _clean_text(str(info.get("content", "")), MAX_TEXT_LEN)
			if content2 == "":
				continue
			var p2 := parse_pos(str(info.get("position", "0,0")))
			out.append({
				"x": clampf(p2.x, X_MIN, X_MAX), "y": clampf(p2.y, Y_MIN, Y_MAX),
				"text": content2,
				"who": _clean_text(str(who), MAX_NAME_LEN),
				"date": _clean_text(str(info.get("date", "")), MAX_DATE_LEN),
				"a": 0.0,
			})
	return {"items": out, "error": ""}

## path 传 DATA_KEY（user_content.json）或空串时自动按 缓存 → 内置 → 旧文件 解析
## scene_id 为当前场景名（如 "autumn" / "nw_rain"），用于过滤带 "scene" 字段的留言
static func load_texts(path: String = "", scene_id: String = "") -> Dictionary:
	var p := path
	if p == "" or p == DATA_KEY or p.ends_with("/user_content.json") or p.ends_with("/user_text.json"):
		p = data_path()
		if not FileAccess.file_exists(p):
			return {"items": [], "error": "找不到 %s" % p}
	var raw := FileAccess.get_file_as_string(p)
	var r := parse_text(raw, scene_id)
	if str(r["error"]) != "" and p == CACHE and FileAccess.file_exists(BUNDLED):
		# 缓存损坏时退回 APK 内置内容，保证玩家至少能看到内置留言
		var fb := parse_text(FileAccess.get_file_as_string(BUNDLED), scene_id)
		if str(fb["error"]) == "":
			return fb
	return r

## 当前生效文件的原始文本（用于判断远程内容是否真的有变化）
static func current_raw() -> String:
	var p := data_path()
	if not FileAccess.file_exists(p):
		return ""
	return FileAccess.get_file_as_string(p)

## 把通过校验的远程文本写入本地缓存（先写临时文件再替换，避免写一半损坏旧缓存）
static func save_cache(raw: String) -> bool:
	var tmp := CACHE + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(raw)
	f.close()
	var abs_tmp := ProjectSettings.globalize_path(tmp)
	var abs_dst := ProjectSettings.globalize_path(CACHE)
	var err := DirAccess.rename_absolute(abs_tmp, abs_dst)
	if err != OK:
		# 某些平台不允许直接覆盖重命名：退回直接写目标文件
		DirAccess.remove_absolute(abs_tmp)
		var f2 := FileAccess.open(CACHE, FileAccess.WRITE)
		if f2 == null:
			return false
		f2.store_string(raw)
		f2.close()
	touch()
	return true