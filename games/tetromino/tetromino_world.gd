extends ArcadeWorld
## 320x240 PICO-8 Tetromino (1984 Alexey Pajitnov tribute in A Harmonic Minor).
## 10x20 centered well, 7-bag randomizer, wall kicks, ghost piece, DAS/ARR,
## soft drop, hard drop, lock delay, and 4-line Quad celebrations.

const GAME_ID := "tetromino"

const COLS := 10
const ROWS := 20
const CELL := 11.0
const WELL_X := 105.0    # 105..215 (110px wide, centered in 320px)
const WELL_Y := 10.0     # 10..230 (220px tall, centered in 240px)

# 7 classic tetrominoes in local 4x4 grid coords (rotation 0)
const SHAPES := {
	"I": [Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 1)],
	"O": [Vector2i(1, 0), Vector2i(2, 0), Vector2i(1, 1), Vector2i(2, 1)],
	"T": [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1)],
	"S": [Vector2i(1, 0), Vector2i(2, 0), Vector2i(0, 1), Vector2i(1, 1)],
	"Z": [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(2, 1)],
	"J": [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1)],
	"L": [Vector2i(2, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1)],
}

const PIECE_COLORS := {
	"I": P8.BLUE,
	"O": P8.YELLOW,
	"T": P8.PINK,
	"S": P8.GREEN,
	"Z": P8.RED,
	"J": P8.INDIGO,
	"L": P8.ORANGE,
}

const PIECE_KEYS := ["I", "O", "T", "S", "Z", "J", "L"]

# Board: 20 rows x 10 cols ("" = empty, else piece key)
var _board: Array = []
var _bag: Array[String] = []

# Active piece
var _cur_kind := "T"
var _cur_cells: Array[Vector2i] = []
var _cur_pos := Vector2i(3, 0)
var _next_kind := "I"

# Timing & feel
var _lines := 0
var _fall_accum := 0.0
var _lock_timer := 0.0
var _grounded := false
var _das_dir := 0
var _das_timer := 0.0
var _arr_timer := 0.0
var _soft_cd := 0.0
var _stick_up_latched := false

# Line clear animation
var _clearing_rows: Array[int] = []
var _clear_timer := 0.0

# FX & Popups
var _sparks: Array[Dictionary] = []
var _popups: Array[Dictionary] = []
var _bgm_player: AudioStreamPlayer = null
var _want_track := -1
var _current_track := -1
var _panic_bgm := false
var _prebuild_started := false

static var _static_bgm_tracks: Dictionary = {}


func start_new_game() -> void:
	begin_session(GAME_ID, 1)
	_init_sfx()
	_lines = 0
	_clearing_rows.clear()
	_clear_timer = 0.0
	_sparks.clear()
	_popups.clear()
	_bag.clear()
	_init_board()
	_next_kind = _pop_bag()
	_panic_bgm = false
	_spawn_piece()
	show_banner("LEVEL 1", 1.2)
	_play_level_bgm(1)
	queue_redraw()


func debug_jump_stage(delta: int = 1) -> void:
	_stage = maxi(1, _stage + delta)
	_lines = (_stage - 1) * 10
	show_banner("LEVEL %d" % _stage, 1.2)
	_play_level_bgm(_stage)
	queue_redraw()


func _init_sfx() -> void:
	if sfx == null:
		return
	# A Harmonic Minor (A4 = 440.00 Hz: A, B, C, D, E, F, G#, A)
	var a4 := 440.00
	var sc := RetroSFX.build_scale(a4, RetroSFX.SCALE_HARMONIC_MINOR)
	var a2 := 110.00
	var e3 := 164.81
	var a3 := 220.00
	var e4 := 329.63
	var b4 := sc[1]
	var c5 := sc[2]
	var d5 := sc[3]
	var e5 := sc[4]
	var gs5 := sc[6]
	var a5 := sc[7]
	var c6 := c5 * 2.0
	var T := -1.0

	sfx.add_arpeggio("tt_move", [e5], 0.016, 0.14, "pulse25")
	sfx.add_arpeggio("tt_rotate", [a5, c6], 0.020, 0.20, "pulse25")
	sfx.add_sweep("tt_lock", 0.055, e3, a2, 0.28, "square", 0.10)
	sfx.add_sweep("tt_harddrop", 0.080, a3, a2 * 0.75, 0.36, "square", 0.14)
	sfx.add_arpeggio("tt_clear", [a4, c5, e5, a5], 0.048, 0.28, "pulse25")
	sfx.add_jingle(
		"tt_quad",
		[e5, b4, c5, d5, c5, b4, a4, T, a5, T],
		[e4, 0.0, e4, 0.0, a3, 0.0, a3, T, a3, T],
		0.055, 0.30,
		[c5, gs5 * 0.5, a4, b4, a4, gs5 * 0.5, e4, T, e5, T]
	)
	sfx.add_jingle(
		"tt_intro",
		[e5, T, b4, c5, d5, T, c5, b4, a4, T],
		[a3, T, e3, 0.0, e3, T, a3, 0.0, a3, T],
		0.068, 0.24
	)
	sfx.add_arpeggio("tt_levelup", [a4, c5, e5, gs5, a5], 0.055, 0.28, "pulse25")
	sfx.add_arpeggio("tt_die", [a4, gs5 * 0.5, e4, d5 * 0.5, c5 * 0.5, a3], 0.075, 0.30, "square")

	if _bgm_player == null:
		_bgm_player = AudioStreamPlayer.new()
		_bgm_player.volume_db = -12.5
		add_child(_bgm_player)


func _exit_tree() -> void:
	pass


func _prebuild_tracks_async() -> void:
	if _prebuild_started or sfx == null:
		return
	_prebuild_started = true
	var specs := [[0, false], [0, true], [1, false], [1, true], [2, false], [2, true], [3, false], [3, true]]
	_build_next_track_in_queue(specs, 0)


