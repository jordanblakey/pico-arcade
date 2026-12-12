extends ArcadeWorld
## Robo Rampage (1981 Donkey Kong-inspired single-screen arcade platformer)
## Strict 320x240 PICO-8 palette, C Blues Pico-POKEY audio, Stage 1 classic girders + Stage 2+ wild barrels & fireballs.

const GAME_ID := "roborampage"

const GRAVITY := 460.0
const RUN_SPEED := 74.0
const CLIMB_SPEED := 48.0
const JUMP_VEL := -144.0

const STAGE_THEMES: Array[Dictionary] = [
	{"girder": P8.RED, "trim": P8.PINK, "ladder": P8.BLUE},           # Stage 1: Classic Red Girders
	{"girder": P8.INDIGO, "trim": P8.BLUE, "ladder": P8.YELLOW},      # Stage 2: Steel Foundry
	{"girder": P8.DARK_PURPLE, "trim": P8.PINK, "ladder": P8.GREEN},  # Stage 3: Twilight Tower
	{"girder": P8.ORANGE, "trim": P8.YELLOW, "ladder": P8.WHITE},     # Stage 4: Sunset Scaffold
]

# Girder definitions: x1, x2, y1 (at x1), y2 (at x2), slope_dir (+1 rolls right, -1 rolls left, 0 flat)
const GIRDERS: Array[Dictionary] = [
	{"x1": 16.0, "x2": 304.0, "y1": 233.0, "y2": 225.0, "roll": -1},  # Tier 0 (bottom, slopes down-left toward oil drum)
	{"x1": 16.0, "x2": 276.0, "y1": 191.0, "y2": 199.0, "roll": 1},   # Tier 1 (slopes down-right)
	{"x1": 44.0, "x2": 304.0, "y1": 167.0, "y2": 159.0, "roll": -1},  # Tier 2 (slopes down-left)
	{"x1": 16.0, "x2": 276.0, "y1": 125.0, "y2": 133.0, "roll": 1},   # Tier 3 (slopes down-right)
	{"x1": 44.0, "x2": 304.0, "y1": 101.0, "y2": 93.0, "roll": -1},   # Tier 4 (slopes down-left)
	{"x1": 16.0, "x2": 252.0, "y1": 67.0, "y2": 67.0, "roll": 1},     # Tier 5 (top boss deck)
	{"x1": 132.0, "x2": 196.0, "y1": 43.0, "y2": 43.0, "roll": 0},    # Tier 6 (rescue goal platform)
]

# Ladders: x, from_tier, to_tier
const LADDERS: Array[Dictionary] = [
	{"x": 252.0, "t0": 0, "t1": 1},
	{"x": 124.0, "t0": 0, "t1": 1},
	{"x": 64.0, "t0": 1, "t1": 2},
	{"x": 168.0, "t0": 1, "t1": 2},
	{"x": 252.0, "t0": 2, "t1": 3},
	{"x": 144.0, "t0": 2, "t1": 3},
	{"x": 64.0, "t0": 3, "t1": 4},
	{"x": 192.0, "t0": 3, "t1": 4},
	{"x": 236.0, "t0": 4, "t1": 5},
	{"x": 164.0, "t0": 5, "t1": 6},
]

const OIL_POS := Vector2(28.0, 231.0)
const BOSS_POS := Vector2(48.0, 67.0)
const RESCUE_POS := Vector2(150.0, 43.0)

var _bonus := 5000
var _bonus_tick := 0.0
var _alive := true
var _death_timer := 0.0
var _clear_timer := 0.0

# Player state
var _p_pos := Vector2(46.0, 226.0)
var _p_vel := Vector2.ZERO
var _p_facing := 1
var _on_ground := true
var _climbing := false
var _climb_ladder_idx := -1
var _coyote_timer := 0.0
var _jump_buf := 0.0
var _walk_anim := 0.0
var _hammer_timer := 0.0
var _hammer_combo := 0
var _invuln_timer := 0.0
var _step_sfx_timer := 0.0

# Entities
var _barrels: Array[Dictionary] = []
var _fireballs: Array[Dictionary] = []
var _hammers: Array[Dictionary] = []
var _sparks: Array[Dictionary] = []
var _popups: Array[Dictionary] = []

var _boss_throw_timer := 1.2
var _boss_anim := 0.0
var _boss_throwing := 0.0
var _oil_lit := false

# Audio
var _bgm_player: AudioStreamPlayer = null
var _bgm_normal_stream: AudioStream = null
var _bgm_hammer_stream: AudioStream = null
var _bgm_thread: Thread = null

static var _cached_bgm_normal: AudioStream = null
static var _cached_bgm_hammer: AudioStream = null


func start_new_game() -> void:
	begin_session(GAME_ID, 3)
	_init_sfx()
	_start_stage(1)


func debug_jump_stage(delta: int = 1) -> void:
	_start_stage(maxi(1, _stage + delta))


func _girder_y(tier: int, x: float) -> float:
	var g: Dictionary = GIRDERS[tier]
	var x1: float = float(g["x1"])
	var x2: float = float(g["x2"])
	var t := clampf((x - x1) / maxf(1.0, x2 - x1), 0.0, 1.0)
	return lerpf(float(g["y1"]), float(g["y2"]), t)


func _ladder_top_y(l: Dictionary) -> float:
	return _girder_y(int(l["t1"]), float(l["x"]))


func _ladder_bot_y(l: Dictionary) -> float:
	return _girder_y(int(l["t0"]), float(l["x"]))


