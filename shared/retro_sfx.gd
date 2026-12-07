class_name RetroSFX
extends Node
## Pico-POKEY Fantasy Sound Chip — synthesizes all Pico Arcade audio in memory.
## Unified hardware constraints: 4 waveforms (square, pulse25, 5-bit metallic poly5,
## 17-bit LFSR noise17), 60Hz register stepping, and 4-bit (16-level) volume quantization.

const SAMPLE_RATE := 22050
const TICK_HZ := 60.0

# Semitone intervals for Pico Arcade's per-cartridge musical modes/scales
const SCALE_MAJOR: Array[int] = [0, 2, 4, 5, 7, 9, 11, 12]
const SCALE_MINOR: Array[int] = [0, 2, 3, 5, 7, 8, 10, 12]
const SCALE_PHRYGIAN: Array[int] = [0, 1, 3, 5, 7, 8, 10, 12]
const SCALE_LYDIAN: Array[int] = [0, 2, 4, 6, 7, 9, 11, 12]
const SCALE_DORIAN: Array[int] = [0, 2, 3, 5, 7, 9, 10, 12]
const SCALE_HARMONIC_MINOR: Array[int] = [0, 2, 3, 5, 7, 8, 11, 12]
const SCALE_WHOLE_TONE: Array[int] = [0, 2, 4, 6, 8, 10, 12]
const SCALE_DIMINISHED: Array[int] = [0, 2, 3, 5, 6, 8, 9, 11, 12]
const SCALE_HIRAJOSHI: Array[int] = [0, 2, 3, 7, 8, 12]

var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next_player := 0