func _build_next_track_in_queue(specs: Array, pos: int) -> void:
	if pos >= specs.size() or not is_inside_tree() or sfx == null:
		return
	var idx: int = int(specs[pos][0])
	var fast: bool = bool(specs[pos][1])
	var key := idx + (10 if fast else 0)
	if _static_bgm_tracks.has(key):
		_build_next_track_in_queue(specs, pos + 1)
		return
	var sp := _get_bgm_spec(idx, fast)
	sfx.make_music_loop_async(sp["lead"], sp["bass"], float(sp["step"]), float(sp["amp"]), sp["harm"], func(wav: AudioStreamWAV) -> void:
		_static_bgm_tracks[key] = wav
		if is_inside_tree() and _want_track == key and not _game_over:
			_apply_bgm_stream(key, wav)
		_build_next_track_in_queue(specs, pos + 1)
	)


func _apply_bgm_stream(key: int, next_stream: AudioStreamWAV) -> void:
	if _bgm_player == null:
		return
	var track_idx := key % 10
	if _current_track != key or not _bgm_player.playing:
		var seek_frac := 0.0
		if _bgm_player.playing and _current_track >= 0 and (_current_track % 10) == track_idx and _bgm_player.stream != null:
			var old_len := _bgm_player.stream.get_length()
			if old_len > 0.01:
				seek_frac = clampf(fmod(_bgm_player.get_playback_position(), old_len) / old_len, 0.0, 0.98)
		_current_track = key
		_bgm_player.stop()
		_bgm_player.stream = next_stream
		_bgm_player.pitch_scale = 1.0
		_bgm_player.play(0.0 if OS.has_feature("web") else seek_frac * next_stream.get_length())


func _play_level_bgm(level_num: int) -> void:
	if _bgm_player == null or sfx == null:
		return
	var track_idx := (level_num - 1) % 4
	var key := track_idx + (10 if _panic_bgm else 0)
	_want_track = key
	_prebuild_tracks_async()
	if _static_bgm_tracks.has(key):
		_apply_bgm_stream(key, _static_bgm_tracks[key])


