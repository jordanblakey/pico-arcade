extends ArcadeWorld
## 320x240 PICO-8 Vortex (1981 Tempest tribute in E Whole-Tone, vertical 3:4 cabinet).
## Stage 1: Classic 16-lane Circle web, Flippers, Rim-Chase, Superzapper, Warp Tunnel.
## Stage 2+: Tankers (split into 2 Flippers), Spikers (leave shootable lane spikes), new web shapes.
## Stage 3+: Fuseballs (crackling edge-crawlers) + faster multi-wave assaults.

const GAME_ID := "vortex"

# Vertical 3:4 cabinet bounds inside 320x240
const PLAY_LEFT := 64.0
const PLAY_RIGHT := 256.0
const CENTER := Vector2(160.0, 124.0)

const WEB_NAMES := ["CIRCLE", "SQUARE", "PLUS", "STAR", "V-WALL", "HORIZON"]
const WEB_COLORS := [P8.BLUE, P8.RED, P8.YELLOW, P8.GREEN, P8.PINK, P8.ORANGE]

# Web geometry (rim points & inner vanishing-pit points)
var _rim_pts: PackedVector2Array = PackedVector2Array()
var _pit_pts: PackedVector2Array = PackedVector2Array()
var _lane_count := 16
var _web_closed := true
var _web_col: Color = P8.BLUE

# Player state
var _lane := 0
var _step_cd := 0.0
var _hold_time := 0.0
var _mouse_spin_accum := 0.0
var _mouse_firing := false
var _fire_cd := 0.0
var _burst_shots := 0
var _burst_cd := 0.0
var _zapper_charges := 2   # 2 = Full Web Clear, 1 = Single-Target Zap, 0 = Empty (recharges each stage & respawn!)
var _zapper_flash := 0.0
var _alive := true
var _respawn_timer := 0.0

# Stage & Warp state
var _enemies_to_spawn := 0
var _spawn_timer := 0.0
var _warping := false
var _warp_t := 0.0
var _warp_scroll := 0.0
var _arriving := false
var _arrive_t := 0.0

# Entities
var _shots: Array[Dictionary] = []        # player shots: {lane, depth}
var _eshots: Array[Dictionary] = []       # enemy shots: {lane, depth}
var _enemies: Array[Dictionary] = []      # {kind, lane, depth, speed, flip_cd, flip_dir, state, anim}
var _spikes: Array[float] = []            # per-lane spike depth (0.0 = none, up to 0.85)
var _sparks: Array[Dictionary] = []
var _popups: Array[Dictionary] = []


func start_new_game() -> void:
	begin_session(GAME_ID, 3)
	_init_sfx()
	_start_stage(1, true)


func debug_jump_stage(delta: int = 1) -> void:
	if delta > 0:
		# Trigger the full 2-phase Warp Tunnel + thruster roar transition!
		_enemies_to_spawn = 0
		_enemies.clear()
		_eshots.clear()
		_shots.clear()
		_alive = true
		_arriving = false
		_warping = true
		_warp_t = 0.0
		_warp_scroll = 0.0
		show_banner("WARP!", 1.35)
		if sfx:
			sfx.play("vx_warp", 0.0, -3.5)
			sfx.play("vx_warp_thruster", 0.0, 1.5)
		queue_redraw()
	else:
		_start_stage(maxi(1, _stage + delta), false)


func _init_sfx() -> void:
	if sfx == null:
		return
	# E Whole-Tone (E4 = 329.63 Hz: E, F#, G#, A#, C, D, E)
	var e4 := 329.63
	var sc := RetroSFX.build_scale(e4, RetroSFX.SCALE_WHOLE_TONE)
	var e3 := e4 * 0.5
	var gs3 := RetroSFX.note_hz(e3, 4)
	var c4 := RetroSFX.note_hz(e3, 8)
	var fs4 := sc[1]
	var gs4 := sc[2]
	var as4 := sc[3]
	var c5 := sc[4]
	var d5 := sc[5]
	var e5 := sc[6]
	var gs5 := gs4 * 2.0
	var c6 := c5 * 2.0
	var e6 := e5 * 2.0
	var T := -1.0

	var e2 := e3 * 0.5
	sfx.add_arpeggio("vx_step", [e5], 0.018, 0.16, "pulse25")
	# Full-bodied Tempest POKEY bolt: short low-end thump attack (G#3->E2) + longer rising wet high-end tail (E3->E5)
	sfx.add_sweep("vx_fire", 0.065, gs3, e2, 0.34, "square", 0.05)
	sfx.add_sweep("vx_fire_zhew", 0.155, e3, e5, 0.24, "pulse25", 0.26)
	sfx.add_arpeggio("vx_hit", [c5, e5, gs5], 0.025, 0.24, "square")
	sfx.add_arpeggio("vx_flip", [as4, d5], 0.024, 0.18, "poly5")
	sfx.add_arpeggio("vx_zapper", [e4, gs4, c5, e5, gs5, c6, e6, c6, gs5, e5], 0.032, 0.34, "pulse25")
	sfx.add_arpeggio("vx_warp", [e4, fs4, gs4, as4, c5, d5, e5, fs4 * 2.0, gs5, e6], 0.055, 0.28, "pulse25")
	# Continuous 3.30s immersive Doppler thruster roar (0.85s punchy exit -> 2.45s gradual horizon arrival!)
	sfx.add_thruster_arc("vx_warp_thruster", 3.30, 130.0, 4800.0, 0.26, e2, 0.62)
	sfx.add_noise("vx_die", 0.58, 2200.0, 120.0, 68.0, 0.50)
	sfx.add_jingle(
		"vx_intro",
		[e4, gs4, c5, e5, d5, c5, gs4, T, e5, T],
		[e3, 0.0, gs3, 0.0, c4, 0.0, e3, T, e3, T],
		0.068, 0.25
	)


