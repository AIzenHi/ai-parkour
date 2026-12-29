class_name AudioMgr
extends Node
## 音频总线与 BGM / 语音播放器（零外部依赖素材：BGM 由脚本合成 OGG，角色语音由 Breeze TTS 2 云机渲染）。
## 总线：Master(0) / Music / Sfx / Voice；A/B 两个音乐播放器做交叉淡入淡出。

const BGM_DIR: String = "res://audio/bgm/"
const VOICE_DIR: String = "res://audio/voice/"
const SFX_DIR: String = "res://audio/sfx/"
## 胜利欢呼音效（素材库人群欢呼 + 掌声 + 礼花混合）：gold=冠军 5.2s / podium=二三名 3.3s
const CHEER_DB: Dictionary = {"gold": 0.5, "podium": -0.5}
const BUS_NAMES: Array[String] = ["Music", "Sfx", "Voice"]
const TRACK_LOOPS: Dictionary = {
	"menu_loop": true, "race0": true, "race1": true, "race2": true, "finish": false,
}

var _music_players: Array[AudioStreamPlayer] = []
var _active_music: int = 0
var _cur_track: String = ""
var _voice_players: Array[AudioStreamPlayer] = []
var _next_voice: int = 0
var _cue_player: AudioStreamPlayer = null      # 人格语音导演专用播放器（单通道，高优先级可抢占）
var _cue_prio: int = 99
var _event_player: AudioStreamPlayer = null    # 胜利欢呼等一次性事件音效（走 Sfx 总线）
var _cheer_kind: String = ""
var _duck_tween: Tween = null                  # BGM duck（角色开口时压低音乐，说完恢复）
var _cache: Dictionary = {}
var _voice_cache: Dictionary = {}
var _tweens: Array[Tween] = []

func _ready() -> void:
	_ensure_buses()
	for i: int in 2:
		var p := AudioStreamPlayer.new()
		p.name = "Music%d" % i
		p.bus = "Music"
		add_child(p)
		_music_players.append(p)
	for i: int in 2:
		var v := AudioStreamPlayer.new()
		v.name = "Voice%d" % i
		v.bus = "Voice"
		add_child(v)
		_voice_players.append(v)
	_cue_player = AudioStreamPlayer.new()
	_cue_player.name = "VoiceCue"
	_cue_player.bus = "Voice"
	add_child(_cue_player)
	_event_player = AudioStreamPlayer.new()
	_event_player.name = "SfxEvent"
	_event_player.bus = "Sfx"
	add_child(_event_player)

func _ensure_buses() -> void:
	for bname: String in BUS_NAMES:
		if AudioServer.get_bus_index(bname) >= 0:
			continue
		AudioServer.add_bus()
		var idx: int = AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, bname)
		AudioServer.set_bus_send(idx, "Master")

## 应用音量设置（0..1 线性）；Master 用 0 号总线。
func apply_volumes(v_master: float, v_music: float, v_sfx: float, v_voice: float) -> void:
	_set_bus("Master", v_master)
	_set_bus("Music", v_music)
	_set_bus("Sfx", v_sfx)
	_set_bus("Voice", v_voice)

func _set_bus(bname: String, linear: float) -> void:
	var idx: int = AudioServer.get_bus_index(bname)
	if idx < 0:
		return
	AudioServer.set_bus_mute(idx, linear <= 0.001)
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(linear, 0.001)))