func _get_bgm_spec(track_idx: int, fast: bool = false) -> Dictionary:
	# All 4 full-length multi-section BGM tracks stay dead-locked to A=440Hz Harmonic Minor!
	var e2 := 82.41; var g2 := 98.00; var gs2 := 103.83; var a2 := 110.00; var b2 := 123.47
	var c3 := 130.81; var d3 := 146.83; var e3 := 164.81; var f3 := 174.61; var a3 := 220.00
	var c4 := 261.63; var d4 := 293.66; var e4 := 329.63; var f4 := 349.23; var g4 := 392.00; var gs4 := 415.30
	var a4 := 440.00; var b4 := 493.88; var c5 := 523.25; var d5 := 587.33; var e5 := 659.25; var f5 := 698.46; var g5 := 783.99; var gs5 := 830.61; var a5 := 880.00; var b5 := 987.77; var c6 := 1046.50
	var T := -1.0
	# Matched 148 BPM normal / 186 BPM high-stack panic (pure tempo jump, ZERO detuning!)
	var bpm := 186.0 if fast else 148.0
	var eighth_sec := 60.0 / (bpm * 2.0)

	if track_idx == 0:
		# Track 1: "MOSCOW FOLK" — 192 steps (~26s) A - A' - B (C Major lift) - C (E7 climax) - D (Finale)
		var lead := [
			# Section A (32)
			a4, c5, e5, a5,  gs5, f5, e5, T,   d5, f5, e5, d5,  c5, b4, a4, T,
			d5, d5, f5, a5,  e5, c5, a4, T,    b4, d5, gs5, b5, a5, T, e5, T,
			# Section A' (32 — soaring variation)
			a4, e5, c5, a5,  gs5, e5, b4, T,   d5, a5, f5, d5,  e5, c5, a4, T,
			f5, e5, d5, c5,  b4, c5, d5, e5,   c5, a4, gs4, b4, a4, T, T, 0.0,
			# Section B (32 — bright C Major relative-major folk dance!)
			c5, e5, g5, c6,  b5, g5, d5, T,    e5, g5, c6, g5,  f5, d5, b4, T,
			c5, g5, e5, c5,  d5, f5, g5, b5,   c6, g5, e5, c5,  d5, T, b4, T,
			# Section C (32 — dramatic A Harmonic Minor bridge)
			e5, T, c5, T,    d5, T, b4, T,     c5, T, a4, T,    gs4, T, b4, 0.0,
			e5, T, c5, T,    d5, T, b4, T,     c5, e5, a5, T,   gs5, T, T, 0.0,
			# Section D (32 — driving Russian dance climax)
			a5, gs5, a5, e5, f5, e5, d5, c5,   b4, d5, f5, gs5, b5, gs5, e5, T,
			a5, e5, c5, a4,  d5, f5, a5, f5,   e5, c5, d5, b4,  a4, T, T, 0.0,
			# Section E (32 — upbeat balalaika turnaround)
			e5, c5, a4, c5,  e5, a5, gs5, e5,  f5, d5, a4, d5,  e5, c5, a4, T,
			b4, d5, gs5, e5, c5, e5, a5, e5,   d5, b4, gs4, b4, a4, T, T, 0.0,
		]
		var bass := [
			a2, e3, a2, e3,  e2, e3, e2, e3,   d3, a2, d3, a2,  a2, e3, a2, e3,
			d3, a2, d3, a2,  a2, e3, a2, e3,   e2, e3, e2, e3,  a2, e3, a2, 0.0,
			a2, e3, a2, e3,  e2, e3, e2, e3,   d3, a2, d3, a2,  a2, e3, a2, e3,
			d3, a2, d3, a2,  e2, e3, e2, e3,   a2, e3, e2, e3,  a2, e3, a2, 0.0,
			c3, g2, c3, g2,  g2, d3, g2, d3,   c3, g2, c3, g2,  g2, d3, g2, d3,
			c3, g2, c3, g2,  g2, d3, g2, d3,   c3, g2, c3, g2,  g2, d3, e2, e3,
			a2, e3, a2, e3,  e2, e3, e2, e3,   a2, e3, a2, e3,  e2, e3, e2, e3,
			a2, e3, a2, e3,  e2, e3, e2, e3,   a2, e3, a2, e3,  e2, e3, e2, 0.0,
			a2, e3, a2, e3,  d3, a2, d3, a2,   e2, e3, e2, e3,  e2, gs2, b2, e3,
			a2, e3, a2, e3,  d3, a2, d3, a2,   e2, e3, e2, e3,  a2, e3, a2, 0.0,
			a2, e3, a2, e3,  a2, e3, e2, e3,   d3, a2, d3, a2,  a2, e3, a2, e3,
			e2, e3, e2, e3,  a2, e3, a2, e3,   e2, e3, e2, e3,  a2, e3, a2, 0.0,
		]
		var harm := [
			e4, 0.0, c5, 0.0, b4, 0.0, gs4, T,  a4, 0.0, a4, 0.0, e4, 0.0, e4, T,
			f4, 0.0, a4, 0.0, c5, 0.0, e4, T,   gs4, 0.0, b4, 0.0, c5, T, c5, T,
			c5, 0.0, e4, 0.0, b4, 0.0, gs4, T,  a4, 0.0, d4, 0.0, c5, 0.0, e4, T,
			a4, 0.0, f4, 0.0, gs4, 0.0, b4, 0.0, e4, 0.0, e4, 0.0, c4, T, T, 0.0,
			g4, 0.0, e4, 0.0, g4, 0.0, b4, T,   c5, 0.0, g4, 0.0, b4, 0.0, g4, T,
			e4, 0.0, g4, 0.0, b4, 0.0, d5, 0.0, e5, 0.0, c5, 0.0, g4, T, gs4, T,
			c5, T, a4, T,     b4, T, gs4, T,    a4, T, e4, T,     e4, T, gs4, 0.0,
			c5, T, a4, T,     b4, T, gs4, T,    a4, c5, e5, T,    e5, T, T, 0.0,
			c5, 0.0, e5, 0.0, a4, 0.0, f4, 0.0, gs4, 0.0, b4, 0.0, e5, 0.0, b4, T,
			c5, 0.0, e4, 0.0, f4, 0.0, a4, 0.0, gs4, 0.0, gs4, 0.0, e4, T, T, 0.0,
			c5, 0.0, e4, 0.0, c5, 0.0, b4, 0.0, a4, 0.0, f4, 0.0, c5, 0.0, e4, T,
			gs4, 0.0, b4, 0.0, e4, 0.0, c5, 0.0, b4, 0.0, e4, 0.0, c4, T, T, 0.0,
		]
		return {"lead": lead, "bass": bass, "step": eighth_sec, "amp": 0.22, "harm": harm}

	elif track_idx == 1:
		# Track 2: J.S. Bach — French Suite No. 3 Menuet (BWV 814, 1722, public domain!)
		# Lively 3-voice chiptune arrangement in A Minor (articulated bass + sparkling Baroque harmony!)
		var c2 := 65.41; var g3 := 196.00; var fs4 := 369.99
		var a_lead := [
			a4, T, b4, c5, d5, e5,    c5, T, b4, T, a4, T,
			gs4, T, a4, b4, c5, d5,   b4, T, a4, gs4, fs4, e4,
			c5, T, d5, e5, f5, g5,    e5, T, d5, T, c5, T,
			d5, T, c5, b4, a4, g4,    c5, T, T, T, T, 0.0,
		]
		var a_bass := [
			a2, e3, g2, d3, f3, c3,   e2, b2, d3, c3, b2, a2,
			e2, b2, e3, b2, d3, b2,   c3, g2, b2, e2, a2, e3,
			a2, e3, c3, g2, e3, c3,   g2, d3, f3, e3, d3, c3,
			b2, g2, g2, d3, g3, d3,   c3, g2, g2, d3, c2, 0.0,
		]
		var a_harm := [
			c4, e4, d4, e4, f4, a4,   e4, a4, gs4, e4, c4, e4,
			b3_hz(), e4, c4, e4, e4, gs4, e4, gs4, c4, b3_hz(), a3, c4,
			e4, a4, g4, c5, a4, c5,   c5, g4, g4, f4, e4, g4,
			g4, b4, e4, d4, c4, b3_hz(), e4, g4, e4, g4, e4, 0.0,
		]
		var b_lead := [
			e5, T, f5, g5, a5, g5,    f5, T, e5, d5, c5, b4,
			e5, T, d5, c5, b4, a4,    gs4, T, fs4, e4, T, 0.0,
			a4, T, c5, b4, a4, gs4,   a4, b4, c5, d5, e5, f5,
			e5, d5, c5, b4, a4, gs4,  a4, T, T, T, T, 0.0,
		]
		var b_bass := [
			c3, g2, b2, g2, a2, e3,   d3, a2, c3, a2, b2, g2,
			c3, g2, b2, g2, a2, e3,   b2, e2, e2, b2, e3, 0.0,
			a2, e3, e3, c3, f3, c3,   d3, a2, c3, a2, b2, e2,
			c3, e3, d3, a2, e3, b2,   a2, e3, e2, b2, a2, 0.0,
		]
		var b_harm := [
			g4, c5, g4, b4, c5, e5,   a4, d5, g4, c5, g4, d4,
			g4, c5, g4, b4, e4, c5,   e4, b3_hz(), d4, b3_hz(), gs4, 0.0,
			c4, e4, a4, e4, c5, b4,   f4, a4, e4, a4, gs4, b4,
			a4, c5, f4, a4, gs4, e4,  c4, e4, c4, e4, c4, 0.0,
		]
		# Full Baroque A - A - B - B binary form (192 steps)
		var lead: Array = []
		var bass: Array = []
		var harm: Array = []
		lead.append_array(a_lead)
		lead.append_array(a_lead)
		lead.append_array(b_lead)
		lead.append_array(b_lead)
		bass.append_array(a_bass)
		bass.append_array(a_bass)
		bass.append_array(b_bass)
		bass.append_array(b_bass)
		harm.append_array(a_harm)
		harm.append_array(a_harm)
		harm.append_array(b_harm)
		harm.append_array(b_harm)
		return {"lead": lead, "bass": bass, "step": eighth_sec, "amp": 0.23, "harm": harm}

	elif track_idx == 2:
		# Track 3: "KALINKA SPRINT" — 128 steps (~16s) high-energy staccato Russian sprint!
		var lead := [
			e5, 0.0, e5, f5, e5, d5, c5, b4,   a4, 0.0, c5, e5, a5, T, e5, 0.0,
			f5, 0.0, f5, g5, f5, e5, d5, c5,   b4, 0.0, d5, f5, gs5, T, e5, 0.0,
			a5, 0.0, a5, gs5, a5, e5, c5, a4,  d5, 0.0, f5, a5, f5, d5, a4, 0.0,
			e5, c5, a4, c5,  b4, d5, gs5, b5,  a5, 0.0, e5, 0.0, a4, T, T, 0.0,
			c5, 0.0, e5, 0.0, g5, e5, c5, 0.0, d5, 0.0, f5, 0.0, b5, g5, d5, 0.0,
			e5, 0.0, g5, 0.0, c6, g5, e5, 0.0, gs5, e5, b4, e5, gs5, b5, e5, 0.0,
			a5, e5, c5, e5,  a5, e5, c5, a4,   f5, d5, a4, d5,  f5, d5, b4, gs4,
			a4, c5, e5, a5,  gs5, b5, e5, gs5, a5, 0.0, a5, 0.0, a4, T, T, 0.0,
		]
		var bass := [
			a2, e3, a2, e3,  a2, e3, e2, e3,   a2, e3, a2, e3,  a2, e3, a2, 0.0,
			d3, a2, d3, a2,  d3, a2, d3, a2,   e2, e3, e2, e3,  e2, e3, e2, 0.0,
			a2, e3, a2, e3,  a2, e3, a2, e3,   d3, a2, d3, a2,  d3, a2, d3, 0.0,
			a2, e3, a2, e3,  e2, e3, e2, e3,   a2, 0.0, e3, 0.0, a2, e3, a2, 0.0,
			c3, g2, c3, g2,  c3, g2, c3, 0.0,  g2, d3, g2, d3,  g2, d3, g2, 0.0,
			c3, g2, c3, g2,  c3, g2, c3, 0.0,  e2, e3, e2, e3,  e2, e3, e2, 0.0,
			a2, e3, a2, e3,  a2, e3, a2, e3,   d3, a2, d3, a2,  e2, e3, e2, e3,
			a2, e3, a2, e3,  e2, e3, e2, e3,   a2, 0.0, a2, 0.0, a2, e3, a2, 0.0,
		]
		var harm := [
			c5, 0.0, c5, d5, c5, b4, a4, gs4,  e4, 0.0, a4, c5, e5, T, c5, 0.0,
			d5, 0.0, d5, e5, d5, c5, a4, a4,   gs4, 0.0, b4, d5, e5, T, b4, 0.0,
			e5, 0.0, e5, e5, e5, c5, a4, e4,   a4, 0.0, d5, f5, d5, a4, f4, 0.0,
			c5, a4, e4, a4,  gs4, b4, e5, gs5, e5, 0.0, c5, 0.0, e4, T, T, 0.0,
			g4, 0.0, c5, 0.0, e5, c5, g4, 0.0, b4, 0.0, d5, 0.0, g5, d5, b4, 0.0,
			c5, 0.0, e5, 0.0, g5, e5, c5, 0.0, e5, b4, gs4, b4, e5, gs5, b4, 0.0,
			c5, a4, e4, a4,  c5, a4, e4, c4,   a4, f4, d4, f4,  a4, f4, gs4, e4,
			e4, a4, c5, e5,  e5, gs5, b4, e5,  c5, 0.0, c5, 0.0, e4, T, T, 0.0,
		]
		return {"lead": lead, "bass": bass, "step": eighth_sec, "amp": 0.22, "harm": harm}

	else:
		# Track 4: "SUGAR PLUM" — Game Boy Tetris C-Type style Tchaikovsky arrangement
		# 128 steps (16 bars of 2/4 at 16th-note resolution) in A Harmonic Minor.
		var gs3 := 207.65
		var b3 := 246.94
		var ds5 := 622.25
		var c_bpm := 136.0 if fast else 108.0
		var sixteenth_sec := 60.0 / (c_bpm * 4.0)
		var lead := [
			# Bars 1-2: Iconic staccato pizzicato intro
			0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0,
			0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0,
			# Bars 3-4: Theme A Phrase 1
			0.0, 0.0, e5, c5,   e5, 0.0, ds5, 0.0,
			b4, 0.0, 0.0, 0.0,  d5, 0.0, c5, 0.0,
			# Bars 5-6: Theme A Phrase 2 + celesta pickup
			c5, 0.0, b4, 0.0,   c5, e5, a4, gs4,
			a4, 0.0, 0.0, 0.0,  e4, gs4, b4, d5,
			# Bars 7-8: Theme A' High Answer
			0.0, 0.0, e5, c5,   e5, 0.0, ds5, 0.0,
			b4, 0.0, 0.0, 0.0,  a5, 0.0, gs5, 0.0,
			# Bars 9-10: Theme A' Resolution
			e5, 0.0, d5, c5,    b4, 0.0, a4, gs4,
			a4, 0.0, 0.0, 0.0,  0.0, 0.0, 0.0, 0.0,
			# Bars 11-14: Section B Cascade (C Major -> E7 -> A Minor)
			c5, 0.0, g5, 0.0,   e5, 0.0, c5, 0.0,
			d5, e5, f5, g5,     e5, 0.0, c5, 0.0,
			b4, 0.0, e5, 0.0,   gs5, 0.0, b5, 0.0,
			a5, gs5, f5, e5,    d5, c5, b4, gs4,
			# Bars 15-16: Final Reprise & Turnaround
			0.0, 0.0, e5, c5,   e5, 0.0, ds5, 0.0,
			b4, 0.0, gs4, 0.0,  a4, T, 0.0, 0.0,
		]
		var bass := [
			a2, 0.0, e3, 0.0,   a2, 0.0, e3, 0.0,
			a2, 0.0, e3, 0.0,   a2, 0.0, e3, 0.0,
			a2, 0.0, e3, 0.0,   a2, 0.0, e3, 0.0,
			e2, 0.0, b2, 0.0,   a2, 0.0, e3, 0.0,
			d3, 0.0, a2, 0.0,   e2, 0.0, b2, 0.0,
			a2, 0.0, e3, 0.0,   e2, 0.0, e3, 0.0,
			a2, 0.0, e3, 0.0,   a2, 0.0, e3, 0.0,
			e2, 0.0, b2, 0.0,   e2, 0.0, e3, 0.0,
			d3, 0.0, a2, 0.0,   e2, 0.0, e3, 0.0,
			a2, 0.0, e3, 0.0,   a2, 0.0, 0.0, 0.0,
			c3, 0.0, g2, 0.0,   c3, 0.0, g2, 0.0,
			g2, 0.0, d3, 0.0,   c3, 0.0, g2, 0.0,
			e2, 0.0, b2, 0.0,   e3, 0.0, b2, 0.0,
			a2, 0.0, d3, 0.0,   e2, 0.0, e3, 0.0,
			a2, 0.0, e3, 0.0,   a2, 0.0, e3, 0.0,
			e2, 0.0, e3, 0.0,   a2, 0.0, 0.0, 0.0,
		]
		var harm := [
			c4, 0.0, a3, 0.0,   c4, 0.0, a3, 0.0,
			c4, 0.0, a3, 0.0,   c4, 0.0, a3, 0.0,
			c4, 0.0, a3, 0.0,   c4, 0.0, b3, 0.0,
			gs3, 0.0, e3, 0.0,  a3, 0.0, c4, 0.0,
			f4, 0.0, d4, 0.0,   e4, 0.0, b3, 0.0,
			c4, 0.0, a3, 0.0,   b3, 0.0, gs3, 0.0,
			c4, 0.0, a3, 0.0,   c4, 0.0, b3, 0.0,
			gs3, 0.0, b3, 0.0,  c5, 0.0, b4, 0.0,
			a4, 0.0, f4, 0.0,   e4, 0.0, b3, 0.0,
			c4, 0.0, a3, 0.0,   c4, 0.0, 0.0, 0.0,
			e4, 0.0, c5, 0.0,   g4, 0.0, e4, 0.0,
			f4, 0.0, b4, 0.0,   g4, 0.0, e4, 0.0,
			gs4, 0.0, b4, 0.0,  e5, 0.0, gs4, 0.0,
			c5, 0.0, a4, 0.0,   gs4, 0.0, e4, 0.0,
			c4, 0.0, a3, 0.0,   c4, 0.0, b3, 0.0,
			gs3, 0.0, e3, 0.0,  c4, T, 0.0, 0.0,
		]
		return {"lead": lead, "bass": bass, "step": sixteenth_sec, "amp": 0.21, "harm": harm}


