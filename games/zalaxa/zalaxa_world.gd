extends ArcadeWorld
## Xalaga (Game #10) — 320x240 PICO-8 swooping-squadron space shooter in Bb Hirajoshi.
## Stage 1: Classic sweeping entries & diving squadrons.
## Stage 2+: Commander Tractor Beam capture & Dual Fighter rescue!
## Stage 3, 6, 9...: Challenging Stage (40 enemies, +10,000 PERFECT bonus!).

const GAME_ID := "xalaga"
const PLAY_LEFT := 70.0
const PLAY_RIGHT := 250.0
const PLAY_W := 180.0
const PLAY_CX := 160.0
const PLAYER_Y := 220.0
const PLAYER_SPEED := 132.0
const SHOT_SPEED := 305.0
const EXTRA_LIFE_STEP := 20000

const E_BEE := 0
const E_BUTTERFLY := 1
const E_BOSS := 2

const ST_WAIT := 0
const ST_ENTER := 1
const ST_FORM := 2
const ST_DIVE := 3
const ST_BEAM := 4
const ST_RETURN := 5
const ST_CHALLENGE := 6

var _stars: Array[Dictionary] = []
var _enemies: Array[Dictionary] = []
var _shots: Array[Dictionary] = []
var _ebullets: Array[Dictionary] = []
var _sparks: Array[Dictionary] = []
var _popups: Array[Dictionary] = []

var _px := 160.0
var _player_alive := true
var _dual_fighter := false
var _invuln_timer := 0.0
var _respawn_timer := 0.0
var _fire_cd := 0.0
var _next_extra_life := EXTRA_LIFE_STEP

# Capture / Rescue sequence state
var _capture_active := false
var _capture_boss_id := -1
var _capture_pos := Vector2.ZERO
var _capture_t := 0.0
var _rescue_active := false
var _rescue_pos := Vector2.ZERO
var _rescue_t := 0.0

# Stage & Formation timers
var _next_eid := 1
var _form_phase := 0.0
var _dive_timer := 2.2
var _stage_clear_timer := 0.0
var _is_challenging := false
var _chal_hits := 0
var _chal_total := 40
var _chal_tally_timer := 0.0
var _sfx_ready := false


func _ready() -> void:
	_init_stars()
	_build_sfx()


func _init_stars() -> void:
	_stars.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 198109
	var cols: Array[Color] = [P8.DARK_BLUE, P8.INDIGO, P8.LIGHT_GRAY, P8.WHITE]
	for i in 38:
		var layer := i % 3
		_stars.append({
			"x": rng.randf_range(PLAY_LEFT + 3.0, PLAY_RIGHT - 3.0),
			"y": rng.randf_range(2.0, 238.0),
			"spd": 18.0 + float(layer) * 20.0,
			"col": cols[mini(layer + (1 if i % 7 == 0 else 0), cols.size() - 1)],
			"phase": rng.randf() * TAU,
		})


func _build_sfx() -> void:
	if _sfx_ready or sfx == null:
		return
	_sfx_ready = true
	# Bb Hirajoshi (Japanese Pentatonic: Bb, C, Db, F, Gb, Bb)
	var s3 := RetroSFX.build_scale(233.08, RetroSFX.SCALE_HIRAJOSHI)
	var s4 := RetroSFX.build_scale(466.16, RetroSFX.SCALE_HIRAJOSHI)
	var s5 := RetroSFX.build_scale(932.33, RetroSFX.SCALE_HIRAJOSHI)
	sfx.add_arpeggio("xg_shoot", [s5[5], s5[3], s5[2], s4[5]], 0.015, 0.24, "pulse25")
	sfx.add_arpeggio("xg_efire", [s5[0], s4[4], s4[3]], 0.018, 0.24, "square")
	sfx.add_arpeggio("xg_hit_boss", [s4[3], s4[5], s5[0]], 0.025, 0.28, "square")
	sfx.add_arpeggio("xg_kill_bee", [s4[2], s4[3], s4[5]], 0.024, 0.25, "pulse25")
	sfx.add_arpeggio("xg_kill_fly", [s4[3], s4[4], s5[0], s5[2]], 0.024, 0.27, "pulse25")
	sfx.add_arpeggio("xg_kill_boss", [s4[0], s4[2], s4[3], s4[5], s5[0], s5[3]], 0.028, 0.30, "square")
	sfx.add_noise("xg_pop", 0.14, 2400.0, 420.0, s3[0], 0.30)
	sfx.add_arpeggio("xg_dive", [s5[2], s5[0], s4[4], s4[3], s4[2]], 0.032, 0.20, "pulse25")
	sfx.add_arpeggio("xg_beam", [s4[0], s4[3], s4[4], s4[3], s4[0]], 0.038, 0.24, "square")
	sfx.add_arpeggio("xg_capture", [s5[0], s4[4], s4[3], s4[2], s4[1], s4[0]], 0.075, 0.28, "square")
	sfx.add_jingle(
		"xg_rescue",
		[s4[0], s4[2], s4[3], s4[5], -1.0, s5[0], s5[2], s5[3], -1.0, -1.0],
		[s3[0], 0.0, s3[3], s3[0], -1.0, s3[3], 0.0, s3[0], -1.0, -1.0],
		0.072, 0.30
	)
	sfx.add_jingle(
		"xg_intro",
		[
			s4[0], s4[1], s4[2], s4[3], -1.0, s4[3], s4[4], s4[3],
			s4[2], s4[3], s4[4], s4[5], -1.0, s4[5], s4[3], s4[4],
			s4[3], s4[2], s4[3], s4[5], -1.0, -1.0, -1.0, 0.0,
		],
		[
			s3[0], 0.0, s3[0], s3[3], -1.0, 0.0, s3[4], 0.0,
			s3[2], 0.0, s3[3], s3[0], -1.0, 0.0, s3[3], 0.0,
			s3[2], 0.0, s3[3], s3[0], s3[3], s4[0], -1.0, 0.0,
		],
		0.088, 0.28,
		[
			0.0, 0.0, s4[0], s4[2], -1.0, s4[2], s4[3], s4[2],
			s4[0], s4[2], s4[3], s4[3], -1.0, s4[3], s4[2], s4[3],
			s4[2], s4[0], s4[2], s4[3], -1.0, -1.0, -1.0, 0.0,
		]
	)
	sfx.add_jingle(
		"xg_stage",
		[s4[0], s4[2], s4[3], s4[5], -1.0, s4[3], s4[5], -1.0, -1.0],
		[s3[0], 0.0, s3[3], s3[0], -1.0, s3[3], s3[0], -1.0, -1.0],
		0.082, 0.27
	)
	sfx.add_jingle(
		"xg_chal_start",
		[s4[3], s4[5], s5[2], s4[5], s4[3], s4[5], s5[3], -1.0, -1.0, -1.0],
		[s3[3], 0.0, s3[0], 0.0, s3[3], 0.0, s3[0], -1.0, -1.0, -1.0],
		0.082, 0.28
	)
	sfx.add_arpeggio("xg_perfect", [s4[0], s4[3], s4[5], s5[0], s5[2], s5[3], s5[5]], 0.065, 0.32, "pulse25")
	sfx.add_arpeggio("xg_die", [s4[5], s4[4], s4[3], s4[2], s4[1], s4[0], s3[3]], 0.065, 0.30, "square")
	sfx.add_noise("xg_die_boom", 0.38, 1900.0, 220.0, s3[0], 0.42)
	sfx.add_arpeggio("xg_1up", [s4[0], s4[3], s5[0], s5[2], s5[3], s5[5]], 0.065, 0.30, "pulse25")


