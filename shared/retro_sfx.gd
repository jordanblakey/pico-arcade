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
	_streams["chomp_a"] = _make_sweep(0.055, 380.0, 880.0, 0.19, "square")
	_streams["chomp_b"] = _make_sweep(0.055, 840.0, 360.0, 0.19, "square")
	_streams["power_pellet"] = _make_arpeggio([261.63, 329.63, 392.0, 523.25], 0.055, 0.28)
	_streams["eat_ghost"] = _make_sweep(0.22, 320.0, 1280.0, 0.32, "square")
	_streams["fruit"] = _make_arpeggio([587.33, 739.99, 880.0], 0.06, 0.28)
	_streams["pakku_die"] = _make_arpeggio([620.0, 540.0, 460.0, 380.0, 300.0, 220.0, 140.0], 0.09, 0.32)
	# Space Invaders 4-note descending bass heartbeat (F2 -> Eb2 -> D2 -> C2)
	_streams["march_0"] = _make_sweep(0.075, 92.5, 87.3, 0.42, "square")
	_streams["march_1"] = _make_sweep(0.075, 82.4, 77.8, 0.42, "square")
	_streams["march_2"] = _make_sweep(0.075, 73.4, 69.3, 0.42, "square")
	_streams["march_3"] = _make_sweep(0.075, 65.4, 61.7, 0.42, "square")
	# Original 2-voice Pakku Pakku arcade start / between-stage jingle (~2.3s)
	_streams["pakku_jingle"] = _make_jingle(
		[
			523.25, 1046.50, 783.99, 659.25, 1046.50, 783.99, 659.25, 0.0,
			587.33, 1174.66, 880.00, 698.46, 1174.66, 880.00, 698.46, 0.0,
			659.25, 783.99, 880.00, 987.77, 1046.50, 0.0, 1046.50, 0.0,
		],
		[
			130.81, 0.0, 196.00, 0.0, 130.81, 0.0, 196.00, 0.0,
			146.83, 0.0, 220.00, 0.0, 196.00, 0.0, 246.94, 0.0,
			130.81, 164.81, 174.61, 196.00, 130.81, 0.0, 261.63, 0.0,
		],
		0.095,
		0.30
	)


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


func _make_jingle(lead: Array, bass: Array, step_len: float, amp: float) -> AudioStreamWAV:
	var per_step := int(SAMPLE_RATE * step_len)
	var steps := lead.size()
	var samples := PackedFloat32Array()
	samples.resize(per_step * steps)
	var p_lead := 0.0
	var p_bass := 0.0
	for s_idx in steps:
		var lf := float(lead[s_idx])
		var bf := float(bass[s_idx]) if s_idx < bass.size() else 0.0
		for i in per_step:
			var t := float(i) / float(per_step)
			var env := minf(t * 22.0, 1.0) * (1.0 - t * 0.65)
			var out := 0.0
			if lf > 0.0:
				p_lead = fmod(p_lead + lf / float(SAMPLE_RATE), 1.0)
				# Bright 25% duty pulse wave for classic arcade lead
				var pulse := 1.0 if p_lead < 0.25 else -1.0
				out += pulse * 0.60 * env
			if bf > 0.0:
				p_bass = fmod(p_bass + bf / float(SAMPLE_RATE), 1.0)
				var tri := 4.0 * absf(p_bass - 0.5) - 1.0
				out += tri * 0.45 * env
			samples[s_idx * per_step + i] = out * amp
	return _pack_wav(samples)