func _init_board() -> void:
	_board.clear()
	for _r in ROWS:
		var row: Array[String] = []
		row.resize(COLS)
		for c in COLS:
			row[c] = ""
		_board.append(row)


func _pop_bag() -> String:
	if _bag.is_empty():
		var fresh: Array[String] = []
		for k in PIECE_KEYS:
			fresh.append(k)
		fresh.shuffle()
		_bag = fresh
	return _bag.pop_back()


func _spawn_piece() -> void:
	_cur_kind = _next_kind
	_next_kind = _pop_bag()
	_cur_cells.clear()
	for v in SHAPES[_cur_kind]:
		_cur_cells.append(v)
	_cur_pos = Vector2i(3, 0)
	_fall_accum = 0.0
	_lock_timer = 0.0
	_grounded = false

	# If spawn collides, top-out -> Game Over!
	if not _fits(_cur_cells, _cur_pos):
		if _bgm_player != null:
			_bgm_player.stop()
		if sfx:
			sfx.play("tt_die", 0.0, -3.0)
		rumble(0.55, 0.80, 0.32)
		trigger_game_over(GAME_ID)


func d4_hz() -> float:
	return 293.66


func b3_hz() -> float:
	return 246.94


func _fits(cells: Array[Vector2i], pos: Vector2i) -> bool:
	for c in cells:
		var gx := pos.x + c.x
		var gy := pos.y + c.y
		if gx < 0 or gx >= COLS or gy >= ROWS:
			return false
		if gy >= 0 and str(_board[gy][gx]) != "":
			return false
	return true


