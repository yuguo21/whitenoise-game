extends Node
## 公共大模型服务（Autoload：LlmService）
## 组件模式：模型文件不随 APK 打包，玩家需要时从「宠物模块：下载」按需下载到 user://llm_component/
## 下载完成后启用本地推理；不需要的用户不下载，游戏照常运行
## Android：调用 GDExtension LLMEngine（llama.cpp 静态链接，后台线程逐 token 生成）
## 其他平台没有原生扩展时直接返回失败，由 npc_chat.gd 改用本地话术兜底
## 开发版/完整版如果 res://models/ 里内置了模型，会自动视为组件已就绪（--force-component 可强制走下载流程测试）

signal chunk(text: String)
signal finished(text: String)
signal failed(reason: String)
signal component_changed()
signal component_progress(done_bytes: int, total_bytes: int)
signal component_finished(ok: bool, message: String)

const DEFAULT_MODEL_FILE := "qwen3-0.6b-q4_k_m.gguf"
const DEFAULT_MODEL_NAME := "Qwen3-0.6B"
const DEFAULT_PROMPT_FORMAT := "qwen3"
const COMPONENT_DIR := "user://llm_component"
const MANIFEST_PATH := "res://data/component_ai.json"
const LOG_PATH := "user://llm_debug.log"
const N_CTX := 32768
const N_THREADS := 4
# 模型约 400MB，不设 HTTPRequest 总超时（0=不限时），由玩家点击取消或网络错误结束
const DL_TIMEOUT := 0.0
const PROGRESS_INTERVAL := 0.1

## 玩家正在输入框打字时为 true：各场景主脚本据此屏蔽键盘快捷键（F 手电、空格暂停、A/D 走路等）
var typing := false

var _native = null
var _native_checked := false
var _busy := false
var _acc := ""
var _model_path := ""
var _model_arg := ""
var _model_file := DEFAULT_MODEL_FILE
var _model_res := "res://models/" + DEFAULT_MODEL_FILE
var _user_model := COMPONENT_DIR + "/" + DEFAULT_MODEL_FILE
var _model_name := DEFAULT_MODEL_NAME
var _prompt_format := DEFAULT_PROMPT_FORMAT
var _req_id := 0
var _last_error := ""
var _prepared := false
var _component_ready := false
var _force_component := false

var _comp_total := 0
var _dl_req: HTTPRequest = null
var _dl_running := false
var _dl_urls: Array = []
var _dl_index := 0
var _dl_done := 0
var _dl_last_err := ""
var _dl_last_emit := 0.0

func _log(msg: String) -> void:
	# 轻量诊断日志：打印到控制台并追加到 user://llm_debug.log（真机可用 adb run-as 查看）
	print("[llm] " + msg)
	var f: FileAccess = null
	if FileAccess.file_exists(LOG_PATH):
		f = FileAccess.open(LOG_PATH, FileAccess.READ_WRITE)
		if f != null:
			f.seek_end()
			if f.get_length() > 32768:
				f.close()
				f = FileAccess.open(LOG_PATH, FileAccess.WRITE)
	else:
		f = FileAccess.open(LOG_PATH, FileAccess.WRITE)
	if f != null:
		f.store_line("%s %s" % [Time.get_datetime_string_from_system(), msg])
		f.close()

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--llm-model:"):
			_model_arg = a.substr("--llm-model:".length())
		elif a == "--force-component":
			_force_component = true
	_read_component_meta()
	# 不在启动瞬间检查/复制模型，挪到首帧之后，菜单出来更快
	call_deferred("_prepare_model")

func _read_component_meta() -> void:
	_comp_total = 0
	_dl_urls.clear()
	if not FileAccess.file_exists(MANIFEST_PATH):
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST_PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var comps = parsed.get("components", {})
	if typeof(comps) != TYPE_DICTIONARY:
		return
	var item = comps.get("ai_danmaku", {})
	if typeof(item) != TYPE_DICTIONARY:
		return
	var fname := str(item.get("file", "")).strip_edges()
	if fname != "":
		_model_file = fname
		_model_res = "res://models/" + _model_file
		_user_model = COMPONENT_DIR + "/" + _model_file
	var mname := str(item.get("model", "")).strip_edges()
	if mname != "":
		_model_name = mname
	var fmt := str(item.get("prompt_format", "")).strip_edges()
	if fmt != "":
		_prompt_format = fmt
	_comp_total = int(item.get("bytes", 0))
	var arr = item.get("urls", [])
	if typeof(arr) == TYPE_ARRAY:
		for u in arr:
			var s := str(u).strip_edges()
			if s != "":
				_dl_urls.append(s)

func _ensure_native() -> void:
	if _native_checked:
		return
	_native_checked = true
	if ClassDB.class_exists("LLMEngine"):
		_native = ClassDB.instantiate("LLMEngine")
		_log("原生 GDExtension LLMEngine 已加载")

func is_native_available() -> bool:
	_ensure_native()
	return _native != null

