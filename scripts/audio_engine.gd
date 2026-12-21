extends Node
## myNoise 播放逻辑复刻（10 图层 × A/B 双流）
## 1) 每层两条互不相同的录音 a/b，当前段剩不到 1 秒时另一条从 0 淡入、旧的 1 秒淡出后停掉
## 2) 图层音量 = 滑块值³ × 主音量（与原站 volume^3 一致）
## 3) 预设就是 10 个滑块的整组取值，切换时平滑过渡

const AudioStore := preload("res://scripts/audio_store.gd")
const LAYER_COUNT := 10
const CROSS_START := 1.0   # 剩 1 秒开始交叠
const CROSS_STOP := 1.2    # 旧的再跑 1.2 秒停掉

var cfg: Dictionary = {}
var bands: Array = []
var levels := PackedFloat32Array()
var master := 0.72
var playing := false
var fade_in := 1.0        # 启动时 1 秒淡入
var switches := 0         # A/B 换流次数（调试用）
var overrides := {}       # 手动调音覆盖：图层下标 -> 0..1；切段/换状态时由调音面板 clear_overrides() 清空

func load_generator(path: String) -> bool:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("读不到配置：" + path)
		return false
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	return load_cfg(parsed)

## 直接传配置字典（nw_main 的合并 JSON 里 audio 节点就是标准配置）
func load_cfg(parsed) -> bool:
	if typeof(parsed) != TYPE_DICTIONARY or not parsed.has("a"):
		push_error("配置格式不对")
		return false
	cfg = parsed

	for c in get_children():
		c.queue_free()
	bands.clear()
	levels = PackedFloat32Array()

	var a_list: Array = cfg["a"]
	var b_list: Array = cfg["b"]
	for i in a_list.size():
		var band := {
			"cur": "a",
			"vol": 0.0,
			"target": 0.0,
			"g": {"a": 1.0, "b": 0.0},
			"gt": {"a": 1.0, "b": 0.0},
			"switched_at": -1.0,
		}
		for k in ["a", "b"]:
			var p := AudioStreamPlayer.new()
			var stream_path: String = (a_list if k == "a" else b_list)[i]
			# 内置音频走资源系统；轻量版 APK 里被移出的音频从 user://audio_ext/ 读取
			var st = AudioStore.load_stream(stream_path)
			if st == null:
				return false
			st.loop = false
			p.stream = st
			p.volume_db = -80.0
			add_child(p)
			band[k] = p
		bands.append(band)
		levels.append(0.4)
	return true

func layer_labels() -> Array:
	return cfg.get("labels", [])

func preset_names() -> Array:
	var out: Array = []
	for p in cfg.get("presets", []):
		out.append(p["n"])
	return out

func preset_vec(name: String) -> Array:
	for p in cfg.get("presets", []):
		if p["n"] == name:
			return p["v"]
	return []

## 单个滑块 0..1
func set_level(i: int, v: float) -> void:
	if i < 0 or i >= levels.size():
		return
	levels[i] = clampf(v, 0.0, 1.0)
	bands[i]["target"] = pow(levels[i], 3.0) * master * fade_in

func set_levels(v: Array) -> void:
	for i in levels.size():
		# 被用户手动调过的层先保持手动值，等切段/换状态 clear_overrides() 后恢复跟预设走
		if overrides.has(i):
			continue
		set_level(i, 0.0 if i >= v.size() else float(v[i]))

## 调音面板手动设某层（0..1），会覆盖预设值直到切段/换状态
func set_user_level(i: int, v: float) -> void:
	if i < 0 or i >= levels.size():
		return
	var val := clampf(v, 0.0, 1.0)
	overrides[i] = val
	set_level(i, val)

## 切段/换状态：清空手动覆盖，重新以新预设为准
func clear_overrides() -> void:
	if overrides.is_empty():
		return
	overrides.clear()
	refresh_targets()

func set_master(m: float) -> void:
	master = clampf(m, 0.0, 1.0)
	refresh_targets()

func refresh_targets() -> void:
	for i in bands.size():
		bands[i]["target"] = pow(levels[i], 3.0) * master * fade_in

func start() -> void:
	playing = true
	fade_in = 0.0
	for b in bands:
		b["vol"] = 0.0
		b["cur"] = "a"
		b["g"] = {"a": 1.0, "b": 0.0}
		b["gt"] = {"a": 1.0, "b": 0.0}
		b["switched_at"] = -1.0
		var pa: AudioStreamPlayer = b["a"]
		var pb: AudioStreamPlayer = b["b"]
		pb.stop()
		pa.volume_db = -80.0
		pa.play()
	refresh_targets()

func stop() -> void:
	playing = false
	for b in bands:
		b["target"] = 0.0

func toggle() -> void:
	if playing:
		stop()
	else:
		start()

func _process(dt: float) -> void:
	if bands.is_empty():
		return
	# 启动淡入（1 秒）
	if playing and fade_in < 1.0:
		fade_in = minf(1.0, fade_in + dt)
		refresh_targets()

	var f_vol := 1.0 - exp(-dt * 6.0)
	var f_gain := 1.0 - exp(-dt * 2.5)   # 与 myNoise 约 1 秒的淡入淡出相当
	var now := float(Time.get_ticks_msec()) / 1000.0

	var debug_audio := "--debug-audio" in OS.get_cmdline_user_args()
	for i in bands.size():
		var b: Dictionary = bands[i]
		var vol: float = lerpf(float(b["vol"]), float(b["target"]), f_vol)
		b["vol"] = vol
		var ga: Dictionary = b["g"]
		var gta: Dictionary = b["gt"]
		ga["a"] = lerpf(float(ga["a"]), float(gta["a"]), f_gain)
		ga["b"] = lerpf(float(ga["b"]), float(gta["b"]), f_gain)

		# 剩余不足 1 秒 → 另一条流从 0 起播，交叉淡入淡出
		if playing and float(b["switched_at"]) < 0.0:
			var cur: String = b["cur"]
			var pc: AudioStreamPlayer = b[cur]
			if pc.playing and pc.stream != null:
				var pos := pc.get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency()
				if pc.stream.get_length() - pos < CROSS_START:
					var nxt: String = "b" if cur == "a" else "a"
					var pn: AudioStreamPlayer = b[nxt]
					pn.volume_db = -80.0
					pn.play()
					gta[nxt] = 1.0
					gta[cur] = 0.0
					b["cur"] = nxt
					b["switched_at"] = now
					switches += 1
					if debug_audio:
						print("A/B 换流: 图层 %d → %s @ %.1fs（本段长 %.1fs）" % [i, nxt, now, pc.stream.get_length()])

		# 旧的流跑够 1.2 秒就停
		if float(b["switched_at"]) > 0.0 and now - float(b["switched_at"]) > CROSS_STOP:
			var old: String = "b" if b["cur"] == "a" else "a"
			var po: AudioStreamPlayer = b[old]
			if po.playing:
				po.stop()
			b["switched_at"] = -1.0

		# 应用增益（直接展开 a/b，避免每帧创建 ["a","b"] 数组字面量与重复字典查找）
		var pa: AudioStreamPlayer = b["a"]
		var pb: AudioStreamPlayer = b["b"]
		var va: float = vol * float(ga["a"])
		var vb: float = vol * float(ga["b"])
		pa.volume_db = -80.0 if va < 0.0005 else linear_to_db(va)
		pb.volume_db = -80.0 if vb < 0.0005 else linear_to_db(vb)

func debug_state() -> String:
	var s := ""
	for i in bands.size():
		s += "%d:%.2f " % [i, float(bands[i]["vol"])]
	return s