func _start_stage(stage_num: int, play_intro: bool, arrive_zoom: bool = false) -> void:
	_stage = stage_num
	_build_web((stage_num - 1) % WEB_NAMES.size())
	_web_col = WEB_COLORS[int(floorf(float(stage_num - 1) / 2.0)) % WEB_COLORS.size()]
	_lane = int(float(_lane_count) * 0.5) if not _web_closed else int(float(_lane_count) * 0.25)
	_zapper_charges = 2
	_zapper_flash = 0.0
	_burst_shots = 0
	_burst_cd = 0.0
	_alive = true
	_respawn_timer = 0.0
	_warping = false
	_warp_t = 0.0
	_arriving = arrive_zoom
	_arrive_t = 0.0
	_shots.clear()
	_eshots.clear()
	_enemies.clear()
	_sparks.clear()
	_popups.clear()
	_spikes.clear()
	_spikes.resize(_lane_count)
	for i in _lane_count:
		_spikes[i] = 0.0

	_enemies_to_spawn = 10 + stage_num * 3
	_spawn_timer = 0.65

	show_banner("STAGE %d" % stage_num, 1.4)
	if play_intro and sfx:
		sfx.play("vx_intro", 0.0, -3.5)
	queue_redraw()


func _build_web(shape_idx: int) -> void:
	_rim_pts.clear()
	_pit_pts.clear()
	var rx := 82.0
	var ry := 92.0
	var pit_scale := 0.20

	match shape_idx:
		0:  # CIRCLE (16-lane classic Stage 1!)
			_lane_count = 16
			_web_closed = true
			for i in _lane_count:
				var a := float(i) * TAU / float(_lane_count)
				var pt := Vector2(cos(a) * rx, sin(a) * ry)
				_rim_pts.append(CENTER + pt)
				_pit_pts.append(CENTER + pt * pit_scale)
		1:  # SQUARE (16 lanes: 4 per side)
			_lane_count = 16
			_web_closed = true
			var corners := [
				Vector2(-rx * 0.88, -ry * 0.86),
				Vector2(rx * 0.88, -ry * 0.86),
				Vector2(rx * 0.88, ry * 0.86),
				Vector2(-rx * 0.88, ry * 0.86),
			]
			for s in 4:
				var a: Vector2 = corners[s]
				var b: Vector2 = corners[(s + 1) % 4]
				for k in 4:
					var pt := a.lerp(b, float(k) / 4.0)
					_rim_pts.append(CENTER + pt)
					_pit_pts.append(CENTER + pt * pit_scale)
		2:  # PLUS (16-lane cross)
			_lane_count = 16
			_web_closed = true
			var pts_raw := [
				Vector2(-26, -86), Vector2(0, -86), Vector2(26, -86),
				Vector2(26, -34), Vector2(80, -34), Vector2(80, 0), Vector2(80, 34),
				Vector2(26, 34), Vector2(26, 86), Vector2(0, 86), Vector2(-26, 86),
				Vector2(-26, 34), Vector2(-80, 34), Vector2(-80, 0), Vector2(-80, -34),
				Vector2(-26, -34),
			]
			for pt in pts_raw:
				_rim_pts.append(CENTER + pt)
				_pit_pts.append(CENTER + pt * pit_scale)
		3:  # STAR (16-lane 8-point star)
			_lane_count = 16
			_web_closed = true
			for i in _lane_count:
				var a := float(i) * TAU / float(_lane_count) - PI * 0.5
				var mult := 1.0 if i % 2 == 0 else 0.58
				var pt := Vector2(cos(a) * rx * mult, sin(a) * ry * mult)
				_rim_pts.append(CENTER + pt)
				_pit_pts.append(CENTER + pt * pit_scale)
		4:  # V-WALL (12-lane open wide V-trough)
			_lane_count = 12
			_web_closed = false
			for i in range(_lane_count + 1):
				var u := float(i) / float(_lane_count)
				var x := lerpf(-rx, rx, u)
				var y := lerpf(-24.0, 82.0, 1.0 - absf(u * 2.0 - 1.0))
				var pt := Vector2(x, y)
				_rim_pts.append(CENTER + pt)
				_pit_pts.append(CENTER + Vector2(x * 0.24, y * 0.24 - 38.0))
		_:  # HORIZON (12-lane open curved rim)
			_lane_count = 12
			_web_closed = false
			for i in range(_lane_count + 1):
				var u := float(i) / float(_lane_count)
				var x := lerpf(-rx, rx, u)
				var arch := sin(u * PI) * 28.0
				var pt := Vector2(x, 76.0 - arch)
				_rim_pts.append(CENTER + pt)
				_pit_pts.append(CENTER + Vector2(x * 0.25, -48.0 - arch * 0.25))


func _lane_edges(lane: int, depth: float) -> Array[Vector2]:
	var i0 := clampi(lane, 0, _rim_pts.size() - 1)
	var i1 := (i0 + 1) % _rim_pts.size() if _web_closed else mini(i0 + 1, _rim_pts.size() - 1)
	var t := pow(clampf(depth, 0.0, 1.25), 1.85)
	var p0 := _pit_pts[i0].lerp(_rim_pts[i0], t)
	var p1 := _pit_pts[i1].lerp(_rim_pts[i1], t)
	return [p0, p1]


