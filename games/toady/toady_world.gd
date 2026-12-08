extends Node2D
## True 320x240 (4:3) PICO-8 Toady — 5-lane highway, 5-lane river with logs & diving turtles,
## 5 home bays, bonus fireflies, Stage 2+ median patrol beetle, and D Major Pentatonic Pico-POKEY audio.

signal game_over_triggered(score: int, best: int, rank: int)
signal player_acted

const P8 := preload("res://shared/pico8.gd")
const SILKSCREEN := preload("res://shared/fonts/Silkscreen-Regular.ttf")
const GAME_ID := "toady"

const PLAY_LEFT := 64.0
const PLAY_RIGHT := 256.0
const ROW_H := 18.0
const TOP_Y := 3.0            # Flush top-to-bottom: 13 rows x 18px = 234px (y = 3..237)
const HOME_XS := [82.0, 121.0, 160.0, 199.0, 238.0]
const MAX_TIME := 35.0
const EXTRA_LIFE_SCORE := 10000

# D Major Pentatonic intervals: D, E, F#, A, B, D
const SCALE_D_PENT: Array[int] = [0, 2, 4, 7, 9, 12]

var sfx: Node

var _score := 0
var _best := 0
var _lives := 3
var _stage := 1
var _extra_life_awarded := false
var _game_over := false
var _acted := false
var _audio_ready := false

# Player state
var _toad_pos := Vector2.ZERO
var _toad_row := 12
var _furthest_row := 12
var _toad_dir := Vector2i.UP
var _hop_timer := 0.0
var _hop_from := Vector2.ZERO
var _hop_to := Vector2.ZERO
var _queued_dir := Vector2i.ZERO
var _stick_dir := Vector2i.ZERO

var _alive := true
var _death_timer := 0.0
var _death_kind := "splat"
var _clear_timer := 0.0
var _round_time := MAX_TIME
var _warn_timer := 0.0
var _anim_time := 0.0
var _shake := 0.0
var _banner_text := ""
var _banner_timer := 0.0

# Stage entities
var _homes_filled: Array[bool] = [false, false, false, false, false]
var _firefly_bay := -1
var _gator_bay := -1
var _firefly_timer := 4.0
var _vehicles: Array[Dictionary] = []
var _platforms: Array[Dictionary] = []
var _median_bug: Dictionary = {}   # Stage 2+ Pico Evolution: patrolling median beetle!
var _sparks: Array[Dictionary] = []
var _popups: Array[Dictionary] = []
var _bgm_player: AudioStreamPlayer = null


func _init_audio() -> void:
	if _audio_ready or sfx == null:
		return
	_audio_ready = true
	# Self-contained D Major Pentatonic (D, E, F#, A, B, D) Pico-POKEY bank
	var s4 := RetroSFX.build_scale(293.66, SCALE_D_PENT)
	var s5 := RetroSFX.build_scale(587.33, SCALE_D_PENT)
	# Directional hop micro-arpeggios
	sfx.add_arpeggio("td_hop_up", [s4[0], s4[2]], 0.028, 0.24, "pulse25")
	sfx.add_arpeggio("td_hop_down", [s4[3], s4[2]], 0.028, 0.22, "pulse25")
	sfx.add_arpeggio("td_hop_left", [s4[1], s4[0]], 0.028, 0.22, "pulse25")
	sfx.add_arpeggio("td_hop_right", [s4[2], s4[3]], 0.028, 0.22, "pulse25")
	# Home bay, firefly bonus, stage clear, extra life
	sfx.add_arpeggio("td_home", [s5[0], s5[2], s5[3], s5[5]], 0.055, 0.30, "pulse25")
	sfx.add_arpeggio("td_fly", [s5[3], s5[4], s5[5], s5[2] * 2.0], 0.05, 0.30, "pulse25")
	sfx.add_arpeggio("td_clear", [s5[0], s5[1], s5[2], s5[3], s5[4], s5[5]], 0.075, 0.32, "pulse25")
	sfx.add_arpeggio("td_1up", [s5[0], s5[2], s5[3], s5[4], s5[5]], 0.08, 0.32, "pulse25")
	# Water splash, road splat, low-time warning
	sfx.add_noise("td_splash", 0.32, 2400.0, 260.0, 146.83, 0.44)
	sfx.add_arpeggio("td_splat", [s4[3], s4[2], s4[1], s4[0], 146.83], 0.065, 0.32, "square")
	sfx.add_arpeggio("td_warn", [s5[3]], 0.04, 0.22, "square")

	# Cheerful 32-bar (128-step) D Major Pentatonic arcade hop-along BGM (pulse25 + triangle + square!)
	if _bgm_player == null:
		_bgm_player = AudioStreamPlayer.new()
		_bgm_player.volume_db = -13.0
		add_child(_bgm_player)
		var d2 := 73.42; var g2 := 98.00; var a2 := 110.00; var b2 := 123.47
		var d3 := 146.83; var e3 := 164.81; var fs3 := 185.00
		var e4 := 329.63; var fs4 := 369.99; var g4 := 392.00; var a4 := 440.00; var b4 := 493.88
		var d5 := 587.33; var e5 := 659.25; var fs5 := 739.99; var a5 := 880.00; var b5 := 987.77; var d6 := 1174.66
		var T := -1.0
		var eighth := 60.0 / (154.0 * 2.0)
		var lead := [
			# Section A (32 — bouncy sunny road-hop melody)
			d5, fs5, a5, b5,  a5, fs5, e5, d5,   e5, fs5, a5, fs5,  e5, T, a4, 0.0,
			d5, fs5, a5, d6,  b5, a5, fs5, d5,   e5, fs5, e5, b4,   d5, T, T, 0.0,
			# Section A' (32 — playful variation)
			a5, fs5, d5, fs5, a5, b5, a5, fs5,   e5, d5, e5, fs5,   a5, T, e5, 0.0,
			fs5, a5, b5, d6,  b5, a5, fs5, e5,   d5, e5, fs5, a5,   d5, T, T, 0.0,
			# Section B (32 — cheerful G/Bm river-log bounce!)
			b5, T, a5, fs5,   b5, a5, fs5, d5,   e5, fs5, a5, b5,   a5, T, fs5, 0.0,
			b5, d6, b5, a5,   fs5, a5, fs5, e5,  d5, b4, d5, e5,    fs5, T, a5, 0.0,
			# Section C (32 — jubilant Frogger home-stretch!)
			d6, b5, a5, fs5,  a5, fs5, e5, d5,   e5, a5, fs5, a5,   b5, T, a5, 0.0,
			fs5, e5, d5, fs5, a5, b5, a5, fs5,   e5, fs5, a5, e5,   d5, T, T, 0.0,
		]
		var bass := [
			d3, a2, d3, a2,   d3, a2, d3, a2,    a2, e3, a2, e3,    a2, e3, a2, 0.0,
			d3, a2, d3, a2,   g2, d3, d3, a2,    a2, e3, a2, e3,    d3, a2, d3, 0.0,
			d3, a2, d3, a2,   d3, a2, d3, a2,    a2, e3, a2, e3,    a2, e3, a2, 0.0,
			g2, d3, g2, d3,   d3, a2, d3, a2,    a2, e3, a2, e3,    d3, a2, d3, 0.0,
			g2, d3, g2, d3,   b2, fs3, b2, fs3,  e3, b2, a2, e3,    d3, a2, d3, 0.0,
			g2, d3, g2, d3,   d3, a2, d3, a2,    b2, fs3, e3, b2,   a2, e3, a2, 0.0,
			d3, a2, d3, a2,   d3, a2, d3, a2,    a2, e3, d3, a2,    g2, d3, a2, 0.0,
			d3, a2, d3, a2,   g2, d3, d3, a2,    a2, e3, a2, e3,    d3, a2, d2, 0.0,
		]
		var harm := [
			fs4, 0.0, a4, 0.0, fs4, 0.0, a4, 0.0, a4, 0.0, e4, 0.0, a4, T, e4, 0.0,
			fs4, 0.0, a4, 0.0, g4, 0.0, fs4, 0.0, a4, 0.0, a4, 0.0, fs4, T, T, 0.0,
			fs4, 0.0, a4, 0.0, fs4, 0.0, d5, 0.0, a4, 0.0, a4, 0.0, e4, T, a4, 0.0,
			g4, 0.0, b4, 0.0,  fs4, 0.0, a4, 0.0, a4, 0.0, e4, 0.0, fs4, T, T, 0.0,
			g4, T, b4, 0.0,    fs4, 0.0, b4, 0.0, g4, 0.0, e4, 0.0, fs4, T, a4, 0.0,
			g4, 0.0, b4, 0.0,  a4, 0.0, fs4, 0.0, fs4, 0.0, g4, 0.0, a4, T, e4, 0.0,
			fs4, 0.0, a4, 0.0, fs4, 0.0, a4, 0.0, e4, 0.0, fs4, 0.0, g4, T, e4, 0.0,
			a4, 0.0, fs4, 0.0, g4, 0.0, fs4, 0.0, a4, 0.0, e4, 0.0, fs4, T, T, 0.0,
		]
		_bgm_player.stream = sfx.make_music_loop(lead, bass, eighth, 0.22, harm)


