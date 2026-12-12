extends ArcadeWorld
## Ping (1972 Atari Pong tribute)
## Strict 320x240 PICO-8 palette, C Major Pico-POKEY audio, 1P vs CPU (Easy/Normal/Hard) + 2P Local,
## curveball spin, timed Power Smash, rally scoring, and endless 1P set progression.

const GAME_ID := "ping"

const COURT_TOP := 28.0
const COURT_BOT := 234.0
const COURT_MID_Y := (COURT_TOP + COURT_BOT) * 0.5
const P1_X := 18.0
const P2_X := 302.0
const PAD_W := 5.0
const PAD_H := 32.0
const PAD_SPEED := 168.0
const BALL_R := 3.0
const WIN_SCORE := 7

const MODE_LABELS: Array[String] = [
	"1P VS CPU - EASY",
	"1P VS CPU - NORMAL",
	"1P VS CPU - HARD",
	"2P LOCAL VERSUS",
]

const STAGE_TRIMS: Array[Color] = [
	P8.BLUE, P8.GREEN, P8.ORANGE, P8.PINK, P8.YELLOW,
]

# Mode state: 0 = Easy, 1 = Normal, 2 = Hard, 3 = 2P Local
var _in_menu := true
var _menu_idx := 1
var _menu_stick_dir := 0
var _menu_input_lock := 0.0
var _mode := 1

var _p1_pts := 0
var _p2_pts := 0
var _p1_y := COURT_MID_Y
var _p2_y := COURT_MID_Y
var _p1_vy := 0.0
var _p2_vy := 0.0
var _p1_smash_cd := 0.0
var _p1_smash_win := 0.0
var _p2_smash_cd := 0.0
var _p2_smash_win := 0.0

var _ball_pos := Vector2(160.0, COURT_MID_Y)
var _ball_vel := Vector2.ZERO
var _ball_spin := 0.0
var _ball_smashed := false
var _ball_trail: Array[Vector2] = []
var _rally := 0

var _serve_timer := 0.0
var _serve_dir := 1
var _hitstop := 0.0
var _match_over_timer := 0.0
var _match_winner := 0 # 1 = P1, 2 = P2
var _is_game_over := false

# CPU AI state
var _cpu_target_y := COURT_MID_Y
var _cpu_err := 0.0
var _cpu_rethink := 0.0

var _sparks: Array[Dictionary] = []
var _popups: Array[Dictionary] = []


func start_new_game() -> void:
	begin_session(GAME_ID, 1)
	_init_sfx()
	_in_menu = true
	_menu_idx = 1
	_menu_stick_dir = 0
	_menu_input_lock = 0.28
	_p1_pts = 0
	_p2_pts = 0
	_p1_y = COURT_MID_Y
	_p2_y = COURT_MID_Y
	_ball_pos = Vector2(160.0, COURT_MID_Y)
	_ball_vel = Vector2.ZERO
	_ball_trail.clear()
	_sparks.clear()
	_popups.clear()
	_match_over_timer = 0.0
	_match_winner = 0
	_is_game_over = false
	queue_redraw()


func debug_jump_stage(delta: int = 1) -> void:
	_stage = maxi(1, _stage + delta)
	if not _in_menu:
		_start_set(_stage)


func _init_sfx() -> void:
	if sfx == null:
		return
	# C Major (C4 = 261.63 Hz)
	var sc := RetroSFX.build_scale(261.63, RetroSFX.SCALE_MAJOR)
	var c4: float = sc[0]; var e4: float = sc[2]; var g4: float = sc[4]
	var c5: float = sc[7]; var e5: float = c5 * 1.2599; var g5: float = c5 * 1.4983; var c6: float = c5 * 2.0
	var T := -1.0

	sfx.add_sweep("pg_p1", 0.055, c5, c5, 0.28, "pulse25", 0.05)
	sfx.add_sweep("pg_p2", 0.055, g4, g4, 0.28, "pulse25", 0.05)
	sfx.add_sweep("pg_wall", 0.04, e4, e4, 0.20, "square", 0.05)
	sfx.add_arpeggio("pg_smash", [c5, e5, g5, c6], 0.025, 0.30, "pulse25")
	sfx.add_arpeggio("pg_score", [c5, e5, g5], 0.045, 0.26, "square")
	sfx.add_arpeggio("pg_miss", [g4, e4, c4], 0.06, 0.28, "square")
	sfx.add_sweep("pg_menu", 0.035, g4, c5, 0.18, "pulse25", 0.05)
	sfx.add_jingle(
		"pg_win",
		[c5, e5, g5, c6, T, g5, c6, T, T],
		[c4, 0.0, g4, c5, T, e4, c4, T, T],
		0.07, 0.28
	)


