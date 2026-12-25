extends Node
## 宠物长期记忆（Autoload：MemoryService）
## “越用越聪明”的轻量实现，全部在本地完成、不联网：
##   1) 玩家画像 + 记忆：用规则从玩家的话里提取称呼、喜欢、讨厌、明确让“记住”的事；
##   2) 好回答库：玩家点“赞”（或下一句明显是正向回应）的宠物回复会被存成优质示例，
##      下次遇到相近的提问时作为一条对话示例注入 prompt（每次最多 1 条，
##      用过会抬高相似度门槛，避免 0.6B 复读同一句）；
##   3) 点“踩”：该回复不再作为示例，之后也不会再原样出现。
## 数据保存在本地 user://pet_memory.json，玩家可在聊天框的“记”面板里查看和清空。
## 调试命令行：--mem-nosave 不写文件

const SAVE_PATH := "user://pet_memory.json"
const HALF_LIFE_SEC := 30.0 * 86400.0
const MAX_FACTS := 40
const MAX_LIKES := 6
const MAX_DISLIKES := 6
const MAX_GOOD := 24
const MAX_BAD := 16
## 好回答示例与当前提问的最低字面相似度（Dice 系数）
const GOOD_SIM_MIN := 0.26
## 每用过一次，有效相似度扣一点，避免同一句被反复带出
const GOOD_USE_PENALTY := 0.09
## 一条记忆（fact）与当前提问的最低相似度
const FACT_SIM_MIN := 0.07
const NOTE_MAX_CHARS := 52
const EX_U_MAX_CHARS := 36
const EX_A_MAX_CHARS := 64

const RECALL_WORDS := ["还记得", "记得", "上次", "之前", "以前", "我跟你说过", "和你说过", "说过"]
## 整句就是在夸宠物（去掉标点后整句匹配，或带 1~2 个语气字）
const POS_FEEDBACK := [
	"哈哈", "嘿嘿", "嗯嗯", "谢谢", "谢谢你", "多谢", "可爱", "真棒", "好棒", "好乖", "乖",
	"不错", "真不错", "有意思", "喜欢", "好耶", "对的", "说得对", "有道理", "好温柔", "好暖",
	"好", "棒", "真好", "真乖", "好听", "好喜欢", "好可爱", "说得真好", "真有意思",
]
## 句子里带这些词也算在夸（像“你真可爱”“好乖呀”）
const PRAISE_TAILS := ["可爱", "好听", "真棒", "好棒", "好乖", "不错", "有意思", "好耶", "好温柔", "好暖", "真乖"]
const POS_FEEDBACK_EN := ["haha", "lol", "yes", "true", "cute", "nice", "thanks", "thank you", "good", "sweet", "aww", "aw"]
const NEG_FEEDBACK := [
	"不对", "不太对", "不是这样", "你说错了", "你说得不对", "别这么说", "不要这么说", "不要这样说", "别这样说",
	"乱七八糟", "听不懂", "答非所问", "答不对", "不准确", "胡说", "不是这个意思", "文不对题",
]

var _data: Dictionary = {}
var _loaded := false
var _can_save := true

func _ready() -> void:
	if "--mem-nosave" in OS.get_cmdline_user_args():
		_can_save = false
	_load()

func _blank_data() -> Dictionary:
	return {
		"version": 1,
		"profile": {"name": "", "likes": [], "dislikes": []},
		"facts": [],
		"good": [],
		"bad": [],
	}

func _load() -> void:
	if _loaded:
		return
	_loaded = true
	_data = _blank_data()
	if FileAccess.file_exists(SAVE_PATH):
		var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
		if f != null:
			var parsed = JSON.parse_string(f.get_as_text())
			if typeof(parsed) == TYPE_DICTIONARY:
				_merge_loaded(parsed)

func _merge_loaded(parsed: Dictionary) -> void:
	var prof = parsed.get("profile", {})
	if typeof(prof) == TYPE_DICTIONARY:
		var nm = prof.get("name", "")
		_data.profile.name = str(nm) if typeof(nm) == TYPE_STRING else ""
		_data.profile.likes = _string_array(prof.get("likes", []))
		_data.profile.dislikes = _string_array(prof.get("dislikes", []))
	for key in ["facts", "good", "bad"]:
		var arr = parsed.get(key, [])
		if typeof(arr) == TYPE_ARRAY:
			var keep: Array = []
			for it in arr:
				if typeof(it) == TYPE_DICTIONARY:
					keep.append(it)
			_data[key] = keep