func start_new_game() -> void:
	_init_audio()
	_score = 0
	_best = ArcadeManager.get_best_score(GAME_ID)
	_lives = 3
	_stage = 1
	_extra_life_awarded = false
	_game_over = false
	_acted = false
	_sparks.clear()
	_popups.clear()
	_load_stage()
	queue_redraw()


func debug_jump_stage(delta: int) -> void:
	_stage = maxi(1, _stage + delta)
	_load_stage()
	queue_redraw()


func _load_stage() -> void:
	_homes_filled = [false, false, false, false, false]
	_firefly_bay = -1
	_gator_bay = -1
	_firefly_timer = randf_range(3.5, 6.5)
	_clear_timer = 0.0
	_build_lanes()
	_reset_toad()
	_banner_text = "STAGE %d" % _stage
	_banner_timer = 1.25


func _reset_toad() -> void:
	_toad_row = 12
	_furthest_row = 12
	_toad_pos = Vector2(160.0, _row_center_y(12))
	_toad_dir = Vector2i.UP
	_hop_timer = 0.0
	_queued_dir = Vector2i.ZERO
	_alive = true
	_death_timer = 0.0
	_round_time = MAX_TIME
	_warn_timer = 0.0
	if _bgm_player != null and not _bgm_player.playing and not _game_over:
		_bgm_player.play()


func _build_lanes() -> void:
	_vehicles.clear()
	_platforms.clear()
	_median_bug.clear()

	var spd_mult := 1.0 + float(_stage - 1) * 0.14

	# 5 Highway lanes (rows 7..11): [row, dir, speed, width, count, spacing, color, kind]
	var road_specs := [
		[7, -1, 48.0, 16.0, 2, 112.0, P8.RED, "racer"],
		[8, 1, 30.0, 30.0, 2, 120.0, P8.YELLOW, "truck"],
		[9, -1, 38.0, 18.0, 3, 76.0, P8.PINK, "sedan"],
		[10, 1, 34.0, 18.0, 3, 78.0, P8.BLUE, "coupe"],
		[11, -1, 26.0, 16.0, 3, 76.0, P8.GREEN, "buggy"],
	]
	for spec in road_specs:
		var r: int = int(spec[0])
		var dir: int = int(spec[1])
		var spd: float = float(spec[2]) * spd_mult
		var w: float = float(spec[3])
		var cnt: int = int(spec[4])
		var gap: float = float(spec[5])
		for i in cnt:
			_vehicles.append({
				"row": r,
				"x": PLAY_LEFT + float(i) * gap + randf_range(0.0, 10.0),
				"vx": float(dir) * spd,
				"w": w,
				"col": spec[6],
				"kind": spec[7],
			})

	# 5 River lanes (rows 1..5): [row, dir, speed, width, count, spacing, kind, dives]
	var river_specs := [
		[1, 1, 34.0, 44.0, 3, 82.0, "log", false],
		[2, -1, 32.0, 28.0, 3, 80.0, "turtle", true],
		[3, 1, 44.0, 40.0, 3, 84.0, "log", false],
		[4, 1, 28.0, 30.0, 3, 78.0, "log", false],
		[5, -1, 30.0, 36.0, 3, 82.0, "turtle", true],
	]
	for spec in river_specs:
		var r: int = int(spec[0])
		var dir: int = int(spec[1])
		var spd: float = float(spec[2]) * spd_mult
		var w: float = float(spec[3])
		var cnt: int = int(spec[4])
		var gap: float = float(spec[5])
		var kind: String = str(spec[6])
		var can_dive: bool = bool(spec[7])
		for i in cnt:
			var p_kind := kind
			if _stage >= 3 and r == 1 and i == 1:
				p_kind = "gator"
			_platforms.append({
				"row": r,
				"x": PLAY_LEFT + float(i) * gap,
				"vx": float(dir) * spd,
				"w": w,
				"kind": p_kind,
				"dives": can_dive and (i == 0),
				"phase": float(r) * 1.3 + float(i) * 2.1,
				"submerged": false,
				"warning": false,
				"jaw_open": false,
			})

	# Stage 2+ Pico Evolution: Patrol Snake on the middle safe median!
	if _stage >= 2:
		_median_bug = {
			"x": PLAY_LEFT + 18.0,
			"vx": 32.0 * spd_mult,
		}