func start_new_game() -> void:
	_build_sfx()
	begin_session(GAME_ID, 3)
	_px = 160.0
	_player_alive = true
	_dual_fighter = false
	_invuln_timer = 1.2
	_respawn_timer = 0.0
	_fire_cd = 0.0
	_next_extra_life = EXTRA_LIFE_STEP
	_capture_active = false
	_capture_boss_id = -1
	_rescue_active = false
	_shots.clear()
	_ebullets.clear()
	_sparks.clear()
	_popups.clear()
	_start_stage(1)


func debug_jump_stage(delta: int = 1) -> void:
	if _game_over:
		return
	var target := maxi(1, _stage + delta)
	_shots.clear()
	_ebullets.clear()
	_capture_active = false
	_rescue_active = false
	_player_alive = true
	_respawn_timer = 0.0
	_start_stage(target)


func _start_stage(stage_num: int) -> void:
	_stage = stage_num
	_enemies.clear()
	_ebullets.clear()
	_stage_clear_timer = 0.0
	_chal_tally_timer = 0.0
	_form_phase = 0.0
	_dive_timer = maxf(1.2, 2.5 - float(_stage - 1) * 0.14)
	_is_challenging = (_stage % 3 == 0)

	if _is_challenging:
		_chal_hits = 0
		_chal_total = 40
		show_banner("CHALLENGING STAGE", 2.0)
		_spawn_challenging_wave()
		if sfx:
			sfx.play("xg_chal_start", 0.0, -1.0)
	else:
		show_banner("STAGE %d" % _stage, 2.2 if _stage == 1 else 1.4)
		_spawn_standard_formation(1.6 if _stage == 1 else 0.0)
		if sfx:
			sfx.play("xg_intro" if _stage == 1 else "xg_stage", 0.0, -1.0)
	queue_redraw()


func _spawn_standard_formation(intro_hold: float = 0.0) -> void:
	# 4 Bosses (row 0), 16 Butterflies (rows 1-2), 20 Bees (rows 3-4) = 40 ships
	var specs: Array[Dictionary] = []
	for c in 4:
		specs.append({"type": E_BOSS, "row": 0, "col": c + 3, "wave": 0, "ord": c})
	for r in 2:
		for c in 8:
			var w := 1 if r == 0 else 2
			specs.append({"type": E_BUTTERFLY, "row": r + 1, "col": c + 1, "wave": w, "ord": c})
	for r in 2:
		for c in 10:
			var w := 2 if (r == 0 and c < 5) else 3
			specs.append({"type": E_BEE, "row": r + 3, "col": c, "wave": w, "ord": c + r * 5})

	for sp in specs:
		var eid := _next_eid
		_next_eid += 1
		var wave_i: int = int(sp["wave"])
		var ord_i: int = int(sp["ord"])
		var from_left := (wave_i % 2 == 0)
		var delay := intro_hold + 0.25 + float(wave_i) * 0.75 + float(ord_i % 10) * 0.11
		var start_p := Vector2(PLAY_LEFT - 12.0 if from_left else PLAY_RIGHT + 12.0, 22.0 + float(wave_i) * 18.0)
		var ctrl_p := Vector2(PLAY_RIGHT - 28.0 if from_left else PLAY_LEFT + 28.0, 152.0 - float(wave_i) * 14.0)
		var etype: int = int(sp["type"])
		_enemies.append({
			"id": eid,
			"type": etype,
			"hp": 2 if etype == E_BOSS else 1,
			"row": int(sp["row"]),
			"col": int(sp["col"]),
			"state": ST_WAIT,
			"delay": delay,
			"pos": start_p,
			"start": start_p,
			"ctrl": ctrl_p,
			"t": 0.0,
			"dur": 1.15,
			"dir": Vector2.DOWN,
			"dive_x0": 160.0,
			"dive_amp": 36.0,
			"dive_freq": 3.4,
			"shot_cd": 0.5,
			"beam_t": 0.0,
			"beam_sfx": 0.0,
			"has_captive": false,
			"escort_count": 0,
		})


func _spawn_challenging_wave() -> void:
	# 5 synchronized waves of 8 ships (40 total) cycling 6 distinct symmetrical Galaga patterns
	var stage_rot := maxi(0, int(float(_stage) / 3.0) - 1)
	for w in 5:
		var pat := (stage_rot * 2 + w) % 6
		var etype := E_BOSS if w == 2 else (E_BUTTERFLY if w % 2 == 1 else E_BEE)
		var dual_mirror := (pat == 0 or pat == 4)  # Symmetrical left + right streams simultaneously!
		for i in 8:
			var eid := _next_eid
			_next_eid += 1
			var mirror := (i % 2 == 1) if dual_mirror else (w % 2 == 1)
			var stream_ord := int(float(i) * 0.5) if dual_mirror else i
			var delay := 0.8 + float(w) * 4.7 + float(stream_ord) * (0.20 if dual_mirror else 0.15)
			var p0 := _eval_challenge_path(pat, 0.0, mirror)
			_enemies.append({
				"id": eid,
				"type": etype,
				"hp": 1,  # 1-hit in Challenging Stage for crisp arcade rhythm
				"row": 0,
				"col": i,
				"state": ST_WAIT,
				"delay": delay,
				"pos": p0,
				"chal_pat": pat,
				"chal_mirror": mirror,
				"t": 0.0,
				"dur": 3.3,
				"dir": Vector2.DOWN,
				"has_captive": false,
			})