func _ready() -> void:
	for i in 16:
		var p := AudioStreamPlayer.new()
		p.volume_db = -8.0
		add_child(p)
		_players.append(p)

	# Core arcade SFX
	_streams["laser"] = _pokey_sweep(0.11, 1120.0, 220.0, 0.30, "square", 0.15)
	_streams["explosion_large"] = _pokey_noise(0.46, 2200.0, 180.0, 92.0, 0.50)
	_streams["explosion_medium"] = _pokey_noise(0.30, 2800.0, 260.0, 140.0, 0.42)
	_streams["explosion_small"] = _pokey_noise(0.18, 3600.0, 420.0, 210.0, 0.36)
	_streams["ship_explode"] = _pokey_noise(0.75, 1900.0, 110.0, 64.0, 0.58)
	_streams["hyperspace"] = _pokey_sweep(0.24, 240.0, 1360.0, 0.28, "pulse25", 0.25)
	_streams["wave_clear"] = _pokey_arpeggio([440.0, 554.37, 659.25, 880.0], 0.085, 0.28, "pulse25")
	_streams["extra_life"] = _pokey_arpeggio([523.25, 659.25, 783.99, 1046.5], 0.09, 0.32, "pulse25")

	# Pakku SFX & 2-voice chiptune jingle
	_streams["chomp_a"] = _pokey_sweep(0.065, 260.0, 620.0, 0.24, "square", 0.14)
	_streams["chomp_b"] = _pokey_sweep(0.065, 580.0, 230.0, 0.24, "square", 0.14)
	_streams["power_pellet"] = _pokey_arpeggio([261.63, 329.63, 392.0, 523.25], 0.055, 0.26, "pulse25")
	_streams["eat_ghost"] = _pokey_sweep(0.22, 320.0, 1280.0, 0.30, "pulse25", 0.20)
	_streams["fruit"] = _pokey_arpeggio([587.33, 739.99, 880.0], 0.06, 0.26, "pulse25")
	_streams["pakku_die"] = _pokey_arpeggio([620.0, 540.0, 460.0, 380.0, 300.0, 220.0, 140.0], 0.09, 0.30, "square")
	_streams["pakku_jingle"] = _pokey_jingle(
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
		0.28
	)

	# Astro Intruders 4-note descending bass heartbeat (F2 -> Eb2 -> D2 -> C2)
	_streams["march_0"] = _pokey_sweep(0.075, 92.5, 87.3, 0.40, "square", 0.0)
	_streams["march_1"] = _pokey_sweep(0.075, 82.4, 77.8, 0.40, "square", 0.0)
	_streams["march_2"] = _pokey_sweep(0.075, 73.4, 69.3, 0.40, "square", 0.0)
	_streams["march_3"] = _pokey_sweep(0.075, 65.4, 61.7, 0.40, "square", 0.0)

	# Crawler POKEY soundscape
	_streams["flea_drop"] = _pokey_flea_drop(0.68, 620.0, 72.0, 0.42)
	_streams["spider_step"] = _pokey_arpeggio([520.0, 690.0, 440.0, 620.0], 0.055, 0.22, "pulse25")
	_streams["scorpion_step"] = _pokey_arpeggio([240.0, 310.0], 0.06, 0.22, "square")
	_streams["crawler_step"] = _pokey_crawler_thump()
	_streams["crawler_shot"] = _pokey_sweep(0.11, 1750.0, 250.0, 0.34, "square", 0.38)

	# Brickout ascending major-scale row tones (bottom row -> top row: C5, E5, G5, A5, B5, C6)
	var brick_notes: Array[float] = [523.25, 659.25, 783.99, 880.00, 987.77, 1046.50]
	for b_i in brick_notes.size():
		_streams["brick_%d" % b_i] = _pokey_arpeggio([brick_notes[b_i]], 0.075, 0.30, "pulse25")
	_streams["brick_paddle"] = _pokey_arpeggio([261.63], 0.065, 0.30, "square")
	_streams["brick_wall_side"] = _pokey_arpeggio([392.00], 0.045, 0.22, "square")
	_streams["brick_wall_top"] = _pokey_arpeggio([1046.50], 0.065, 0.28, "square")
	_streams["brick_launch"] = _pokey_arpeggio([261.63, 392.00, 523.25], 0.04, 0.26, "pulse25")
	_streams["brick_armor"] = _pokey_arpeggio([783.99, 1046.50], 0.032, 0.26, "square")
	_streams["brick_powerup"] = _pokey_arpeggio([523.25, 659.25, 783.99, 987.77, 1046.50], 0.055, 0.30, "pulse25")
	_streams["brick_clear"] = _pokey_arpeggio([523.25, 659.25, 783.99, 1046.50, 1318.51], 0.08, 0.32, "pulse25")
	_streams["brick_lose"] = _pokey_arpeggio([392.00, 329.63, 261.63, 130.81], 0.085, 0.30, "square")

	# Space Rocks — A Minor musical soundscape (heartbeat A2<->C3 minor 3rd, triad rocks A2/C3/E3, laser A6->E5, thrust A1)
	_streams["ast_beat_0"] = _pokey_arpeggio([110.00], 0.075, 0.34, "square")
	_streams["ast_beat_1"] = _pokey_arpeggio([130.81], 0.075, 0.34, "square")
	_streams["ast_laser"] = _pokey_arpeggio([1760.00, 1567.98, 1318.51, 1046.50, 880.00, 659.25], 0.015, 0.26, "pulse25")
	_streams["ast_rock_lg"] = _pokey_noise(0.42, 1800.0, 220.0, 110.00, 0.46)
	_streams["ast_rock_md"] = _pokey_noise(0.28, 2400.0, 320.0, 130.81, 0.40)
	_streams["ast_rock_sm"] = _pokey_noise(0.17, 3200.0, 480.0, 164.81, 0.34)
	_streams["ast_thrust"] = _pokey_noise(0.12, 520.0, 260.0, 55.00, 0.20)
	_streams["ast_extra_life"] = _pokey_arpeggio([440.00, 523.25, 659.25, 880.00], 0.09, 0.32, "pulse25")
	_streams["ast_wave_clear"] = _pokey_arpeggio([329.63, 440.00, 523.25, 659.25], 0.085, 0.28, "pulse25")
	_streams["ast_ufo_laser"] = _pokey_arpeggio([659.25, 523.25, 440.00], 0.032, 0.26, "square")
	_streams["ast_hyperspace"] = _pokey_arpeggio([220.00, 261.63, 329.63, 440.00, 523.25, 659.25, 880.00], 0.032, 0.28, "pulse25")


func play(sfx_name: String, pitch_jitter: float = 0.06, volume_offset_db: float = 0.0) -> void:
	if not _streams.has(sfx_name):
		return
	# Prefer an idle player so rapid-fire shots never steal a long jingle or warp thruster!
	var player: AudioStreamPlayer = null
	for k in _players.size():
		var idx := (_next_player + k) % _players.size()
		if not _players[idx].playing:
			player = _players[idx]
			_next_player = (idx + 1) % _players.size()
			break
	if player == null:
		player = _players[_next_player]
		_next_player = (_next_player + 1) % _players.size()
	player.stream = _streams[sfx_name]
	player.pitch_scale = randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter)
	player.volume_db = -8.0 + volume_offset_db
	player.play()