func _init_sfx() -> void:
	if sfx == null:
		return
	# C Blues (C4 = 261.63 Hz: C, Eb, F, Gb, G, Bb, C)
	var c2 := 65.41; var eb2 := 77.78; var f2 := 87.31; var gb2 := 92.50; var g2 := 98.00; var bb2 := 116.54
	var c3 := 130.81; var eb3 := 155.56; var f3 := 174.61; var g3 := 196.00; var bb3 := 233.08
	var c4 := 261.63; var eb4 := 311.13; var f4 := 349.23; var gb4 := 369.99; var g4 := 392.00; var bb4 := 466.16
	var c5 := 523.25; var eb5 := 622.25; var f5 := 698.46; var g5 := 783.99
	var T := -1.0

	sfx.add_sweep("br_step", 0.035, c3, g2, 0.14, "square", 0.08)
	sfx.add_sweep("br_jump", 0.14, c4, g5, 0.24, "pulse25", 0.12)
	sfx.add_arpeggio("br_bonus", [c5, eb5, g5], 0.036, 0.24, "pulse25")
	sfx.add_noise("br_smash", 0.18, 1600.0, 220.0, c2, 0.42)
	sfx.add_arpeggio("br_hammer_pick", [c4, eb4, g4, c5], 0.04, 0.26, "square")
	sfx.add_arpeggio("br_die", [g4, gb4, f4, eb4, c4, bb3, g3], 0.085, 0.30, "square")
	sfx.add_jingle(
		"br_clear",
		[c5, eb5, f5, g5, T, eb5, g5, c5 * 2.0, T, T],
		[c3, 0.0, f3, g3, T, eb3, g3, c4, T, T],
		0.072, 0.28
	)

	if _bgm_player == null:
		_bgm_player = AudioStreamPlayer.new()
		_bgm_player.volume_db = -14.0
		add_child(_bgm_player)
		var step := 60.0 / (136.0 * 2.0)
		var lead := [
			# Classic walking girder blues groove
			c4, 0.0, eb4, f4,  gb4, f4, eb4, c4,  g4, 0.0, f4, eb4,  c4, T, 0.0, 0.0,
			c4, 0.0, eb4, g4,  bb4, g4, f4, eb4,  f4, eb4, c4, bb3,  c4, T, 0.0, 0.0,
			f4, 0.0, g4, bb4,  c5, bb4, g4, f4,   eb4, f4, g4, f4,   eb4, T, 0.0, 0.0,
			g4, 0.0, gb4, f4,  eb4, c4, bb3, c4,  g3, bb3, c4, eb4,  c4, T, 0.0, 0.0,
		]
		var bass := [
			c2, g2, c3, g2,    c2, g2, bb2, g2,   c2, g2, c3, g2,    c2, eb2, f2, g2,
			c2, g2, c3, g2,    eb2, bb2, c3, g2,  f2, c3, g2, bb2,   c2, g2, c2, 0.0,
			f2, c3, f2, c3,    f2, c3, eb3, c3,   c2, g2, c3, g2,    c2, eb2, f2, gb2,
			g2, bb2, c3, g2,   f2, c3, g2, bb2,   c2, g2, eb2, g2,   c2, g2, c2, 0.0,
		]
		var harm := [
			0.0, 0.0, g3, 0.0,  bb3, 0.0, g3, 0.0,  bb3, 0.0, g3, 0.0,  eb3, T, 0.0, 0.0,
			0.0, 0.0, g3, 0.0,  c4, 0.0, bb3, 0.0,  bb3, 0.0, g3, 0.0,  eb3, T, 0.0, 0.0,
			c4, 0.0, eb4, 0.0,  f4, 0.0, eb4, 0.0,  g3, 0.0, bb3, 0.0,  g3, T, 0.0, 0.0,
			bb3, 0.0, c4, 0.0,  g3, 0.0, f3, 0.0,   eb3, 0.0, g3, 0.0,  eb3, T, 0.0, 0.0,
		]
		var ham_lead := [
			c5, g4, c5, eb5,  f5, eb5, c5, g4,  bb4, f4, bb4, c5,  eb5, c5, bb4, g4,
		]
		var ham_bass := [
			c3, c3, g2, g2,   f2, f2, c3, c3,   bb2, bb2, f2, f2,  g2, g2, bb2, g2,
		]
		if _cached_bgm_normal != null:
			_bgm_normal_stream = _cached_bgm_normal
			_bgm_hammer_stream = _cached_bgm_hammer
			_bgm_player.stream = _bgm_normal_stream
		else:
			sfx.make_music_loop_async(lead, bass, step, 0.20, harm, func(norm: AudioStreamWAV) -> void:
				_cached_bgm_normal = norm
				_on_bgm_normal_ready(norm)
				if _cached_bgm_hammer == null and is_inside_tree() and sfx != null:
					sfx.make_music_loop_async(ham_lead, ham_bass, 0.095, 0.24, [], func(ham: AudioStreamWAV) -> void:
						_cached_bgm_hammer = ham
						_on_bgm_hammer_ready(ham)
					)
			)


func _on_bgm_normal_ready(stream: AudioStream) -> void:
	_bgm_normal_stream = stream
	if not is_inside_tree():
		return
	if _bgm_player != null and _bgm_player.stream == null:
		_bgm_player.stream = _bgm_normal_stream
		if _alive and _clear_timer <= 0.0 and not _bgm_player.playing:
			_bgm_player.play()


func _on_bgm_hammer_ready(stream: AudioStream) -> void:
	_bgm_hammer_stream = stream


func _exit_tree() -> void:
	if _bgm_thread != null and _bgm_thread.is_started():
		_bgm_thread.wait_to_finish()
		_bgm_thread = null


func _start_stage(stage_num: int) -> void:
	_stage = stage_num
	_bonus = mini(5000 + (stage_num - 1) * 1000, 8000)
	_bonus_tick = 0.0
	_alive = true
	_death_timer = 0.0
	_clear_timer = 0.0
	_barrels.clear()
	_fireballs.clear()
	_sparks.clear()
	_popups.clear()
	_oil_lit = false
	_boss_throw_timer = 0.9
	_boss_throwing = 0.0

	# Place 2 classic Hammers (one on Tier 1 left-mid, one on Tier 3 right-mid)
	_hammers = [
		{"pos": Vector2(42.0, _girder_y(1, 42.0) - 14.0), "active": true},
		{"pos": Vector2(216.0, _girder_y(3, 216.0) - 14.0), "active": true},
	]

	_reset_player_pos()
	show_banner("STAGE %d" % _stage, 1.3)
	if _bgm_player != null:
		if _bgm_normal_stream != null and _bgm_player.stream != _bgm_normal_stream:
			_bgm_player.stream = _bgm_normal_stream
		if _bgm_player.stream != null and not _bgm_player.playing:
			_bgm_player.play()
	queue_redraw()