func _eval_challenge_path(pat: int, t: float, mirror: bool) -> Vector2:
	# Returns a smooth (x, y) inside the 3:4 playfield (PLAY_LEFT..PLAY_RIGHT, 0..240)
	var s := -1.0 if mirror else 1.0
	var x := PLAY_CX
	var y := 80.0
	match pat:
		0:
			# Top-center entry -> dive -> full 360 mid-air loop -> sweep out side
			if t < 0.25:
				var u := t / 0.25
				x = PLAY_CX + s * lerpf(8.0, 42.0, u)
				y = lerpf(-10.0, 118.0, u)
			elif t < 0.72:
				var u := (t - 0.25) / 0.47
				var ang := u * TAU
				x = PLAY_CX + s * (16.0 + cos(ang) * 26.0)
				y = 118.0 + sin(ang) * 26.0
			else:
				var u := (t - 0.72) / 0.28
				x = PLAY_CX + s * lerpf(42.0, -104.0, u)
				y = lerpf(118.0, 42.0, u)
		1:
			# Lower-side ribbon S-curve climbing across upper field & diving out opposite side
			x = PLAY_CX + s * lerpf(-102.0, 102.0, t)
			y = 112.0 - sin(t * PI) * 68.0 + sin(t * TAU * 1.5) * 24.0
		2:
			# Classic centered Figure-8 infinity weave
			if t < 0.18:
				var u := t / 0.18
				x = PLAY_CX + s * lerpf(-102.0, 0.0, u)
				y = lerpf(36.0, 102.0, u)
			elif t < 0.82:
				var u := (t - 0.18) / 0.64
				x = PLAY_CX + s * sin(u * TAU) * 64.0
				y = 102.0 + sin(u * TAU * 2.0) * 34.0
			else:
				var u := (t - 0.82) / 0.18
				x = PLAY_CX + s * lerpf(0.0, 104.0, u)
				y = lerpf(102.0, 36.0, u)
		3:
			# High-to-low corkscrew double-spiral (enters y=-14, exits cleanly below y=254)
			x = PLAY_CX + s * cos(t * TAU * 2.0) * lerpf(62.0, 34.0, t)
			y = lerpf(-14.0, 254.0, t) + sin(t * TAU * 2.0) * 14.0
		4:
			# Symmetrical twin crossover (enters top y=-14, crosses center twice, exits cleanly out top y=-14)
			x = PLAY_CX + s * cos(t * TAU) * 74.0
			y = lerpf(-14.0, 178.0, sin(t * PI))
		_:
			# Bottom-up fountain sweep (enters low side, arcs to top, loops through center, exits top)
			x = PLAY_CX + s * lerpf(-102.0, 102.0, t) + s * sin(t * TAU) * 24.0
			y = 166.0 - sin(t * PI) * 132.0 + cos(t * TAU * 2.0) * 12.0
	return Vector2(x, y)


func _slot_pos(row: int, col: int) -> Vector2:
	var breathe := 1.0 + sin(_form_phase) * 0.05
	var sway := sin(_form_phase * 0.65) * 6.0
	var cx := PLAY_CX + (float(col) - 4.5) * 15.0 * breathe + sway
	var cy := 22.0 + float(row) * 15.0
	return Vector2(cx, cy)


func _process(delta: float) -> void:
	step_common_timers(delta)
	_update_stars(delta)
	_update_fx(delta)

	if _game_over:
		queue_redraw()
		return

	if _chal_tally_timer > 0.0:
		_chal_tally_timer -= delta
		if _chal_tally_timer <= 0.0:
			_start_stage(_stage + 1)
		queue_redraw()
		return

	if _stage_clear_timer > 0.0:
		_stage_clear_timer -= delta
		if _stage_clear_timer <= 0.0:
			_start_stage(_stage + 1)
		queue_redraw()
		return

	_form_phase += delta * 2.1
	_update_player(delta)
	_update_capture_and_rescue(delta)
	_update_shots(delta)
	_update_enemies(delta)
	_update_enemy_bullets(delta)

	# Check stage completion
	if _enemies.is_empty() and not _capture_active and not _rescue_active:
		if _is_challenging:
			var bonus := _chal_hits * 100
			if _chal_hits >= _chal_total:
				bonus = 10000
				if sfx:
					sfx.play("xg_perfect", 0.0, 0.0)
			elif sfx:
				sfx.play("xg_stage", 0.0, 0.0)
			_add_score_check_1up(bonus)
			_chal_tally_timer = 2.8
		else:
			_stage_clear_timer = 1.25

	queue_redraw()


func _update_stars(delta: float) -> void:
	for s in _stars:
		var ny: float = float(s["y"]) + float(s["spd"]) * delta
		if ny > 240.0:
			ny -= 240.0
			s["x"] = randf_range(PLAY_LEFT + 3.0, PLAY_RIGHT - 3.0)
		s["y"] = ny


func _update_player(delta: float) -> void:
	if _capture_active:
		return

	if not _player_alive:
		_respawn_timer -= delta
		if _respawn_timer <= 0.0 and _ebullets.is_empty():
			_player_alive = true
			_px = 160.0
			_invuln_timer = 2.0
		return

	if _invuln_timer > 0.0:
		_invuln_timer = maxf(0.0, _invuln_timer - delta)

	var dir := Input.get_axis("arcade_left", "arcade_right")
	var raw_x := ArcadeManager.get_left_stick().x
	if absf(raw_x) > 0.14:
		var mag := (absf(raw_x) - 0.14) / 0.86
		dir = clampf(dir + signf(raw_x) * pow(clampf(mag, 0.0, 1.0), 1.6), -1.0, 1.0)

	if absf(dir) > 0.02:
		mark_acted()
		var margin := 16.0 if _dual_fighter else 9.0
		_px = clampf(_px + dir * PLAYER_SPEED * delta, PLAY_LEFT + margin, PLAY_RIGHT - margin)

	_fire_cd = maxf(0.0, _fire_cd - delta)
	var max_shots := 4 if _dual_fighter else 2
	var wants_fire := Input.is_action_just_pressed("arcade_a") or (Input.is_action_pressed("arcade_a") and _fire_cd <= 0.0)
	if wants_fire and _fire_cd <= 0.0 and _shots.size() < max_shots:
		mark_acted()
		_fire_cd = 0.14
		if _dual_fighter:
			_shots.append({"pos": Vector2(_px - 7.0, PLAYER_Y - 7.0)})
			_shots.append({"pos": Vector2(_px + 7.0, PLAYER_Y - 7.0)})
		else:
			_shots.append({"pos": Vector2(_px, PLAYER_Y - 7.0)})
		if sfx:
			sfx.play("xg_shoot", 0.0, -3.0)


