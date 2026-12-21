extends Node
## 全局整点铃：每 60 分钟响一次（按墙上时钟对齐，每逢 :00 响），
## 声音是代码合成的清脆铃，不依赖任何音频素材
## 响铃后发出 rung 信号，由当前场景决定让 AI 说一句什么
## 调试：HourlyBell.set_interval(3.0) 或命令行 --bell:3 改成按秒计时

signal rung(hour: int, minute: int)

var override_sec := 0.0   # >0 时按秒计时（仅调试用），默认按整点

var _acc := 0.0
var _hour := -1
var _player: AudioStreamPlayer

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_player = AudioStreamPlayer.new()
	_player.stream = _build_bell()
	_player.volume_db = -4.0
	add_child(_player)
	_hour = int(Time.get_datetime_dict_from_system()["hour"])
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--bell:"):
			set_interval(float(a.split(":")[1]))

func _process(dt: float) -> void:
	if override_sec > 0.0:
		_acc += dt
		if _acc < override_sec:
			return
		_acc = 0.0
		ring()
		return
	var h := int(Time.get_datetime_dict_from_system()["hour"])
	if h != _hour:
		_hour = h
		ring()

## sec<=0 恢复整点模式
func set_interval(sec: float) -> void:
	override_sec = 0.0 if sec <= 0.0 else maxf(0.5, sec)
	_acc = 0.0

## 立刻响一次（调试/测试用）
func ring() -> void:
	if _player != null:
		_player.play()
	var t := Time.get_datetime_dict_from_system()
	rung.emit(int(t.get("hour", 0)), int(t.get("minute", 0)))

## 合成铃声：G6 为基音 + 两个泛音，指数衰减；0.30 秒后再敲一下，形成"叮—叮"的辨识度
func _build_bell() -> AudioStreamWAV:
	var rate := 44100
	var dur := 1.9
	var n := int(rate * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var f1 := 1568.0  # G6
	var f2 := 2349.0  # D7
	var f3 := 3136.0  # G7
	for i in n:
		var t := float(i) / float(rate)
		var v := 0.0
		# 第一次敲击
		v += _strike(t, f1, 4.6) * 0.62
		v += _strike(t, f2, 6.2) * 0.26
		v += _strike(t, f3, 8.5) * 0.12
		# 第二次敲击（稍轻，错开 0.30 秒）
		var t2 := t - 0.30
		if t2 > 0.0:
			v += _strike(t2, f1, 5.2) * 0.34
			v += _strike(t2, f3, 9.0) * 0.08
		# 起音 3ms 防爆音
		if t < 0.003:
			v *= t / 0.003
		var s := int(clampf(v, -1.0, 1.0) * 32767.0)
		data[i * 2] = s & 0xFF
		data[i * 2 + 1] = (s >> 8) & 0xFF
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.stereo = false
	stream.data = data
	return stream

## 单个分音的衰减包络
func _strike(t: float, freq: float, decay: float) -> float:
	if t < 0.0:
		return 0.0
	return sin(TAU * freq * t) * exp(-t * decay)