func is_busy() -> bool:
	return _busy

func component_size() -> int:
	return _comp_total

func component_size_text() -> String:
	if _comp_total <= 0:
		return ""
	return "%.1f MB" % (float(_comp_total) / 1048576.0)

func component_model_name() -> String:
	return _model_name

func prompt_format() -> String:
	return _prompt_format

func is_component_downloading() -> bool:
	return _dl_running

func is_component_ready() -> bool:
	_prepare_model()
	return _component_ready

func model_ready() -> bool:
	_prepare_model()
	return _component_ready

func last_error() -> String:
	return _last_error

func _file_size(path: String) -> int:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return -1
	var n: int = f.get_length()
	f.close()
	return n

func _user_model_valid() -> bool:
	if _comp_total <= 0:
		return false
	return _file_size(_user_model) == _comp_total

## 准备模型路径：优先用随包内置模型（完整版/开发版），否则检查已下载的组件
func _prepare_model() -> void:
	if _prepared:
		return
	_prepared = true
	if _model_arg != "":
		_model_path = _model_arg
		_component_ready = FileAccess.file_exists(_model_path)
		component_changed.emit()
		return
	if not _force_component and FileAccess.file_exists(_model_res):
		if OS.has_feature("android"):
			_copy_bundled_model()
		else:
			_model_path = ProjectSettings.globalize_path(_model_res)
			_component_ready = true
		component_changed.emit()
		return
	if _user_model_valid():
		_model_path = ProjectSettings.globalize_path(_user_model)
		_component_ready = true
	else:
		_model_path = ""
		_component_ready = false
	component_changed.emit()

## 完整版 APK 内置了模型：首次复制到 user://llm_component/ 供 llama.cpp 读取，之后复用
func _copy_bundled_model() -> void:
	var src_size := _file_size(_model_res)
	if src_size <= 0:
		_last_error = "内置模型文件缺失"
		_log(_last_error)
		return
	if _file_size(_user_model) == src_size:
		_model_path = ProjectSettings.globalize_path(_user_model)
		_component_ready = true
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(COMPONENT_DIR))
	var rr := FileAccess.open(_model_res, FileAccess.READ)
	var ww := FileAccess.open(_user_model + ".part", FileAccess.WRITE)
	if rr == null or ww == null:
		_last_error = "模型复制失败"
		_log(_last_error)
		return
	while true:
		var buf: PackedByteArray = rr.get_buffer(1 << 20)
		if buf.size() == 0:
			break
		ww.store_buffer(buf)
	ww.close()
	rr.close()
	var da := DirAccess.open(COMPONENT_DIR)
	if da != null:
		da.rename(_model_file + ".part", _model_file)
	_model_path = ProjectSettings.globalize_path(_user_model)
	_component_ready = _file_size(_user_model) == src_size
	_log("内置模型已复制到 user://llm_component（%d 字节）" % src_size)

# ---------- 组件按需下载 ----------

func _ensure_dl_req() -> void:
	if _dl_req != null:
		return
	_dl_req = HTTPRequest.new()
	_dl_req.timeout = DL_TIMEOUT
	add_child(_dl_req)
	_dl_req.request_completed.connect(_on_dl_completed)

func start_component_download() -> void:
	_prepare_model()
	if _component_ready:
		component_finished.emit(true, "")
		return
	if _dl_running:
		return
	if _dl_urls.is_empty() or _comp_total <= 0:
		_last_error = "缺少组件下载配置"
		_log(_last_error)
		component_finished.emit(false, _last_error)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(COMPONENT_DIR))
	_dl_index = 0
	_dl_done = 0
	_dl_last_err = ""
	_dl_last_emit = 0.0
	_dl_running = true
	_ensure_dl_req()
	_log("开始下载宠物模块（%d 字节，%d 条线路）" % [_comp_total, _dl_urls.size()])
	_begin_url()

func _begin_url() -> void:
	if not _dl_running or _dl_req == null:
		return
	if _dl_index >= _dl_urls.size():
		_finish_component(false, _dl_last_err if _dl_last_err != "" else "所有下载线路均失败")
		return
	var part := _user_model + ".part"
	var part_abs := ProjectSettings.globalize_path(part)
	if FileAccess.file_exists(part):
		DirAccess.remove_absolute(part_abs)
	_dl_req.download_file = part_abs
	_dl_req.body_size_limit = -1
	var url := str(_dl_urls[_dl_index])
	var err := _dl_req.request(url)
	if err != OK:
		_dl_last_err = "线路%d 无法发起请求(%d)" % [_dl_index + 1, err]
		_dl_index += 1
		call_deferred("_begin_url")