func _update_capture_and_rescue(delta: float) -> void:
	if _capture_active:
		_capture_t += delta
		var boss := _find_enemy_by_id(_capture_boss_id)
		var target := Vector2(_px, 120.0)
		if not boss.is_empty():
			target = Vector2(boss["pos"]) + Vector2(0.0, -12.0)
		_capture_pos = _capture_pos.move_toward(target, 78.0 * delta)
		if _capture_t >= 1.55 or _capture_pos.distance_to(target) < 3.0:
			_capture_active = false
			if not boss.is_empty():
				boss["has_captive"] = true
				boss["state"] = ST_RETURN
			_capture_boss_id = -1
			_lives -= 1
			_dual_fighter = false
			_player_alive = false
			if _lives <= 0:
				trigger_game_over(GAME_ID)
			else:
				_respawn_timer = 1.0

	if _rescue_active:
		_rescue_t += delta
		var dock_target := Vector2(_px + 14.0, PLAYER_Y)
		_rescue_pos = _rescue_pos.move_toward(dock_target, 125.0 * delta)
		if _rescue_pos.distance_to(dock_target) < 4.0 or _rescue_t > 2.2:
			_rescue_active = false
			_dual_fighter = true
			_px = clampf(_px, PLAY_LEFT + 16.0, PLAY_RIGHT - 16.0)
			_popups.append({"pos": Vector2(_px, PLAYER_Y - 14.0), "text": "DUAL!", "col": P8.YELLOW, "age": 0.0})


func _update_shots(delta: float) -> void:
	for i in range(_shots.size() - 1, -1, -1):
		var s: Dictionary = _shots[i]
		var sp: Vector2 = Vector2(s["pos"]) + Vector2(0.0, -SHOT_SPEED * delta)
		s["pos"] = sp
		if sp.y < 2.0:
			_shots.remove_at(i)
			continue

		var hit := false
		for ei in range(_enemies.size() - 1, -1, -1):
			var e: Dictionary = _enemies[ei]
			if int(e["state"]) == ST_WAIT:
				continue
			var ep: Vector2 = e["pos"]
			var rad := 8.5 if int(e["type"]) == E_BOSS else 7.0
			if sp.distance_to(ep) <= rad:
				hit = true
				_damage_enemy(ei)
				break
			# If Boss is carrying a captive ship above it, hitting the captive destroys it!
			if bool(e["has_captive"]) and sp.distance_to(ep + Vector2(0.0, -12.0)) <= 6.5:
				hit = true
				e["has_captive"] = false
				_spawn_sparks(ep + Vector2(0.0, -12.0), P8.RED, 12)
				if sfx:
					sfx.play("xg_pop", 0.0, -2.0)
				break
		if hit:
			_shots.remove_at(i)


func _damage_enemy(idx: int) -> void:
	var e: Dictionary = _enemies[idx]
	e["hp"] = int(e["hp"]) - 1
	var ep: Vector2 = e["pos"]
	if int(e["hp"]) > 0:
		_spawn_sparks(ep, P8.BLUE, 8)
		if sfx:
			sfx.play("xg_hit_boss", 0.0, -1.0)
		return

	var etype: int = int(e["type"])
	var st: int = int(e["state"])
	var diving := (st == ST_DIVE or st == ST_BEAM or st == ST_ENTER)
	var pts := 100 if _is_challenging else 50
	if not _is_challenging:
		match etype:
			E_BEE:
				pts = 100 if diving else 50
			E_BUTTERFLY:
				pts = 160 if diving else 80
			E_BOSS:
				if diving:
					var esc: int = int(e.get("escort_count", 0))
					pts = 1600 if esc >= 2 else (800 if esc == 1 else 400)
				else:
					pts = 150
	else:
		_chal_hits += 1

	_add_score_check_1up(pts)
	if pts >= 400:
		_popups.append({"pos": ep, "text": "%d" % pts, "col": P8.YELLOW, "age": 0.0})

	# Rescue captured fighter if Boss is destroyed while diving or beaming!
	if bool(e["has_captive"]):
		if diving and _player_alive and not _dual_fighter:
			_rescue_active = true
			_rescue_pos = ep + Vector2(0.0, -12.0)
			_rescue_t = 0.0
			if sfx:
				sfx.play("xg_rescue", 0.0, 0.0)
		else:
			_spawn_sparks(ep + Vector2(0.0, -12.0), P8.RED, 12)

	var spark_col: Color = P8.GREEN if etype == E_BOSS else (P8.PINK if etype == E_BUTTERFLY else P8.YELLOW)
	_spawn_sparks(ep, spark_col, 12 if etype == E_BOSS else 8)
	if sfx:
		if etype == E_BOSS:
			sfx.play("xg_kill_boss", 0.0, 0.0)
		elif etype == E_BUTTERFLY:
			sfx.play("xg_kill_fly", 0.0, -2.0)
		else:
			sfx.play("xg_kill_bee", 0.0, -3.0)
		sfx.play("xg_pop", 0.0, -4.0)

	_enemies.remove_at(idx)