func _reset_player_pos() -> void:
	_p_pos = Vector2(56.0, _girder_y(0, 56.0))
	_p_vel = Vector2.ZERO
	_p_facing = 1
	_on_ground = true
	_climbing = false
	_climb_ladder_idx = -1
	_coyote_timer = 0.0
	_jump_buf = 0.0
	_hammer_timer = 0.0
	_hammer_combo = 0
	_invuln_timer = 1.5


func _process(delta: float) -> void:
	step_common_timers(delta)
	_step_particles(delta)
	_boss_anim += delta * 4.0
	if _boss_throwing > 0.0:
		_boss_throwing = maxf(0.0, _boss_throwing - delta)

	if _clear_timer > 0.0:
		_clear_timer -= delta
		if _clear_timer <= 0.0:
			_start_stage(_stage + 1)
		queue_redraw()
		return

	if not _alive:
		_death_timer -= delta
		if _death_timer <= 0.0:
			if _lives <= 0:
				trigger_game_over(GAME_ID)
			else:
				_alive = true
				_barrels.clear()
				_fireballs.clear()
				_reset_player_pos()
				if _bgm_player != null and _bgm_normal_stream != null:
					_bgm_player.stream = _bgm_normal_stream
					_bgm_player.play()
		queue_redraw()
		return

	if _invuln_timer > 0.0:
		_invuln_timer = maxf(0.0, _invuln_timer - delta)

	# Bonus countdown (classic DK: -100 every 2.0s)
	_bonus_tick += delta
	if _bonus_tick >= 2.0:
		_bonus_tick -= 2.0
		_bonus = maxi(0, _bonus - 100)
		if _bonus <= 0:
			_kill_player()
			queue_redraw()
			return

	# Hammer timer + BGM switch
	if _hammer_timer > 0.0:
		_hammer_timer = maxf(0.0, _hammer_timer - delta)
		if _hammer_timer <= 0.0 and _bgm_player != null and _bgm_normal_stream != null:
			_bgm_player.stream = _bgm_normal_stream
			_bgm_player.play()

	_step_player(delta)
	_step_boss(delta)
	_step_barrels(delta)
	_step_fireballs(delta)
	queue_redraw()


func _step_player(delta: float) -> void:
	var ix := Input.get_axis("arcade_left", "arcade_right")
	var iy := Input.get_axis("arcade_up", "arcade_down")
	var st := ArcadeManager.get_left_stick()
	if absf(st.x) > 0.25:
		ix = st.x
	if absf(st.y) > 0.25:
		iy = st.y

	if absf(ix) > 0.25 or absf(iy) > 0.25:
		mark_acted()

	if Input.is_action_just_pressed("arcade_a"):
		mark_acted()
		_jump_buf = 0.11
	else:
		_jump_buf = maxf(0.0, _jump_buf - delta)

	# Check ladder grab (disabled while swinging hammer)
	if not _climbing and _hammer_timer <= 0.0 and absf(iy) > 0.35:
		for i in LADDERS.size():
			var l: Dictionary = LADDERS[i]
			var lx: float = float(l["x"])
			if absf(_p_pos.x - lx) <= 7.0:
				var top_y := _ladder_top_y(l)
				var bot_y := _ladder_bot_y(l)
				if iy < -0.35 and _p_pos.y <= bot_y + 4.0 and _p_pos.y > top_y + 2.0:
					_climbing = true
					_climb_ladder_idx = i
					_p_pos.x = lx
					_p_vel = Vector2.ZERO
					break
				elif iy > 0.35 and _p_pos.y >= top_y - 4.0 and _p_pos.y < bot_y - 2.0:
					_climbing = true
					_climb_ladder_idx = i
					_p_pos.x = lx
					_p_vel = Vector2.ZERO
					break

	if _climbing:
		var l: Dictionary = LADDERS[_climb_ladder_idx]
		var top_y := _ladder_top_y(l)
		var bot_y := _ladder_bot_y(l)
		if absf(iy) > 0.25:
			_p_pos.y += signf(iy) * CLIMB_SPEED * delta
			_walk_anim += delta * 10.0
			_step_sfx_timer -= delta
			if _step_sfx_timer <= 0.0:
				_step_sfx_timer = 0.16
				if sfx:
					sfx.play("br_step", 0.0, -7.0)
		if _p_pos.y <= top_y:
			_p_pos.y = top_y
			_climbing = false
			_on_ground = true
		elif _p_pos.y >= bot_y:
			_p_pos.y = bot_y
			_climbing = false
			_on_ground = true
		elif _jump_buf > 0.0 and absf(ix) > 0.25:
			# Jump off ladder
			_climbing = false
			_p_vel.y = JUMP_VEL * 0.85
			_jump_buf = 0.0
			if sfx:
				sfx.play("br_jump", 0.0, -5.0)
	else:
		# Horizontal movement (slight speed boost while swinging Hammer!)
		if absf(ix) > 0.25:
			_p_facing = 1 if ix > 0.0 else -1
			var spd := RUN_SPEED * (1.14 if _hammer_timer > 0.0 else 1.0)
			_p_pos.x += float(_p_facing) * spd * delta
			_p_pos.x = clampf(_p_pos.x, 20.0, 300.0)
			if _on_ground:
				_walk_anim += delta * 12.0
				_step_sfx_timer -= delta
				if _step_sfx_timer <= 0.0:
					_step_sfx_timer = 0.15
					if sfx:
						sfx.play("br_step", 0.0, -7.0)
		else:
			_walk_anim = 0.0

		if _on_ground:
			_coyote_timer = 0.08
		else:
			_coyote_timer = maxf(0.0, _coyote_timer - delta)

		if _jump_buf > 0.0 and _coyote_timer > 0.0:
			_p_vel.y = JUMP_VEL
			_on_ground = false
			_coyote_timer = 0.0
			_jump_buf = 0.0
			if sfx:
				sfx.play("br_jump", 0.0, -5.0)

		var prev_y := _p_pos.y
		_p_vel.y = minf(_p_vel.y + GRAVITY * delta, 240.0)
		_p_pos.y += _p_vel.y * delta
		_on_ground = false

		# Snap onto girders when falling or walking along a slope
		if _p_vel.y >= 0.0:
			for tier in GIRDERS.size():
				var g: Dictionary = GIRDERS[tier]
				if _p_pos.x >= float(g["x1"]) - 2.0 and _p_pos.x <= float(g["x2"]) + 2.0:
					var gy := _girder_y(tier, _p_pos.x)
					if prev_y <= gy + 5.0 and _p_pos.y >= gy - 1.0:
						_p_pos.y = gy
						_p_vel.y = 0.0
						_on_ground = true
						break

		if _p_pos.y > 246.0:
			_kill_player()
			return

	# Pick up Hammers
	for h in _hammers:
		if not bool(h["active"]):
			continue
		var hp: Vector2 = h["pos"]
		if hp.distance_to(_p_pos + Vector2(0.0, -7.0)) < 11.0:
			h["active"] = false
			_hammer_timer = 8.5
			_hammer_combo = 0
			_climbing = false
			if sfx:
				sfx.play("br_hammer_pick", 0.0, -3.0)
			if _bgm_player != null and _bgm_hammer_stream != null:
				_bgm_player.stream = _bgm_hammer_stream
				_bgm_player.play()
			_spawn_popup(hp, "SMASH!", P8.YELLOW)

	# Check Rescue Goal (reaching top goal platform)
	if _p_pos.y <= 46.0 and _p_pos.x >= 132.0 and _p_pos.x <= 196.0:
		add_score(_bonus)
		_spawn_popup(RESCUE_POS + Vector2(0.0, -12.0), "+%d" % _bonus, P8.YELLOW)
		_spawn_burst(RESCUE_POS + Vector2(0.0, -8.0), [P8.PINK, P8.WHITE, P8.YELLOW], 18, 56.0, 0.7)
		_clear_timer = 2.0
		_barrels.clear()
		_fireballs.clear()
		if _bgm_player != null:
			_bgm_player.stop()
		if sfx:
			sfx.play("br_clear", 0.0, -2.0)
		show_banner("RESCUED!", 1.8)