func _on_dl_completed(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	if not _dl_running:
		return
	var part := _user_model + ".part"
	var part_abs := ProjectSettings.globalize_path(part)
	var got := _file_size(part)
	if result == HTTPRequest.RESULT_SUCCESS and code == 200 and got == _comp_total:
		var dst_abs := ProjectSettings.globalize_path(_user_model)
		if FileAccess.file_exists(_user_model):
			DirAccess.remove_absolute(dst_abs)
		var err := DirAccess.rename_absolute(part_abs, dst_abs)
		if err == OK and _user_model_valid():
			if _dl_req != null:
				_dl_req.download_file = ""
			_dl_running = false
			_dl_done = _comp_total
			_component_ready = true
			_model_path = dst_abs
			_dl_last_err = ""
			component_progress.emit(_comp_total, _comp_total)
			_log("宠物模块下载完成：%d 字节" % _comp_total)
			component_finished.emit(true, "")
			component_changed.emit()
			return
		_dl_last_err = "保存组件失败"
	else:
		_dl_last_err = _dl_err_text(result, code, got)
	_log("线路%d 失败：%s" % [_dl_index + 1, _dl_last_err])
	_dl_index += 1
	call_deferred("_begin_url")

func _dl_err_text(result: int, code: int, got: int) -> String:
	if result != HTTPRequest.RESULT_SUCCESS:
		return "连接失败(%d)" % result
	if code != 200:
		return "HTTP %d" % code
	if got != _comp_total:
		return "文件大小不符 %d/%d" % [got, _comp_total]
	return "未知错误"

func _finish_component(ok: bool, msg: String) -> void:
	_dl_running = false
	if _dl_req != null:
		_dl_req.download_file = ""
		if _dl_req.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
			_dl_req.cancel_request()
	if not ok:
		_last_error = msg
		_log("组件下载失败：" + msg)
	component_finished.emit(ok, msg)

func cancel_component_download() -> void:
	if not _dl_running:
		return
	_dl_running = false
	if _dl_req != null:
		_dl_req.download_file = ""
		if _dl_req.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
			_dl_req.cancel_request()
	var part := _user_model + ".part"
	if FileAccess.file_exists(part):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(part))
	_log("已取消宠物模块下载")

# ---------- 推理 ----------

## 开始一轮生成；返回是否成功启动（同一时间只保留最新请求）
func start(prompt: String, max_tokens: int = 40, temp: float = 0.7, top_p: float = 0.9, top_k: int = 40, repeat_penalty: float = 1.25) -> bool:
	cancel()
	_prepare_model()
	if not _component_ready or _model_path == "" or not FileAccess.file_exists(_model_path):
		_last_error = "宠物模块未下载"
		_log("无法开始生成：" + _last_error)
		failed.emit(_last_error)
		return false
	_req_id += 1
	_acc = ""
	_last_error = ""
	_ensure_native()
	if _native == null:
		_last_error = "当前平台没有原生模型扩展"
		_log("无法开始生成：" + _last_error)
		failed.emit(_last_error)
		return false
	if not bool(_native.is_loaded()):
		var t0 := Time.get_ticks_msec()
		if not bool(_native.load_model(_model_path, N_CTX, N_THREADS)):
			_last_error = str(_native.last_error())
			_log("加载模型失败：" + _last_error)
			failed.emit(_last_error)
			return false
		_log("模型加载成功，用时 %d ms，路径 %s" % [Time.get_ticks_msec() - t0, _model_path])
	_native.generate(prompt, max_tokens, temp, top_p, top_k, repeat_penalty)
	_busy = true
	return true

func cancel() -> void:
	_req_id += 1
	if _native != null:
		if bool(_native.is_busy()):
			_native.stop()
	_busy = false
	_acc = ""

func _process(_dt: float) -> void:
	if _dl_running and _dl_req != null:
		var now := float(Time.get_ticks_msec()) / 1000.0
		if now - _dl_last_emit >= PROGRESS_INTERVAL:
			_dl_last_emit = now
			var got := int(_dl_req.get_downloaded_bytes())
			if got > _comp_total:
				got = _comp_total
			if got != _dl_done:
				_dl_done = got
				component_progress.emit(_dl_done, _comp_total)
	if not _busy or _native == null:
		return
	var got_text := ""
	while true:
		var part: String = str(_native.poll())
		if part == "":
			break
		got_text += part
	if got_text != "":
		_acc += got_text
		chunk.emit(got_text)
	if not bool(_native.is_busy()):
		# 生成线程可能在上面 poll 与 is_busy 之间刚吐出最后一段：排空一次再结束，
		# 避免最后一段（或整条短回复）丢掉、finished 收到空串导致这一轮没有记录
		var tail := ""
		while true:
			var rest: String = str(_native.poll())
			if rest == "":
				break
			tail += rest
		if tail != "":
			_acc += tail
			chunk.emit(tail)
		var err: String = str(_native.last_error())
		_busy = false
		if err != "" and _acc == "":
			_last_error = err
			_log("推理失败：" + err)
			failed.emit(err)
		else:
			_log("推理完成：%d 字，用时 %d ms" % [_acc.length(), int(_native.last_elapsed_ms())])
			finished.emit(_acc)

func _exit_tree() -> void:
	cancel_component_download()
	if _native != null and bool(_native.is_loaded()):
		_native.unload()