func _string_array(v) -> Array:
	var out: Array = []
	if typeof(v) == TYPE_ARRAY:
		for it in v:
			if typeof(it) == TYPE_STRING and str(it).strip_edges() != "":
				out.append(str(it))
	return out

func save() -> void:
	if not _can_save:
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(_data))

# ---------- 对外：对话过程中调用 ----------

## 从玩家的一句话里提取可长期保存的信息（称呼 / 喜欢 / 讨厌 / 明确要求记住的事）
func observe_user(text: String, pet: String) -> void:
	_load()
	var s := text.strip_edges()
	if s == "":
		return
	var changed := false
	# 1) 明确要求“记住…”
	var ri := s.find("记住")
	if ri >= 0:
		var content := s.substr(ri + 2)
		content = _trim_lead(content)
		content = _strip_tail_punct(content)
		if content.length() >= 2:
			if _add_fact(_third_person(content), pet):
				changed = true
	# 2) 称呼
	if not _is_question(s):
		for pat in ["我叫", "我的名字叫", "我的名字是", "叫我"]:
			var idx := s.find(pat)
			if idx >= 0 and idx <= 4:
				var cand := _cut_at_punct(s.substr(idx + pat.length()))
				cand = _strip_tail_particles(cand)
				if cand.length() >= 1 and cand.length() <= 6 and not _has_any(cand, ["什么", "谁", "啥"]):
					if str(_data.profile.name) != cand:
						_data.profile.name = cand
						changed = true
				break
	# 3) 喜欢 / 讨厌（问句不抽，避免把“我喜欢什么”存成偏好）
	if not _is_question(s):
		var dis := _match_tail(s, ["我最不喜欢", "我不喜欢", "我最讨厌", "我讨厌"])
		if dis != "":
			if _add_profile_item("dislikes", dis, MAX_DISLIKES):
				changed = true
				if _add_fact(_third_person("我不喜欢" + dis), pet):
					pass
		else:
			var lik := _match_tail(s, ["我最喜欢", "我喜欢", "我爱"])
			if lik != "" and lik != "你" and lik != "你们":
				if _add_profile_item("likes", lik, MAX_LIKES):
					changed = true
					if _add_fact(_third_person("我喜欢" + lik), pet):
						pass
	if changed:
		save()

## 取本次回复要带进 prompt 的内容：记忆提示 + 1 条好回答示例（都可为空）
func recall(user_text: String, pet: String) -> Dictionary:
	_load()
	var res := {"note": "", "ex_u": "", "ex_a": ""}
	var u := user_text.strip_edges()
	if u == "":
		return res
	var parts: Array = []
	var prof: Dictionary = _data.profile
	# 称呼：问到名字或打招呼时带上
	var nm := str(prof.get("name", ""))
	if nm != "" and (_asks_name(u) or _is_greeting(u)):
		parts.append("玩家叫" + nm)
	# 事实记忆：按字面相似度 + 时间新鲜度取最相关的一条
	var best_fact := _recall_fact(u)
	# 偏好：只在与当前这句话相关时带；已经被事实包含就不重复
	var liked: Array = []
	for it in prof.likes:
		if _item_matches(str(it), u) and not best_fact.contains(str(it)):
			liked.append(str(it))
	var disliked: Array = []
	for it in prof.dislikes:
		if _item_matches(str(it), u) and not best_fact.contains(str(it)):
			disliked.append(str(it))
	if best_fact != "":
		parts.append(best_fact)
	if liked.size() > 0:
		parts.append("玩家喜欢" + _join_cn(liked))
	if disliked.size() > 0:
		parts.append("玩家不喜欢" + _join_cn(disliked))
	var note := "；".join(parts)
	if note.length() > NOTE_MAX_CHARS:
		note = note.substr(0, NOTE_MAX_CHARS - 1) + "…"
	res.note = note
	# 好回答示例
	var g := _pick_good(u, pet)
	if not g.is_empty():
		res.ex_u = str(g.get("u", ""))
		res.ex_a = str(g.get("a", ""))
		g["uses"] = int(g.get("uses", 0)) + 1
		save()
	return res