func _start_set(stage_num: int) -> void:
	_stage = stage_num
	_p1_pts = 0
	_p2_pts = 0
	_p1_y = COURT_MID_Y
	_p2_y = COURT_MID_Y
	_match_over_timer = 0.0
	_match_winner = 0
	_sparks.clear()
	_popups.clear()
	_reset_serve(1 if randf() < 0.5 else -1)
	if _mode < 3:
		show_banner("SET %d" % _stage, 1.2)
	else:
		show_banner("2P VERSUS!", 1.2)


func _reset_serve(dir: int) -> void:
	_ball_pos = Vector2(160.0, COURT_MID_Y)
	_ball_vel = Vector2.ZERO
	_ball_spin = 0.0
	_ball_smashed = false
	_ball_trail.clear()
	_rally = 0
	_serve_dir = dir
	_serve_timer = 0.85
	_cpu_target_y = COURT_MID_Y
	_cpu_err = 0.0


func _process(delta: float) -> void:
	step_common_timers(delta)
	_step_particles(delta)

	if _is_game_over:
		queue_redraw()
		return

	if _in_menu:
		_step_menu(delta)
		queue_redraw()
		return

	if _match_over_timer > 0.0:
		_match_over_timer -= delta
		if _match_over_timer <= 0.0:
			if _mode < 3:
				if _match_winner == 1:
					_start_set(_stage + 1)
				else:
					_is_game_over = true
					trigger_game_over(GAME_ID)
			else:
				_in_menu = true
				_menu_input_lock = 0.25
		elif _mode == 3 and Input.is_action_just_pressed("arcade_a"):
			_start_set(1)
		queue_redraw()
		return

	if _hitstop > 0.0:
		_hitstop -= delta
		queue_redraw()
		return

	_step_paddles(delta)

	if _serve_timer > 0.0:
		_serve_timer -= delta
		if _serve_timer <= 0.0:
			var base_spd := 142.0 + float(_stage - 1) * 10.0
			var ang := randf_range(-0.42, 0.42)
			_ball_vel = Vector2(cos(ang) * float(_serve_dir), sin(ang)) * base_spd
		queue_redraw()
		return

	_step_ball(delta)
	queue_redraw()


func _step_menu(delta: float) -> void:
	if _menu_input_lock > 0.0:
		_menu_input_lock = maxf(0.0, _menu_input_lock - delta)

	var st_y := ArcadeManager.get_left_stick().y
	var cur_stick_dir := -1 if st_y < -0.45 else (1 if st_y > 0.45 else 0)
	var stick_up := cur_stick_dir == -1 and _menu_stick_dir != -1
	var stick_down := cur_stick_dir == 1 and _menu_stick_dir != 1
	_menu_stick_dir = cur_stick_dir

	if Input.is_action_just_pressed("arcade_up") or stick_up:
		_menu_idx = (_menu_idx - 1 + MODE_LABELS.size()) % MODE_LABELS.size()
		if sfx:
			sfx.play("pg_menu", 0.0, -5.0)
	elif Input.is_action_just_pressed("arcade_down") or stick_down:
		_menu_idx = (_menu_idx + 1) % MODE_LABELS.size()
		if sfx:
			sfx.play("pg_menu", 0.0, -5.0)
	elif _menu_input_lock <= 0.0 and Input.is_action_just_pressed("arcade_a"):
		mark_acted()
		_mode = _menu_idx
		_in_menu = false
		if sfx:
			sfx.play("pg_score", 0.0, -4.0)
		_start_set(1)