func _lane_center(lane: int, depth: float) -> Vector2:
	var e := _lane_edges(lane, depth)
	return (e[0] + e[1]) * 0.5


func _step_lane(lane: int, dir: int) -> int:
	if _web_closed:
		return posmod(lane + dir, _lane_count)
	return clampi(lane + dir, 0, _lane_count - 1)


func _process(delta: float) -> void:
	step_common_timers(delta)
	_step_particles(delta)
	if _zapper_flash > 0.0:
		_zapper_flash = maxf(0.0, _zapper_flash - delta * 2.4)

	if _game_over:
		queue_redraw()
		return

	if _warping:
		_step_warp(delta)
		queue_redraw()
		return

	if _arriving:
		_step_player_move_only(delta)
		_arrive_t += delta
		if _arrive_t >= 2.35:
			_arriving = false
		queue_redraw()
		return

	if not _alive:
		_respawn_timer -= delta
		if _respawn_timer <= 0.0:
			if _lives <= 0:
				trigger_game_over(GAME_ID)
			else:
				_alive = true
				_zapper_charges = 2
				_enemies.clear()
				_eshots.clear()
				_shots.clear()
		queue_redraw()
		return

	_step_player(delta)
	_step_spawner(delta)
	_step_shots(delta)
	_step_enemies(delta)
	_step_enemy_shots(delta)

	# Check stage clear -> launch Warp Tunnel!
	if _enemies_to_spawn <= 0 and _enemies.is_empty() and _alive:
		_warping = true
		_warp_t = 0.0
		_warp_scroll = 0.0
		_shots.clear()
		_eshots.clear()
		add_score(500 * _stage)
		var has_spikes := false
		for sp in _spikes:
			if sp > 0.20:
				has_spikes = true
				break
		show_banner("DODGE SPIKES!" if has_spikes else "WARP!", 1.35)
		if sfx:
			sfx.play("vx_warp", 0.0, -3.5)
			sfx.play("vx_warp_thruster", 0.0, 1.5)

	queue_redraw()


func _step_warp(delta: float) -> void:
	_step_player_move_only(delta)
	# Authentic Tempest: you can shoot spikes in your lane during Warp!
	if _fire_cd > 0.0:
		_fire_cd -= delta
	if (Input.is_action_pressed("arcade_a") or _mouse_firing) and _fire_cd <= 0.0 and _shots.size() < 8:
		_shots.append({"lane": _lane, "depth": 0.94})
		_fire_cd = 0.048
		if sfx:
			sfx.play("vx_fire", 0.0, -5.5)
			sfx.play("vx_fire_zhew", 0.0, -7.0)
	_step_shots(delta)

	_warp_t += delta
	_warp_scroll += delta * 3.4
	# Give 0.38s lead-in to steer off or shoot green spikes before exiting the old tube
	if _warp_t > 0.38 and _warp_t < 0.78 and _spikes[_lane] > 0.25:
		_spikes[_lane] = 0.0
		_kill_player("SPIKED IN WARP!")
		_warping = false
		return
	if _warp_t >= 0.85:
		_start_stage(_stage + 1, false, true)


func _step_player_move_only(delta: float) -> void:
	var move := Input.get_axis("arcade_left", "arcade_right")
	var stick_x := ArcadeManager.get_left_stick().x
	if absf(stick_x) > 0.22:
		move = clampf(move + stick_x, -1.0, 1.0)

	if _step_cd > 0.0:
		_step_cd -= delta
	if absf(move) > 0.25:
		_hold_time += delta
		if _step_cd <= 0.0:
			mark_acted()
			var dir := 1 if move > 0.0 else -1
			var next_lane := _step_lane(_lane, dir)
			if next_lane != _lane:
				_lane = next_lane
				if sfx:
					sfx.play("vx_step", 0.0, -13.0)
			# Deliberate 1-2 lane precision at start (0.115s), ramping to spinner-speed (0.038s) when held
			if _hold_time < 0.24:
				_step_cd = 0.115
			else:
				var ramp := clampf((_hold_time - 0.24) / 0.28, 0.0, 1.0)
				_step_cd = lerpf(0.085, 0.038, ramp)
	else:
		_hold_time = 0.0
		_step_cd = 0.0