func _update_enemies(delta: float) -> void:
	var any_in_form := false
	var any_beaming := false
	for e in _enemies:
		var st: int = int(e["state"])
		if st == ST_FORM:
			any_in_form = true
		elif st == ST_BEAM:
			any_beaming = true

	# In Challenging Stage, if all active ships are cleared early, advance next wave cleanly to 0.35s
	if _is_challenging and not _enemies.is_empty():
		var any_flying := false
		var min_wait := 999.0
		for e in _enemies:
			if int(e["state"]) != ST_WAIT:
				any_flying = true
				break
			min_wait = minf(min_wait, float(e["delay"]))
		if not any_flying and min_wait > 0.35:
			var shift := min_wait - 0.35
			for e in _enemies:
				e["delay"] = float(e["delay"]) - shift

	# Trigger diving attack runs on standard stages
	if not _is_challenging and any_in_form and not _capture_active:
		_dive_timer -= delta
		if _dive_timer <= 0.0:
			_launch_dive_squadron(not any_beaming)
			_dive_timer = maxf(0.85, 2.35 - float(_stage - 1) * 0.14)

	for i in range(_enemies.size() - 1, -1, -1):
		var e: Dictionary = _enemies[i]
		var st: int = int(e["state"])
		var prev_pos: Vector2 = e["pos"]

		match st:
			ST_WAIT:
				e["delay"] = float(e["delay"]) - delta
				if float(e["delay"]) <= 0.0:
					e["state"] = ST_CHALLENGE if _is_challenging else ST_ENTER
					e["t"] = 0.0
			ST_ENTER:
				e["t"] = float(e["t"]) + delta / float(e["dur"])
				var t := clampf(float(e["t"]), 0.0, 1.0)
				var dst := _slot_pos(int(e["row"]), int(e["col"]))
				var p0: Vector2 = e["start"]
				var p1: Vector2 = e["ctrl"]
				var p := p0.lerp(p1, t).lerp(p1.lerp(dst, t), t)
				e["pos"] = p
				if t >= 1.0:
					e["state"] = ST_FORM
					e["pos"] = dst
			ST_FORM:
				e["pos"] = _slot_pos(int(e["row"]), int(e["col"]))
			ST_DIVE:
				e["t"] = float(e["t"]) + delta
				var dive_t: float = float(e["t"])
				var loop_dur := 0.45
				var loop_r := 13.0
				var lside: float = float(e.get("loop_side", 1.0))
				var dstart: Vector2 = e.get("dive_start", prev_pos)
				if dive_t < loop_dur:
					# Authentic Galaga upward peel-off telegraph loop (100% continuous from formation slot!)
					var ang := (dive_t / loop_dur) * PI
					var lx := dstart.x + lside * loop_r * (1.0 - cos(ang))
					var ly := dstart.y - loop_r * sin(ang)
					e["pos"] = Vector2(clampf(lx, PLAY_LEFT + 8.0, PLAY_RIGHT - 8.0), maxf(ly, 8.0))
				else:
					var sub_t := dive_t - loop_dur
					var loop_end_x := clampf(dstart.x + lside * loop_r * 2.0, PLAY_LEFT + 8.0, PLAY_RIGHT - 8.0)
					var spd := minf(92.0 + float(_stage - 1) * 8.0, 152.0)
					var ny: float = dstart.y + sub_t * spd
					var base_x := lerpf(loop_end_x, float(e["dive_x0"]), minf(sub_t * 0.85, 1.0))
					var nx := base_x + sin(sub_t * float(e["dive_freq"])) * float(e["dive_amp"])
					nx = clampf(nx, PLAY_LEFT + 10.0, PLAY_RIGHT - 10.0)
					e["pos"] = Vector2(nx, ny)
					# Fire aimed plasma bolt mid-dive
					e["shot_cd"] = float(e["shot_cd"]) - delta
					if float(e["shot_cd"]) <= 0.0 and ny > 48.0 and ny < 168.0 and _player_alive:
						e["shot_cd"] = maxf(0.55, 1.05 - float(_stage - 1) * 0.06)
						_fire_enemy_bolt(Vector2(nx, ny))
					if ny > 248.0:
						e["pos"] = Vector2(nx, 4.0)
						e["state"] = ST_RETURN
			ST_BEAM:
				# Stage 2+ Commander Boss descends to y=148 and fires Tractor Beam!
				var bp: Vector2 = e["pos"]
				if bp.y < 146.0:
					bp = bp.move_toward(Vector2(clampf(_px, PLAY_LEFT + 22.0, PLAY_RIGHT - 22.0), 146.0), 96.0 * delta)
					e["pos"] = bp
				else:
					e["beam_t"] = float(e["beam_t"]) + delta
					e["beam_sfx"] = float(e["beam_sfx"]) - delta
					if float(e["beam_sfx"]) <= 0.0:
						e["beam_sfx"] = 0.24
						if sfx:
							sfx.play("xg_beam", 0.0, -4.0)
					# Check if player enters active Tractor Beam cone
					if _player_alive and not _dual_fighter and _invuln_timer <= 0.0 and float(e["beam_t"]) > 0.35 and absf(_px - bp.x) <= 15.0:
						_capture_active = true
						_capture_boss_id = int(e["id"])
						_capture_pos = Vector2(_px, PLAYER_Y)
						_capture_t = 0.0
						if sfx:
							sfx.play("xg_capture", 0.0, 0.0)
					if float(e["beam_t"]) >= 2.5 and not _capture_active:
						e["state"] = ST_RETURN
			ST_RETURN:
				var dst := _slot_pos(int(e["row"]), int(e["col"]))
				var np: Vector2 = prev_pos.move_toward(dst, 118.0 * delta)
				e["pos"] = np
				if np.distance_to(dst) < 2.5:
					e["pos"] = dst
					e["state"] = ST_FORM
			ST_CHALLENGE:
				e["t"] = float(e["t"]) + delta / float(e["dur"])
				var t: float = float(e["t"])
				if t >= 1.0:
					_enemies.remove_at(i)
					continue
				e["pos"] = _eval_challenge_path(int(e["chal_pat"]), t, bool(e["chal_mirror"]))

		# Check collision with player fighter
		if _player_alive and _invuln_timer <= 0.0 and not _capture_active and int(e["state"]) != ST_WAIT:
			if _hits_player(Vector2(e["pos"]), 8.0):
				_spawn_sparks(Vector2(e["pos"]), P8.ORANGE, 10)
				_enemies.remove_at(i)
				_hit_player()