func _try_move(delta_p: Vector2i) -> bool:
	var np := _cur_pos + delta_p
	if _fits(_cur_cells, np):
		_cur_pos = np
		if delta_p.x != 0 and _grounded:
			_lock_timer = minf(_lock_timer, 0.15)
		return true
	return false


func _try_rotate(cw: bool) -> void:
	if _cur_kind == "O":
		return
	var dim := 4 if _cur_kind == "I" else 3
	var rotated: Array[Vector2i] = []
	for c in _cur_cells:
		if cw:
			rotated.append(Vector2i(dim - 1 - c.y, c.x))
		else:
			rotated.append(Vector2i(c.y, dim - 1 - c.x))

	var kicks := [
		Vector2i(0, 0),
		Vector2i(-1, 0),
		Vector2i(1, 0),
		Vector2i(0, -1),
		Vector2i(-2, 0),
		Vector2i(2, 0),
	]
	for k in kicks:
		if _fits(rotated, _cur_pos + k):
			_cur_cells = rotated
			_cur_pos += k
			if _grounded:
				_lock_timer = minf(_lock_timer, 0.15)
			if sfx:
				sfx.play("tt_rotate", 0.0, -8.0)
			return


func _ghost_y() -> int:
	var gy := _cur_pos.y
	while _fits(_cur_cells, Vector2i(_cur_pos.x, gy + 1)):
		gy += 1
	return gy


