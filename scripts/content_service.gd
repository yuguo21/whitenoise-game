extends Node
## user_content.json 在线获取（Autoload：ContentService）
## 规则：玩家每次进入场景（任意 125 个场景的 control_bar 就绪）都重新获取一次最新 user_content.json
##   · 线路复用 data/audio_packs.json 的 bases：GitHub 直连 → 代理 → jsDelivr，逐个回退（支持 --dlbase: 覆盖）
##   · 每次请求带时间戳参数绕开 CDN 缓存，拿到就是最新内容
##   · 只有解析/校验通过且内容有变化才写入 user://user_content.json 并通知场景重读（0.5 秒内生效）
##   · 所有线路失败（断网等）静默保留上一次缓存 / APK 内置内容，不影响单机离线游玩

signal refreshed(ok: bool, changed: bool)

const Store := preload("res://scripts/text_store.gd")
const AudioStore := preload("res://scripts/audio_store.gd")

const REMOTE_FILE := "user_content.json"
const TIMEOUT := 8.0
const MAX_BYTES := 262144   # 单份 user_content.json 上限 256KB
const MAX_REDIRECTS := 3

var last_ok := false
var last_changed := false
var _req: HTTPRequest = null
var _bases: Array = []
var _base_i := 0
var _running := false
var _gen := 0
var _stamp := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

## 进入场景时调用一次；重复调用会取消上一次未完成的请求，只认最后一次
func refresh() -> void:
	_gen += 1
	_running = false
	if _req != null and is_instance_valid(_req):
		_req.cancel_request()
		_req.queue_free()
	_req = null
	_bases.clear()
	for b in AudioStore.bases():
		var s := str(b).strip_edges()
		if s != "":
			_bases.append(s.rstrip("/"))
	_base_i = 0
	if _bases.is_empty():
		_finish(false, false)
		return
	_running = true
	_try_next()

func _try_next(gen: int = -1) -> void:
	if gen != -1 and gen != _gen:
		return
	if not _running:
		return
	if _base_i >= _bases.size():
		_finish(false, false)
		return
	if _req == null or not is_instance_valid(_req):
		_req = HTTPRequest.new()
		_req.timeout = TIMEOUT
		_req.body_size_limit = MAX_BYTES
		_req.max_redirects = MAX_REDIRECTS
		add_child(_req)
		_req.request_completed.connect(_on_done.bind(_gen))
	_stamp += 1
	var url := "%s/%s?t=%d_%d" % [_bases[_base_i], REMOTE_FILE, int(Time.get_unix_time_from_system()), _stamp]
	_base_i += 1
	var err := _req.request(url, ["Cache-Control: no-cache", "Accept: application/json"], HTTPClient.METHOD_GET)
	if err != OK:
		_try_next.call_deferred(_gen)

func _on_done(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray, gen: int) -> void:
	if not _running or gen != _gen:
		return
	if result == HTTPRequest.RESULT_SUCCESS and code == 200 and body.size() > 0 and body.size() <= MAX_BYTES:
		var raw := body.get_string_from_utf8()
		var parsed := Store.parse_text(raw, "")
		if str(parsed["error"]) == "":
			var changed := false
			if raw != Store.current_raw():
				changed = Store.save_cache(raw)
			_finish(true, changed)
			return
	_try_next()

func _finish(ok: bool, changed: bool) -> void:
	_running = false
	last_ok = ok
	last_changed = changed
	refreshed.emit(ok, changed)