func _launch_dive_squadron(allow_beam: bool) -> void:
	var form_enemies: Array[Dictionary] = []
	for e in _enemies:
		if int(e["state"]) == ST_FORM:
			form_enemies.append(e)
	if form_enemies.is_empty():
		return

	# Check if any Boss can do a Stage 2+ Tractor Beam run!
	var any_captive := false
	for e in _enemies:
		if bool(e["has_captive"]):
			any_captive = true
	if allow_beam and _stage >= 2 and not _dual_fighter and not any_captive and randf() < 0.35:
		for e in form_enemies:
			if int(e["type"]) == E_BOSS:
				e["state"] = ST_BEAM
				e["beam_t"] = 0.0
				e["beam_sfx"] = 0.0
				if sfx:
					sfx.play("xg_dive", 0.0, -3.0)
				return

	var leader: Dictionary = form_enemies[randi() % form_enemies.size()]
	var divers: Array[Dictionary] = [leader]
	# If Boss dives, pull up to 2 nearby Butterflies as escorts!
	if int(leader["type"]) == E_BOSS:
		var escorts := 0
		for e in form_enemies:
			if int(e["type"]) == E_BUTTERFLY and escorts < 2:
				divers.append(e)
				escorts += 1
		leader["escort_count"] = escorts
	elif form_enemies.size() > 6 and randf() < 0.45:
		var wing: Dictionary = form_enemies[randi() % form_enemies.size()]
		if wing != leader:
			divers.append(wing)

	for d in divers:
		var dp: Vector2 = d["pos"]
		d["state"] = ST_DIVE
		d["t"] = 0.0
		d["dive_start"] = dp
		d["loop_side"] = -1.0 if dp.x > PLAY_CX else 1.0
		d["dive_x0"] = clampf(lerpf(dp.x, _px, 0.70), PLAY_LEFT + 22.0, PLAY_RIGHT - 22.0)
		d["dive_amp"] = randf_range(16.0, 30.0) * (1.0 if randi() % 2 == 0 else -1.0)
		d["dive_freq"] = randf_range(2.8, 4.2)
		d["shot_cd"] = randf_range(0.28, 0.65)
	if sfx:
		sfx.play("xg_dive", 0.0, -3.0)


func _fire_enemy_bolt(origin: Vector2) -> void:
	var target := Vector2(_px + randf_range(-12.0, 12.0), PLAYER_Y)
	var spd := minf(122.0 + float(_stage - 1) * 9.0, 178.0)
	var vel := (target - origin).normalized() * spd
	_ebullets.append({"pos": origin, "vel": vel, "age": 0.0})
	if sfx:
		sfx.play("xg_efire", 0.0, -5.0)


func _update_enemy_bullets(delta: float) -> void:
	for i in range(_ebullets.size() - 1, -1, -1):
		var b: Dictionary = _ebullets[i]
		b["age"] = float(b["age"]) + delta
		var bp: Vector2 = Vector2(b["pos"]) + Vector2(b["vel"]) * delta
		b["pos"] = bp
		if bp.y > 244.0 or bp.x < PLAY_LEFT - 6.0 or bp.x > PLAY_RIGHT + 6.0:
			_ebullets.remove_at(i)
			continue
		if _player_alive and _invuln_timer <= 0.0 and not _capture_active and _hits_player(bp, 5.5):
			_ebullets.remove_at(i)
			_hit_player()


func _hits_player(p: Vector2, rad: float) -> bool:
	if _dual_fighter:
		return p.distance_to(Vector2(_px - 7.0, PLAYER_Y)) <= rad or p.distance_to(Vector2(_px + 7.0, PLAYER_Y)) <= rad
	return p.distance_to(Vector2(_px, PLAYER_Y)) <= rad


func _hit_player() -> void:
	_shake = 0.75
	rumble(0.60, 0.80, 0.30)
	_spawn_sparks(Vector2(_px, PLAYER_Y), P8.WHITE, 14)
	_spawn_sparks(Vector2(_px, PLAYER_Y), P8.RED, 10)
	if sfx:
		sfx.play("xg_die", 0.0, -1.0)
		sfx.play("xg_die_boom", 0.0, -2.0)

	# In Dual Fighter mode, losing a wingman drops back to Single Fighter with brief invulnerability!
	if _dual_fighter:
		_dual_fighter = false
		_invuln_timer = 1.6
		return

	_player_alive = false
	_lives -= 1
	if _lives <= 0:
		trigger_game_over(GAME_ID)
	else:
		_respawn_timer = 1.35


func _add_score_check_1up(pts: int) -> void:
	add_score(pts)
	if _score >= _next_extra_life:
		_next_extra_life += EXTRA_LIFE_STEP
		_lives += 1
		_popups.append({"pos": Vector2(_px, PLAYER_Y - 14.0), "text": "1UP!", "col": P8.GREEN, "age": 0.0})
		if sfx:
			sfx.play("xg_1up", 0.0, 0.0)


func _find_enemy_by_id(eid: int) -> Dictionary:
	for e in _enemies:
		if int(e["id"]) == eid:
			return e
	return {}