# --- Public Per-Cartridge Sound Bank API ---

static func note_hz(root_hz: float, semitones: int) -> float:
	return root_hz * pow(2.0, float(semitones) / 12.0)


static func build_scale(root_hz: float, intervals: Array[int]) -> Array[float]:
	var out: Array[float] = []
	for st in intervals:
		out.append(note_hz(root_hz, st))
	return out


func add_sweep(sfx_name: String, duration: float, start_freq: float, end_freq: float, amp: float = 0.30, wave: String = "square", poly_mix: float = 0.0) -> void:
	_streams[sfx_name] = _pokey_sweep(duration, start_freq, end_freq, amp, wave, poly_mix)


func add_noise(sfx_name: String, duration: float, start_clk: float, end_clk: float, sub_freq: float, amp: float = 0.42) -> void:
	_streams[sfx_name] = _pokey_noise(duration, start_clk, end_clk, sub_freq, amp)


func add_thruster_arc(sfx_name: String, duration: float, low_clk: float, peak_clk: float, peak_ratio: float, sub_freq: float, amp: float = 0.56) -> void:
	_streams[sfx_name] = _pokey_thruster_arc(duration, low_clk, peak_clk, peak_ratio, sub_freq, amp)


func add_arpeggio(sfx_name: String, notes: Array, note_len: float = 0.08, amp: float = 0.28, wave: String = "pulse25") -> void:
	_streams[sfx_name] = _pokey_arpeggio(notes, note_len, amp, wave)


func add_jingle(sfx_name: String, lead: Array, bass: Array, step_len: float = 0.095, amp: float = 0.28, harmony: Array = []) -> void:
	_streams[sfx_name] = _pokey_jingle(lead, bass, step_len, amp, harmony)


func make_music_loop(lead: Array, bass: Array, step_len: float = 0.125, amp: float = 0.22, harmony: Array = [], harm_wave: String = "triangle") -> AudioStreamWAV:
	var wav := _pokey_jingle(lead, bass, step_len, amp, harmony, harm_wave)
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = int(wav.data.size() / 2.0)
	return wav


## WebGL-friendly time-sliced BGM synthesizer: renders in <=5ms chunks per frame so 60 FPS never stutters.
func make_music_loop_async(lead: Array, bass: Array, step_len: float, amp: float, harmony: Array, on_ready: Callable, harm_wave: String = "triangle") -> void:
	var per_step := int(SAMPLE_RATE * step_len)
	var steps := maxi(maxi(lead.size(), bass.size()), harmony.size())
	var total := per_step * steps
	var samples := PackedFloat32Array()
	samples.resize(total)
	var has_harm := not harmony.is_empty()
	var budget_us := 4500

	await _render_jingle_voice_async(samples, lead, steps, per_step, step_len, "pulse25", (0.48 if has_harm else 0.58) * amp, budget_us)
	if not is_inside_tree():
		return
	if has_harm:
		var h_gain := 0.50 if harm_wave == "triangle" else 0.34
		await _render_jingle_voice_async(samples, harmony, steps, per_step, step_len, harm_wave, h_gain * amp, budget_us)
		if not is_inside_tree():
			return
	await _render_jingle_voice_async(samples, bass, steps, per_step, step_len, "square", (0.28 if has_harm else 0.36) * amp, budget_us)
	if not is_inside_tree():
		return

	# Time-sliced PCM packing (5ms budget per frame)
	var data := PackedByteArray()
	data.resize(total * 2)
	var i := 0
	var t0 := Time.get_ticks_usec()
	while i < total:
		var end_i := mini(i + 4096, total)
		for k in range(i, end_i):
			var s := int(clampf(samples[k], -1.0, 1.0) * 32767.0)
			data.encode_s16(k * 2, s)
		i = end_i
		if i < total and (Time.get_ticks_usec() - t0) >= budget_us:
			await get_tree().process_frame
			if not is_inside_tree():
				return
			t0 = Time.get_ticks_usec()

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = total
	if on_ready.is_valid():
		on_ready.call(wav)


# --- Pico-POKEY Hardware Synthesis Primitives ---

func _q4(v: float) -> float:
	return floorf(clampf(v, 0.0, 1.0) * 15.0) / 15.0


func _osc_wave(phase01: float, wave: String) -> float:
	if wave == "triangle":
		# 4-bit quantized retro NES/Game Boy triangle (warm, flute/bell-like midtones!)
		var tri := 4.0 * absf(phase01 - 0.5) - 1.0
		return roundf(tri * 7.0) / 7.0
	if wave == "pulse25":
		return 1.0 if phase01 < 0.25 else -1.0
	return 1.0 if phase01 < 0.5 else -1.0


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