func _step_boss(delta: float) -> void:
	_boss_throw_timer -= delta
	if _boss_throw_timer <= 0.0:
		var interval := maxf(1.35, 2.55 - float(_stage - 1) * 0.22)
		_boss_throw_timer = interval * randf_range(0.85, 1.15)
		_boss_throwing = 0.35

		# Choose barrel type: Blue (fire igniter), Red Wild (Stage 2+ straight dropper), or Brown normal
		var kind := "normal"
		if not _oil_lit or randf() < minf(0.18 + float(_stage - 1) * 0.06, 0.40):
			kind = "blue"
		elif _stage >= 2 and randf() < minf(0.16 + float(_stage - 2) * 0.06, 0.32):
			kind = "wild"

		var spd := 54.0 + float(_stage - 1) * 6.0
		if kind == "blue":
			spd += 18.0
		_barrels.append({
			"pos": Vector2(BOSS_POS.x + 18.0, BOSS_POS.y - 4.0),
			"vel": Vector2(spd, 0.0),
			"tier": 5,
			"kind": kind,
			"falling_ladder": false,
			"ladder_end_y": 0.0,
			"last_ladder": -1,
			"jumped": false,
			"rot": 0.0,
		})


func _step_barrels(delta: float) -> void:
	var hammer_box := _get_hammer_pos()
	for i in range(_barrels.size() - 1, -1, -1):
		var b: Dictionary = _barrels[i]
		var pos: Vector2 = b["pos"]
		var vel: Vector2 = b["vel"]
		var kind := str(b["kind"])
		b["rot"] = float(b["rot"]) + delta * 12.0 * (1.0 if vel.x >= 0.0 else -1.0)

		if kind == "wild":
			# Drops straight down bouncing across girders!
			vel.y = minf(vel.y + GRAVITY * 0.72 * delta, 185.0)
			pos += vel * delta
			vel.x = move_toward(vel.x, clampf((_p_pos.x - pos.x) * 0.8, -32.0, 32.0), 40.0 * delta)
		elif bool(b["falling_ladder"]):
			pos.y += 72.0 * delta
			if pos.y >= float(b["ladder_end_y"]):
				pos.y = float(b["ladder_end_y"])
				b["falling_ladder"] = false
				var t_new := int(b["tier"])
				var roll_dir := int(GIRDERS[t_new]["roll"])
				vel.x = float(roll_dir) * absf(vel.x)
		else:
			var tier := int(b["tier"])
			var g: Dictionary = GIRDERS[tier]
			var roll_dir := int(g["roll"])
			vel.x = float(roll_dir) * maxf(absf(vel.x), 54.0 + float(_stage - 1) * 6.0)
			pos.x += vel.x * delta

			# Check if barrel passes over a ladder going down (roll RNG ONCE per ladder!)
			var base_chance := minf(0.22 + float(_stage - 1) * 0.04, 0.42)
			var ladder_chance := base_chance + (0.18 if kind == "blue" else 0.0)
			for li in LADDERS.size():
				var l: Dictionary = LADDERS[li]
				if int(l["t1"]) == tier and absf(pos.x - float(l["x"])) < 3.0:
					if int(b["last_ladder"]) != li:
						b["last_ladder"] = li
						if randf() < ladder_chance:
							b["falling_ladder"] = true
							b["tier"] = int(l["t0"])
							b["ladder_end_y"] = _girder_y(int(l["t0"]), float(l["x"])) - 4.0
							pos.x = float(l["x"])
							break

			if not bool(b["falling_ladder"]):
				if pos.x >= float(g["x1"]) and pos.x <= float(g["x2"]):
					var floor_y := _girder_y(tier, pos.x) - 4.0
					if pos.y < floor_y or vel.y < 0.0:
						vel.y = minf(vel.y + GRAVITY * delta, 210.0)
						pos.y += vel.y * delta
						if pos.y >= floor_y:
							pos.y = floor_y
							if vel.y > 55.0:
								vel.y = -vel.y * 0.36
							else:
								vel.y = 0.0
					else:
						pos.y = floor_y
						vel.y = 0.0
				else:
					# Drop off girder edge to tier below with a lively bounce on landing!
					vel.y = minf(vel.y + GRAVITY * delta, 210.0)
					pos.y += vel.y * delta
					if tier > 0:
						var below_y := _girder_y(tier - 1, clampf(pos.x, float(GIRDERS[tier - 1]["x1"]), float(GIRDERS[tier - 1]["x2"]))) - 4.0
						if pos.y >= below_y:
							pos.y = below_y
							vel.y = -68.0
							b["tier"] = tier - 1

		b["pos"] = pos
		b["vel"] = vel

		# Hammer smash check! (forgiving 18px reach + escalating combo bonus!)
		if _hammer_timer > 0.0 and (pos.distance_to(hammer_box) < 18.0 or pos.distance_to(_p_pos + Vector2(float(_p_facing) * 8.0, -7.0)) < 13.0):
			_hammer_combo += 1
			var pts := mini(300 + (_hammer_combo - 1) * 200, 1000)
			if kind == "blue":
				pts += 200
			add_score(pts)
			_spawn_popup(pos, "+%d" % pts, P8.YELLOW if _hammer_combo < 3 else P8.ORANGE)
			_spawn_burst(pos, [P8.BROWN, P8.ORANGE, P8.YELLOW, P8.WHITE], 14, 68.0, 0.42)
			_shake = 0.5
			if sfx:
				sfx.play("br_smash", 0.0, -3.0)
			rumble(0.35, 0.55, 0.14)
			_barrels.remove_at(i)
			continue

		# Jump-over-barrel bonus (+100)!
		if not bool(b["jumped"]) and not _on_ground and not _climbing and _p_pos.y < pos.y - 4.0 and _p_pos.y > pos.y - 26.0 and absf(_p_pos.x - pos.x) < 8.0:
			b["jumped"] = true
			add_score(100)
			_spawn_popup(_p_pos + Vector2(0.0, -14.0), "+100", P8.WHITE)
			if sfx:
				sfx.play("br_bonus", 0.0, -4.0)

		# Player collision
		if _alive and _invuln_timer <= 0.0 and pos.distance_to(_p_pos + Vector2(0.0, -6.0)) < 8.5:
			_kill_player()
			return

		# Oil drum ignition / despawn at bottom-left or offscreen
		if pos.distance_to(OIL_POS) < 12.0:
			if kind == "blue" or not _oil_lit:
				_oil_lit = true
				_spawn_fireball()
			_barrels.remove_at(i)
		elif pos.x < 4.0 or pos.x > 316.0 or pos.y > 246.0:
			_barrels.remove_at(i)