func _step_paddles(delta: float) -> void:
	var half_h := PAD_H * 0.5
	var min_y := COURT_TOP + half_h + 2.0
	var max_y := COURT_BOT - half_h - 2.0

	# Smash timers
	_p1_smash_cd = maxf(0.0, _p1_smash_cd - delta)
	_p1_smash_win = maxf(0.0, _p1_smash_win - delta)
	_p2_smash_cd = maxf(0.0, _p2_smash_cd - delta)
	_p2_smash_win = maxf(0.0, _p2_smash_win - delta)

	# Player 1 Input
	var pads := Input.get_connected_joypads()
	var p1_in := 0.0
	if _mode < 3:
		p1_in = Input.get_axis("arcade_up", "arcade_down")
		var st := ArcadeManager.get_left_stick()
		if absf(st.y) > 0.2:
			p1_in = st.y
		if Input.is_action_just_pressed("arcade_a") and _p1_smash_cd <= 0.0:
			mark_acted()
			_p1_smash_win = 0.16
			_p1_smash_cd = 0.45
	else:
		if Input.is_physical_key_pressed(KEY_W):
			p1_in -= 1.0
		if Input.is_physical_key_pressed(KEY_S):
			p1_in += 1.0
		var p1_smash := Input.is_physical_key_pressed(KEY_SPACE)
		if pads.size() >= 1:
			var j0 := pads[0]
			var jy := Input.get_joy_axis(j0, JOY_AXIS_LEFT_Y)
			if absf(jy) > 0.22:
				p1_in = jy
			if Input.is_joy_button_pressed(j0, JOY_BUTTON_DPAD_UP):
				p1_in = -1.0
			elif Input.is_joy_button_pressed(j0, JOY_BUTTON_DPAD_DOWN):
				p1_in = 1.0
			if Input.is_joy_button_pressed(j0, JOY_BUTTON_A):
				p1_smash = true
		if p1_smash and _p1_smash_cd <= 0.0:
			_p1_smash_win = 0.16
			_p1_smash_cd = 0.45

	if absf(p1_in) > 0.15:
		mark_acted()
	var old_p1 := _p1_y
	_p1_y = clampf(_p1_y + p1_in * PAD_SPEED * delta, min_y, max_y)
	_p1_vy = (_p1_y - old_p1) / maxf(delta, 0.001)

	# Player 2 (CPU or Local 2P — Keyboard UP/DOWN+Enter or Gamepad 2)
	var old_p2 := _p2_y
	if _mode == 3:
		var p2_in := 0.0
		if Input.is_physical_key_pressed(KEY_UP):
			p2_in -= 1.0
		if Input.is_physical_key_pressed(KEY_DOWN):
			p2_in += 1.0
		var p2_smash := Input.is_physical_key_pressed(KEY_ENTER)
		if pads.size() >= 2:
			var j1 := pads[1]
			var jy2 := Input.get_joy_axis(j1, JOY_AXIS_LEFT_Y)
			if absf(jy2) > 0.22:
				p2_in = jy2
			if Input.is_joy_button_pressed(j1, JOY_BUTTON_DPAD_UP):
				p2_in = -1.0
			elif Input.is_joy_button_pressed(j1, JOY_BUTTON_DPAD_DOWN):
				p2_in = 1.0
			if Input.is_joy_button_pressed(j1, JOY_BUTTON_A):
				p2_smash = true
		if p2_smash and _p2_smash_cd <= 0.0:
			_p2_smash_win = 0.16
			_p2_smash_cd = 0.45
		_p2_y = clampf(_p2_y + p2_in * PAD_SPEED * delta, min_y, max_y)
	else:
		# Reactive CPU AI with human-like reaction & slight aim error
		var cpu_spd := (105.0 if _mode == 0 else (138.0 if _mode == 1 else 166.0)) + float(_stage - 1) * 8.0
		var err_range := 16.0 if _mode == 0 else (9.0 if _mode == 1 else 4.0)
		_cpu_rethink -= delta
		if _cpu_rethink <= 0.0:
			_cpu_rethink = 0.18 if _mode == 0 else (0.11 if _mode == 1 else 0.06)
			_cpu_err = randf_range(-err_range, err_range)
		if _ball_vel.x > 0.0:
			_cpu_target_y = _ball_pos.y + _cpu_err
			# Hard CPU occasionally triggers a timed Power Smash as the ball arrives!
			if _mode == 2 and _p2_smash_cd <= 0.0 and _ball_pos.x > P2_X - 30.0 and absf(_ball_pos.y - _p2_y) <= PAD_H * 0.45:
				if randf() < 0.35:
					_p2_smash_win = 0.16
					_p2_smash_cd = 1.4
				else:
					_p2_smash_cd = 0.5
		else:
			_cpu_target_y = COURT_MID_Y + _cpu_err * 0.4
		_p2_y = clampf(move_toward(_p2_y, _cpu_target_y, cpu_spd * delta), min_y, max_y)
	_p2_vy = (_p2_y - old_p2) / maxf(delta, 0.001)