func _hard_drop() -> void:
	var target_y := _ghost_y()
	var drop_rows := target_y - _cur_pos.y
	if drop_rows > 0:
		add_score(drop_rows * 2)
		# Crisp vertical drop streaks
		var col: Color = PIECE_COLORS[_cur_kind]
		for c in _cur_cells:
			var sx := WELL_X + float(_cur_pos.x + c.x) * CELL + CELL * 0.5
			var sy := WELL_Y + float(target_y + c.y) * CELL
			_sparks.append({
				"pos": Vector2(sx, sy),
				"vel": Vector2(randf_range(-18.0, 18.0), randf_range(-42.0, -14.0)),
				"col": P8.WHITE if randf() < 0.5 else col,
				"age": 0.0,
				"life": 0.22,
			})
	_cur_pos.y = target_y
	_shake = 0.28
	if sfx:
		sfx.play("tt_harddrop", 0.0, -5.0)
	rumble(0.22, 0.30, 0.07)
	_lock_piece(false)


func _lock_piece(play_lock_sfx: bool = true) -> void:
	for c in _cur_cells:
		var gx := _cur_pos.x + c.x
		var gy := _cur_pos.y + c.y
		if gy >= 0 and gy < ROWS and gx >= 0 and gx < COLS:
			_board[gy][gx] = _cur_kind
	if play_lock_sfx and sfx:
		sfx.play("tt_lock", 0.0, -7.0)

	# Check for completed rows
	_clearing_rows.clear()
	for r in ROWS:
		var full := true
		for c in COLS:
			if str(_board[r][c]) == "":
				full = false
				break
		if full:
			_clearing_rows.append(r)

	if not _clearing_rows.is_empty():
		_clear_timer = 0.32
		var n := _clearing_rows.size()
		var base_pts: int = int([0, 100, 300, 500, 800][mini(n, 4)])
		var pts := base_pts * _stage
		add_score(pts)
		var mid_y := WELL_Y + float(_clearing_rows[0]) * CELL
		if n >= 4:
			_shake = 0.80
			_spawn_popup(Vector2(160.0, mid_y), "QUAD! +%d" % pts, P8.YELLOW)
			if sfx:
				sfx.play("tt_quad", 0.0, -2.5)
			rumble(0.45, 0.70, 0.22)
		else:
			var lbl := "TRIPLE!" if n == 3 else ("DOUBLE!" if n == 2 else "+%d" % pts)
			_spawn_popup(Vector2(160.0, mid_y), lbl, P8.WHITE if n == 1 else P8.BLUE)
			if sfx:
				sfx.play("tt_clear", 0.0, -3.5)
			rumble(0.20, 0.25, 0.10)
		for r in _clearing_rows:
			for c in COLS:
				var sx := WELL_X + float(c) * CELL + CELL * 0.5
				var sy := WELL_Y + float(r) * CELL + CELL * 0.5
				_sparks.append({
					"pos": Vector2(sx, sy),
					"vel": Vector2(randf_range(-55.0, 55.0), randf_range(-55.0, 20.0)),
					"col": P8.YELLOW if n >= 4 else P8.WHITE,
					"age": 0.0,
					"life": 0.36,
				})
	else:
		_spawn_piece()


func _finish_clear_rows() -> void:
	var cleared := _clearing_rows.size()
	for r in _clearing_rows:
		_board.remove_at(r)
		var empty_row: Array[String] = []
		empty_row.resize(COLS)
		for c in COLS:
			empty_row[c] = ""
		_board.insert(0, empty_row)
	_clearing_rows.clear()

	_lines += cleared
	var new_level := 1 + int(floorf(float(_lines) / 10.0))
	if new_level > _stage:
		_stage = new_level
		show_banner("LEVEL %d" % _stage, 1.3)
		_play_level_bgm(_stage)
		if sfx:
			sfx.play("tt_levelup", 0.0, -3.5)

	_spawn_piece()


func _gravity_interval() -> float:
	# Classic escalating Tetris gravity curve (Level 1 = 0.78s/row -> Level 15+ = 0.06s/row)
	return maxf(0.055, 0.78 * pow(0.84, float(_stage - 1)))


func _process(delta: float) -> void:
	step_common_timers(delta)
	_step_particles(delta)

	if _game_over:
		queue_redraw()
		return

	if not _clearing_rows.is_empty():
		_clear_timer -= delta
		if _clear_timer <= 0.0:
			_finish_clear_rows()
		queue_redraw()
		return

	_step_input(delta)
	_step_gravity(delta)
	_check_panic_bgm()
	queue_redraw()


func _check_panic_bgm() -> void:
	if _bgm_player == null or not _bgm_player.playing:
		return
	var highest_row := ROWS
	for r in ROWS:
		for c in COLS:
			if str(_board[r][c]) != "":
				highest_row = r
				break
		if highest_row < ROWS:
			break
	# Hysteresis: enter frantic 186 BPM at row <= 5, relax back to 148 BPM once cleared below row 8
	var want_panic := true if highest_row <= 5 else (false if highest_row >= 8 else _panic_bgm)
	if want_panic != _panic_bgm:
		var track_idx := (_stage - 1) % 3
		var target_key := track_idx + (10 if want_panic else 0)
		if _static_bgm_tracks.has(target_key):
			_panic_bgm = want_panic
			_play_level_bgm(_stage)