## 玩家点“赞”或明显正反馈：把这轮回复记为优质示例
func like(user_text: String, reply: String, pet: String) -> void:
	_load()
	var u := user_text.strip_edges()
	var a := reply.strip_edges()
	if u == "" or a == "" or a.length() > EX_A_MAX_CHARS:
		return
	if typeof(_data.get("bad")) == TYPE_ARRAY:
		_data.bad = _data.bad.filter(func(b): return str(b.get("a", "")) != a)
	var good: Array = _data.good
	for g in good:
		if str(g.get("a", "")) == a:
			if str(g.get("u", "")) == u:
				g["score"] = int(g.get("score", 1)) + 1
				g["uses"] = 0
				g["ts"] = _now()
				save()
				return
	good.append({"u": u.substr(0, EX_U_MAX_CHARS), "a": a, "pet": pet, "ts": _now(), "uses": 0, "score": 1})
	while good.size() > MAX_GOOD:
		# 丢掉分最低、最旧的
		var worst := 0
		for i in range(1, good.size()):
			var si := float(good[i].get("score", 1)) * 2.0 + float(int(good[i].get("ts", 0))) / 1.0e10
			var sw := float(good[worst].get("score", 1)) * 2.0 + float(int(good[worst].get("ts", 0))) / 1.0e10
			if si < sw:
				worst = i
		good.remove_at(worst)
	save()

## 玩家点“踩”或明显负反馈：不再复用这句，以后生成到同样的回复会被判废
func dislike(user_text: String, reply: String, pet: String) -> void:
	_load()
	var u := user_text.strip_edges()
	var a := reply.strip_edges()
	if a == "":
		return
	var good: Array = _data.good
	_data.good = good.filter(func(g): return str(g.get("a", "")) != a)
	var bad: Array = _data.bad
	var exists := false
	for b in bad:
		if str(b.get("a", "")) == a:
			exists = true
	if not exists:
		bad.append({"u": u.substr(0, EX_U_MAX_CHARS), "a": a, "pet": pet, "ts": _now()})
	while bad.size() > MAX_BAD:
		bad.pop_front()
	save()

func is_bad_reply(reply: String) -> bool:
	_load()
	var a := reply.strip_edges()
	for b in _data.bad:
		if str(b.get("a", "")) == a:
			return true
	return false

func has_any_memory() -> bool:
	_load()
	if str(_data.profile.name) != "":
		return true
	if _data.profile.likes.size() > 0 or _data.profile.dislikes.size() > 0:
		return true
	return _data.facts.size() > 0 or _data.good.size() > 0 or _data.bad.size() > 0

## “记”面板里展示的内容摘要
func summary() -> String:
	_load()
	var lines: Array = []
	var nm := str(_data.profile.name)
	lines.append("称呼：" + (nm if nm != "" else "还没告诉我"))
	var likes: Array = _data.profile.likes
	lines.append("喜欢：" + (_join_cn(likes) if likes.size() > 0 else "—"))
	var dislikes: Array = _data.profile.dislikes
	lines.append("不喜欢：" + (_join_cn(dislikes) if dislikes.size() > 0 else "—"))
	var facts: Array = _data.facts
	var shown := 0
	var i := facts.size() - 1
	while i >= 0 and shown < 3:
		lines.append("记得：" + str(facts[i].get("text", "")))
		i -= 1
		shown += 1
	if facts.size() == 0:
		lines.append("记得：还没有")
	lines.append("像样的回答 %d 条 · 不喜欢的 %d 条" % [_data.good.size(), _data.bad.size()])
	return "\n".join(lines)

func clear_all() -> void:
	_data = _blank_data()
	_loaded = true
	save()

# ---------- 反馈识别（给 npc_chat 判断玩家的下一句话是夸还是嫌） ----------

func is_positive_feedback(text: String) -> bool:
	var s := _strip_to_text(text)
	if s == "" or s.length() > 6:
		return false
	if POS_FEEDBACK_EN.has(s.to_lower()):
		return true
	# “不错”本身是正向，其余带否定字的不算
	var t := s
	if t.begins_with("不错") or t.begins_with("真不错"):
		t = t.replace("不错", "好")
	if t.contains("不") or t.contains("没") or t.contains("别") or t.contains("错") or t.contains("差"):
		return false
	# 整句就是一句夸
	if POS_FEEDBACK.has(t):
		return true
	# 前面带一个程度字（真好 / 好棒 / 太可爱 / 很乖）再比一次
	for pre in ["真", "好", "太", "很"]:
		if t.begins_with(pre) and t.length() > 1 and POS_FEEDBACK.has(t.substr(pre.length())):
			return true
	# 夸 + 最多两个语气字（好可爱呀 / 真棒呢）
	for p in POS_FEEDBACK:
		var ps := str(p)
		var extra := t.length() - ps.length()
		if t.begins_with(ps) and extra >= 1 and extra <= 2:
			var rest := t.substr(ps.length())
			if ps == "好" and rest == "的":
				continue  # “好的”只是应一声，不算夸
			var ok := true
			for i in rest.length():
				if not "啊呀哦呢啦了的吧嘛哈嗯".contains(rest.substr(i, 1)):
					ok = false
			if ok:
				return true
	# 句子尾巴上带这些词也算在夸（“你真可爱”“这个好暖”）
	for p in PRAISE_TAILS:
		if t.contains(str(p)):
			return true
	return false