func handle_mouse_input(event: InputEvent, _vp_pos: Vector2) -> void:
	if _game_over or not _alive or _rim_pts.is_empty():
		return
	if event is InputEventMouseMotion:
		# Horizontal mouse X acts like a 1981 optical spinner dial (screen-space px on 800px display)
		const PX_PER_LANE := 36.0
		_mouse_spin_accum += event.relative.x
		var steps := int(_mouse_spin_accum / PX_PER_LANE)
		if steps != 0:
			_mouse_spin_accum -= float(steps) * PX_PER_LANE
			var dir := 1 if steps > 0 else -1
			var moved := false
			for _k in absi(steps):
				var next_lane := _step_lane(_lane, dir)
				if next_lane != _lane:
					_lane = next_lane
					moved = true
			if moved and sfx:
				sfx.play("vx_step", 0.0, -15.0)
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_mouse_firing = event.pressed
			if event.pressed:
				mark_acted()
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			_trigger_zapper()
		elif event.pressed and (event.button_index == MOUSE_BUTTON_WHEEL_UP or event.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			# Scroll wheel acts as a physical free-spinning rotary dial!
			var dir := 1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1
			var next_lane := _step_lane(_lane, dir)
			if next_lane != _lane:
				_lane = next_lane
				mark_acted()
				if sfx:
					sfx.play("vx_step", 0.0, -14.0)


func _step_player(delta: float) -> void:
	_step_player_move_only(delta)

	if _fire_cd > 0.0:
		_fire_cd -= delta
	if _burst_cd > 0.0:
		_burst_cd -= delta
	var firing := Input.is_action_pressed("arcade_a") or _mouse_firing
	if not firing:
		_burst_shots = 0
	elif _fire_cd <= 0.0 and _burst_cd <= 0.0 and _shots.size() < 8:
		mark_acted()
		_shots.append({"lane": _lane, "depth": 0.94})
		_fire_cd = 0.048
		_burst_shots += 1
		if _burst_shots >= 8:
			_burst_shots = 0
			_burst_cd = 0.46
		if sfx:
			sfx.play("vx_fire", 0.0, -5.5)
			sfx.play("vx_fire_zhew", 0.0, -7.0)

	# Authentic 2-tier Superzapper (X / B or Right Click)
	if Input.is_action_just_pressed("arcade_b"):
		_trigger_zapper()


func _trigger_zapper() -> void:
	if _warping or not _alive or _zapper_charges <= 0:
		return
	mark_acted()
	_zapper_flash = 1.0
	_shake = 0.85 if _zapper_charges == 2 else 0.45
	if _zapper_charges == 2:
		_eshots.clear()
		for e in _enemies:
			var ep := _lane_center(int(e["lane"]), float(e["depth"]))
			add_score(150)
			_spawn_burst(ep, [P8.WHITE, P8.PINK, P8.YELLOW], 8, 60.0, 0.35)
		_enemies.clear()
		show_banner("SUPERZAPPER!", 1.0)
	else:
		# Second charge zaps the enemy closest to the rim!
		var best_idx := -1
		var best_d := -1.0
		for i in _enemies.size():
			var d := float(_enemies[i]["depth"])
			if d > best_d:
				best_d = d
				best_idx = i
		if best_idx >= 0:
			_destroy_enemy(best_idx)
		show_banner("ZAP!", 0.65)
	_zapper_charges -= 1
	if sfx:
		sfx.play("vx_zapper", 0.0, -2.5)
	rumble(0.45, 0.70, 0.25)


func _step_spawner(delta: float) -> void:
	if _enemies_to_spawn <= 0:
		return
	var max_active := mini(5 + _stage * 2, 13)
	if _enemies.size() >= max_active:
		return
	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		_spawn_timer = maxf(0.42, 1.18 - float(_stage - 1) * 0.11)
		_enemies_to_spawn -= 1
		var lane := randi() % _lane_count
		var kind := "flipper"
		var roll := randf()
		if _stage >= 3 and roll < 0.20:
			kind = "fuseball"
		elif _stage >= 2 and roll < 0.44:
			kind = "spiker"
		elif _stage >= 2 and roll < 0.65:
			kind = "tanker"
		var spd := 0.22 + minf(float(_stage - 1) * 0.028, 0.22) + randf_range(-0.02, 0.04)
		if kind == "fuseball":
			spd *= 1.25
		_enemies.append({
			"kind": kind,
			"lane": lane,
			"depth": 0.02,
			"speed": spd,
			"flip_cd": randf_range(0.55, 1.15),
			"flip_dir": 1 if randf() < 0.5 else -1,
			"shot_cd": randf_range(1.2, 2.4),
			"retreating": false,
			"latch_cd": 0.24,
		})


func _step_shots(delta: float) -> void:
	for i in range(_shots.size() - 1, -1, -1):
		var s: Dictionary = _shots[i]
		var prev_d := float(s["depth"])
		var d := prev_d - 1.55 * delta
		s["depth"] = d
		var sl := int(s["lane"])

		if d <= 0.02:
			_shots.remove_at(i)
			continue

		# Hit enemy shot?
		var hit_something := false
		for j in range(_eshots.size() - 1, -1, -1):
			var es: Dictionary = _eshots[j]
			if int(es["lane"]) == sl and absf(float(es["depth"]) - d) < 0.11:
				var ep := _lane_center(sl, float(es["depth"]))
				_spawn_burst(ep, [P8.WHITE, P8.ORANGE], 4, 38.0, 0.18)
				_eshots.remove_at(j)
				hit_something = true
				break
		if hit_something:
			_shots.remove_at(i)
			continue

		# Hit climbing enemy inside the tube (rim Flippers at depth >= 0.98 must be dodged or Superzapped!)
		for j in range(_enemies.size() - 1, -1, -1):
			var e: Dictionary = _enemies[j]
			var ed := float(e["depth"])
			if int(e["lane"]) == sl and ed < 0.98 and absf(ed - d) < 0.12:
				_destroy_enemy(j)
				hit_something = true
				break
		if hit_something:
			_shots.remove_at(i)
			continue

		# Chip away at green lane spike?
		if _spikes[sl] > 0.04 and d <= _spikes[sl] and prev_d >= _spikes[sl] - 0.12:
			_spikes[sl] = maxf(0.0, _spikes[sl] - 0.14)
			var sp := _lane_center(sl, _spikes[sl])
			_spawn_burst(sp, [P8.GREEN, P8.YELLOW], 4, 30.0, 0.18)
			add_score(10)
			_shots.remove_at(i)


func _destroy_enemy(idx: int) -> void:
	var e: Dictionary = _enemies[idx]
	var kind := str(e["kind"])
	var el := int(e["lane"])
	var ed := float(e["depth"])
	var pos := _lane_center(el, ed)
	_enemies.remove_at(idx)

	var pts := 150
	var cols: Array[Color] = [P8.WHITE, P8.RED, P8.YELLOW]
	if kind == "tanker":
		pts = 100
		cols = [P8.WHITE, P8.PINK, P8.BLUE]
		# Splits into 2 Flippers in adjacent lanes!
		for off in [-1, 1]:
			_enemies.append({
				"kind": "flipper",
				"lane": _step_lane(el, off),
				"depth": ed,
				"speed": float(e["speed"]) * 1.15,
				"flip_cd": 0.6,
				"flip_dir": off,
				"shot_cd": 1.6,
				"retreating": false,
				"latch_cd": 0.24,
			})
	elif kind == "spiker":
		pts = 50
		cols = [P8.WHITE, P8.GREEN, P8.YELLOW]
	elif kind == "fuseball":
		pts = 250
		cols = [P8.WHITE, P8.YELLOW, P8.PINK]

	add_score(pts)
	_spawn_burst(pos, cols, 9, 55.0, 0.30)
	_spawn_popup(pos, "+%d" % pts, cols[1])
	if sfx:
		sfx.play("vx_hit", 0.0, -5.0)
	rumble(0.14, 0.08, 0.05)


func _step_enemies(delta: float) -> void:
	for i in range(_enemies.size() - 1, -1, -1):
		var e: Dictionary = _enemies[i]
		var kind := str(e["kind"])
		var el := int(e["lane"])
		var ed := float(e["depth"])
		var spd := float(e["speed"])

		if kind == "spiker":
			if not bool(e["retreating"]):
				ed += spd * delta
				_spikes[el] = maxf(_spikes[el], minf(ed, 0.84))
				if ed >= 0.78:
					e["retreating"] = true
			else:
				ed -= spd * 1.1 * delta
				if ed <= 0.03:
					_enemies.remove_at(i)
					continue
			e["depth"] = ed
		else:
			if ed < 1.0:
				ed = minf(1.0, ed + spd * delta)
				e["depth"] = ed
				# Flippers & Fuseballs can lane-hop while climbing on Stage 2+
				if (kind == "fuseball" or (kind == "flipper" and _stage >= 2)) and ed > 0.25:
					var fcd := float(e["flip_cd"]) - delta
					if fcd <= 0.0:
						fcd = randf_range(0.55, 1.05) if kind == "fuseball" else randf_range(0.85, 1.4)
						el = _step_lane(el, int(e["flip_dir"]))
						e["lane"] = el
						if sfx:
							sfx.play("vx_flip", 0.0, -12.0)
					e["flip_cd"] = fcd
			else:
				# On the rim! Flippers & Fuseballs chase the player along the rim!
				var fcd := float(e["flip_cd"]) - delta
				if fcd <= 0.0:
					fcd = maxf(0.42, 0.68 - float(_stage - 1) * 0.035)
					var dir := _chase_dir(el, _lane)
					el = _step_lane(el, dir)
					e["lane"] = el
					if sfx:
						sfx.play("vx_flip", 0.0, -10.0)
				e["flip_cd"] = fcd

		# Enemy shoots up its lane
		if ed > 0.15 and ed < 0.85 and kind != "fuseball":
			var scd := float(e["shot_cd"]) - delta
			if scd <= 0.0:
				scd = randf_range(1.6, 3.0)
				if _eshots.size() < 4 + _stage:
					_eshots.append({"lane": el, "depth": ed})
			e["shot_cd"] = scd

		# Rim capture: once an enemy reaches the rim and lands on your lane, you're caught!
		if el == _lane and ed >= 0.96:
			_kill_player("CAPTURED!")
			return


func _chase_dir(from_lane: int, to_lane: int) -> int:
	if from_lane == to_lane:
		return 0
	if not _web_closed:
		return 1 if to_lane > from_lane else -1
	var cw := posmod(to_lane - from_lane, _lane_count)
	var ccw := posmod(from_lane - to_lane, _lane_count)
	return 1 if cw <= ccw else -1


func _step_enemy_shots(delta: float) -> void:
	for i in range(_eshots.size() - 1, -1, -1):
		var es: Dictionary = _eshots[i]
		var d := float(es["depth"]) + (0.68 + float(_stage - 1) * 0.05) * delta
		es["depth"] = d
		if d >= 0.96:
			if int(es["lane"]) == _lane:
				_eshots.remove_at(i)
				_kill_player("BLASTED!")
				return
			_eshots.remove_at(i)


func _kill_player(msg: String) -> void:
	if not _alive:
		return
	_alive = false
	_lives -= 1
	_respawn_timer = 1.6
	_shake = 0.95
	var p := _lane_center(_lane, 1.0)
	_spawn_burst(p, [P8.WHITE, P8.YELLOW, P8.ORANGE, P8.RED], 22, 74.0, 0.55)
	show_banner(msg, 1.2)
	if sfx:
		sfx.play("vx_die", 0.0, -2.0)
	rumble(0.55, 0.85, 0.35)


func _spawn_burst(pos: Vector2, cols: Array[Color], count: int, speed: float, life: float) -> void:
	for i in count:
		var a := randf() * TAU
		var s := randf_range(speed * 0.35, speed)
		_sparks.append({
			"pos": pos,
			"vel": Vector2(cos(a), sin(a)) * s,
			"col": cols[i % cols.size()],
			"age": 0.0,
			"life": life * randf_range(0.65, 1.15),
		})


func _spawn_popup(pos: Vector2, text: String, col: Color) -> void:
	_popups.append({"pos": pos, "text": text, "col": col, "age": 0.0, "life": 0.65})


func _step_particles(delta: float) -> void:
	for i in range(_sparks.size() - 1, -1, -1):
		var s: Dictionary = _sparks[i]
		s["age"] = float(s["age"]) + delta
		if float(s["age"]) >= float(s["life"]):
			_sparks.remove_at(i)
		else:
			s["pos"] = Vector2(s["pos"]) + Vector2(s["vel"]) * delta
	for i in range(_popups.size() - 1, -1, -1):
		var pop: Dictionary = _popups[i]
		pop["age"] = float(pop["age"]) + delta
		pop["pos"] = Vector2(pop["pos"]) + Vector2(0.0, -16.0 * delta)
		if float(pop["age"]) >= float(pop["life"]):
			_popups.remove_at(i)


# --- Rendering (Strict 320x240 PICO-8, Vertical 3:4 Vector Cabinet) ---

func _draw() -> void:
	draw_rect(Rect2(0, 0, 320, 240), P8.BLACK, true)
	apply_shake_transform(3.5)

	_draw_web()
	_draw_spikes()
	_draw_shots()
	_draw_enemies()
	if _alive and not _arriving:
		_draw_claw()

	# Sparks & Popups
	for s in _sparks:
		var sp: Vector2 = s["pos"]
		var sz := 2.0 if float(s["age"]) < float(s["life"]) * 0.5 else 1.0
		draw_rect(Rect2(floorf(sp.x), floorf(sp.y), sz, sz), s["col"], true)
	for pop in _popups:
		var pp: Vector2 = pop["pos"]
		draw_string(SILKSCREEN, Vector2(floorf(pp.x - 16.0), floorf(pp.y)), str(pop["text"]), HORIZONTAL_ALIGNMENT_CENTER, 32.0, 8, pop["col"])

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_draw_side_bezels()
	draw_boxed_banner(106.0, P8.PINK, P8.WHITE)


func _draw_web() -> void:
	if _rim_pts.is_empty():
		return

	var base_col := _web_col
	if _zapper_flash > 0.0:
		base_col = P8.WHITE if int(_zapper_flash * 20.0) % 2 == 0 else P8.PINK

	var edge_count := _rim_pts.size() if _web_closed else _rim_pts.size() - 1
	var web_scale := 1.0
	if _warping:
		# Snappy 0.85s exit: old tube blasts right past the screen edge!
		web_scale = 1.0 + pow(_warp_t / 0.85, 2.0) * 3.4
	elif _arriving:
		# Gradual 2.35s 3D-perspective arrival (~3x exit): tiny on horizon, then rushes up to surround you!
		var u := clampf(_arrive_t / 2.35, 0.0, 1.0)
		web_scale = lerpf(0.02, 1.0, pow(u, 2.3))

	# Star-streaks radiating from horizon during warp exit & new-stage arrival
	if _warping or _arriving:
		var phase := _warp_t * 3.0 if _warping else _arrive_t * 3.0
		for k in 14:
			var ang := float(k) * TAU / 14.0 + 0.21
			var d0 := fmod(phase + float(k) * 0.19, 1.0)
			var d1 := minf(1.0, d0 + 0.12)
			var p0 := CENTER + Vector2(cos(ang), sin(ang)) * (pow(d0, 1.7) * 115.0)
			var p1 := CENTER + Vector2(cos(ang), sin(ang)) * (pow(d1, 1.7) * 115.0)
			draw_line(p0, p1, P8.WHITE if d0 > 0.55 else P8.LIGHT_GRAY, 1.0, false)

	# Radial lane rails (pit -> rim, both scaled together for seamless 3D zoom!)
	for i in _rim_pts.size():
		var p_in := CENTER + (_pit_pts[i] - CENTER) * web_scale
		var p_out := CENTER + (_rim_pts[i] - CENTER) * web_scale
		draw_line(p_in, p_out, base_col, 1.0, false)

	# Pit inner ring & outer rim ring
	for i in edge_count:
		var j := (i + 1) % _rim_pts.size()
		var i0 := CENTER + (_pit_pts[i] - CENTER) * web_scale
		var i1 := CENTER + (_pit_pts[j] - CENTER) * web_scale
		draw_line(i0, i1, P8.DARK_BLUE, 1.0, false)
		var r0 := CENTER + (_rim_pts[i] - CENTER) * web_scale
		var r1 := CENTER + (_rim_pts[j] - CENTER) * web_scale
		draw_line(r0, r1, base_col, 1.0, false)

	# Depth rings during Warp Tunnel (locked to the exact same scaled radial rails!)
	if _warping:
		for k in 3:
			var wd := fmod(_warp_scroll + float(k) * 0.33, 1.0)
			var wt := pow(wd, 1.85)
			var wcol: Color = P8.WHITE if wd > 0.7 else P8.PINK
			for i in edge_count:
				var j := (i + 1) % _rim_pts.size()
				var i0 := CENTER + (_pit_pts[i] - CENTER) * web_scale
				var i1 := CENTER + (_pit_pts[j] - CENTER) * web_scale
				var r0 := CENTER + (_rim_pts[i] - CENTER) * web_scale
				var r1 := CENTER + (_rim_pts[j] - CENTER) * web_scale
				var a := i0.lerp(r0, wt)
				var b := i1.lerp(r1, wt)
				draw_line(a, b, wcol, 1.0, false)

	# Highlight active player lane in crisp P8.YELLOW!
	if _alive and not _arriving:
		var i0 := _lane
		var i1 := (_lane + 1) % _rim_pts.size() if _web_closed else mini(_lane + 1, _rim_pts.size() - 1)
		var p_in0 := CENTER + (_pit_pts[i0] - CENTER) * web_scale
		var p_in1 := CENTER + (_pit_pts[i1] - CENTER) * web_scale
		var o0 := CENTER + (_rim_pts[i0] - CENTER) * web_scale
		var o1 := CENTER + (_rim_pts[i1] - CENTER) * web_scale
		draw_line(p_in0, o0, P8.YELLOW, 1.0, false)
		draw_line(p_in1, o1, P8.YELLOW, 1.0, false)
		draw_line(o0, o1, P8.YELLOW, 2.0, false)


func _draw_spikes() -> void:
	for i in _lane_count:
		if _spikes[i] <= 0.03:
			continue
		var p_start := _lane_center(i, 0.02)
		var p_end := _lane_center(i, _spikes[i])
		draw_line(p_start, p_end, P8.GREEN, 1.0, false)
		draw_rect(Rect2(floorf(p_end.x - 1), floorf(p_end.y - 1), 3, 3), P8.YELLOW, true)


func _draw_shots() -> void:
	for s in _shots:
		var d := float(s["depth"])
		var p := _lane_center(int(s["lane"]), d)
		var sz := 3.0 if d > 0.55 else 2.0
		draw_rect(Rect2(floorf(p.x - sz * 0.5), floorf(p.y - sz * 0.5), sz, sz), P8.YELLOW, true)
		draw_rect(Rect2(floorf(p.x), floorf(p.y), 1, 1), P8.WHITE, true)

	for es in _eshots:
		var d := float(es["depth"])
		var p := _lane_center(int(es["lane"]), d)
		var col: Color = P8.WHITE if int(_anim_time * 16.0) % 2 == 0 else P8.ORANGE
		draw_rect(Rect2(floorf(p.x - 2), floorf(p.y - 2), 4, 4), P8.RED, true)
		draw_rect(Rect2(floorf(p.x - 1), floorf(p.y - 1), 2, 2), col, true)


func _draw_enemies() -> void:
	var pulse := int(_anim_time * 10.0) % 2 == 0
	for e in _enemies:
		var kind := str(e["kind"])
		var el := int(e["lane"])
		var ed := float(e["depth"])
		var edges := _lane_edges(el, ed)
		var p0 := edges[0]
		var p1 := edges[1]
		var c := (p0 + p1) * 0.5
		var span := maxf(3.0, p0.distance_to(p1) * 0.42)

		if kind == "flipper":
			# Classic Tempest red bow-tie vector critter
			var d_vec := (p1 - p0).normalized()
			var n_vec := Vector2(-d_vec.y, d_vec.x)
			var a := c - d_vec * span - n_vec * (span * 0.55)
			var b := c - d_vec * span + n_vec * (span * 0.55)
			var d := c + d_vec * span - n_vec * (span * 0.55)
			var f := c + d_vec * span + n_vec * (span * 0.55)
			draw_line(a, f, P8.RED, 1.0, false)
			draw_line(b, d, P8.RED, 1.0, false)
			draw_line(a, b, P8.YELLOW if pulse else P8.RED, 1.0, false)
			draw_line(d, f, P8.YELLOW if pulse else P8.RED, 1.0, false)
		elif kind == "tanker":
			# Pink/Blue armored diamond-box that splits into 2 Flippers
			var r := maxf(2.5, span * 0.72)
			var pts := PackedVector2Array([
				c + Vector2(0, -r), c + Vector2(r, 0),
				c + Vector2(0, r), c + Vector2(-r, 0), c + Vector2(0, -r),
			])
			draw_polyline(pts, P8.PINK, 1.0, false)
			draw_rect(Rect2(floorf(c.x - 1), floorf(c.y - 1), 3, 3), P8.BLUE if pulse else P8.WHITE, true)
		elif kind == "spiker":
			# Green spiral critter
			var r := maxf(2.0, span * 0.65)
			draw_rect(Rect2(floorf(c.x - r * 0.5), floorf(c.y - r * 0.5), floorf(r), floorf(r)), P8.GREEN, false, 1.0)
			draw_rect(Rect2(floorf(c.x - 1), floorf(c.y - 1), 2, 2), P8.YELLOW if pulse else P8.GREEN, true)
		else:
			# Fuseball: crackling neon star orb
			var r := maxf(3.0, span * 0.8)
			var col: Color = P8.YELLOW if pulse else P8.PINK
			draw_line(c + Vector2(-r, 0), c + Vector2(r, 0), col, 1.0, false)
			draw_line(c + Vector2(0, -r), c + Vector2(0, r), P8.BLUE if pulse else P8.WHITE, 1.0, false)
			draw_rect(Rect2(floorf(c.x - 1), floorf(c.y - 1), 3, 3), P8.WHITE, true)


func _draw_claw() -> void:
	var edges := _lane_edges(_lane, 1.0)
	var p0 := edges[0]
	var p1 := edges[1]
	var mid := (p0 + p1) * 0.5
	var inward := (CENTER - mid).normalized()
	var tip := mid + inward * 8.0
	var out_l := p0.lerp(mid, 0.15) - inward * 3.0
	var out_r := p1.lerp(mid, 0.15) - inward * 3.0
	var notch := mid - inward * 1.5

	# Iconic Tempest yellow Blaster Claw
	var pts := PackedVector2Array([out_l, tip, out_r, notch, out_l])
	draw_colored_polygon(PackedVector2Array([out_l, tip, notch]), P8.ORANGE)
	draw_colored_polygon(PackedVector2Array([out_r, tip, notch]), P8.ORANGE)
	draw_polyline(pts, P8.YELLOW, 1.0, false)
	draw_rect(Rect2(floorf(tip.x - 1), floorf(tip.y - 1), 2, 2), P8.WHITE, true)


func _draw_side_bezels() -> void:
	draw_rect(Rect2(0, 0, PLAY_LEFT, 240), P8.BLACK, true)
	draw_rect(Rect2(PLAY_RIGHT, 0, 320.0 - PLAY_RIGHT, 240), P8.BLACK, true)
	# Neon 1981 Tempest Pink/Blue cabinet side trim
	draw_rect(Rect2(0, 0, 2, 240), P8.PINK, true)
	draw_rect(Rect2(2, 0, 1, 240), P8.BLUE, true)
	draw_rect(Rect2(318, 0, 2, 240), P8.PINK, true)
	draw_rect(Rect2(317, 0, 1, 240), P8.BLUE, true)
	draw_rect(Rect2(PLAY_LEFT - 1, 0, 1, 240), P8.DARK_BLUE, true)
	draw_rect(Rect2(PLAY_RIGHT, 0, 1, 240), P8.DARK_BLUE, true)

	# --- Left Bezel: SCORE / HI / ZAPPER / LIVES ---
	draw_string(SILKSCREEN, Vector2(6, 20), "SCORE", HORIZONTAL_ALIGNMENT_LEFT, 54.0, 8, P8.PINK)
	draw_string(SILKSCREEN, Vector2(6, 32), "%06d" % _score, HORIZONTAL_ALIGNMENT_LEFT, 54.0, 8, P8.WHITE)
	draw_string(SILKSCREEN, Vector2(6, 52), "HI", HORIZONTAL_ALIGNMENT_LEFT, 54.0, 8, P8.INDIGO)
	draw_string(SILKSCREEN, Vector2(6, 64), "%06d" % _best, HORIZONTAL_ALIGNMENT_LEFT, 54.0, 8, P8.LIGHT_GRAY)

	# 2-Tier Superzapper status (Full Clear -> Single Zap -> Empty)
	var z_col: Color = P8.YELLOW if _zapper_charges == 2 else (P8.ORANGE if _zapper_charges == 1 else P8.DARK_GRAY)
	draw_string(SILKSCREEN, Vector2(6, 94), "ZAPPER", HORIZONTAL_ALIGNMENT_LEFT, 54.0, 8, z_col)
	draw_rect(Rect2(6, 99, 20, 6), P8.DARK_BLUE, true)
	draw_rect(Rect2(29, 99, 20, 6), P8.DARK_BLUE, true)
	if _zapper_charges >= 1:
		draw_rect(Rect2(7, 100, 18, 4), z_col, true)
	if _zapper_charges >= 2:
		draw_rect(Rect2(30, 100, 18, 4), P8.YELLOW, true)

	# Spare ships
	draw_string(SILKSCREEN, Vector2(6, 196), "SHIPS", HORIZONTAL_ALIGNMENT_LEFT, 54.0, 8, P8.YELLOW)
	for i in mini(maxi(_lives - 1, 0), 4):
		var lx := 10.0 + float(i) * 12.0
		var ly := 212.0
		draw_line(Vector2(lx - 4, ly), Vector2(lx, ly - 5), P8.YELLOW, 1.0, false)
		draw_line(Vector2(lx + 4, ly), Vector2(lx, ly - 5), P8.YELLOW, 1.0, false)
		draw_line(Vector2(lx - 4, ly), Vector2(lx, ly - 2), P8.ORANGE, 1.0, false)
		draw_line(Vector2(lx + 4, ly), Vector2(lx, ly - 2), P8.ORANGE, 1.0, false)

	# --- Right Bezel: VORTEX / STAGE / WEB / LEGEND ---
	draw_string(SILKSCREEN, Vector2(PLAY_RIGHT + 6, 20), "VORTEX", HORIZONTAL_ALIGNMENT_LEFT, 54.0, 8, P8.PINK)
	draw_string(SILKSCREEN, Vector2(PLAY_RIGHT + 6, 40), "STAGE", HORIZONTAL_ALIGNMENT_LEFT, 54.0, 8, P8.LIGHT_GRAY)
	draw_string(SILKSCREEN, Vector2(PLAY_RIGHT + 6, 52), "%02d" % _stage, HORIZONTAL_ALIGNMENT_LEFT, 54.0, 8, P8.WHITE)
	var wname: String = WEB_NAMES[(_stage - 1) % WEB_NAMES.size()]
	draw_string(SILKSCREEN, Vector2(PLAY_RIGHT + 6, 70), wname, HORIZONTAL_ALIGNMENT_LEFT, 54.0, 8, _web_col)

	# Compact score legend
	draw_string(SILKSCREEN, Vector2(PLAY_RIGHT + 6, 174), "FLIP 150", HORIZONTAL_ALIGNMENT_LEFT, 56.0, 8, P8.RED)
	draw_string(SILKSCREEN, Vector2(PLAY_RIGHT + 6, 190), "TANK 100", HORIZONTAL_ALIGNMENT_LEFT, 56.0, 8, P8.PINK)
	draw_string(SILKSCREEN, Vector2(PLAY_RIGHT + 6, 206), "SPIKE 50", HORIZONTAL_ALIGNMENT_LEFT, 56.0, 8, P8.GREEN)
	draw_string(SILKSCREEN, Vector2(PLAY_RIGHT + 6, 222), "FUSE 250", HORIZONTAL_ALIGNMENT_LEFT, 56.0, 8, P8.YELLOW)