func _step_input(delta: float) -> void:
	# Horizontal DAS / ARR (Keyboard, D-Pad, Left Stick)
	var st := ArcadeManager.get_left_stick()
	var dir := 0
	if Input.is_action_pressed("arcade_left") or st.x < -0.45:
		dir = -1
	elif Input.is_action_pressed("arcade_right") or st.x > 0.45:
		dir = 1

	if dir != 0:
		mark_acted()
		if dir != _das_dir:
			_das_dir = dir
			_das_timer = 0.0
			_arr_timer = 0.0
			if _try_move(Vector2i(dir, 0)) and sfx:
				sfx.play("tt_move", 0.0, -12.0)
		else:
			_das_timer += delta
			if _das_timer >= 0.15:
				_arr_timer += delta
				if _arr_timer >= 0.045:
					_arr_timer -= 0.045
					if _try_move(Vector2i(dir, 0)) and sfx:
						sfx.play("tt_move", 0.0, -14.0)
	else:
		_das_dir = 0
		_das_timer = 0.0
		_arr_timer = 0.0

	# Rotation: Z / A = CW, X / B = CCW
	if Input.is_action_just_pressed("arcade_a"):
		mark_acted()
		_try_rotate(true)
	elif Input.is_action_just_pressed("arcade_b"):
		mark_acted()
		_try_rotate(false)

	# Hard Drop: UP (keyboard/D-pad or flick Left Stick up)
	var stick_up := st.y < -0.72
	var hard_drop_pressed := Input.is_action_just_pressed("arcade_up") or (stick_up and not _stick_up_latched)
	_stick_up_latched = stick_up
	if hard_drop_pressed:
		mark_acted()
		_hard_drop()
		return

	# Soft Drop: DOWN
	if _soft_cd > 0.0:
		_soft_cd -= delta
	if (Input.is_action_pressed("arcade_down") or st.y > 0.45) and _soft_cd <= 0.0:
		mark_acted()
		if _try_move(Vector2i(0, 1)):
			add_score(1)
			_fall_accum = 0.0
		_soft_cd = 0.042


func _step_gravity(delta: float) -> void:
	_fall_accum += delta
	var interval := _gravity_interval()
	if _fall_accum >= interval:
		_fall_accum -= interval
		if _try_move(Vector2i(0, 1)):
			_lock_timer = 0.0

	# Check grounded state for forgiving lock delay
	_grounded = not _fits(_cur_cells, _cur_pos + Vector2i(0, 1))
	if _grounded:
		_lock_timer += delta
		if _lock_timer >= 0.45:
			_lock_piece(true)
	else:
		_lock_timer = 0.0


func _spawn_popup(pos: Vector2, text: String, col: Color) -> void:
	_popups.append({"pos": pos, "text": text, "col": col, "age": 0.0, "life": 0.85})


func _step_particles(delta: float) -> void:
	for i in range(_sparks.size() - 1, -1, -1):
		var s: Dictionary = _sparks[i]
		s["age"] = float(s["age"]) + delta
		if float(s["age"]) >= float(s["life"]):
			_sparks.remove_at(i)
		else:
			s["pos"] = Vector2(s["pos"]) + Vector2(s["vel"]) * delta
	for i in range(_popups.size() - 1, -1, -1):
		var p: Dictionary = _popups[i]
		p["age"] = float(p["age"]) + delta
		p["pos"] = Vector2(p["pos"]) + Vector2(0.0, -18.0 * delta)
		if float(p["age"]) >= float(p["life"]):
			_popups.remove_at(i)


# --- Rendering (Strict 320x240 PICO-8, Centered 10x20 Well + Side HUD) ---

func _draw() -> void:
	draw_rect(Rect2(0, 0, 320, 240), P8.BLACK, true)
	apply_shake_transform(3.0)

	# Outer indigo/blue arcade cabinet trim
	draw_rect(Rect2(0, 0, 2, 240), P8.INDIGO, true)
	draw_rect(Rect2(2, 0, 1, 240), P8.BLUE, true)
	draw_rect(Rect2(318, 0, 2, 240), P8.INDIGO, true)
	draw_rect(Rect2(317, 0, 1, 240), P8.BLUE, true)

	# Crisp 2px metallic well frame
	var well_w := float(COLS) * CELL
	var well_h := float(ROWS) * CELL
	draw_rect(Rect2(WELL_X - 2, WELL_Y - 2, well_w + 4, well_h + 4), P8.DARK_GRAY, true)
	draw_rect(Rect2(WELL_X - 1, WELL_Y - 1, well_w + 2, well_h + 2), P8.LIGHT_GRAY, true)
	draw_rect(Rect2(WELL_X, WELL_Y, well_w, well_h), P8.BLACK, true)

	# Subtle 1px dark-blue alignment dots inside well
	for r in range(1, ROWS):
		for c in range(1, COLS):
			draw_rect(Rect2(WELL_X + float(c) * CELL, WELL_Y + float(r) * CELL, 1, 1), P8.DARK_BLUE, true)

	# Locked blocks
	var flash_col: Color = P8.WHITE if int(_clear_timer * 24.0) % 2 == 0 else P8.YELLOW
	for r in ROWS:
		var is_clearing := _clearing_rows.has(r)
		for c in COLS:
			var k: String = str(_board[r][c])
			if k != "":
				var col: Color = flash_col if is_clearing else PIECE_COLORS[k]
				_draw_block(WELL_X + float(c) * CELL, WELL_Y + float(r) * CELL, CELL, col, "" if is_clearing else k)

	# Ghost piece + Active falling piece
	if not _game_over and _clearing_rows.is_empty():
		var gy := _ghost_y()
		var pcol: Color = PIECE_COLORS[_cur_kind]
		if gy != _cur_pos.y:
			for c in _cur_cells:
				var bx := WELL_X + float(_cur_pos.x + c.x) * CELL
				var by := WELL_Y + float(gy + c.y) * CELL
				draw_rect(Rect2(bx + 1, by + 1, CELL - 2, CELL - 2), P8.DARK_GRAY, false, 1.0)
				draw_rect(Rect2(bx + 1, by + 1, 2, 2), pcol, true)
		for c in _cur_cells:
			var bx := WELL_X + float(_cur_pos.x + c.x) * CELL
			var by := WELL_Y + float(_cur_pos.y + c.y) * CELL
			if _cur_pos.y + c.y >= 0:
				_draw_block(bx, by, CELL, pcol, _cur_kind)

	# Sparks & Popups
	for s in _sparks:
		var sp: Vector2 = s["pos"]
		var sz := 2.0 if float(s["age"]) < float(s["life"]) * 0.5 else 1.0
		draw_rect(Rect2(floorf(sp.x), floorf(sp.y), sz, sz), s["col"], true)
	for pop in _popups:
		var pp: Vector2 = pop["pos"]
		draw_string(SILKSCREEN, Vector2(floorf(pp.x - 42.0), floorf(pp.y)), str(pop["text"]), HORIZONTAL_ALIGNMENT_CENTER, 84.0, 8, pop["col"])

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_draw_side_panels()
	draw_boxed_banner(106.0, P8.BLUE, P8.WHITE)