func is_negative_feedback(text: String) -> bool:
	var s := _strip_to_text(text)
	if s == "":
		return false
	for p in NEG_FEEDBACK:
		if s.contains(str(p)):
			return true
	return false

# ---------- 内部 ----------

func _now() -> int:
	return int(Time.get_unix_time_from_system())

func _add_fact(text: String, pet: String) -> bool:
	var facts: Array = _data.facts
	for f in facts:
		if _sim(str(f.get("text", "")), text) >= 0.85:
			f["ts"] = _now()
			return false
	facts.append({"text": text, "pet": pet, "ts": _now(), "uses": 0})
	while facts.size() > MAX_FACTS:
		# 丢最旧且最少被用到的
		var worst := 0
		for i in range(1, facts.size()):
			if int(facts[i].get("uses", 0)) < int(facts[worst].get("uses", 0)) or \
					(int(facts[i].get("uses", 0)) == int(facts[worst].get("uses", 0)) and int(facts[i].get("ts", 0)) < int(facts[worst].get("ts", 0))):
				worst = i
		facts.remove_at(worst)
	return true

func _add_profile_item(key: String, item: String, cap: int) -> bool:
	var arr: Array = _data.profile[key]
	for it in arr:
		if str(it) == item:
			return false
	arr.append(item)
	while arr.size() > cap:
		arr.pop_front()
	return true

func _recall_fact(u: String) -> String:
	var facts: Array = _data.facts
	if facts.size() == 0:
		return ""
	var trigger := _has_any(u, RECALL_WORDS)
	var now := _now()
	var best := -1
	var best_score := 0.0
	for i in facts.size():
		var f: Dictionary = facts[i]
		var txt := str(f.get("text", ""))
		var sim := _sim(txt, u)
		var decay := pow(0.5, float(now - int(f.get("ts", now))) / HALF_LIFE_SEC)
		var score := sim + decay * 0.05
		var thr := FACT_SIM_MIN * 0.5 if trigger else FACT_SIM_MIN
		if sim >= thr and score > best_score:
			best = i
			best_score = score
	if best < 0 and trigger:
		# 玩家在问“还记得吗”但字面不相似：给出最近主动提起的那条
		best = facts.size() - 1
	if best < 0:
		return ""
	var chosen: Dictionary = facts[best]
	chosen["uses"] = int(chosen.get("uses", 0)) + 1
	save()
	return str(chosen.get("text", ""))

func _pick_good(u: String, pet: String) -> Dictionary:
	var good: Array = _data.good
	if good.size() == 0:
		return {}
	var best := -1
	var best_score := 0.0
	for i in good.size():
		var g: Dictionary = good[i]
		if pet != "" and str(g.get("pet", "")) != pet:
			continue
		var sim := _sim(str(g.get("u", "")), u)
		var score := sim - GOOD_USE_PENALTY * int(g.get("uses", 0))
		if sim >= GOOD_SIM_MIN and score > best_score:
			best = i
			best_score = score
	if best < 0:
		return {}
	return good[best]

## 当前这句话是否在问名字
func _asks_name(u: String) -> bool:
	return _has_any(u, ["我叫什么", "我的名字", "我叫啥", "我叫谁", "我是谁", "记得我叫", "记得我的名字"])

func _is_greeting(u: String) -> bool:
	var s := _strip_to_text(u)
	return s.length() <= 6 and _has_any(u, ["你好", "嗨", "哈喽", "早安", "早上好", "晚上好", "在吗", "hi", "hello"])

## 偏好词条与当前句子的匹配：短词（≤2 字）只要有一个字出现就算，长词看字面相似度或原样包含
func _item_matches(item: String, u: String) -> bool:
	if item == "":
		return false
	if u.contains(item):
		return true
	if item.length() <= 2:
		for i in item.length():
			var ch := item.substr(i, 1)
			if u.contains(ch) and not "我你他的了是在有和就都也很不".contains(ch):
				return true
		return false
	return _sim(item, u) >= 0.25

func _join_cn(arr: Array) -> String:
	var s := ""
	for i in arr.size():
		if i > 0:
			s += "、"
		s += str(arr[i])
	return s