func _poll_hop_input() -> void:
	var d := Vector2i.ZERO
	if Input.is_action_just_pressed("arcade_up"):
		d = Vector2i.UP
	elif Input.is_action_just_pressed("arcade_down"):
		d = Vector2i.DOWN
	elif Input.is_action_just_pressed("arcade_left"):
		d = Vector2i.LEFT
	elif Input.is_action_just_pressed("arcade_right"):
		d = Vector2i.RIGHT
	if d != Vector2i.ZERO:
		_request_hop(d)


func _request_hop(d: Vector2i) -> void:
	if not _acted:
		_acted = true
		player_acted.emit()
	if _hop_timer > 0.0:
		_queued_dir = d
	else:
		_begin_hop(d)


func _begin_hop(d: Vector2i) -> void:
	var target_row := _toad_row + d.y
	if target_row < 0 or target_row > 12:
		return
	var target_x := _toad_pos.x + float(d.x) * 14.0
	if target_x < PLAY_LEFT + 6.0 or target_x > PLAY_RIGHT - 6.0:
		return

	_toad_dir = d
	_hop_from = _toad_pos
	_hop_to = Vector2(target_x, _row_center_y(target_row))
	_toad_row = target_row
	_hop_timer = 0.085

	if sfx:
		var sname := "td_hop_up" if d == Vector2i.UP else ("td_hop_down" if d == Vector2i.DOWN else ("td_hop_left" if d == Vector2i.LEFT else "td_hop_right"))
		sfx.play(sname, 0.0, -3.0)


func _process(delta: float) -> void:
	_anim_time += delta
	_shake = maxf(0.0, _shake - delta * 3.0)
	if _banner_timer > 0.0:
		_banner_timer = maxf(0.0, _banner_timer - delta)
	_update_fx(delta)

	if _game_over:
		queue_redraw()
		return

	_update_lanes(delta)
	_update_firefly(delta)

	if _clear_timer > 0.0:
		_clear_timer -= delta
		if _clear_timer <= 0.0:
			_stage += 1
			_load_stage()
		queue_redraw()
		return

	if not _alive:
		_death_timer -= delta
		if _death_timer <= 0.0:
			_lives -= 1
			if _lives <= 0:
				_trigger_game_over()
			else:
				_reset_toad()
		queue_redraw()
		return

	# Read Arrows / WASD / D-Pad + Left Stick edge-triggered hops
	_poll_hop_input()
	var st := ArcadeManager.get_left_stick()
	var sx := st.x
	var sy := st.y
	var sd := Vector2i.ZERO
	if Vector2(sx, sy).length() > 0.55:
		if absf(sx) > absf(sy):
			sd = Vector2i.RIGHT if sx > 0.0 else Vector2i.LEFT
		else:
			sd = Vector2i.DOWN if sy > 0.0 else Vector2i.UP
	if sd != Vector2i.ZERO and sd != _stick_dir:
		_request_hop(sd)
	if Vector2(sx, sy).length() < 0.3 or sd != Vector2i.ZERO:
		_stick_dir = sd

	# Round timer
	_round_time -= delta
	if _round_time <= 7.0 and _round_time > 0.0:
		_warn_timer -= delta
		if _warn_timer <= 0.0:
			_warn_timer = 0.65
			if sfx:
				sfx.play("td_warn", 0.0, -4.0)
	if _round_time <= 0.0:
		_kill_toad("splat")
		queue_redraw()
		return

	# Advance hop interpolation
	if _hop_timer > 0.0:
		_hop_timer = maxf(0.0, _hop_timer - delta)
		var t := 1.0 - (_hop_timer / 0.085)
		_toad_pos = _hop_from.lerp(_hop_to, t)
		if _hop_timer <= 0.0:
			_toad_pos = _hop_to
			_on_landed()
			if _alive and _clear_timer <= 0.0 and _queued_dir != Vector2i.ZERO:
				var q := _queued_dir
				_queued_dir = Vector2i.ZERO
				_begin_hop(q)
	else:
		_check_standing_hazards(delta)

	queue_redraw()


