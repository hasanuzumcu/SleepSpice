extends Node

signal mute_changed(muted: bool)

const AUDIO_DIR := "res://assets/audio/"
const SFX_FILES := {
	"rain_loop": "rain_loop.wav",
	"tape_tick": "tape_tick.wav",
	"btn_click": "btn_click.wav",
	"anomaly_buzz": "anomaly_buzz.wav",
	"play_ok": "play_ok.wav",
	"play_fail": "play_fail.wav",
	"overheat_beep": "overheat_beep.wav",
	"speech_tick": "speech_tick.wav",
	"token_chime": "token_chime.wav"
}

const RAIN_VOLUME_DB := -15.5
const SFX_POOL_SIZE := 6

var is_muted: bool = false

var _streams: Dictionary = {}
var _rain_player: AudioStreamPlayer = null
var _sfx_pool: Array[AudioStreamPlayer] = []
var _pool_cursor: int = 0
var _last_tick_msec: int = 0
var _last_buzz_msec: int = 0
var _last_speech_msec: int = 0
var _last_token_msec: int = 0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_load_all_streams()
	_setup_players()
	start_rain_ambience()


func _load_all_streams() -> void:
	for key in SFX_FILES.keys():
		var key_str: String = String(key)
		var path: String = AUDIO_DIR + String(SFX_FILES[key_str])
		var is_loop: bool = (key_str == "rain_loop")
		var stream := _load_wav_stream(path, is_loop)
		if stream != null:
			_streams[key_str] = stream
		else:
			push_warning("AudioManager: Could not load audio file: " + path)


func _load_wav_stream(path: String, looped: bool = false) -> AudioStreamWAV:
	if ResourceLoader.exists(path):
		var loaded := ResourceLoader.load(path)
		if loaded is AudioStreamWAV:
			var wav := (loaded as AudioStreamWAV).duplicate() as AudioStreamWAV
			_configure_loop(wav, looped)
			return wav

	return _parse_pcm16_wav_file(path, looped)


func _parse_pcm16_wav_file(path: String, looped: bool) -> AudioStreamWAV:
	if not FileAccess.file_exists(path):
		return null
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() < 44:
		return null

	var riff := f.get_buffer(4).get_string_from_ascii()
	f.get_32()
	var wave_tag := f.get_buffer(4).get_string_from_ascii()
	if riff != "RIFF" or wave_tag != "WAVE":
		return null

	var channels := 1
	var sample_rate := 22050
	var bits_per_sample := 16
	var pcm_data := PackedByteArray()

	while f.get_position() + 8 <= f.get_length():
		var chunk_id := f.get_buffer(4).get_string_from_ascii()
		var chunk_size := int(f.get_32())
		var next_pos := f.get_position() + chunk_size
		if chunk_id == "fmt " and chunk_size >= 16:
			f.get_16() # audio_format (1 = PCM)
			channels = maxi(1, int(f.get_16()))
			sample_rate = maxi(8000, int(f.get_32()))
			f.get_32() # byte_rate
			f.get_16() # block_align
			bits_per_sample = int(f.get_16())
		elif chunk_id == "data":
			var avail := mini(chunk_size, int(f.get_length() - f.get_position()))
			if avail > 0:
				pcm_data = f.get_buffer(avail)
		f.seek(mini(next_pos + (chunk_size % 2), f.get_length()))

	if pcm_data.is_empty() or bits_per_sample != 16:
		return null

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sample_rate
	wav.stereo = (channels >= 2)
	wav.data = pcm_data
	_configure_loop(wav, looped)
	return wav


func _configure_loop(wav: AudioStreamWAV, looped: bool) -> void:
	if not looped:
		wav.loop_mode = AudioStreamWAV.LOOP_DISABLED
		return
	var bytes_per_frame := (2 if wav.format == AudioStreamWAV.FORMAT_16_BITS else 1) * (2 if wav.stereo else 1)
	var total_frames := int(wav.data.size() / maxi(1, bytes_per_frame))
	if total_frames > 0:
		wav.loop_begin = 0
		wav.loop_end = total_frames
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD


func _setup_players() -> void:
	_rain_player = AudioStreamPlayer.new()
	_rain_player.volume_db = RAIN_VOLUME_DB
	_rain_player.finished.connect(_on_rain_finished)
	add_child(_rain_player)

	for i in range(SFX_POOL_SIZE):
		var p := AudioStreamPlayer.new()
		add_child(p)
		_sfx_pool.append(p)


func start_rain_ambience() -> void:
	if _rain_player == null or not _streams.has("rain_loop"):
		return
	_rain_player.stream = _streams["rain_loop"]
	if not _rain_player.playing:
		_rain_player.play()


func _on_rain_finished() -> void:
	if _rain_player != null and _streams.has("rain_loop"):
		_rain_player.play()


func toggle_mute() -> void:
	set_muted(not is_muted)


func set_muted(muted: bool) -> void:
	if is_muted == muted:
		return
	is_muted = muted
	AudioServer.set_bus_mute(0, is_muted)
	mute_changed.emit(is_muted)
	if not is_muted:
		play_btn_click()


func has_stream(sfx_id: String) -> bool:
	return _streams.has(sfx_id)


func play_sfx(sfx_id: String, pitch_jitter: float = 0.0, volume_db: float = 0.0, fixed_pitch: float = 1.0) -> void:
	if is_muted or not _streams.has(sfx_id) or _sfx_pool.is_empty():
		return
	var player := _sfx_pool[_pool_cursor]
	_pool_cursor = (_pool_cursor + 1) % _sfx_pool.size()
	player.stream = _streams[sfx_id]
	player.volume_db = volume_db
	var jitter := _rng.randf_range(-pitch_jitter, pitch_jitter) if pitch_jitter > 0.0 else 0.0
	player.pitch_scale = maxf(0.5, fixed_pitch + jitter)
	player.play()


func play_btn_click() -> void:
	play_sfx("btn_click", 0.025, -2.5)


func play_tape_tick() -> void:
	var now := Time.get_ticks_msec()
	if now - _last_tick_msec < 22:
		return
	_last_tick_msec = now
	play_sfx("tape_tick", 0.04, -3.5)


func play_anomaly_buzz() -> void:
	var now := Time.get_ticks_msec()
	if now - _last_buzz_msec < 80:
		return
	_last_buzz_msec = now
	play_sfx("anomaly_buzz", 0.03, -3.0)


func play_result_tone(is_success: bool) -> void:
	if is_success:
		play_sfx("play_ok", 0.0, -2.0)
	else:
		play_sfx("play_fail", 0.0, -1.5)


func play_overheat_beep(pitch_scale: float = 1.0) -> void:
	play_sfx("overheat_beep", 0.0, -2.0, pitch_scale)


func play_speech_tick(voice_pitch: float = 1.0) -> void:
	var now := Time.get_ticks_msec()
	if now - _last_speech_msec < 42:
		return
	_last_speech_msec = now
	var sfx_id := "speech_tick" if has_stream("speech_tick") else "tape_tick"
	play_sfx(sfx_id, 0.045, -7.0, voice_pitch)


func play_token_chime(pitch_scale: float = 1.0) -> void:
	var now := Time.get_ticks_msec()
	if now - _last_token_msec < 28:
		return
	_last_token_msec = now
	var sfx_id := "token_chime" if has_stream("token_chime") else "play_ok"
	play_sfx(sfx_id, 0.025, -2.5, pitch_scale)


func play_token_spend() -> void:
	var sfx_id := "token_chime" if has_stream("token_chime") else "btn_click"
	play_sfx(sfx_id, 0.02, -4.0, 0.78)


func haptic_light() -> void:
	Input.vibrate_handheld(12)


func haptic_anomaly() -> void:
	Input.vibrate_handheld(45)


func haptic_error() -> void:
	Input.vibrate_handheld(68)
