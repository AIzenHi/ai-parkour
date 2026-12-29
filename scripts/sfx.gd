class_name Sfx
extends Node
## 纯代码合成的音效库（零素材依赖）：把 16-bit 单声道 PCM 写进 AudioStreamWAV，再用一组复用的 AudioStreamPlayer 播放。
## 走 Sfx 总线（音量由设置面板控制）；play_var 支持变调（连吃 Token 音高递增 / 连击提示）。

const RATE: int = 22050
const VOICES: int = 12

var _players: Array[AudioStreamPlayer] = []
var _streams: Dictionary = {}
var _next: int = 0

func _ready() -> void:
	for i: int in VOICES:
		var p := AudioStreamPlayer.new()
		p.name = "SfxPlayer%d" % i
		if AudioServer.get_bus_index("Sfx") >= 0:
			p.bus = "Sfx"
		add_child(p)
		_players.append(p)
	_streams["count"] = _tone(660.0, 660.0, 0.14, 0.42, "sine")
	_streams["go"] = _tone(880.0, 1320.0, 0.32, 0.48, "sine")
	_streams["jump"] = _tone(320.0, 780.0, 0.16, 0.38, "triangle")
	_streams["slide"] = _noise_sweep(0.22, 0.32)
	_streams["token"] = _tone(1180.0, 1720.0, 0.10, 0.30, "sine")
	_streams["hit"] = _tone(240.0, 85.0, 0.30, 0.45, "saw")
	_streams["finish"] = _arpeggio([523.25, 659.25, 783.99, 1046.5], 0.11, 0.40)
	_streams["click"] = _tone(540.0, 720.0, 0.06, 0.22, "sine")
	_streams["bump"] = _tone(210.0, 70.0, 0.20, 0.46, "saw")
	_streams["land"] = _tone(150.0, 85.0, 0.10, 0.24, "sine")
	_streams["lane"] = _noise_sweep(0.12, 0.20)
	# ---- 道具 / 大招 / 技术分 / 系统
	_streams["item_get"] = _arpeggio([587.33, 739.99, 880.0, 1174.66], 0.055, 0.34)
	_streams["item_use"] = _sweep(420.0, 1250.0, 0.22, 0.34, "saw")
	_streams["shield"] = _tone(1500.0, 820.0, 0.30, 0.30, "sine")
	_streams["block"] = _tone(980.0, 420.0, 0.26, 0.40, "triangle")
	_streams["boost"] = _sweep(260.0, 1400.0, 0.34, 0.36, "saw")
	_streams["mount"] = _arpeggio([392.0, 523.25, 659.25, 783.99, 1046.5], 0.07, 0.36)
	_streams["glitch"] = _sweep(1600.0, 220.0, 0.28, 0.30, "square")
	_streams["throttle"] = _tone(300.0, 90.0, 0.26, 0.38, "square")
	_streams["ult"] = _arpeggio([329.63, 440.0, 659.25, 880.0], 0.05, 0.46)
	_streams["perfect"] = _tone(1320.0, 1980.0, 0.14, 0.30, "sine")
	_streams["combo"] = _tone(880.0, 1100.0, 0.07, 0.22, "triangle")
	_streams["unlock"] = _arpeggio([523.25, 659.25, 783.99, 1046.5, 1318.5], 0.085, 0.36)
	_streams["rival"] = _arpeggio([220.0, 277.18, 329.63, 440.0], 0.09, 0.42)
	_streams["share"] = _tone(1200.0, 700.0, 0.08, 0.26, "square")
	_streams["pad"] = _sweep(360.0, 1500.0, 0.26, 0.36, "triangle")
	_streams["dash"] = _noise_sweep(0.30, 0.36)
	_streams["foul"] = _tone(196.0, 130.0, 0.30, 0.36, "square")
	_streams["ready"] = _tone(440.0, 440.0, 0.20, 0.34, "sine")

## 播放一个已注册的音效名；未注册的名字会被忽略。
func play(sound_name: String) -> void:
	play_var(sound_name, 1.0)

## 带音高倍率的播放（1.0 = 原调）。
func play_var(sound_name: String, pitch: float) -> void:
	if not _streams.has(sound_name):
		return
	var p: AudioStreamPlayer = _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = _streams[sound_name] as AudioStream
	p.pitch_scale = clampf(pitch, 0.5, 2.4)
	p.play()

func _osc(wave: String, phase: float) -> float:
	match wave:
		"triangle":
			return asin(sin(phase)) * 0.6366
		"saw":
			return 2.0 * (phase / TAU - floor(phase / TAU + 0.5))
		"square":
			return 1.0 if sin(phase) >= 0.0 else -1.0
		_:
			return sin(phase)

func _tone(f0: float, f1: float, dur: float, amp: float, wave: String) -> AudioStreamWAV:
	var n: int = int(dur * float(RATE))
	var out := PackedFloat32Array()
	out.resize(n)
	var phase: float = 0.0
	for i: int in n:
		var t: float = float(i) / float(n)
		var f: float = lerpf(f0, f1, t)
		phase += TAU * f / float(RATE)
		var env: float = minf(1.0, t * 14.0) * pow(1.0 - t, 1.6)
		out[i] = _osc(wave, phase) * env * amp
	return _to_wav(out)

func _sweep(f0: float, f1: float, dur: float, amp: float, wave: String) -> AudioStreamWAV:
	var n: int = int(dur * float(RATE))
	var out := PackedFloat32Array()
	out.resize(n)
	var phase: float = 0.0
	for i: int in n:
		var t: float = float(i) / float(n)
		var f: float = f0 * pow(f1 / f0, t)
		phase += TAU * f / float(RATE)
		var env: float = minf(1.0, t * 10.0) * pow(1.0 - t, 0.7)
		out[i] = _osc(wave, phase) * env * amp
	return _to_wav(out)

func _noise_sweep(dur: float, amp: float) -> AudioStreamWAV:
	var n: int = int(dur * float(RATE))
	var out := PackedFloat32Array()
	out.resize(n)
	var lp: float = 0.0
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 77
	for i: int in n:
		var t: float = float(i) / float(n)
		var cutoff: float = lerpf(0.5, 0.06, t)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), cutoff)
		var env: float = minf(1.0, t * 10.0) * pow(1.0 - t, 1.2)
		out[i] = lp * env * amp
	return _to_wav(out)

func _arpeggio(freqs: Array[float], step: float, amp: float) -> AudioStreamWAV:
	var total: int = int(float(freqs.size()) * step * float(RATE))
	var out := PackedFloat32Array()
	out.resize(total)
	for k: int in freqs.size():
		var start: int = int(float(k) * step * float(RATE))
		var dn: int = int(step * float(RATE) * 1.7)
		var phase: float = 0.0
		for i: int in dn:
			if start + i >= total:
				break
			var t: float = float(i) / float(dn)
			phase += TAU * freqs[k] / float(RATE)
			var env: float = minf(1.0, t * 20.0) * pow(1.0 - t, 1.4)
			out[start + i] += sin(phase) * env * amp * 0.8
	return _to_wav(out)

func _to_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i: int in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	return w