func _step_ball(delta: float) -> void:
	# Apply curveball spin (slower decay so heavy English visibly arcs across the court!)
	_ball_vel.y += _ball_spin * delta
	_ball_spin = move_toward(_ball_spin, 0.0, 45.0 * delta)
	_ball_pos += _ball_vel * delta

	_ball_trail.push_front(_ball_pos)
	if _ball_trail.size() > 7:
		_ball_trail.pop_back()

	# Top/bottom wall bounce
	if _ball_pos.y - BALL_R <= COURT_TOP:
		_ball_pos.y = COURT_TOP + BALL_R
		_ball_vel.y = absf(_ball_vel.y)
		if sfx:
			sfx.play("pg_wall", 0.0, -5.0)
	elif _ball_pos.y + BALL_R >= COURT_BOT:
		_ball_pos.y = COURT_BOT - BALL_R
		_ball_vel.y = -absf(_ball_vel.y)
		if sfx:
			sfx.play("pg_wall", 0.0, -5.0)

	var half_h := PAD_H * 0.5
	# Left Paddle (P1) collision
	if _ball_vel.x < 0.0 and _ball_pos.x - BALL_R <= P1_X + PAD_W * 0.5 and _ball_pos.x >= P1_X - PAD_W:
		if absf(_ball_pos.y - _p1_y) <= half_h + BALL_R + 1.0:
			_bounce_off_paddle(1, _p1_y, _p1_vy, _p1_smash_win > 0.0)
			_p1_smash_win = 0.0

	# Right Paddle (P2 / CPU) collision
	if _ball_vel.x > 0.0 and _ball_pos.x + BALL_R >= P2_X - PAD_W * 0.5 and _ball_pos.x <= P2_X + PAD_W:
		if absf(_ball_pos.y - _p2_y) <= half_h + BALL_R + 1.0:
			_bounce_off_paddle(-1, _p2_y, _p2_vy, _p2_smash_win > 0.0)
			_p2_smash_win = 0.0

	# Scoring checks
	if _ball_pos.x < -6.0:
		_award_point(2)
	elif _ball_pos.x > 326.0:
		_award_point(1)


func _bounce_off_paddle(dir_x: int, pad_y: float, pad_vy: float, smashed: bool) -> void:
	_rally += 1
	var offset := clampf((_ball_pos.y - pad_y) / (PAD_H * 0.5), -1.0, 1.0)
	var spd := minf(_ball_vel.length() + 7.5, 290.0)
	if smashed:
		spd = minf(spd * 1.24, 315.0)
		_ball_smashed = true
		_hitstop = 0.045
		_shake = 0.55
		_spawn_burst(_ball_pos, [P8.YELLOW, P8.WHITE, P8.ORANGE], 12, 68.0, 0.35)
		_spawn_popup(_ball_pos + Vector2(float(dir_x) * 14.0, -10.0), "SMASH!", P8.YELLOW)
		if sfx:
			sfx.play("pg_smash", 0.0, -2.0)
		rumble(0.4, 0.6, 0.12)
	else:
		_ball_smashed = false
		_spawn_burst(_ball_pos, [P8.WHITE, P8.BLUE if dir_x > 0 else P8.ORANGE], 6, 42.0, 0.22)
		if sfx:
			sfx.play("pg_p1" if dir_x > 0 else "pg_p2", 0.0, -4.0)
		rumble(0.15, 0.25, 0.05)

	var max_ang := 0.92
	var ang := offset * max_ang
	_ball_vel = Vector2(cos(ang) * float(dir_x), sin(ang)) * spd
	_ball_spin = clampf(pad_vy * 1.45, -260.0, 260.0)
	# Hard CPU puts variable English on returns — sometimes faking toward P1 then curving hard away!
	if dir_x < 0 and _mode == 2 and randf() < 0.68:
		var away_dir := -1.0 if _p1_y > COURT_MID_Y else 1.0
		var curve_mag := randf_range(150.0, 320.0)
		_ball_spin = away_dir * curve_mag
		# Slight fake-out angle opposite the curve so it bends sharply away mid-flight!
		if curve_mag > 220.0:
			var fake_ang := clampf(ang - away_dir * 0.28, -0.75, 0.75)
			_ball_vel = Vector2(cos(fake_ang) * float(dir_x), sin(fake_ang)) * spd
	_ball_pos.x = (P1_X + PAD_W * 0.5 + BALL_R + 0.5) if dir_x > 0 else (P2_X - PAD_W * 0.5 - BALL_R - 0.5)

	# 1P Rally Score Bonus
	if _mode < 3 and dir_x > 0:
		var pts := 10 * mini(_rally, 10)
		add_score(pts)