func _draw_block(x: float, y: float, sz: float, col: Color, _kind: String = "") -> void:
	var w := sz - 1.0
	draw_rect(Rect2(x, y, w, w), col, true)
	# Crisp 1px top/left highlight & bottom/right shadow for chunky 8-bit bevel
	draw_rect(Rect2(x, y, w, 1.0), P8.WHITE, true)
	draw_rect(Rect2(x, y, 1.0, w), P8.WHITE, true)
	draw_rect(Rect2(x, y + w - 1.0, w, 1.0), P8.DARK_BLUE, true)
	draw_rect(Rect2(x + w - 1.0, y, 1.0, w), P8.DARK_BLUE, true)


func _draw_side_panels() -> void:
	# --- Left Panel: SCORE / HI / LEVEL / LINES ---
	draw_string(SILKSCREEN, Vector2(10, 22), "SCORE", HORIZONTAL_ALIGNMENT_LEFT, 86.0, 8, P8.BLUE)
	draw_string(SILKSCREEN, Vector2(10, 34), "%06d" % _score, HORIZONTAL_ALIGNMENT_LEFT, 86.0, 8, P8.WHITE)

	draw_string(SILKSCREEN, Vector2(10, 56), "HI", HORIZONTAL_ALIGNMENT_LEFT, 86.0, 8, P8.INDIGO)
	draw_string(SILKSCREEN, Vector2(10, 68), "%06d" % _best, HORIZONTAL_ALIGNMENT_LEFT, 86.0, 8, P8.LIGHT_GRAY)

	draw_string(SILKSCREEN, Vector2(10, 102), "LEVEL", HORIZONTAL_ALIGNMENT_LEFT, 86.0, 8, P8.YELLOW)
	draw_string(SILKSCREEN, Vector2(10, 114), "%02d" % _stage, HORIZONTAL_ALIGNMENT_LEFT, 86.0, 8, P8.WHITE)

	draw_string(SILKSCREEN, Vector2(10, 136), "LINES", HORIZONTAL_ALIGNMENT_LEFT, 86.0, 8, P8.GREEN)
	draw_string(SILKSCREEN, Vector2(10, 148), "%03d" % _lines, HORIZONTAL_ALIGNMENT_LEFT, 86.0, 8, P8.WHITE)

	# --- Right Panel: TETROMINO / NEXT PREVIEW / LINE BONUS ---
	draw_string(SILKSCREEN, Vector2(226, 22), "TETROMINO", HORIZONTAL_ALIGNMENT_LEFT, 86.0, 8, P8.INDIGO)

	draw_string(SILKSCREEN, Vector2(226, 46), "NEXT", HORIZONTAL_ALIGNMENT_LEFT, 86.0, 8, P8.LIGHT_GRAY)
	var nbox := Rect2(226, 52, 68, 46)
	draw_rect(nbox, P8.DARK_BLUE, true)
	draw_rect(nbox, P8.INDIGO, false, 1.0)

	# Center next tetromino cleanly inside the preview box
	var ncells: Array = SHAPES[_next_kind]
	var min_x := 99
	var max_x := -99
	var min_y := 99
	var max_y := -99
	for c in ncells:
		min_x = mini(min_x, c.x)
		max_x = maxi(max_x, c.x)
		min_y = mini(min_y, c.y)
		max_y = maxi(max_y, c.y)
	var nsz := 10.0
	var pw := float(max_x - min_x + 1) * nsz
	var ph := float(max_y - min_y + 1) * nsz
	var ox := floorf(nbox.position.x + (nbox.size.x - pw) * 0.5)
	var oy := floorf(nbox.position.y + (nbox.size.y - ph) * 0.5)
	var ncol: Color = PIECE_COLORS[_next_kind]
	for c in ncells:
		_draw_block(ox + float(c.x - min_x) * nsz, oy + float(c.y - min_y) * nsz, nsz, ncol, _next_kind)

	# Line-clear score legend
	draw_string(SILKSCREEN, Vector2(226, 152), "1L   100", HORIZONTAL_ALIGNMENT_LEFT, 86.0, 8, P8.LIGHT_GRAY)
	draw_string(SILKSCREEN, Vector2(226, 168), "2L   300", HORIZONTAL_ALIGNMENT_LEFT, 86.0, 8, P8.BLUE)
	draw_string(SILKSCREEN, Vector2(226, 184), "3L   500", HORIZONTAL_ALIGNMENT_LEFT, 86.0, 8, P8.GREEN)
	draw_string(SILKSCREEN, Vector2(226, 200), "4L   800", HORIZONTAL_ALIGNMENT_LEFT, 86.0, 8, P8.YELLOW)