func _update_lanes(delta: float) -> void:
	for v in _vehicles:
		var nx: float = float(v["x"]) + float(v["vx"]) * delta
		var w: float = float(v["w"])
		if float(v["vx"]) > 0.0 and nx - w * 0.5 > PLAY_RIGHT + 14.0:
			nx = PLAY_LEFT - w * 0.5 - 14.0
		elif float(v["vx"]) < 0.0 and nx + w * 0.5 < PLAY_LEFT - 14.0:
			nx = PLAY_RIGHT + 14.0 + w * 0.5
		v["x"] = nx

	for p in _platforms:
		var nx: float = float(p["x"]) + float(p["vx"]) * delta
		var w: float = float(p["w"])
		if float(p["vx"]) > 0.0 and nx - w * 0.5 > PLAY_RIGHT + 20.0:
			nx = PLAY_LEFT - w * 0.5 - 20.0
		elif float(p["vx"]) < 0.0 and nx + w * 0.5 < PLAY_LEFT - 20.0:
			nx = PLAY_RIGHT + 20.0 + w * 0.5
		p["x"] = nx
		if bool(p["dives"]):
			var cyc := fmod(_anim_time + float(p["phase"]), 5.6)
			# 4 readable stages: 0=surfaced, 1=sinking, 2=underwater (bubbles!), 3=surfacing
			if cyc < 2.8:
				p["dive_stage"] = 0
			elif cyc < 3.5:
				p["dive_stage"] = 1
			elif cyc < 4.7:
				p["dive_stage"] = 2
			else:
				p["dive_stage"] = 3
			p["submerged"] = (int(p["dive_stage"]) == 2)
		elif str(p["kind"]) == "gator":
			p["jaw_open"] = fmod(_anim_time + float(p["phase"]), 2.2) > 1.15

	if not _median_bug.is_empty():
		var bx: float = float(_median_bug["x"]) + float(_median_bug["vx"]) * delta
		if bx < PLAY_LEFT + 12.0:
			bx = PLAY_LEFT + 12.0
			_median_bug["vx"] = absf(float(_median_bug["vx"]))
		elif bx > PLAY_RIGHT - 12.0:
			bx = PLAY_RIGHT - 12.0
			_median_bug["vx"] = -absf(float(_median_bug["vx"]))
		_median_bug["x"] = bx


func _update_firefly(delta: float) -> void:
	_firefly_timer -= delta
	if _firefly_timer <= 0.0:
		if _firefly_bay >= 0 or _gator_bay >= 0:
			_firefly_bay = -1
			_gator_bay = -1
			_firefly_timer = randf_range(3.5, 6.0)
		else:
			var open_bays: Array[int] = []
			for i in 5:
				if not _homes_filled[i]:
					open_bays.append(i)
			if not open_bays.is_empty():
				var pick := open_bays[randi() % open_bays.size()]
				if _stage >= 3 and randf() < 0.45:
					_gator_bay = pick
					_firefly_timer = 4.5
				else:
					_firefly_bay = pick
					_firefly_timer = 6.5


func _on_landed() -> void:
	# Award +10 for new furthest row reached
	if _toad_row < _furthest_row and _toad_row > 0:
		_furthest_row = _toad_row
		_add_score(10)

	# Reached Home Row (Row 0)?
	if _toad_row == 0:
		var landed_bay := -1
		for i in 5:
			if absf(_toad_pos.x - float(HOME_XS[i])) <= 11.5:
				landed_bay = i
				break
		if landed_bay == -1 or _homes_filled[landed_bay]:
			_kill_toad("splash")
			return
		if _gator_bay == landed_bay:
			_kill_toad("splat")
			return

		_homes_filled[landed_bay] = true
		var time_bonus := int(_round_time) * 10
		var bonus := 50 + time_bonus
		if _firefly_bay == landed_bay:
			bonus += 200
			_firefly_bay = -1
			if sfx:
				sfx.play("td_fly", 0.0, 0.0)
		else:
			if sfx:
				sfx.play("td_home", 0.0, 0.0)
		_add_score(bonus)
		var bpos := Vector2(float(HOME_XS[landed_bay]), _row_center_y(0))
		_popups.append({"pos": bpos, "text": "+%d" % bonus, "col": P8.YELLOW, "age": 0.0})
		_spawn_sparks(bpos, P8.YELLOW, 12)

		var all_full := true
		for f in _homes_filled:
			if not f:
				all_full = false
				break
		if all_full:
			_add_score(1000)
			_clear_timer = 1.6
			_banner_text = "STAGE CLEAR!"
			_banner_timer = 1.6
			if sfx:
				sfx.play("td_clear", 0.0, 0.0)
		else:
			_reset_toad()
		return

	_check_standing_hazards(0.0)


func _check_standing_hazards(delta: float) -> void:
	# Highway rows 7..11
	if _toad_row >= 7 and _toad_row <= 11:
		for v in _vehicles:
			if int(v["row"]) == _toad_row:
				if absf(_toad_pos.x - float(v["x"])) < float(v["w"]) * 0.5 + 3.0:
					_kill_toad("splat")
					return
		return

	# Median patrol beetle (Row 6, Stage 2+)
	if _toad_row == 6 and not _median_bug.is_empty():
		if absf(_toad_pos.x - float(_median_bug["x"])) < 7.5:
			_kill_toad("splat")
			return

	# River rows 1..5
	if _toad_row >= 1 and _toad_row <= 5:
		var on_plat := false
		for p in _platforms:
			if int(p["row"]) == _toad_row and not bool(p["submerged"]):
				var px: float = float(p["x"])
				var half_w: float = float(p["w"]) * 0.5
				if str(p["kind"]) == "gator":
					# Riding the gator's back is safe; stepping on its open jaws is deadly!
					if _toad_pos.x >= px - half_w - 1.0 and _toad_pos.x <= px + half_w + 1.0:
						if bool(p["jaw_open"]) and _toad_pos.x >= px + half_w - 13.0:
							_kill_toad("splat")
							return
						_toad_pos.x += float(p["vx"]) * delta
						on_plat = true
						break
				elif absf(_toad_pos.x - px) <= half_w + 1.5:
					_toad_pos.x += float(p["vx"]) * delta
					on_plat = true
					break
		if not on_plat or _toad_pos.x < PLAY_LEFT + 4.0 or _toad_pos.x > PLAY_RIGHT - 4.0:
			_kill_toad("splash")


func _kill_toad(kind: String) -> void:
	if not _alive:
		return
	_alive = false
	_death_kind = kind
	_death_timer = 1.05
	_shake = 0.55
	_spawn_sparks(_toad_pos, P8.BLUE if kind == "splash" else P8.RED, 14)
	_rumble(0.55, 0.70, 0.25)
	if _bgm_player != null:
		_bgm_player.stop()
	if sfx:
		sfx.play("td_splash" if kind == "splash" else "td_splat", 0.0, 0.0)


func _add_score(pts: int) -> void:
	_score += pts
	_best = maxi(_best, _score)
	if not _extra_life_awarded and _score >= EXTRA_LIFE_SCORE:
		_extra_life_awarded = true
		_lives += 1
		_popups.append({"pos": _toad_pos, "text": "1UP!", "col": P8.GREEN, "age": 0.0})
		if sfx:
			sfx.play("td_1up", 0.0, 0.0)