func _award_point(scorer: int) -> void:
	_shake = 0.65
	_spawn_burst(Vector2(16.0 if scorer == 2 else 304.0, _ball_pos.y), [P8.WHITE, P8.YELLOW, P8.RED], 14, 72.0, 0.45)
	if scorer == 1:
		_p1_pts += 1
		if _mode < 3:
			add_score(150)
			_spawn_popup(Vector2(160.0, 80.0), "+150", P8.YELLOW)
		if sfx:
			sfx.play("pg_score", 0.0, -3.0)
	else:
		_p2_pts += 1
		if sfx:
			sfx.play("pg_miss", 0.0, -3.0)

	if _p1_pts >= WIN_SCORE:
		_ball_vel = Vector2.ZERO
		_match_winner = 1
		_match_over_timer = 2.0
		if _mode < 3:
			add_score(1000)
			show_banner("SET %d CLEAR!" % _stage, 1.8)
		else:
			show_banner("P1 WINS!", 1.8)
		if sfx:
			sfx.play("pg_win", 0.0, -2.0)
	elif _p2_pts >= WIN_SCORE:
		_ball_vel = Vector2.ZERO
		_match_winner = 2
		_match_over_timer = 1.8
		show_banner("CPU WINS!" if _mode < 3 else "P2 WINS!", 1.6)
	else:
		_reset_serve(-1 if scorer == 1 else 1)


func _spawn_burst(pos: Vector2, cols: Array[Color], count: int, speed: float, life: float) -> void:
	for i in count:
		var a := randf() * TAU
		var s := randf_range(speed * 0.3, speed)
		_sparks.append({
			"pos": pos,
			"vel": Vector2(cos(a), sin(a)) * s,
			"col": cols[i % cols.size()],
			"age": 0.0,
			"life": life * randf_range(0.65, 1.15),
		})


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
		p["pos"] = Vector2(p["pos"]) + Vector2(0.0, -14.0 * delta)
		if float(p["age"]) >= float(p["life"]):
			_popups.remove_at(i)


# --- Rendering (Strict 320x240 PICO-8) ---