func _spawn_fireball() -> void:
	var max_fires := mini(1 + _stage, 4)
	if _fireballs.size() >= max_fires:
		return
	_fireballs.append({
		"pos": OIL_POS + Vector2(6.0, -6.0),
		"dir": 1,
		"tier": 0,
		"climbing": false,
		"target_y": 0.0,
		"anim": randf_range(0.0, TAU),
	})
	_spawn_burst(OIL_POS + Vector2(0.0, -10.0), [P8.ORANGE, P8.YELLOW, P8.RED], 10, 44.0, 0.35)


func _step_fireballs(delta: float) -> void:
	var hammer_box := _get_hammer_pos()
	var spd := 34.0 + float(_stage - 1) * 4.0
	for i in range(_fireballs.size() - 1, -1, -1):
		var f: Dictionary = _fireballs[i]
		var pos: Vector2 = f["pos"]
		f["anim"] = float(f["anim"]) + delta * 12.0

		if bool(f["climbing"]):
			var ty := float(f["target_y"])
			pos.y = move_toward(pos.y, ty, 30.0 * delta)
			if absf(pos.y - ty) <= 0.5:
				f["climbing"] = false
		else:
			var tier := int(f["tier"])
			var g: Dictionary = GIRDERS[tier]
			var dir := int(f["dir"])
			pos.x += float(dir) * spd * delta
			if pos.x <= float(g["x1"]) + 6.0:
				f["dir"] = 1
			elif pos.x >= float(g["x2"]) - 6.0:
				f["dir"] = -1
			pos.y = _girder_y(tier, clampf(pos.x, float(g["x1"]), float(g["x2"]))) - 4.0

			# Occasionally climb a ladder toward player's height
			for l in LADDERS:
				if absf(pos.x - float(l["x"])) < 1.8 and randf() < 0.04:
					if int(l["t0"]) == tier and _p_pos.y < pos.y - 8.0 and int(l["t1"]) <= 5:
						f["climbing"] = true
						f["tier"] = int(l["t1"])
						f["target_y"] = _girder_y(int(l["t1"]), float(l["x"])) - 4.0
						pos.x = float(l["x"])
						break
					elif int(l["t1"]) == tier and _p_pos.y > pos.y + 8.0:
						f["climbing"] = true
						f["tier"] = int(l["t0"])
						f["target_y"] = _girder_y(int(l["t0"]), float(l["x"])) - 4.0
						pos.x = float(l["x"])
						break

		f["pos"] = pos

		if _hammer_timer > 0.0 and pos.distance_to(hammer_box) < 15.0:
			add_score(500)
			_spawn_popup(pos, "+500", P8.ORANGE)
			_spawn_burst(pos, [P8.RED, P8.ORANGE, P8.YELLOW, P8.WHITE], 14, 68.0, 0.45)
			_shake = 0.5
			if sfx:
				sfx.play("br_smash", 0.0, -3.0)
			rumble(0.4, 0.6, 0.16)
			_fireballs.remove_at(i)
			continue

		if _alive and _invuln_timer <= 0.0 and pos.distance_to(_p_pos + Vector2(0.0, -6.0)) < 8.5:
			_kill_player()
			return


func _get_hammer_pos() -> Vector2:
	var swing_up := int(_anim_time * 14.0) % 2 == 0
	if swing_up:
		return _p_pos + Vector2(0.0, -16.0)
	return _p_pos + Vector2(float(_p_facing) * 11.0, -6.0)