func _trigger_game_over() -> void:
	_game_over = true
	if _bgm_player != null:
		_bgm_player.stop()
	var rank := ArcadeManager.record_score(GAME_ID, _score)
	_best = ArcadeManager.get_best_score(GAME_ID)
	game_over_triggered.emit(_score, _best, rank)


func _row_center_y(r: int) -> float:
	return TOP_Y + (float(r) + 0.5) * ROW_H


func _spawn_sparks(pos: Vector2, col: Color, count: int) -> void:
	for i in count:
		var ang := (float(i) / float(count)) * TAU + randf_range(-0.3, 0.3)
		var spd := randf_range(22.0, 68.0)
		_sparks.append({
			"pos": pos,
			"vel": Vector2.from_angle(ang) * spd,
			"col": col,
			"age": 0.0,
			"life": randf_range(0.22, 0.42),
		})


func _update_fx(delta: float) -> void:
	for i in range(_sparks.size() - 1, -1, -1):
		var s: Dictionary = _sparks[i]
		s["age"] = float(s["age"]) + delta
		s["pos"] = Vector2(s["pos"]) + Vector2(s["vel"]) * delta
		if float(s["age"]) >= float(s["life"]):
			_sparks.remove_at(i)
	for i in range(_popups.size() - 1, -1, -1):
		var p: Dictionary = _popups[i]
		p["age"] = float(p["age"]) + delta
		p["pos"] = Vector2(p["pos"]) + Vector2(0.0, -10.0 * delta)
		if float(p["age"]) >= 0.9:
			_popups.remove_at(i)


func _rumble(weak: float, strong: float, duration: float) -> void:
	if Input.get_connected_joypads().size() > 0:
		Input.start_joy_vibration(0, weak, strong, duration)


# --- Rendering (Strict 320x240 PICO-8, zero alpha!) ---