func _draw() -> void:
	draw_rect(Rect2(0, 0, 320, 240), P8.BLACK, true)
	apply_shake_transform(3.5)

	var trim_col: Color = STAGE_TRIMS[(_stage - 1) % STAGE_TRIMS.size()]

	# Court top/bottom rails + dashed center net
	draw_rect(Rect2(8, COURT_TOP - 2, 304, 2), trim_col, true)
	draw_rect(Rect2(8, COURT_BOT, 304, 2), trim_col, true)
	var ny := COURT_TOP + 3.0
	while ny < COURT_BOT - 3.0:
		draw_rect(Rect2(159, ny, 2, 5), P8.DARK_GRAY, true)
		ny += 9.0

	# Big Retro Set Scores flanking net
	draw_string(SILKSCREEN, Vector2(96, 54), "%d" % _p1_pts, HORIZONTAL_ALIGNMENT_CENTER, 48.0, 16, P8.BLUE)
	draw_string(SILKSCREEN, Vector2(176, 54), "%d" % _p2_pts, HORIZONTAL_ALIGNMENT_CENTER, 48.0, 16, P8.ORANGE)

	# Paddles (with bright flash during Power Smash window)
	var p1_col: Color = P8.YELLOW if _p1_smash_win > 0.0 else P8.BLUE
	var p2_col: Color = P8.YELLOW if _p2_smash_win > 0.0 else P8.ORANGE
	draw_rect(Rect2(floorf(P1_X - PAD_W * 0.5), floorf(_p1_y - PAD_H * 0.5), PAD_W, PAD_H), p1_col, true)
	draw_rect(Rect2(floorf(P1_X + PAD_W * 0.5) - 1.0, floorf(_p1_y - PAD_H * 0.5) + 1.0, 1.0, PAD_H - 2.0), P8.WHITE, true)

	draw_rect(Rect2(floorf(P2_X - PAD_W * 0.5), floorf(_p2_y - PAD_H * 0.5), PAD_W, PAD_H), p2_col, true)
	draw_rect(Rect2(floorf(P2_X - PAD_W * 0.5), floorf(_p2_y - PAD_H * 0.5) + 1.0, 1.0, PAD_H - 2.0), P8.WHITE, true)

	# Ball Motion Trail + Ball
	if not _in_menu:
		for i in range(_ball_trail.size() - 1, 0, -1):
			var tp: Vector2 = _ball_trail[i]
			var sz := 4.0 if i <= 2 else 2.0
			var tcol: Color = P8.ORANGE if _ball_smashed else (P8.PINK if absf(_ball_spin) > 45.0 else P8.DARK_BLUE)
			draw_rect(Rect2(floorf(tp.x - sz * 0.5), floorf(tp.y - sz * 0.5), sz, sz), tcol, true)
		var bcol: Color = P8.YELLOW if _ball_smashed else P8.WHITE
		draw_rect(Rect2(floorf(_ball_pos.x - BALL_R), floorf(_ball_pos.y - BALL_R), BALL_R * 2.0, BALL_R * 2.0), bcol, true)

	# Sparks & Popups
	for s in _sparks:
		var sp: Vector2 = s["pos"]
		var sz := 2.0 if float(s["age"]) < float(s["life"]) * 0.5 else 1.0
		draw_rect(Rect2(floorf(sp.x), floorf(sp.y), sz, sz), s["col"], true)
	for pop in _popups:
		var pp: Vector2 = pop["pos"]
		draw_string(SILKSCREEN, Vector2(floorf(pp.x - 32.0), floorf(pp.y)), str(pop["text"]), HORIZONTAL_ALIGNMENT_CENTER, 64.0, 8, pop["col"])

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_draw_hud()

	# Pre-Match Mode Selector Overlay
	if _is_game_over:
		queue_redraw()
		return

	if _in_menu:
		draw_rect(Rect2(56, 62, 208, 122), P8.BLACK, true)
		draw_rect(Rect2(56, 62, 208, 1), P8.BLUE, true)
		draw_rect(Rect2(56, 183, 208, 1), P8.BLUE, true)
		draw_rect(Rect2(56, 62, 1, 122), P8.BLUE, true)
		draw_rect(Rect2(263, 62, 1, 122), P8.BLUE, true)
		draw_string(SILKSCREEN, Vector2(56, 84), "PING", HORIZONTAL_ALIGNMENT_CENTER, 208.0, 16, P8.WHITE)
		draw_string(SILKSCREEN, Vector2(56, 98), "FIRST TO %d WINS" % WIN_SCORE, HORIZONTAL_ALIGNMENT_CENTER, 208.0, 8, P8.LIGHT_GRAY)
		for i in MODE_LABELS.size():
			var sel := (i == _menu_idx)
			var ry := 116.0 + float(i) * 15.0
			if sel:
				draw_rect(Rect2(68, ry - 9, 184, 12), P8.DARK_BLUE, true)
			var txt := ("> " + MODE_LABELS[i] + " <") if sel else MODE_LABELS[i]
			draw_string(SILKSCREEN, Vector2(56, ry), txt, HORIZONTAL_ALIGNMENT_CENTER, 208.0, 8, P8.YELLOW if sel else P8.WHITE)

	draw_boxed_banner(108.0, P8.BLUE, P8.WHITE)


func _draw_hud() -> void:
	draw_rect(Rect2(0, 0, 320, 24), P8.BLACK, true)
	draw_line(Vector2(0, 24), Vector2(320, 24), P8.DARK_GRAY, 1.0, false)
	draw_string(SILKSCREEN, Vector2(6, 10), "SCORE %06d" % _score, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, P8.WHITE)
	draw_string(SILKSCREEN, Vector2(106, 10), "HI %06d" % _best, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, P8.INDIGO)
	draw_string(SILKSCREEN, Vector2(236, 10), "SET %02d" % _stage, HORIZONTAL_ALIGNMENT_RIGHT, 78.0, 8, P8.BLUE)

	var mode_names: Array[String] = ["CPU EASY", "CPU NORMAL", "CPU HARD", "2P VERSUS"]
	var mode_cols: Array[Color] = [P8.GREEN, P8.YELLOW, P8.RED, P8.PINK]
	draw_string(SILKSCREEN, Vector2(6, 21), "RALLY %02d" % _rally, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, P8.YELLOW if _rally >= 5 else P8.LIGHT_GRAY)
	draw_string(SILKSCREEN, Vector2(100, 21), mode_names[_mode], HORIZONTAL_ALIGNMENT_CENTER, 120.0, 8, mode_cols[_mode])
	draw_string(SILKSCREEN, Vector2(236, 21), "FIRST TO %d" % WIN_SCORE, HORIZONTAL_ALIGNMENT_RIGHT, 78.0, 8, P8.ORANGE)
