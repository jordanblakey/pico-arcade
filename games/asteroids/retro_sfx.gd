class_name RetroSFX
extends Node
## Synthesizes retro arcade sound effects in memory using AudioStreamWAV.

const SAMPLE_RATE := 22050

var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next_player := 0


func _ready() -> void:
	for i in 12:
		var p := AudioStreamPlayer.new()
		p.volume_db = -8.0
		add_child(p)
		_players.append(p)

	_streams["laser"] = _make_sweep(0.11, 1040.0, 210.0, 0.32, "square")
	_streams["explosion_large"] = _make_explosion(0.45, 95.0, 0.55)
	_streams["explosion_medium"] = _make_explosion(0.30, 145.0, 0.45)
	_streams["explosion_small"] = _make_explosion(0.18, 220.0, 0.38)
	_streams["ship_explode"] = _make_explosion(0.75, 65.0, 0.65)
	_streams["hyperspace"] = _make_sweep(0.24, 240.0, 1320.0, 0.30, "sine")
	_streams["wave_clear"] = _make_arpeggio([440.0, 554.37, 659.25, 880.0], 0.085, 0.30)
	_streams["extra_life"] = _make_arpeggio([523.25, 659.25, 783.99, 1046.5], 0.09, 0.34)


func play(sfx_name: String, pitch_jitter: float = 0.06, volume_offset_db: float = 0.0) -> void:
	if not _streams.has(sfx_name):
		return
	var player := _players[_next_player]
	_next_player = (_next_player + 1) % _players.size()
	player.stream = _streams[sfx_name]
	player.pitch_scale = randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter)
	player.volume_db = -8.0 + volume_offset_db
	player.play()


func _pack_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		var s := int(clampf(samples[i], -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, s)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav


func _make_sweep(duration: float, start_freq: float, end_freq: float, amp: float, wave: String) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var phase := 0.0
	for i in count:
		var t := float(i) / float(count)
		var freq := lerpf(start_freq, end_freq, t)
		phase += TAU * freq / float(SAMPLE_RATE)
		var env := (1.0 - t) * (1.0 - t)
		var raw := sin(phase)
		if wave == "square":
			raw = 1.0 if raw >= 0.0 else -1.0
		samples[i] = raw * env * amp
	return _pack_wav(samples)


func _make_explosion(duration: float, tone_freq: float, amp: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var phase := 0.0
	var smooth := 0.0
	for i in count:
		var t := float(i) / float(count)
		var env := pow(1.0 - t, 1.8)
		var noise := randf_range(-1.0, 1.0)
		smooth = lerpf(smooth, noise, 0.25)
		var freq := lerpf(tone_freq, tone_freq * 0.35, t)
		phase += TAU * freq / float(SAMPLE_RATE)
		var sub := sin(phase) * 0.45
		samples[i] = (smooth * 0.75 + sub) * env * amp
	return _pack_wav(samples)


func _make_arpeggio(notes: Array[float], note_len: float, amp: float) -> AudioStreamWAV:
	var per_note := int(SAMPLE_RATE * note_len)
	var count := per_note * notes.size()
	var samples := PackedFloat32Array()
	samples.resize(count)
	var phase := 0.0
	for n_idx in notes.size():
		var freq := notes[n_idx]
		for i in per_note:
			var t := float(i) / float(per_note)
			phase += TAU * freq / float(SAMPLE_RATE)
			var env := minf(t * 14.0, 1.0) * (1.0 - t * 0.75)
			var tri := (2.0 / PI) * asin(sin(phase))
			samples[n_idx * per_note + i] = tri * env * amp
	return _pack_wav(samples)