func _kill_player() -> void:
	if not _alive:
		return
	_alive = false
	_lives -= 1
	_death_timer = 1.4
	_hammer_timer = 0.0
	_shake = 0.85
	_spawn_burst(_p_pos + Vector2(0.0, -6.0), [P8.RED, P8.BLUE, P8.WHITE, P8.YELLOW], 18, 66.0, 0.5)
	if _bgm_player != null:
		_bgm_player.stop()
	if sfx:
		sfx.play("br_die", 0.0, -3.0)
	rumble(0.55, 0.80, 0.30)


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
	_popups.append({"pos": pos, "text": text, "col": col, "age": 0.0, "life": 0.90})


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

	var theme: Dictionary = STAGE_THEMES[(_stage - 1) % STAGE_THEMES.size()]
	var g_col: Color = theme["girder"]
	var g_trim: Color = theme["trim"]
	var l_col: Color = theme["ladder"]

	# 1. Ladders (drawn behind girders)
	for l in LADDERS:
		var lx := floorf(float(l["x"]))
		var top_y := floorf(_ladder_top_y(l))
		var bot_y := floorf(_ladder_bot_y(l))
		draw_rect(Rect2(lx - 4, top_y, 1, bot_y - top_y), l_col, true)
		draw_rect(Rect2(lx + 3, top_y, 1, bot_y - top_y), l_col, true)
		var rung_y := top_y + 3.0
		while rung_y < bot_y - 1.0:
			draw_rect(Rect2(lx - 3, rung_y, 6, 1), l_col, true)
			rung_y += 4.0

	# 2. Sloped Steel Girders (stepped pixel segments)
	for tier in GIRDERS.size():
		var g: Dictionary = GIRDERS[tier]
		var x1 := int(float(g["x1"]))
		var x2 := int(float(g["x2"]))
		var seg := 8
		var x := x1
		while x < x2:
			var w := mini(seg, x2 - x)
			var gy := floorf(_girder_y(tier, float(x) + float(w) * 0.5))
			draw_rect(Rect2(x, gy, w, 6), g_col, true)
			draw_rect(Rect2(x, gy, w, 1), g_trim, true)
			draw_rect(Rect2(x + 2, gy + 2, w - 4, 2), P8.BLACK, true)
			x += seg

	# 3. Oil Drum + Flickering Fire (bottom-left)
	var ox := floorf(OIL_POS.x)
	var oy := floorf(OIL_POS.y)
	draw_rect(Rect2(ox - 6, oy - 12, 12, 12), P8.BLUE, true)
	draw_rect(Rect2(ox - 6, oy - 10, 12, 1), P8.WHITE, true)
	draw_rect(Rect2(ox - 6, oy - 4, 12, 1), P8.WHITE, true)
	if _oil_lit:
		var fl := int(_anim_time * 14.0) % 2 == 0
		draw_rect(Rect2(ox - 4, oy - 17, 8, 5), P8.RED if fl else P8.ORANGE, true)
		draw_rect(Rect2(ox - 2, oy - 20, 4, 5), P8.YELLOW if fl else P8.ORANGE, true)

	# 4. Stacked Spare Barrels + Boss Gorilla on Top Deck
	var bx := floorf(BOSS_POS.x)
	var by := floorf(BOSS_POS.y)
	# Spare Gear stack to the left of the Mech Boss
	for row in 2:
		for col in 2:
			var gx := 24.0 + float(col) * 10.0
			var gy := by - 5.0 - float(row) * 10.0
			draw_rect(Rect2(gx - 3, gy - 3, 6, 6), P8.ORANGE, true)
			draw_rect(Rect2(gx - 1, gy - 4, 2, 8), P8.BROWN, true)
			draw_rect(Rect2(gx - 4, gy - 1, 8, 2), P8.BROWN, true)
			draw_rect(Rect2(gx - 1, gy - 1, 2, 2), P8.BLACK, true)
	# Industrial Demolition Mech Boss (chunky steel/indigo chassis, glowing red visor, orange hazard stripes)
	var beat := int(_boss_anim) % 2 == 0
	var arm_up := _boss_throwing > 0.0
	# Armored torso + hazard chest stripe
	draw_rect(Rect2(bx - 10, by - 22, 20, 14), P8.DARK_GRAY, true)
	draw_rect(Rect2(bx - 9, by - 23, 18, 2), P8.LIGHT_GRAY, true)
	draw_rect(Rect2(bx - 7, by - 19, 14, 6), P8.INDIGO, true)
	draw_rect(Rect2(bx - 7, by - 16, 14, 2), P8.ORANGE, true) # Hazard stripe
	draw_rect(Rect2(bx - 4, by - 16, 2, 2), P8.BLACK, true)
	draw_rect(Rect2(bx + 2, by - 16, 2, 2), P8.BLACK, true)
	# Mech head + antenna + glowing red scanner visor
	draw_rect(Rect2(bx - 1, by - 32, 2, 3), P8.YELLOW, true)
	draw_rect(Rect2(bx - 6, by - 29, 12, 7), P8.DARK_GRAY, true)
	draw_rect(Rect2(bx - 5, by - 28, 10, 1), P8.LIGHT_GRAY, true)
	draw_rect(Rect2(bx - 5, by - 27, 10, 3), P8.BLACK, true)
	var eye_off := -2.0 if beat else 2.0
	draw_rect(Rect2(bx - 2 + eye_off, by - 26, 4, 2), P8.RED, true)
	draw_rect(Rect2(bx - 1 + eye_off, by - 26, 2, 1), P8.YELLOW, true)
	# Hydraulic piston arms + clamps
	if arm_up:
		draw_rect(Rect2(bx - 14, by - 28, 4, 11), P8.INDIGO, true)
		draw_rect(Rect2(bx + 10, by - 28, 4, 11), P8.INDIGO, true)
		draw_rect(Rect2(bx - 14, by - 29, 4, 3), P8.ORANGE, true)
		draw_rect(Rect2(bx + 10, by - 29, 4, 3), P8.ORANGE, true)
	else:
		var la := 0 if beat else 2
		var ra := 2 if beat else 0
		draw_rect(Rect2(bx - 14, by - 20 + la, 4, 11), P8.INDIGO, true)
		draw_rect(Rect2(bx + 10, by - 20 + ra, 4, 11), P8.INDIGO, true)
		draw_rect(Rect2(bx - 14, by - 10 + la, 4, 3), P8.ORANGE, true)
		draw_rect(Rect2(bx + 10, by - 10 + ra, 4, 3), P8.ORANGE, true)
	# Heavy mech treads/legs
	draw_rect(Rect2(bx - 9, by - 8, 6, 6), P8.DARK_GRAY, true)
	draw_rect(Rect2(bx + 3, by - 8, 6, 6), P8.DARK_GRAY, true)
	draw_rect(Rect2(bx - 10, by - 2, 7, 2), P8.LIGHT_GRAY, true)
	draw_rect(Rect2(bx + 3, by - 2, 7, 2), P8.LIGHT_GRAY, true)

	# 5. Captured Mini Astro-Bot on Goal Platform (blinking antenna + waving arms)
	var rx := floorf(RESCUE_POS.x)
	var ry := floorf(RESCUE_POS.y)
	var wave := int(_anim_time * 5.0) % 2 == 0
	var r_bob := -1.0 if wave else 0.0
	draw_rect(Rect2(rx - 1, ry - 16 + r_bob, 2, 2), P8.YELLOW if wave else P8.RED, true) # Blinking antenna
	draw_rect(Rect2(rx - 4, ry - 14 + r_bob, 8, 6), P8.WHITE, true)
	draw_rect(Rect2(rx - 3, ry - 13 + r_bob, 6, 3), P8.DARK_BLUE, true)
	draw_rect(Rect2(rx - 2, ry - 12 + r_bob, 1, 1), P8.BLUE, true)
	draw_rect(Rect2(rx + 1, ry - 12 + r_bob, 1, 1), P8.BLUE, true)
	draw_rect(Rect2(rx - 3, ry - 8, 6, 5), P8.BLUE, true)
	draw_rect(Rect2(rx - 2, ry - 7, 4, 2), P8.YELLOW, true)
	draw_rect(Rect2(rx - 4, ry - 3, 3, 3), P8.DARK_GRAY, true)
	draw_rect(Rect2(rx + 1, ry - 3, 3, 3), P8.DARK_GRAY, true)
	draw_rect(Rect2(rx - 6, ry - (11 if wave else 8), 2, 3), P8.LIGHT_GRAY, true)
	draw_rect(Rect2(rx + 4, ry - (8 if wave else 11), 2, 3), P8.LIGHT_GRAY, true)
	if _clear_timer > 0.0:
		# Floating heart on rescue!
		draw_rect(Rect2(rx + 6, ry - 18, 2, 2), P8.RED, true)
		draw_rect(Rect2(rx + 9, ry - 18, 2, 2), P8.RED, true)
		draw_rect(Rect2(rx + 6, ry - 16, 5, 2), P8.RED, true)
		draw_rect(Rect2(rx + 7, ry - 14, 3, 1), P8.RED, true)
		draw_rect(Rect2(rx + 8, ry - 13, 1, 1), P8.RED, true)
	elif int(_anim_time * 2.0) % 2 == 0:
		draw_string(SILKSCREEN, Vector2(rx + 8, ry - 10), "SOS!", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, P8.WHITE)

	# 6. Pickable Giant Wrenches
	for h in _hammers:
		if not bool(h["active"]):
			continue
		var hp: Vector2 = h["pos"]
		var hx := floorf(hp.x)
		var hy := floorf(hp.y)
		var glint: Color = P8.YELLOW if int(_anim_time * 8.0) % 2 == 0 else P8.WHITE
		# Open-jaw wrench head on top + steel/blue grip handle
		draw_rect(Rect2(hx - 4, hy - 6, 8, 4), P8.LIGHT_GRAY, true)
		draw_rect(Rect2(hx - 2, hy - 6, 4, 2), P8.BLACK, true) # Open U-jaw notch
		draw_rect(Rect2(hx - 4, hy - 6, 2, 1), glint, true)
		draw_rect(Rect2(hx + 2, hy - 6, 2, 1), glint, true)
		draw_rect(Rect2(hx - 1, hy - 2, 2, 7), P8.BLUE, true)

	# 7. Rolling Gears (animated 8-tooth spinning cogwheels!)
	for b in _barrels:
		var bp: Vector2 = b["pos"]
		var x := floorf(bp.x)
		var y := floorf(bp.y)
		var kind := str(b["kind"])
		var g_outer: Color = P8.BLUE if kind == "blue" else (P8.RED if kind == "wild" else P8.ORANGE)
		var g_rim: Color = P8.WHITE if kind == "blue" else (P8.YELLOW if kind == "wild" else P8.LIGHT_GRAY)
		var g_hub: Color = P8.DARK_BLUE if kind == "blue" else (P8.ORANGE if kind == "wild" else P8.BROWN)
		var phase := int(absf(float(b["rot"]))) % 2 == 0
		# Spinning gear teeth (alternates cardinal + / diagonal x)
		if phase:
			draw_rect(Rect2(x - 1, y - 5, 2, 10), g_rim, true)
			draw_rect(Rect2(x - 5, y - 1, 10, 2), g_rim, true)
		else:
			draw_rect(Rect2(x - 4, y - 4, 2, 2), g_rim, true)
			draw_rect(Rect2(x + 2, y - 4, 2, 2), g_rim, true)
			draw_rect(Rect2(x - 4, y + 2, 2, 2), g_rim, true)
			draw_rect(Rect2(x + 2, y + 2, 2, 2), g_rim, true)
		# Cogwheel body + hollow dark axle center
		draw_rect(Rect2(x - 3, y - 3, 6, 6), g_outer, true)
		draw_rect(Rect2(x - 2, y - 2, 4, 4), g_hub, true)
		draw_rect(Rect2(x - 1, y - 1, 2, 2), P8.BLACK, true)

	# 8. Fireballs (animated dancing flame crown + eyes)
	for f in _fireballs:
		var fp: Vector2 = f["pos"]
		var fx := floorf(fp.x)
		var fy := floorf(fp.y)
		var flick := int(float(f["anim"])) % 2 == 0
		draw_rect(Rect2(fx - 4, fy - 4, 8, 8), P8.RED, true)
		draw_rect(Rect2(fx - 3, fy - 6, 6, 4), P8.ORANGE, true)
		draw_rect(Rect2(fx + (-2 if flick else 0), fy - 8, 2, 3), P8.YELLOW, true)
		draw_rect(Rect2(fx + (1 if flick else -2), fy - 7, 2, 2), P8.WHITE, true)
		draw_rect(Rect2(fx - 3, fy - 2, 2, 2), P8.WHITE, true)
		draw_rect(Rect2(fx + 1, fy - 2, 2, 2), P8.WHITE, true)
		draw_rect(Rect2(fx - 2, fy - 1, 1, 1), P8.BLACK, true)
		draw_rect(Rect2(fx + 2, fy - 1, 1, 1), P8.BLACK, true)

	# 9. Player Sprite (Original Hardhat Engineer Hero + properly rotated swinging hammer)
	if _alive and (_invuln_timer <= 0.0 or int(_anim_time * 16.0) % 2 == 0):
		var px := floorf(_p_pos.x)
		var py := floorf(_p_pos.y)
		var wf := int(_walk_anim) % 4
		var bob := -1.0 if (wf == 1 or wf == 3) else 0.0
		var jumping := not _on_ground and not _climbing
		# Yellow safety hardhat + white headlamp
		draw_rect(Rect2(px - 3, py - 14 + bob, 6, 2), P8.YELLOW, true)
		draw_rect(Rect2(px - 4 + _p_facing, py - 13 + bob, 8, 1), P8.YELLOW, true)
		draw_rect(Rect2(px + _p_facing * 2, py - 14 + bob, 2, 1), P8.WHITE, true)
		# Peach face + crisp eye (no mustache!)
		draw_rect(Rect2(px - 3, py - 12 + bob, 6, 4), P8.PEACH, true)
		if not _climbing:
			draw_rect(Rect2(px + _p_facing * 1, py - 11 + bob, 1, 2), P8.BLACK, true)
		# Green engineer jumpsuit + dark-green toolbelt + white gloves
		draw_rect(Rect2(px - 3, py - 8 + bob, 6, 5), P8.GREEN, true)
		draw_rect(Rect2(px - 3, py - 5 + bob, 6, 1), P8.DARK_GREEN, true)
		draw_rect(Rect2(px - 1, py - 5 + bob, 2, 1), P8.YELLOW, true) # Belt buckle
		var arm_l_y := py - (11 if jumping else (8 if wf == 1 else 7)) + bob
		var arm_r_y := py - (11 if jumping else (8 if wf == 3 else 7)) + bob
		draw_rect(Rect2(px - 5, arm_l_y, 2, 3), P8.DARK_GREEN, true)
		draw_rect(Rect2(px + 3, arm_r_y, 2, 3), P8.DARK_GREEN, true)
		draw_rect(Rect2(px - 5, arm_l_y + 2, 2, 2), P8.WHITE, true)
		draw_rect(Rect2(px + 3, arm_r_y + 2, 2, 2), P8.WHITE, true)
		# Boots (animated walk / jump stride)
		var lf := -2.0 if jumping else (-1.0 if wf == 1 else 0.0)
		var rf := -1.0 if jumping else (-1.0 if wf == 3 else 0.0)
		draw_rect(Rect2(px - 4, py - 3 + lf, 3, 3), P8.DARK_GRAY, true)
		draw_rect(Rect2(px + 1, py - 3 + rf, 3, 3), P8.DARK_GRAY, true)

		# Swinging Giant Wrench (rotates 90° so open steel jaws slam down toward the ground!)
		if _hammer_timer > 0.0:
			var swing_up := int(_anim_time * 14.0) % 2 == 0
			var hcol: Color = P8.YELLOW if int(_anim_time * 16.0) % 2 == 0 else P8.WHITE
			if swing_up:
				# Held upright overhead: vertical handle + open U-jaw wrench head on top
				draw_rect(Rect2(px - 1, py - 19, 2, 7), P8.BLUE, true)
				draw_rect(Rect2(px - 5, py - 24, 10, 5), P8.LIGHT_GRAY, true)
				draw_rect(Rect2(px - 2, py - 24, 4, 3), P8.BLACK, true) # Open wrench notch
				draw_rect(Rect2(px - 5, py - 24, 3, 1), hcol, true)
				draw_rect(Rect2(px + 2, py - 24, 3, 1), hcol, true)
			else:
				# Swung forward & downward: horizontal handle + vertical open wrench jaws slamming down!
				var dir := float(_p_facing)
				var h_start := px + (4.0 if dir > 0.0 else -11.0)
				draw_rect(Rect2(h_start, py - 8, 7, 2), P8.BLUE, true)
				var m_x := px + (10.0 if dir > 0.0 else -15.0)
				draw_rect(Rect2(m_x, py - 11, 5, 10), P8.LIGHT_GRAY, true)
				draw_rect(Rect2(m_x + (2.0 if dir > 0.0 else 0.0), py - 8, 3, 4), P8.BLACK, true) # Open jaws
				draw_rect(Rect2(m_x, py - 2, 5, 1), hcol, true) # Impact edge facing ground!

	# 10. Sparks & Popups
	for s in _sparks:
		var sp: Vector2 = s["pos"]
		var sz := 2.0 if float(s["age"]) < float(s["life"]) * 0.5 else 1.0
		draw_rect(Rect2(floorf(sp.x), floorf(sp.y), sz, sz), s["col"], true)
	for pop in _popups:
		var pp: Vector2 = pop["pos"]
		draw_string(SILKSCREEN, Vector2(floorf(pp.x - 32.0), floorf(pp.y)), str(pop["text"]), HORIZONTAL_ALIGNMENT_CENTER, 64.0, 8, pop["col"])

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_draw_hud()
	draw_boxed_banner(108.0, P8.RED, P8.WHITE)


func _draw_hud() -> void:
	draw_rect(Rect2(0, 0, 320, 24), P8.BLACK, true)
	draw_line(Vector2(0, 24), Vector2(320, 24), P8.DARK_GRAY, 1.0, false)
	draw_string(SILKSCREEN, Vector2(6, 10), "SCORE %06d" % _score, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, P8.WHITE)
	draw_string(SILKSCREEN, Vector2(106, 10), "HI %06d" % _best, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, P8.INDIGO)
	draw_string(SILKSCREEN, Vector2(236, 10), "STAGE %02d" % _stage, HORIZONTAL_ALIGNMENT_RIGHT, 78.0, 8, P8.ORANGE)

	draw_string(SILKSCREEN, Vector2(6, 21), "LIVES %d" % maxi(_lives, 0), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, P8.RED)
	var b_col: Color = P8.YELLOW if _bonus > 1000 else P8.RED
	draw_string(SILKSCREEN, Vector2(236, 21), "BONUS %04d" % _bonus, HORIZONTAL_ALIGNMENT_RIGHT, 78.0, 8, b_col)