func _stream_for(track: String) -> AudioStream:
	if _cache.has(track):
		return _cache[track] as AudioStream
	var st: AudioStream = null
	for ext: String in [".ogg", ".mp3", ".wav"]:
		var p: String = BGM_DIR + track + ext
		if ResourceLoader.exists(p):
			var res: Resource = load(p)
			if res is AudioStream:
				st = res as AudioStream
				break
	if st is AudioStreamOggVorbis:
		(st as AudioStreamOggVorbis).loop = bool(TRACK_LOOPS.get(track, true))
	elif st is AudioStreamMP3:
		(st as AudioStreamMP3).loop = bool(TRACK_LOOPS.get(track, true))
	elif st is AudioStreamWAV:
		(st as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD if bool(TRACK_LOOPS.get(track, true)) else AudioStreamWAV.LOOP_DISABLED
	_cache[track] = st
	return st

func has_track(track: String) -> bool:
	return _stream_for(track) != null

## 切换 BGM（fade 秒交叉淡入淡出）；track == "" 表示停止。
func play_bgm(track: String, fade: float = 0.45) -> void:
	if track == _cur_track:
		return
	_cur_track = track
	_kill_tweens()
	_kill_duck()
	_music_players[_active_music].volume_db = 0.0
	var old_idx: int = _active_music
	var old_p: AudioStreamPlayer = _music_players[old_idx]
	if track == "":
		_fade_out(old_p, fade)
		return
	var st: AudioStream = _stream_for(track)
	if st == null:
		_fade_out(old_p, fade)
		return
	var new_idx: int = 1 - old_idx
	var np: AudioStreamPlayer = _music_players[new_idx]
	np.stream = st
	np.volume_db = -36.0
	np.play()
	_active_music = new_idx
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(np, "volume_db", 0.0, maxf(fade, 0.05))
	if old_p.playing:
		tw.tween_property(old_p, "volume_db", -50.0, maxf(fade, 0.05))
		tw.chain().tween_callback(func() -> void: old_p.stop())
	_tweens.append(tw)

func _fade_out(p: AudioStreamPlayer, fade: float) -> void:
	if not p.playing:
		return
	var tw := create_tween()
	tw.tween_property(p, "volume_db", -50.0, maxf(fade, 0.05))
	tw.tween_callback(func() -> void: p.stop())
	_tweens.append(tw)

func _kill_tweens() -> void:
	for tw: Tween in _tweens:
		if tw != null and tw.is_valid():
			tw.kill()
	_tweens.clear()

func _load_voice(voice_name: String) -> AudioStream:
	if voice_name == "":
		return null
	if _voice_cache.has(voice_name):
		return _voice_cache[voice_name] as AudioStream
	var st: AudioStream = null
	var p: String = VOICE_DIR + voice_name + ".wav"
	if ResourceLoader.exists(p):
		var res: Resource = load(p)
		if res is AudioStream:
			st = res as AudioStream
	_voice_cache[voice_name] = st
	return st

## 语音资源是否存在（人格语音库测试 / 兜底判断用）；rel 为 audio/voice/ 下相对路径（不含 .wav）。
func has_voice(rel: String) -> bool:
	return _load_voice(rel) != null

func play_voice(voice_name: String, amp_db: float = 0.0) -> bool:
	var st: AudioStream = _load_voice(voice_name)
	if st == null:
		return false
	var vp: AudioStreamPlayer = _voice_players[_next_voice]
	_next_voice = (_next_voice + 1) % _voice_players.size()
	vp.stream = st
	vp.volume_db = amp_db
	vp.play()
	return true

## 人格语音导演播放通道：rel 为 audio/voice/ 下相对路径（如 deepseek/hit_0）。
## 返回语音时长（秒，>0 成功；资源缺失返回 0.0）。同一时刻只保留一条：导演侧已用 hold() 锁窗口 +
## 优先级判定保证「同级/低级被拦、高级可抢占、选角重播/冲线可强制打断」，这里只要开播就停掉上一条并替换。
func play_voice_cue(rel: String, prio: int = 2, amp_db: float = 0.0) -> float:
	var st: AudioStream = _load_voice(rel)
	if st == null:
		return 0.0
	_cue_player.stop()
	_cue_player.stream = st
	_cue_player.volume_db = amp_db
	_cue_player.play()
	_cue_prio = prio
	return st.get_length()

func stop_cue() -> void:
	if _cue_player != null:
		_cue_player.stop()
	_cue_prio = 99

func is_cue_playing() -> bool:
	return _cue_player != null and _cue_player.playing

func cue_priority() -> int:
	return _cue_prio

## 胜利欢呼：kind = "gold"（冠军，欢呼+掌声+礼花）/ "podium"（二三名，欢呼+掌声）。
## 走 Sfx 总线（受音效音量控制），与角色胜利台词同时播放但电平更低，不抢人声。
func _cheer_stream(kind: String) -> AudioStream:
	var key: String = "cheer_" + kind
	if _cache.has(key):
		return _cache[key] as AudioStream
	var fname: String = "victory_gold" if kind == "gold" else "victory_podium"
	var st: AudioStream = null
	var p: String = SFX_DIR + fname + ".ogg"
	if ResourceLoader.exists(p):
		var res: Resource = load(p)
		if res is AudioStream:
			st = res as AudioStream
	_cache[key] = st
	return st

func has_cheer(kind: String = "gold") -> bool:
	return _cheer_stream(kind) != null

func play_cheer(kind: String = "gold", amp_db: float = -999.0) -> bool:
	var st: AudioStream = _cheer_stream(kind)
	if st == null or _event_player == null:
		return false
	_event_player.stop()
	_event_player.stream = st
	_event_player.volume_db = float(CHEER_DB.get(kind, 0.0)) if amp_db < -900.0 else amp_db
	_event_player.play()
	_cheer_kind = kind
	return true

func is_cheer_playing() -> bool:
	return _event_player != null and _event_player.playing

func cheer_kind() -> String:
	return _cheer_kind

func stop_cheer() -> void:
	if _event_player != null:
		_event_player.stop()
	_cheer_kind = ""

## 角色开口时压低 BGM（默认 −6dB）：0.1s 渐入、保持 hold 秒、0.22s 恢复。
func duck_music(db: float = -6.0, hold: float = 1.5) -> void:
	if _music_players.is_empty():
		return
	var p: AudioStreamPlayer = _music_players[_active_music]
	if not p.playing:
		return
	_kill_duck()
	_duck_tween = create_tween()
	_duck_tween.tween_property(p, "volume_db", db, 0.10)
	_duck_tween.tween_interval(maxf(hold, 0.1))
	_duck_tween.tween_property(p, "volume_db", 0.0, 0.22)
	_duck_tween.tween_callback(func() -> void:
		_duck_tween = null
		p.volume_db = 0.0)

func _kill_duck() -> void:
	if _duck_tween != null and _duck_tween.is_valid():
		_duck_tween.kill()
	_duck_tween = null

func duck_level_db() -> float:
	if _music_players.is_empty():
		return 0.0
	return _music_players[_active_music].volume_db

func voice_available(voice_name: String) -> bool:
	for vp: AudioStreamPlayer in _voice_players:
		if vp.stream != null and vp.playing:
			return true
	return _cue_player != null and _cue_player.playing

func stop_all_voice() -> void:
	for vp: AudioStreamPlayer in _voice_players:
		vp.stop()
	stop_cue()
	_kill_duck()
	if not _music_players.is_empty():
		_music_players[_active_music].volume_db = 0.0