func _pokey_sweep(duration: float, start_freq: float, end_freq: float, amp: float, wave: String, poly_mix: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var total_ticks := maxf(2.0, roundf(duration * TICK_HZ))
	var phase := 0.0
	var poly_phase := 0.0
	var lfsr := 0x1F
	var poly_hold := 1.0
	for i in count:
		var t := float(i) / float(count)
		# 60Hz register-stepped pitch & 4-bit volume quantization
		var step_t := floorf(t * total_ticks) / total_ticks
		var freq := start_freq * pow(end_freq / start_freq, step_t)
		phase = fmod(phase + freq / float(SAMPLE_RATE), 1.0)
		var out := _osc_wave(phase, wave)
		if poly_mix > 0.0:
			poly_phase += (freq * 3.5) / float(SAMPLE_RATE)
			if poly_phase >= 1.0:
				poly_phase -= 1.0
				var bit := ((lfsr >> 0) ^ (lfsr >> 2)) & 1
				lfsr = (lfsr >> 1) | (bit << 4)
				poly_hold = 1.0 if (lfsr & 1) == 1 else -1.0
			out = out * (1.0 - poly_mix) + poly_hold * poly_mix
		var env := _q4(pow(1.0 - step_t, 1.35))
		samples[i] = out * env * amp
	return _pack_wav(samples)


func _pokey_noise(duration: float, start_clk: float, end_clk: float, sub_freq: float, amp: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var total_ticks := maxf(4.0, roundf(duration * TICK_HZ))
	var n_phase := 0.0
	var s_phase := 0.0
	var lfsr := 0x1FFFF
	var n_hold := 1.0
	for i in count:
		var t := float(i) / float(count)
		var step_t := floorf(t * total_ticks) / total_ticks
		var clk := start_clk * pow(end_clk / start_clk, step_t)
		n_phase += clk / float(SAMPLE_RATE)
		if n_phase >= 1.0:
			n_phase -= 1.0
			var bit := ((lfsr >> 0) ^ (lfsr >> 5)) & 1
			lfsr = (lfsr >> 1) | (bit << 16)
			n_hold = 1.0 if (lfsr & 1) == 1 else -1.0
		var sf := lerpf(sub_freq, sub_freq * 0.35, step_t)
		s_phase = fmod(s_phase + sf / float(SAMPLE_RATE), 1.0)
		var sub := 1.0 if s_phase < 0.5 else -1.0
		var env := _q4(pow(1.0 - step_t, 1.65))
		samples[i] = (n_hold * 0.72 + sub * 0.28) * env * amp
	return _pack_wav(samples)


func _pokey_thruster_arc(duration: float, low_clk: float, peak_clk: float, peak_ratio: float, sub_freq: float, amp: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var total_ticks := maxf(8.0, roundf(duration * TICK_HZ))
	var n_phase := 0.0
	var s_phase := 0.0
	var lfsr := 0x1FFFF
	var n_hold := 1.0
	var pr := clampf(peak_ratio, 0.15, 0.85)
	for i in count:
		var t := float(i) / float(count)
		var step_t := floorf(t * total_ticks) / total_ticks
		# Continuous arch: low rumble -> peak jet roar -> low retro-brake landing
		var arch := (step_t / pr) if step_t <= pr else ((1.0 - step_t) / (1.0 - pr))
		arch = clampf(arch, 0.0, 1.0)
		var clk := low_clk * pow(peak_clk / low_clk, arch)
		n_phase += clk / float(SAMPLE_RATE)
		if n_phase >= 1.0:
			n_phase -= 1.0
			var bit := ((lfsr >> 0) ^ (lfsr >> 5)) & 1
			lfsr = (lfsr >> 1) | (bit << 16)
			n_hold = 1.0 if (lfsr & 1) == 1 else -1.0
		# Heavy low-end sub-rumble swells with the thruster
		var sf := lerpf(sub_freq * 0.65, sub_freq * 1.45, arch)
		s_phase = fmod(s_phase + sf / float(SAMPLE_RATE), 1.0)
		var sub := 1.0 if s_phase < 0.5 else -1.0
		# Immersive swell-in -> full roar across peak -> long atmospheric tail
		var env_raw := 1.0
		if step_t < 0.08:
			env_raw = lerpf(0.35, 1.0, step_t / 0.08)
		elif step_t > 0.62:
			env_raw = pow(maxf(0.0, (1.0 - step_t) / 0.38), 1.55)
		var env := _q4(env_raw)
		samples[i] = (n_hold * 0.56 + sub * 0.44) * env * amp
	return _pack_wav(samples)


func _pokey_arpeggio(notes: Array, note_len: float, amp: float, wave: String) -> AudioStreamWAV:
	var per_note := int(SAMPLE_RATE * note_len)
	var count := per_note * notes.size()
	var samples := PackedFloat32Array()
	samples.resize(count)
	var ticks_per_note := maxf(2.0, roundf(note_len * TICK_HZ))
	var phase := 0.0
	for n_idx in notes.size():
		var freq := float(notes[n_idx])
		for i in per_note:
			var t := float(i) / float(per_note)
			var step_t := floorf(t * ticks_per_note) / ticks_per_note
			phase = fmod(phase + freq / float(SAMPLE_RATE), 1.0)
			var env := _q4(1.0 - step_t * 0.75)
			samples[n_idx * per_note + i] = _osc_wave(phase, wave) * env * amp
	return _pack_wav(samples)


func _pokey_jingle(lead: Array, bass: Array, step_len: float, amp: float, harmony: Array = [], harm_wave: String = "pulse25") -> AudioStreamWAV:
	var per_step := int(SAMPLE_RATE * step_len)
	var steps := maxi(maxi(lead.size(), bass.size()), harmony.size())
	var samples := PackedFloat32Array()
	samples.resize(per_step * steps)
	var has_harm := not harmony.is_empty()
	_render_jingle_voice(samples, lead, steps, per_step, step_len, "pulse25", (0.48 if has_harm else 0.58) * amp)
	if has_harm:
		var h_gain := 0.50 if harm_wave == "triangle" else 0.34
		_render_jingle_voice(samples, harmony, steps, per_step, step_len, harm_wave, h_gain * amp)
	_render_jingle_voice(samples, bass, steps, per_step, step_len, "square", (0.28 if has_harm else 0.36) * amp)
	return _pack_wav(samples)


func _render_jingle_voice(samples: PackedFloat32Array, track: Array, steps: int, per_step: int, step_len: float, wave: String, gain: float) -> void:
	# Optimized 60Hz tick-chunked voice renderer (~6x faster in GDScript!)
	var wave_id := 2 if wave == "triangle" else (1 if wave == "pulse25" else 0)
	var inv_sr := 1.0 / float(SAMPLE_RATE)
	var gap_samples := mini(int(SAMPLE_RATE * 0.008), int(float(per_step) * 0.2))
	var phase := 0.0
	var s_idx := 0
	var track_sz := track.size()
	while s_idx < steps:
		var freq := float(track[s_idx]) if s_idx < track_sz else 0.0
		if freq <= 0.0:
			s_idx += 1
			continue
		var run_steps := 1
		while s_idx + run_steps < steps and s_idx + run_steps < track_sz and float(track[s_idx + run_steps]) < 0.0:
			run_steps += 1
		var total_samples := run_steps * per_step
		var total_ticks := maxi(2, int(roundf(float(run_steps) * step_len * TICK_HZ)))
		var active_samples := maxi(1, total_samples - gap_samples)
		var base_offset := s_idx * per_step
		var dphase := freq * inv_sr
		var decay := 0.58 if run_steps == 1 else 0.80
		var inv_ticks := 1.0 / float(total_ticks)
		for tk in total_ticks:
			var s0 := int(float(tk) * float(active_samples) * inv_ticks)
			var s1 := int(float(tk + 1) * float(active_samples) * inv_ticks)
			if s1 <= s0:
				continue
			var step_t := float(tk) * inv_ticks
			var shape := (1.0 - step_t * decay) if run_steps == 1 else (1.0 - pow(step_t, 1.8) * decay)
			var vol := (floorf(clampf(shape, 0.0, 1.0) * 15.0) / 15.0) * gain
			if wave_id == 0:
				for i in range(s0, s1):
					phase += dphase
					if phase >= 1.0:
						phase -= 1.0
					samples[base_offset + i] += vol if phase < 0.5 else -vol
			elif wave_id == 1:
				for i in range(s0, s1):
					phase += dphase
					if phase >= 1.0:
						phase -= 1.0
					samples[base_offset + i] += vol if phase < 0.25 else -vol
			else:
				for i in range(s0, s1):
					phase += dphase
					if phase >= 1.0:
						phase -= 1.0
					var tri := 4.0 * absf(phase - 0.5) - 1.0
					samples[base_offset + i] += (roundf(tri * 7.0) / 7.0) * vol
		s_idx += run_steps


func _render_jingle_voice_async(samples: PackedFloat32Array, track: Array, steps: int, per_step: int, step_len: float, wave: String, gain: float, budget_us: int) -> void:
	var wave_id := 2 if wave == "triangle" else (1 if wave == "pulse25" else 0)
	var inv_sr := 1.0 / float(SAMPLE_RATE)
	var gap_samples := mini(int(SAMPLE_RATE * 0.008), int(float(per_step) * 0.2))
	var phase := 0.0
	var s_idx := 0
	var track_sz := track.size()
	var t0 := Time.get_ticks_usec()
	while s_idx < steps:
		var freq := float(track[s_idx]) if s_idx < track_sz else 0.0
		if freq <= 0.0:
			s_idx += 1
			continue
		var run_steps := 1
		while s_idx + run_steps < steps and s_idx + run_steps < track_sz and float(track[s_idx + run_steps]) < 0.0:
			run_steps += 1
		var total_samples := run_steps * per_step
		var total_ticks := maxi(2, int(roundf(float(run_steps) * step_len * TICK_HZ)))
		var active_samples := maxi(1, total_samples - gap_samples)
		var base_offset := s_idx * per_step
		var dphase := freq * inv_sr
		var decay := 0.58 if run_steps == 1 else 0.80
		var inv_ticks := 1.0 / float(total_ticks)
		for tk in total_ticks:
			var s0 := int(float(tk) * float(active_samples) * inv_ticks)
			var s1 := int(float(tk + 1) * float(active_samples) * inv_ticks)
			if s1 <= s0:
				continue
			var step_t := float(tk) * inv_ticks
			var shape := (1.0 - step_t * decay) if run_steps == 1 else (1.0 - pow(step_t, 1.8) * decay)
			var vol := (floorf(clampf(shape, 0.0, 1.0) * 15.0) / 15.0) * gain
			if wave_id == 0:
				for i in range(s0, s1):
					phase += dphase
					if phase >= 1.0:
						phase -= 1.0
					samples[base_offset + i] += vol if phase < 0.5 else -vol
			elif wave_id == 1:
				for i in range(s0, s1):
					phase += dphase
					if phase >= 1.0:
						phase -= 1.0
					samples[base_offset + i] += vol if phase < 0.25 else -vol
			else:
				for i in range(s0, s1):
					phase += dphase
					if phase >= 1.0:
						phase -= 1.0
					var tri := 4.0 * absf(phase - 0.5) - 1.0
					samples[base_offset + i] += (roundf(tri * 7.0) / 7.0) * vol
		s_idx += run_steps
		if (Time.get_ticks_usec() - t0) >= budget_us:
			await get_tree().process_frame
			if not is_inside_tree():
				return
			t0 = Time.get_ticks_usec()


func _pokey_flea_drop(duration: float, start_freq: float, end_freq: float, amp: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var total_ticks := maxf(4.0, roundf(duration * TICK_HZ))
	var phase := 0.0
	var sub_phase := 0.0
	for i in count:
		var t := float(i) / float(count)
		var step_t := floorf(t * total_ticks) / total_ticks
		var freq := start_freq * pow(end_freq / start_freq, step_t)
		phase = fmod(phase + freq / float(SAMPLE_RATE), 1.0)
		sub_phase = fmod(sub_phase + (freq * 0.5) / float(SAMPLE_RATE), 1.0)
		var sq := _osc_wave(phase, "square")
		var sub := _osc_wave(sub_phase, "square")
		var env := _q4(minf((1.0 - t) * 16.0, 1.0) * lerpf(0.50, 1.0, step_t))
		samples[i] = (sq * 0.55 + sub * 0.45) * env * amp
	return _pack_wav(samples)


func _pokey_crawler_thump() -> AudioStreamWAV:
	var duration := 0.055
	var count := int(SAMPLE_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var total_ticks := maxf(3.0, roundf(duration * TICK_HZ))
	var phase := 0.0
	for i in count:
		var t := float(i) / float(count)
		var step_t := floorf(t * total_ticks) / total_ticks
		var freq := lerpf(92.0, 580.0, pow(step_t, 2.5))
		phase = fmod(phase + freq / float(SAMPLE_RATE), 1.0)
		var env := _q4(1.0 - step_t * 0.72)
		samples[i] = _osc_wave(phase, "square") * env * 0.28
	return _pack_wav(samples)
