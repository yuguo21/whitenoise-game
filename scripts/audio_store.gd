extends RefCounted
## 音频来源解析：内置（打进 APK 的 res://audio/）与外部包（首次进入场景时下载到 user://audio_ext/）
## 轻量版 APK 只内置前 10 个手工场景的音频；其余 115 个场景的音频按 data/audio_packs.json 下载
## 完整版 APK 里所有音频都能被资源系统加载到，这里会自动走内置分支，不会联网

const MANIFEST_PATH := "res://data/audio_packs.json"
const EXTERNAL_ROOT := "user://audio_ext/"
const AUDIO_PREFIX := "res://audio/"

static var _manifest: Dictionary = {}
static var _manifest_loaded := false
static var _bundled_cache := {}
static var _bases_override: Array = []
static var _bases_checked := false

static func manifest() -> Dictionary:
	if not _manifest_loaded:
		_manifest_loaded = true
		if FileAccess.file_exists(MANIFEST_PATH):
			var parsed = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST_PATH))
			if typeof(parsed) == TYPE_DICTIONARY:
				_manifest = parsed
	return _manifest

static func bases() -> Array:
	# 调试：--dlbase:http://127.0.0.1:8765 可临时改用本地/其它下载源
	if not _bases_checked:
		_bases_checked = true
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--dlbase:"):
				_bases_override.append(a.substr("--dlbase:".length()))
			elif a.begins_with("--dlbase="):
				_bases_override.append(a.substr("--dlbase=".length()))
	if not _bases_override.is_empty():
		return _bases_override
	var b = manifest().get("bases", [])
	return b if typeof(b) == TYPE_ARRAY else []

static func dir_for_scene(scene: String) -> String:
	var m = manifest().get("scenes", {})
	if typeof(m) != TYPE_DICTIONARY:
		return ""
	return str(m.get(scene, ""))

static func pack(dir: String) -> Dictionary:
	var p = manifest().get("packs", {})
	if typeof(p) != TYPE_DICTIONARY:
		return {}
	var v = p.get(dir, {})
	return v if typeof(v) == TYPE_DICTIONARY else {}

static func pack_files(dir: String) -> Array:
	var pk := pack(dir)
	var fs = pk.get("files", [])
	return fs if typeof(fs) == TYPE_ARRAY else []

static func local_dir(dir: String) -> String:
	return EXTERNAL_ROOT + dir

static func local_file(dir: String, file_name: String) -> String:
	return EXTERNAL_ROOT + dir + "/" + file_name

static func complete_marker(dir: String) -> String:
	return EXTERNAL_ROOT + dir + "/.complete"

## 该目录的音频是否已经打进 APK（资源系统能加载到）
static func is_bundled(dir: String) -> bool:
	if dir == "":
		return false
	if _bundled_cache.has(dir):
		return bool(_bundled_cache[dir])
	var probe := ""
	var fs := pack_files(dir)
	if fs.is_empty():
		probe = AUDIO_PREFIX + dir + "/0a.ogg"
	else:
		var first = fs[0]
		var name := str(first[0]) if typeof(first) == TYPE_ARRAY else str(first.get("n", ""))
		probe = AUDIO_PREFIX + dir + "/" + name
	var ok := probe != "" and ResourceLoader.exists(probe)
	_bundled_cache[dir] = ok
	return ok

## 内置或已完整下载到本地
static func is_ready(dir: String) -> bool:
	if dir == "":
		return true
	if is_bundled(dir):
		return true
	return FileAccess.file_exists(complete_marker(dir))

## 加载音频流：内置走 load()，外部包用 AudioStreamOggVorbis.load_from_file()
static func load_stream(stream_path: String) -> AudioStream:
	if stream_path == "":
		return null
	if ResourceLoader.exists(stream_path):
		var st = load(stream_path)
		if st != null:
			return st
	if stream_path.begins_with(AUDIO_PREFIX):
		var rel := stream_path.substr(AUDIO_PREFIX.length())
		var fp := EXTERNAL_ROOT + rel
		if FileAccess.file_exists(fp):
			var st2 = AudioStreamOggVorbis.load_from_file(ProjectSettings.globalize_path(fp))
			if st2 != null:
				return st2
	push_error("音频加载失败（既未内置也未下载）：" + stream_path)
	return null

## 删除外部包目录（调试用）
static func remove_local(dir: String) -> void:
	var abs_dir := ProjectSettings.globalize_path(local_dir(dir))
	var da := DirAccess.open(abs_dir)
	if da == null:
		return
	for f in da.get_files():
		da.remove(f)
	DirAccess.remove_absolute(abs_dir)