extends Node
## 外部音频包下载器：进入未内置音频的场景时，按 data/audio_packs.json 把该场景的 ogg 逐个下载到 user://audio_ext/<DIR>/
## 4 个 HTTPRequest 并发，支持多线路回退（代理 → 直连 → CDN）、断点续传（已下载且大小一致的文件跳过）
## 某个文件所有线路都失败时立即报错，保留已下好的文件，点“重试”从断点继续
## 进度信号：progress(done_bytes, total_bytes, files_done, files_total)；结束信号：finished(ok, message)

signal progress(done_bytes: int, total_bytes: int, files_done: int, files_total: int)
signal finished(ok: bool, message: String)

const AudioStore := preload("res://scripts/audio_store.gd")
const WORKERS := 4
const TIMEOUT := 120.0
const PROGRESS_INTERVAL := 0.1

var _dir := ""
var _running := false
var _files_total := 0
var _files_done := 0
var _bytes_total := 0
var _bytes_done := 0
var _queue: Array = []
var _workers: Array = []
var _last_emit := 0.0
var _pending_after := -1

func is_running() -> bool:
	return _running

func start(dir: String) -> void:
	cancel()
	_dir = dir
	_queue.clear()
	_bytes_done = 0
	_files_done = 0
	_last_emit = 0.0
	var fs := AudioStore.pack_files(dir)
	if fs.is_empty():
		finished.emit.call_deferred(false, "没有该场景的音频清单：" + dir)
		return
	var abs_dir := ProjectSettings.globalize_path(AudioStore.local_dir(dir))
	DirAccess.make_dir_recursive_absolute(abs_dir)
	_bytes_total = 0
	for ent in fs:
		var name := ""
		var size := 0
		if typeof(ent) == TYPE_ARRAY:
			name = str(ent[0])
			size = int(ent[1])
		elif typeof(ent) == TYPE_DICTIONARY:
			name = str(ent.get("n", ""))
			size = int(ent.get("s", 0))
		if name == "":
			continue
		_files_total += 1
		_bytes_total += size
		# 续传：已存在且大小一致的文件直接跳过
		var exist_size := _file_size(AudioStore.local_file(dir, name))
		if size > 0 and exist_size == size:
			_files_done += 1
			_bytes_done += size
			continue
		_queue.append({"n": name, "s": size, "attempt": 0})
	# 清掉可能残留的“已完成”标记
	var marker := AudioStore.complete_marker(dir)
	if FileAccess.file_exists(marker):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(marker))
	if _queue.is_empty():
		_succeed()
		return
	_running = true
	_ensure_workers()
	for w in _workers:
		var req: HTTPRequest = w["req"]
		req.timeout = TIMEOUT
		w["task"] = {}
		w["base_i"] = 0
		w["wait_until"] = 0
	_try_pump()
	_emit_progress()

func cancel() -> void:
	_pending_after = -1
	if not _running and _workers.is_empty():
		return
	_running = false
	_queue.clear()
	for w in _workers:
		var req: HTTPRequest = w["req"]
		if req.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
			req.cancel_request()
		w["task"] = {}
		w["base_i"] = 0

func _ensure_workers() -> void:
	if not _workers.is_empty():
		return
	for i in WORKERS:
		var req := HTTPRequest.new()
		req.timeout = TIMEOUT
		add_child(req)
		req.request_completed.connect(_on_worker_done.bind(i))
		_workers.append({"req": req, "task": {}, "base_i": 0, "wait_until": 0})

func _process(dt: float) -> void:
	# 成功后延迟几帧再通知，让 UI 先画出 100%
	if _pending_after > 0:
		_pending_after -= 1
		if _pending_after == 0:
			_finish_ok()
		return
	if not _running:
		return
	_try_pump()
	if not _running:
		return
	_emit_progress()

func _try_pump() -> void:
	if not _running:
		return
	var now := Time.get_ticks_msec()
	var busy := false
	for i in _workers.size():
		var w: Dictionary = _workers[i]
		if not (w["task"] as Dictionary).is_empty():
			busy = true
			continue
		if now < int(w["wait_until"]) or _queue.is_empty():
			continue
		var task: Dictionary = _queue.pop_front()
		w["task"] = task
		w["base_i"] = 0
		_send(i)
		busy = true
	if not busy and _queue.is_empty():
		if _files_done >= _files_total:
			_pending_after = 18   # 约 0.3 秒
		else:
			_fail("下载未完成，请重试")

func _send(i: int) -> void:
	var w: Dictionary = _workers[i]
	var task: Dictionary = w["task"]
	var bases := AudioStore.bases()
	var bi := int(w["base_i"])
	if bi >= bases.size():
		_on_task_exhausted(i)
		return
	var url := str(bases[bi]) + "/audio/" + _dir + "/" + str(task["n"])
	var req: HTTPRequest = w["req"]
	var err := req.request(url)
	if err != OK:
		w["base_i"] = bi + 1
		_send(i)