func _is_question(s: String) -> bool:
	return _has_any(s, ["吗", "什么", "哪", "怎么", "为什么", "？", "?", "多少", "谁"])

func _has_any(text: String, words: Array) -> bool:
	var lower := text.to_lower()
	for w in words:
		if lower.contains(str(w)):
			return true
	return false

## 去掉标点空格，只留文字，用于反馈识别
func _strip_to_text(text: String) -> String:
	var out := ""
	for i in text.length():
		var c := text.unicode_at(i)
		if (c >= 0x4e00 and c <= 0x9fff) or (c >= 48 and c <= 57) or (c >= 65 and c <= 90) or (c >= 97 and c <= 122) or c == 39:
			out += char(c)
	return out.strip_edges()

func _cut_at_punct(s: String) -> String:
	var out := ""
	for i in s.length():
		var c := s.unicode_at(i)
		if c in [0x2c, 0x2e, 0x3002, 0xff0c, 0xff01, 0xff1f, 0x3001, 0xff1b, 0x3b, 0x21, 0x3f, 0x20, 0x3000, 0x201c, 0x201d, 0x300c, 0x300d, 0x2014, 0x2026]:
			break
		out += char(c)
	return out.strip_edges()

func _trim_lead(s: String) -> String:
	var t := s.strip_edges()
	var changed := true
	while changed and t.length() > 0:
		changed = false
		for ch in ["：", ":", "，", ",", "。", ".", "！", "!", "？", "?", "、", " ", "\t", "哦", "啊", "呀", "吧", "呢", "嗯", "~", "～"]:
			if t.begins_with(ch) and t.length() > ch.length():
				t = t.substr(ch.length()).strip_edges()
				changed = true
		for w in ["你要", "你得", "你帮我", "帮我", "一下", "这件事", "这个", "我说的话"]:
			if t.begins_with(w) and t.length() > w.length():
				t = t.substr(w.length()).strip_edges()
				changed = true
	return t

func _strip_tail_punct(s: String) -> String:
	var t := s.strip_edges()
	while t.length() > 0 and "。.！!？?，,、~～…".contains(t.substr(t.length() - 1, 1)):
		t = t.substr(0, t.length() - 1).strip_edges()
	return t

func _strip_tail_particles(s: String) -> String:
	var t := s.strip_edges()
	var changed := true
	while changed and t.length() > 0:
		changed = false
		for w in ["就行", "就好了", "好了", "就可以", "吧", "啊", "哦", "呀", "呢", "嘛", "啦"]:
			if t.ends_with(w) and t.length() > w.length():
				t = t.substr(0, t.length() - w.length())
				changed = true
	return t

## 在小句里找“标记词 + 内容”，返回标记词后面的部分（最长 14 字）
func _match_tail(s: String, markers: Array) -> String:
	for m in markers:
		var idx := s.find(str(m))
		if idx >= 0:
			var tail := _cut_at_punct(s.substr(idx + str(m).length()))
			tail = _strip_tail_particles(tail)
			# 太短（只有一个“了/的”）或太长都不要
			if tail.length() < 1 or tail.length() > 14:
				return ""
			if tail in ["了", "的", "啊", "吧", "呢"]:
				return ""
			return tail
	return ""

## 把玩家第一人称改成第三人称，便于模型当记忆读（“我喜欢…”→“玩家喜欢…”）
func _third_person(s: String) -> String:
	return s.replace("我的", "玩家的").replace("我", "玩家")

func _sim(a: String, b: String) -> float:
	var ga := _bigrams(a)
	var gb := _bigrams(b)
	if ga.size() == 0 or gb.size() == 0:
		return 0.0
	var common := 0
	for k in ga:
		if gb.has(k):
			common += 1
	return float(common * 2) / float(ga.size() + gb.size())

## 字面二元组（汉字 + 小写字母数字），英文按词 + 三字片段近似
func _bigrams(text: String) -> Dictionary:
	var out := {}
	var s := ""
	for i in text.length():
		var c := text.unicode_at(i)
		if (c >= 0x4e00 and c <= 0x9fff) or (c >= 48 and c <= 57):
			s += char(c)
		elif (c >= 65 and c <= 90) or (c >= 97 and c <= 122):
			s += char(c + 32)
		else:
			s += " "
	var parts := s.split(" ", false)
	for p in parts:
		var w := str(p)
		if w.length() == 1:
			out["1:" + w] = true
		else:
			for i in w.length() - 1:
				out[w.substr(i, 2)] = true
	return out