func _draw() -> void:
	draw_rect(Rect2(0, 0, 320, 240), P8.BLACK, true)

	var shake_off := Vector2.ZERO
	if _shake > 0.0:
		var mag := _shake * _shake * 3.0
		shake_off = Vector2(roundf(randf_range(-mag, mag)), roundf(randf_range(-mag, mag)))
	draw_set_transform(shake_off, 0.0, Vector2.ONE)

	# River background (rows 0..5 inside vertical 3:4 playfield)
	draw_rect(Rect2(PLAY_LEFT, TOP_Y, PLAY_RIGHT - PLAY_LEFT, ROW_H * 6.0), P8.DARK_BLUE, true)
	# Subtle pixel water ripples
	for r in range(1, 6):
		var ry := TOP_Y + float(r) * ROW_H + 6.0
		for k in 4:
			var rx := fmod(float(k) * 48.0 + _anim_time * (10.0 if r % 2 == 0 else -10.0) + float(r) * 19.0, PLAY_RIGHT - PLAY_LEFT)
			if rx < 0.0:
				rx += PLAY_RIGHT - PLAY_LEFT
			draw_rect(Rect2(floorf(PLAY_LEFT + rx), ry, 6, 1), P8.BLUE, true)

	# Home Hedge Bank (row 0) with 5 lily-pad goal bays
	draw_rect(Rect2(PLAY_LEFT, TOP_Y, PLAY_RIGHT - PLAY_LEFT, ROW_H), P8.DARK_GREEN, true)
	draw_rect(Rect2(PLAY_LEFT, TOP_Y, PLAY_RIGHT - PLAY_LEFT, 3), P8.GREEN, true)
	for i in 5:
		var bx := float(HOME_XS[i])
		var by := _row_center_y(0)
		draw_rect(Rect2(bx - 11.0, TOP_Y + 2.0, 22.0, ROW_H - 2.0), P8.DARK_BLUE, true)
		if _gator_bay != i:
			# Crisp lily pad inside open goal bays (hidden while a cove gator surfaces)
			draw_rect(Rect2(bx - 6.0, by - 3.0, 12.0, 7.0), P8.DARK_GREEN, true)
			draw_rect(Rect2(bx - 4.0, by - 4.0, 8.0, 1.0), P8.DARK_GREEN, true)
			draw_rect(Rect2(bx - 1.0, by - 4.0, 2.0, 3.0), P8.DARK_BLUE, true)  # lily pad notch
		if _homes_filled[i]:
			_draw_toad_sprite(Vector2(bx, by), Vector2i.DOWN, false)
		elif _gator_bay == i:
			# Snapping Cove Alligator peeking out of the home bay (matches river gator's solid green head)
			var snap := int(_anim_time * 7.0) % 2 == 0
			draw_rect(Rect2(bx - 4.0, by - 4.0, 8.0, 5.0), P8.GREEN, true)
			draw_rect(Rect2(bx - 3.0, by - 3.0, 2.0, 2.0), P8.YELLOW, true)
			draw_rect(Rect2(bx + 1.0, by - 3.0, 2.0, 2.0), P8.YELLOW, true)
			if snap:
				draw_rect(Rect2(bx - 4.0, by + 1.0, 8.0, 3.0), P8.RED, true)
				draw_rect(Rect2(bx - 3.0, by + 1.0, 1.0, 1.0), P8.WHITE, true)
				draw_rect(Rect2(bx, by + 1.0, 1.0, 1.0), P8.WHITE, true)
				draw_rect(Rect2(bx + 2.0, by + 1.0, 1.0, 1.0), P8.WHITE, true)
				draw_rect(Rect2(bx - 4.0, by + 4.0, 8.0, 1.0), P8.DARK_GREEN, true)
			else:
				draw_rect(Rect2(bx - 4.0, by + 1.0, 8.0, 1.0), P8.DARK_GREEN, true)
		elif _firefly_bay == i:
			# Optional +200 bonus firefly (always visible with fluttering wings & pulsing tail)
			var wing_y := -3.0 if int(_anim_time * 12.0) % 2 == 0 else -1.0
			draw_rect(Rect2(bx - 4.0, by + wing_y, 2.0, 2.0), P8.WHITE, true)
			draw_rect(Rect2(bx + 2.0, by + wing_y, 2.0, 2.0), P8.WHITE, true)
			draw_rect(Rect2(bx - 2.0, by - 1.0, 4.0, 3.0), P8.ORANGE, true)
			var glow: Color = P8.YELLOW if int(_anim_time * 8.0) % 2 == 0 else P8.WHITE
			draw_rect(Rect2(bx - 1.0, by + 1.0, 2.0, 2.0), glow, true)

	# Safe Median (row 6) & Starting Curb (row 12)
	for safe_r in [6, 12]:
		var sy := TOP_Y + float(safe_r) * ROW_H
		draw_rect(Rect2(PLAY_LEFT, sy, PLAY_RIGHT - PLAY_LEFT, ROW_H), P8.DARK_PURPLE, true)
		draw_rect(Rect2(PLAY_LEFT, sy, PLAY_RIGHT - PLAY_LEFT, 1), P8.INDIGO, true)
		draw_rect(Rect2(PLAY_LEFT, sy + ROW_H - 1.0, PLAY_RIGHT - PLAY_LEFT, 1), P8.INDIGO, true)
		for cx in range(int(PLAY_LEFT) + 6, int(PLAY_RIGHT) - 4, 22):
			draw_rect(Rect2(cx, sy + 5.0, 6, 3), P8.INDIGO, true)

	# Highway dashed lane markings (between rows 7..11)
	for r in range(8, 12):
		var ly := TOP_Y + float(r) * ROW_H
		for dx in range(int(PLAY_LEFT) + 4, int(PLAY_RIGHT) - 4, 18):
			draw_rect(Rect2(dx, ly, 8, 1), P8.DARK_GRAY, true)

	# River platforms (logs & 4-stage animated diving turtles)
	for p in _platforms:
		var px := floorf(float(p["x"]))
		var py := floorf(_row_center_y(int(p["row"])))
		var w := floorf(float(p["w"]))
		if str(p["kind"]) == "log":
			draw_rect(Rect2(px - w * 0.5, py - 5, w, 10), P8.BROWN, true)
			draw_rect(Rect2(px - w * 0.5 + 1, py - 4, w - 2, 2), P8.ORANGE, true)
			draw_rect(Rect2(px - w * 0.5, py - 3, 2, 6), P8.PEACH, true)
			draw_rect(Rect2(px + w * 0.5 - 2, py - 3, 2, 6), P8.DARK_GRAY, true)
		elif str(p["kind"]) == "gator":
			# Swimming River Alligator (scaly dark-green/green back + snapping jaws on right!)
			var left_x := px - w * 0.5
			var right_x := px + w * 0.5
			# Tapered tail on left
			draw_rect(Rect2(left_x, py - 2, 10, 4), P8.DARK_GREEN, true)
			draw_rect(Rect2(left_x + 4, py - 1, 6, 2), P8.GREEN, true)
			# Ridged scaly back (safe to ride!)
			draw_rect(Rect2(left_x + 10, py - 4, w - 22, 8), P8.DARK_GREEN, true)
			for sc in range(int(left_x + 12), int(right_x - 14), 5):
				draw_rect(Rect2(sc, py - 3, 3, 2), P8.GREEN, true)
				draw_rect(Rect2(sc + 1, py + 1, 3, 2), P8.GREEN, true)
			# Head & snapping jaws on right
			var hx := right_x - 12.0
			draw_rect(Rect2(hx, py - 4, 12, 8), P8.GREEN, true)
			draw_rect(Rect2(hx + 1, py - 3, 2, 2), P8.YELLOW, true)
			draw_rect(Rect2(hx + 1, py + 1, 2, 2), P8.YELLOW, true)
			if bool(p["jaw_open"]):
				# Open red jaws + white teeth!
				draw_rect(Rect2(hx + 4, py - 2, 8, 4), P8.RED, true)
				draw_rect(Rect2(hx + 5, py - 2, 1, 1), P8.WHITE, true)
				draw_rect(Rect2(hx + 8, py - 2, 1, 1), P8.WHITE, true)
				draw_rect(Rect2(hx + 10, py - 2, 1, 1), P8.WHITE, true)
				draw_rect(Rect2(hx + 6, py + 1, 1, 1), P8.WHITE, true)
				draw_rect(Rect2(hx + 9, py + 1, 1, 1), P8.WHITE, true)
			else:
				draw_rect(Rect2(hx + 4, py, 8, 1), P8.DARK_GREEN, true)
		else:
			var dstage: int = int(p.get("dive_stage", 0))
			var count := maxi(2, int(w / 12.0))
			var step := w / float(count)
			var flip := int(_anim_time * 6.0) % 2 == 0
			for t_i in count:
				var tx := floorf(px - w * 0.5 + (float(t_i) + 0.5) * step)
				if dstage == 2:
					# Underwater: visible animated bubble rings so you see them swimming below!
					var boff := -1.0 if flip else 1.0
					draw_rect(Rect2(tx - 2 + boff, py - 1, 2, 2), P8.BLUE, false, 1.0)
					draw_rect(Rect2(tx + 1 - boff, py + 1, 1, 1), P8.WHITE, true)
				elif dstage == 1 or dstage == 3:
					# Sinking / Surfacing: half-submerged shell + white water ring
					draw_rect(Rect2(tx - 4, py - 3, 8, 6), P8.BLUE, false, 1.0)
					draw_rect(Rect2(tx - 2, py - 2, 4, 4), P8.RED, true)
					draw_rect(Rect2(tx - 1, py - 1, 2, 2), P8.ORANGE, true)
					if flip:
						draw_rect(Rect2(tx + 3, py - 2, 1, 1), P8.WHITE, true)
				else:
					# Full surfaced turtle with flippers & head
					draw_rect(Rect2(tx - 4, py - 3, 8, 6), P8.RED, true)
					draw_rect(Rect2(tx - 2, py - 2, 4, 4), P8.ORANGE, true)
					draw_rect(Rect2(tx - 6, py - 1, 2, 2), P8.GREEN, true)
					var fy := 1.0 if flip else 0.0
					draw_rect(Rect2(tx - 3, py - 4 - fy, 2, 1), P8.GREEN, true)
					draw_rect(Rect2(tx + 1, py - 4 - fy, 2, 1), P8.GREEN, true)
					draw_rect(Rect2(tx - 3, py + 3 + fy, 2, 1), P8.GREEN, true)
					draw_rect(Rect2(tx + 1, py + 3 + fy, 2, 1), P8.GREEN, true)

	# Highway vehicles
	for v in _vehicles:
		var vx := floorf(float(v["x"]))
		var vy := floorf(_row_center_y(int(v["row"])))
		var w := floorf(float(v["w"]))
		var col: Color = v["col"]
		var facing_r := float(v["vx"]) > 0.0
		draw_rect(Rect2(vx - w * 0.5, vy - 4, w, 8), col, true)
		# Windshield & roof accent
		var cab_x := vx + (w * 0.15 if facing_r else -w * 0.35)
		draw_rect(Rect2(cab_x, vy - 3, w * 0.25, 6), P8.WHITE, true)
		# Headlights
		var hl_x := (vx + w * 0.5 - 2.0) if facing_r else (vx - w * 0.5)
		draw_rect(Rect2(hl_x, vy - 3, 2, 2), P8.YELLOW, true)
		draw_rect(Rect2(hl_x, vy + 1, 2, 2), P8.YELLOW, true)
		# Tires
		draw_rect(Rect2(vx - w * 0.35, vy - 5, 4, 1), P8.DARK_GRAY, true)
		draw_rect(Rect2(vx + w * 0.15, vy - 5, 4, 1), P8.DARK_GRAY, true)
		draw_rect(Rect2(vx - w * 0.35, vy + 4, 4, 1), P8.DARK_GRAY, true)
		draw_rect(Rect2(vx + w * 0.15, vy + 4, 4, 1), P8.DARK_GRAY, true)

	# Stage 2+ Median Patrol Snake (slithering undulating body + flickering red tongue)
	if not _median_bug.is_empty():
		var bx := floorf(float(_median_bug["x"]))
		var by := floorf(_row_center_y(6))
		var dir_x := 1.0 if float(_median_bug["vx"]) >= 0.0 else -1.0
		# 5 undulating segments trailing behind the head
		for s_i in range(4, 0, -1):
			var sx := bx - dir_x * float(s_i) * 3.0
			var sy := by + roundf(sin(_anim_time * 12.0 - float(s_i) * 1.1) * 1.5)
			var col: Color = P8.YELLOW if s_i % 2 == 0 else P8.GREEN
			var h := 2.0 if s_i == 4 else 3.0
			draw_rect(Rect2(sx - 1.0, sy - h * 0.5, 3.0, h), col, true)
		# Head + eye + flickering red tongue
		draw_rect(Rect2(bx - 2.0, by - 2.0, 4.0, 4.0), P8.GREEN, true)
		draw_rect(Rect2(bx + (1.0 if dir_x > 0.0 else -2.0), by - 1.0, 1.0, 1.0), P8.WHITE, true)
		if int(_anim_time * 10.0) % 2 == 0:
			var tx := bx + dir_x * 3.0
			draw_rect(Rect2(tx, by, 3.0 * dir_x, 1.0), P8.RED, true)

	# Toady player
	if _alive and not _game_over:
		var toad_draw_pos := _toad_pos
		if _hop_timer <= 0.0:
			toad_draw_pos.y += float(int(floorf(_anim_time * 2.5)) % 2)
		_draw_toad_sprite(toad_draw_pos, _toad_dir, _hop_timer > 0.0)
	elif not _alive and _death_timer > 0.15:
		var dp := Vector2(floorf(_toad_pos.x), floorf(_toad_pos.y))
		# Classic 1-bit pixel Jolly Roger skull & bold 2px red crossbones
		draw_line(dp + Vector2(-6, -6), dp + Vector2(6, 6), P8.RED, 2.0, false)
		draw_line(dp + Vector2(6, -6), dp + Vector2(-6, 6), P8.RED, 2.0, false)
		draw_rect(Rect2(dp.x - 3, dp.y - 4, 6, 5), P8.WHITE, true)
		draw_rect(Rect2(dp.x - 4, dp.y - 3, 8, 3), P8.WHITE, true)
		draw_rect(Rect2(dp.x - 2, dp.y + 1, 4, 2), P8.WHITE, true)
		# Eye sockets & teeth
		draw_rect(Rect2(dp.x - 2, dp.y - 2, 1, 2), P8.BLACK, true)
		draw_rect(Rect2(dp.x + 1, dp.y - 2, 1, 2), P8.BLACK, true)
		draw_rect(Rect2(dp.x - 1, dp.y + 2, 1, 1), P8.BLACK, true)
		draw_rect(Rect2(dp.x + 1, dp.y + 2, 1, 1), P8.BLACK, true)

	# Sparks & Popups
	for s in _sparks:
		var sp: Vector2 = s["pos"]
		var sz := 2.0 if float(s["age"]) < float(s["life"]) * 0.5 else 1.0
		draw_rect(Rect2(floorf(sp.x), floorf(sp.y), sz, sz), s["col"], true)
	for pop in _popups:
		var pp: Vector2 = pop["pos"]
		draw_string(SILKSCREEN, Vector2(floorf(pp.x - 18.0), floorf(pp.y)), str(pop["text"]), HORIZONTAL_ALIGNMENT_CENTER, 36.0, 8, pop["col"])

	# Vertical 3:4 Arcade Side Bezels (masking traffic & river logs + full side HUD incl. TIME)
	_draw_side_bezels()

	# White-boxed Stage banner
	if _banner_timer > 0.0 and not _game_over:
		var bx := Rect2(96, 104, 128, 22)
		draw_rect(bx, P8.BLACK, true)
		draw_rect(bx, P8.WHITE, false, 1.0)
		draw_string(SILKSCREEN, Vector2(96, 120), _banner_text, HORIZONTAL_ALIGNMENT_CENTER, 128.0, 16, P8.WHITE)

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_side_bezels() -> void:
	draw_rect(Rect2(0, 0, PLAY_LEFT, 240), P8.BLACK, true)
	draw_rect(Rect2(PLAY_RIGHT, 0, 320.0 - PLAY_RIGHT, 240), P8.BLACK, true)
	# Crisp 1981 green/yellow Frogger cabinet trim + dark-blue playfield frame
	draw_rect(Rect2(0, 0, 2, 240), P8.GREEN, true)
	draw_rect(Rect2(2, 0, 1, 240), P8.YELLOW, true)
	draw_rect(Rect2(318, 0, 2, 240), P8.GREEN, true)
	draw_rect(Rect2(317, 0, 1, 240), P8.YELLOW, true)
	draw_rect(Rect2(PLAY_LEFT - 1, 0, 1, 240), P8.DARK_BLUE, true)
	draw_rect(Rect2(PLAY_RIGHT, 0, 1, 240), P8.DARK_BLUE, true)

	# --- Left Bezel: SCORE / HI / TOADS ---
	draw_string(SILKSCREEN, Vector2(6, 20), "SCORE", HORIZONTAL_ALIGNMENT_LEFT, 54.0, 8, P8.GREEN)
	draw_string(SILKSCREEN, Vector2(6, 32), "%06d" % _score, HORIZONTAL_ALIGNMENT_LEFT, 54.0, 8, P8.WHITE)
	draw_string(SILKSCREEN, Vector2(6, 52), "HI", HORIZONTAL_ALIGNMENT_LEFT, 54.0, 8, P8.INDIGO)
	draw_string(SILKSCREEN, Vector2(6, 64), "%06d" % _best, HORIZONTAL_ALIGNMENT_LEFT, 54.0, 8, P8.LIGHT_GRAY)

	draw_string(SILKSCREEN, Vector2(6, 196), "TOADS", HORIZONTAL_ALIGNMENT_LEFT, 54.0, 8, P8.GREEN)
	for i in mini(maxi(_lives - 1, 0), 4):
		var lx := 12.0 + float(i) * 12.0
		_draw_toad_sprite(Vector2(lx, 210.0), Vector2i.UP, false)

	# --- Right Bezel: TOADY / STAGE / TIME / BONUS ---
	draw_string(SILKSCREEN, Vector2(PLAY_RIGHT + 6, 20), "TOADY", HORIZONTAL_ALIGNMENT_LEFT, 54.0, 8, P8.GREEN)
	draw_string(SILKSCREEN, Vector2(PLAY_RIGHT + 6, 40), "STAGE", HORIZONTAL_ALIGNMENT_LEFT, 54.0, 8, P8.LIGHT_GRAY)
	draw_string(SILKSCREEN, Vector2(PLAY_RIGHT + 6, 52), "%02d" % _stage, HORIZONTAL_ALIGNMENT_LEFT, 54.0, 8, P8.WHITE)

	var ratio := clampf(_round_time / MAX_TIME, 0.0, 1.0)
	var bar_col: Color = P8.GREEN if ratio > 0.45 else (P8.YELLOW if ratio > 0.2 else P8.RED)
	draw_string(SILKSCREEN, Vector2(PLAY_RIGHT + 6, 78), "TIME", HORIZONTAL_ALIGNMENT_LEFT, 54.0, 8, P8.WHITE)
	draw_rect(Rect2(PLAY_RIGHT + 6, 84, 52, 8), P8.DARK_BLUE, true)
	draw_rect(Rect2(PLAY_RIGHT + 7, 85, floorf(50.0 * ratio), 6), bar_col, true)

	# Bonus legend
	draw_string(SILKSCREEN, Vector2(PLAY_RIGHT + 6, 188), "FLY", HORIZONTAL_ALIGNMENT_LEFT, 54.0, 8, P8.YELLOW)
	draw_string(SILKSCREEN, Vector2(PLAY_RIGHT + 6, 198), "+200", HORIZONTAL_ALIGNMENT_LEFT, 54.0, 8, P8.WHITE)
	draw_string(SILKSCREEN, Vector2(PLAY_RIGHT + 6, 214), "HOME", HORIZONTAL_ALIGNMENT_LEFT, 54.0, 8, P8.GREEN)
	draw_string(SILKSCREEN, Vector2(PLAY_RIGHT + 6, 224), "+50", HORIZONTAL_ALIGNMENT_LEFT, 54.0, 8, P8.WHITE)


