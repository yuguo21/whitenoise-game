extends RefCounted
## user_text.json 的读取（天气漫步 和 Black Hole 夜路 共用）
## 支持扁平格式 [{"name":..,"position":"x,y","content":..,"date":..}] 和旧的嵌套格式 [{"名字":{...}}]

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

## 返回 {"items": Array, "error": String}
static func load_texts(path: String) -> Dictionary:
	var out: Array = []
	if not FileAccess.file_exists(path):
		return {"items": out, "error": "找不到 %s" % path}
	var txt := sanitize(FileAccess.get_file_as_string(path))
	var data = JSON.parse_string(txt)
	if data == null:
		return {"items": out, "error": "user_text.json 解析失败，请检查括号与逗号"}
	if typeof(data) != TYPE_ARRAY:
		data = [data]

	for entry in data:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		# 扁平格式：{"name":"徐平平","position":"30,0","content":"…","date":"…"}
		if entry.has("content") or entry.has("position"):
			var content := str(entry.get("content", "")).strip_edges()
			if content == "":
				continue
			var p := parse_pos(str(entry.get("position", "0,0")))
			out.append({
				"x": p.x, "y": p.y,
				"text": content, "who": str(entry.get("name", "")), "date": str(entry.get("date", "")),
				"a": 0.0,
			})
			continue
		# 嵌套格式：{"李大力":{"position":"30,0","content":"…","date":"…"}}
		for who in entry.keys():
			var info = entry[who]
			if typeof(info) != TYPE_DICTIONARY:
				continue
			var content2 := str(info.get("content", "")).strip_edges()
			if content2 == "":
				continue
			var p2 := parse_pos(str(info.get("position", "0,0")))
			out.append({
				"x": p2.x, "y": p2.y,
				"text": content2, "who": str(who), "date": str(info.get("date", "")),
				"a": 0.0,
			})
	return {"items": out, "error": ""}