func _spawn_sparks(pos: Vector2, col: Color, count: int) -> void:
	for i in count:
		var ang := (float(i) / float(count)) * TAU + randf_range(-0.25, 0.25)
		var spd := randf_range(28.0, 88.0)
		_sparks.append({
			"pos": pos,
			"vel": Vector2.from_angle(ang) * spd,
			"col": col,
			"age": 0.0,
			"life": randf_range(0.20, 0.42),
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
		p["pos"] = Vector2(p["pos"]) + Vector2(0.0, -12.0 * delta)
		if float(p["age"]) >= 0.95:
			_popups.remove_at(i)


# --- Rendering (Strict 320x240 PICO-8, zero alpha!) ---

func _draw() -> void:
	draw_rect(Rect2(0, 0, 320, 240), P8.BLACK, true)
	apply_shake_transform(3.5)

	# Scrolling multi-layer twinkling starfield (inside 3:4 vertical playfield)
	for s in _stars:
		var blink := int(floorf(_anim_time * 4.0 + float(s["phase"]))) % 6 == 0
		if not blink:
			draw_rect(Rect2(floorf(float(s["x"])), floorf(float(s["y"])), 1, 1), s["col"], true)

	# Tractor beams (drawn beneath bosses)
	for e in _enemies:
		if int(e["state"]) == ST_BEAM and Vector2(e["pos"]).y >= 144.0:
			_draw_tractor_beam(Vector2(e["pos"]), float(e["beam_t"]))

	# Enemies (+ captured fighter perched above Boss!)
	var wing_frame := int(floorf(_anim_time * 5.0)) % 2
	for e in _enemies:
		if int(e["state"]) == ST_WAIT:
			continue
		var ep := Vector2(floorf(Vector2(e["pos"]).x), floorf(Vector2(e["pos"]).y))
		match int(e["type"]):
			E_BOSS:
				_draw_boss(ep, int(e["hp"]), wing_frame)
			E_BUTTERFLY:
				_draw_butterfly(ep, wing_frame)
			_:
				_draw_bee(ep, wing_frame)
		if bool(e["has_captive"]):
			_draw_fighter(ep.x, ep.y - 12.0, true)

	# Active Capture / Rescue fighter in transit
	if _capture_active:
		_draw_fighter(floorf(_capture_pos.x), floorf(_capture_pos.y), true)
	if _rescue_active:
		_draw_fighter(floorf(_rescue_pos.x), floorf(_rescue_pos.y), false)

	# Player shots (crisp yellow/white streaks)
	for s in _shots:
		var sp := Vector2(floorf(Vector2(s["pos"]).x), floorf(Vector2(s["pos"]).y))
		draw_rect(Rect2(sp.x - 1, sp.y - 4, 2, 6), P8.YELLOW, true)
		draw_rect(Rect2(sp.x - 1, sp.y - 4, 2, 2), P8.WHITE, true)

	# Enemy plasma bolts (vivid pulsing green/pink diamond — distinct from player shots!)
	for b in _ebullets:
		var bp := Vector2(floorf(Vector2(b["pos"]).x), floorf(Vector2(b["pos"]).y))
		var pulse := int(floorf(float(b["age"]) * 18.0)) % 2 == 0
		var outer := P8.GREEN if pulse else P8.PINK
		draw_rect(Rect2(bp.x - 2, bp.y, 5, 1), outer, true)
		draw_rect(Rect2(bp.x, bp.y - 2, 1, 5), outer, true)
		draw_rect(Rect2(bp.x - 1, bp.y - 1, 3, 3), outer, true)
		draw_rect(Rect2(bp.x, bp.y, 1, 1), P8.WHITE, true)

	# Player Starfighter (Single or Dual Fighter!)
	if _player_alive and not _capture_active and (_invuln_timer <= 0.0 or int(_anim_time * 16.0) % 2 == 0):
		var px := floorf(_px)
		if _dual_fighter:
			_draw_fighter(px - 7.0, PLAYER_Y, false)
			_draw_fighter(px + 7.0, PLAYER_Y, false)
		else:
			_draw_fighter(px, PLAYER_Y, false)

	# Sparks & Floating Score Popups
	for spk in _sparks:
		var p: Vector2 = spk["pos"]
		var sz := 2.0 if float(spk["age"]) < float(spk["life"]) * 0.5 else 1.0
		draw_rect(Rect2(floorf(p.x), floorf(p.y), sz, sz), spk["col"], true)
	for pop in _popups:
		var pp: Vector2 = pop["pos"]
		draw_string(SILKSCREEN, Vector2(floorf(pp.x - 20.0), floorf(pp.y)), str(pop["text"]), HORIZONTAL_ALIGNMENT_CENTER, 40.0, 8, pop["col"])

	# Classic Vertical 3:4 Arcade Side Bezels (masking entry/exit outside 70..250 + side HUD)
	_draw_side_bezels()

	# Challenging Stage Results Box
	if _chal_tally_timer > 0.0 and not _game_over:
		var box := Rect2(78, 86, 164, 54)
		draw_rect(box, P8.BLACK, true)
		draw_rect(box, P8.YELLOW, false, 1.0)
		var perfect := _chal_hits >= _chal_total
		draw_string(SILKSCREEN, Vector2(78, 102), "PERFECT!" if perfect else "CHALLENGE DONE", HORIZONTAL_ALIGNMENT_CENTER, 164.0, 8, P8.YELLOW if perfect else P8.WHITE)
		draw_string(SILKSCREEN, Vector2(78, 118), "HITS  %d / %d" % [_chal_hits, _chal_total], HORIZONTAL_ALIGNMENT_CENTER, 164.0, 8, P8.BLUE)
		var bonus := 10000 if perfect else _chal_hits * 100
		draw_string(SILKSCREEN, Vector2(78, 132), "BONUS +%d" % bonus, HORIZONTAL_ALIGNMENT_CENTER, 164.0, 8, P8.GREEN)
	else:
		draw_boxed_banner(104.0, P8.YELLOW if _is_challenging else P8.WHITE, P8.YELLOW if _is_challenging else P8.WHITE)

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_side_bezels() -> void:
	# Left & Right 70px vertical cabinet bezels framing the true 3:4 (180x240) playfield
	draw_rect(Rect2(0, 0, PLAY_LEFT, 240), P8.BLACK, true)
	draw_rect(Rect2(PLAY_RIGHT, 0, 320.0 - PLAY_RIGHT, 240), P8.BLACK, true)
	# Crisp retro cabinet racing trim on far outer edges + inner playfield borders
	draw_rect(Rect2(0, 0, 2, 240), P8.RED, true)
	draw_rect(Rect2(2, 0, 1, 240), P8.ORANGE, true)
	draw_rect(Rect2(318, 0, 2, 240), P8.RED, true)
	draw_rect(Rect2(317, 0, 1, 240), P8.ORANGE, true)
	draw_rect(Rect2(PLAY_LEFT - 1, 0, 1, 240), P8.DARK_BLUE, true)
	draw_rect(Rect2(PLAY_RIGHT, 0, 1, 240), P8.DARK_BLUE, true)

	# --- Left Bezel: SCORE / HI / LIVES ---
	draw_string(SILKSCREEN, Vector2(6, 20), "SCORE", HORIZONTAL_ALIGNMENT_LEFT, 60.0, 8, P8.RED)
	draw_string(SILKSCREEN, Vector2(6, 32), "%06d" % _score, HORIZONTAL_ALIGNMENT_LEFT, 60.0, 8, P8.WHITE)
	draw_string(SILKSCREEN, Vector2(6, 52), "HI", HORIZONTAL_ALIGNMENT_LEFT, 60.0, 8, P8.INDIGO)
	draw_string(SILKSCREEN, Vector2(6, 64), "%06d" % _best, HORIZONTAL_ALIGNMENT_LEFT, 60.0, 8, P8.LIGHT_GRAY)

	draw_string(SILKSCREEN, Vector2(6, 198), "SHIPS", HORIZONTAL_ALIGNMENT_LEFT, 60.0, 8, P8.BLUE)
	for i in mini(maxi(_lives - 1, 0), 5):
		var lx := 8.0 + float(i) * 11.0
		draw_rect(Rect2(lx + 3, 206, 2, 6), P8.WHITE, true)
		draw_rect(Rect2(lx + 1, 209, 6, 3), P8.WHITE, true)
		draw_rect(Rect2(lx, 210, 2, 2), P8.BLUE, true)
		draw_rect(Rect2(lx + 6, 210, 2, 2), P8.BLUE, true)
		draw_rect(Rect2(lx + 3, 208, 2, 2), P8.RED, true)

	# --- Right Bezel: ZALAXA Title / STAGE / DUAL / Stage Flags ---
	draw_string(SILKSCREEN, Vector2(PLAY_RIGHT + 6, 20), "ZALAXA", HORIZONTAL_ALIGNMENT_LEFT, 60.0, 8, P8.BLUE)
	draw_string(SILKSCREEN, Vector2(PLAY_RIGHT + 6, 40), "STAGE", HORIZONTAL_ALIGNMENT_LEFT, 60.0, 8, P8.YELLOW if _is_challenging else P8.LIGHT_GRAY)
	draw_string(SILKSCREEN, Vector2(PLAY_RIGHT + 6, 52), "%02d" % _stage, HORIZONTAL_ALIGNMENT_LEFT, 60.0, 8, P8.WHITE)

	if _dual_fighter:
		var blink := int(floorf(_anim_time * 8.0)) % 2 == 0
		draw_rect(Rect2(PLAY_RIGHT + 6, 72, 54, 14), P8.DARK_BLUE, true)
		draw_rect(Rect2(PLAY_RIGHT + 6, 72, 54, 14), P8.YELLOW if blink else P8.WHITE, false, 1.0)
		draw_string(SILKSCREEN, Vector2(PLAY_RIGHT + 6, 82), "DUAL!", HORIZONTAL_ALIGNMENT_CENTER, 54.0, 8, P8.YELLOW)

	# Classic Galaga stage pennant flags at bottom-right
	var tens := int(float(_stage) / 10.0)
	var ones := _stage % 10
	var fx := PLAY_RIGHT + 8.0
	var fy := 206.0
	for _t in mini(tens, 4):
		draw_rect(Rect2(fx, fy, 1, 9), P8.WHITE, true)
		draw_rect(Rect2(fx + 1, fy, 6, 5), P8.RED, true)
		draw_rect(Rect2(fx + 2, fy + 1, 3, 3), P8.YELLOW, true)
		fx += 10.0
	for _o in mini(ones, 5):
		if fx > 306.0:
			fx = PLAY_RIGHT + 8.0
			fy += 12.0
		draw_rect(Rect2(fx, fy, 1, 8), P8.WHITE, true)
		draw_rect(Rect2(fx + 1, fy, 5, 4), P8.YELLOW, true)
		draw_rect(Rect2(fx + 1, fy + 2, 4, 2), P8.RED, true)
		fx += 8.0


func _draw_fighter(x: float, y: float, captive: bool) -> void:
	var hull := P8.RED if captive else P8.WHITE
	var wing := P8.ORANGE if captive else P8.BLUE
	var core := P8.YELLOW if captive else P8.RED
	# Nose & central fuselage
	draw_rect(Rect2(x - 1, y - 5, 2, 10), hull, true)
	draw_rect(Rect2(x - 3, y - 2, 6, 6), hull, true)
	# Twin swept wings + wingtip blasters
	draw_rect(Rect2(x - 5, y, 10, 4), hull, true)
	draw_rect(Rect2(x - 6, y + 1, 2, 4), wing, true)
	draw_rect(Rect2(x + 4, y + 1, 2, 4), wing, true)
	draw_rect(Rect2(x - 5, y - 1, 1, 2), P8.YELLOW, true)
	draw_rect(Rect2(x + 4, y - 1, 1, 2), P8.YELLOW, true)
	# Cockpit & flickering thruster
	draw_rect(Rect2(x - 1, y - 1, 2, 2), core, true)
	if not captive and int(floorf(_anim_time * 20.0)) % 2 == 0:
		draw_rect(Rect2(x - 1, y + 5, 2, 2), P8.ORANGE, true)


func _draw_boss(p: Vector2, hp: int, frame: int) -> void:
	var body := P8.GREEN if hp >= 2 else P8.BLUE
	var crown := P8.YELLOW if hp >= 2 else P8.PINK
	var wy := -1.0 if frame == 0 else 1.0
	draw_rect(Rect2(p.x - 4, p.y - 5, 8, 2), crown, true)
	draw_rect(Rect2(p.x - 6, p.y - 3, 12, 5), body, true)
	draw_rect(Rect2(p.x - 8, p.y - 1 + wy, 3, 4), body, true)
	draw_rect(Rect2(p.x + 5, p.y - 1 + wy, 3, 4), body, true)
	draw_rect(Rect2(p.x - 3, p.y - 1, 2, 2), P8.RED, true)
	draw_rect(Rect2(p.x + 1, p.y - 1, 2, 2), P8.RED, true)
	draw_rect(Rect2(p.x - 2, p.y + 2, 4, 2), crown, true)


func _draw_butterfly(p: Vector2, frame: int) -> void:
	var spread := 1.0 if frame == 0 else 0.0
	draw_rect(Rect2(p.x - 5 - spread, p.y - 3, 4, 5), P8.RED, true)
	draw_rect(Rect2(p.x + 1 + spread, p.y - 3, 4, 5), P8.RED, true)
	draw_rect(Rect2(p.x - 4 - spread, p.y - 2, 2, 2), P8.PINK, true)
	draw_rect(Rect2(p.x + 2 + spread, p.y - 2, 2, 2), P8.PINK, true)
	draw_rect(Rect2(p.x - 1, p.y - 4, 2, 8), P8.ORANGE, true)
	draw_rect(Rect2(p.x - 2, p.y - 2, 4, 2), P8.WHITE, true)


func _draw_bee(p: Vector2, frame: int) -> void:
	var wy := -1.0 if frame == 0 else 1.0
	draw_rect(Rect2(p.x - 5, p.y - 2 + wy, 3, 3), P8.BLUE, true)
	draw_rect(Rect2(p.x + 2, p.y - 2 + wy, 3, 3), P8.BLUE, true)
	draw_rect(Rect2(p.x - 2, p.y - 3, 4, 6), P8.YELLOW, true)
	draw_rect(Rect2(p.x - 2, p.y, 4, 1), P8.RED, true)
	draw_rect(Rect2(p.x - 1, p.y - 2, 2, 1), P8.WHITE, true)


func _draw_tractor_beam(boss_pos: Vector2, t: float) -> void:
	# Expanding pulsing concentric PICO-8 pixel rings directly beneath Boss
	var rings := 7
	var step := int(floorf(t * 16.0))
	for r in rings:
		var ry := boss_pos.y + 8.0 + float(r) * 10.0
		if ry > 224.0:
			break
		var rw := 8.0 + float(r) * 4.5
		var col := P8.WHITE if (r + step) % 3 == 0 else (P8.BLUE if (r + step) % 3 == 1 else P8.DARK_BLUE)
		draw_rect(Rect2(floorf(boss_pos.x - rw), floorf(ry), floorf(rw * 2.0), 2), col, true)