func _draw_toad_sprite(pos: Vector2, dir: Vector2i, leaping: bool) -> void:
	var c := Vector2(floorf(pos.x), floorf(pos.y))
	var st := 1.0 if leaping else 0.0
	var blinking := not leaping and fmod(_anim_time, 3.2) > 3.05
	# Authored facing UP, then rotated cleanly in exact 90-degree pixel steps
	_draw_rot_rect(c, Rect2(-2, -4 - st, 4, 2), dir, P8.GREEN)             # Snout
	_draw_rot_rect(c, Rect2(-3, -2 - st, 6, 5 + st * 2.0), dir, P8.GREEN) # Body
	_draw_rot_rect(c, Rect2(-2, -1, 4, 3), dir, P8.DARK_GREEN)            # Back stripe
	# Front paws
	_draw_rot_rect(c, Rect2(-5, -3 - st, 2, 2), dir, P8.GREEN)
	_draw_rot_rect(c, Rect2(3, -3 - st, 2, 2), dir, P8.GREEN)
	# Hind legs splay outward in the airborne pose.
	if leaping:
		_draw_rot_rect(c, Rect2(-7, 2, 3, 2), dir, P8.GREEN)
		_draw_rot_rect(c, Rect2(4, 2, 3, 2), dir, P8.GREEN)
	else:
		_draw_rot_rect(c, Rect2(-5, 1, 2, 3), dir, P8.GREEN)
		_draw_rot_rect(c, Rect2(3, 1, 2, 3), dir, P8.GREEN)
	# Bright yellow eyes at front of head
	_draw_rot_rect(c, Rect2(-2, -3 - st, 1, 2), dir, P8.GREEN if blinking else P8.YELLOW)
	_draw_rot_rect(c, Rect2(1, -3 - st, 1, 2), dir, P8.GREEN if blinking else P8.YELLOW)


func _draw_rot_rect(center: Vector2, r: Rect2, dir: Vector2i, col: Color) -> void:
	var out: Rect2
	if dir == Vector2i.DOWN:
		out = Rect2(-r.end.x, -r.end.y, r.size.x, r.size.y)
	elif dir == Vector2i.RIGHT:
		out = Rect2(-r.end.y, r.position.x, r.size.y, r.size.x)
	elif dir == Vector2i.LEFT:
		out = Rect2(r.position.y, -r.end.x, r.size.y, r.size.x)
	else:
		out = r
	draw_rect(Rect2(center + out.position, out.size), col, true)