func _on_worker_done(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray, i: int) -> void:
	if not _running:
		return
	var w: Dictionary = _workers[i]
	var task: Dictionary = w["task"]
	if task.is_empty():
		return
	var name := str(task["n"])
	var expect := int(task["s"])
	if "--debug-dl" in OS.get_cmdline_user_args():
		print("[dl] done w=%d file=%s result=%d code=%d bytes=%d expect=%d base_i=%d" % [i, name, result, code, body.size(), expect, int(w["base_i"])])
	var ok := result == HTTPRequest.RESULT_SUCCESS and code == 200 and body.size() > 0 \
		and (expect <= 0 or body.size() == expect)
	if ok and _write_file(name, body):
		_files_done += 1
		_bytes_done += expect if expect > 0 else body.size()
		w["task"] = {}
		w["base_i"] = 0
		_emit_progress()
		return
	# 这一条线路失败，换下一条
	w["base_i"] = int(w["base_i"]) + 1
	var bases := AudioStore.bases()
	if int(w["base_i"]) < bases.size():
		_send(i)
		return
	task["last"] = _err_text(result, code, body.size(), expect)
	w["task"] = {}
	_on_task_exhausted_task(i, task)

func _on_task_exhausted(i: int) -> void:
	var w: Dictionary = _workers[i]
	var task: Dictionary = w["task"]
	w["task"] = {}
	if not task.is_empty():
		_on_task_exhausted_task(i, task)

func _on_task_exhausted_task(_i: int, task: Dictionary) -> void:
	if "--debug-dl" in OS.get_cmdline_user_args():
		print("[dl] exhausted file=%s last=%s" % [str(task["n"]), str(task.get("last", ""))])
	if not _running:
		return
	# 所有线路都失败：直接报错，已下好的文件保留，点“重试”从断点继续
	_fail("音频下载失败：%s · %s" % [str(task["n"]), str(task.get("last", "网络错误"))])

func _emit_progress() -> void:
	var now := float(Time.get_ticks_msec()) / 1000.0
	if now - _last_emit < PROGRESS_INTERVAL and _running:
		return
	_last_emit = now
	var active := 0
	for w in _workers:
		if not (w["task"] as Dictionary).is_empty():
			var req: HTTPRequest = w["req"]
			active += req.get_downloaded_bytes()
	var done := mini(_bytes_total, _bytes_done + active)
	progress.emit(done, _bytes_total, _files_done, _files_total)

func _succeed() -> void:
	_finish_ok()

func _finish_ok() -> void:
	_pending_after = -1
	_running = false
	var marker := AudioStore.complete_marker(_dir)
	var f := FileAccess.open(marker, FileAccess.WRITE)
	if f != null:
		f.store_string("%d\n%d\n" % [Time.get_unix_time_from_system(), _bytes_total])
		f.close()
	# 延后一帧再取消/清理 HTTPRequest，避免在 request_completed 回调里同步 cancel 自己
	_stop_workers.call_deferred()
	progress.emit(_bytes_total, _bytes_total, _files_total, _files_total)
	finished.emit(true, "")

func _fail(msg: String) -> void:
	if "--debug-dl" in OS.get_cmdline_user_args():
		print("[dl] fail: ", msg)
	_pending_after = -1
	_running = false
	_queue.clear()
	_stop_workers.call_deferred()
	finished.emit(false, msg)

func _stop_workers() -> void:
	for w in _workers:
		var req: HTTPRequest = w["req"]
		if req.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
			req.cancel_request()
		w["task"] = {}

func _write_file(file_name: String, body: PackedByteArray) -> bool:
	var path := AudioStore.local_file(_dir, file_name)
	var part := path + ".part"
	var f := FileAccess.open(part, FileAccess.WRITE)
	if f == null:
		return false
	f.store_buffer(body)
	f.close()
	var abs_part := ProjectSettings.globalize_path(part)
	var abs_path := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(abs_path)
	var err := DirAccess.rename_absolute(abs_part, abs_path)
	return err == OK and FileAccess.file_exists(path)

func _file_size(path: String) -> int:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return -1
	var n := f.get_length()
	f.close()
	return n

func _err_text(result: int, code: int, got: int, expect: int) -> String:
	if result != HTTPRequest.RESULT_SUCCESS:
		return "连接失败(%d)" % result
	if code != 200:
		return "HTTP %d" % code
	if expect > 0 and got != expect:
		return "文件不完整 %d/%d" % [got, expect]
	return "写入失败"