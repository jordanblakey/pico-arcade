extends ArcadeWorld
## 320x240 PICO-8 Star Guard (1981 Defender tribute in F Minor).
## Stage 1: Wrap-around planet, live top Scanner Radar, Landers abducting Humanoids,
## mid-air catch & ground rescue, Mutants, Planet Explosion, and Smart Bombs.
## Wave 2+: Bombers (space mines) and Pods (burst into Swarmers).

const GAME_ID := "starguard"

const WORLD_W := 1280.0       # 4 full 320px screens wide, seamless wrap-around!
const PLAY_TOP := 36.0        # Below top HUD + Scanner Radar
const PLAY_BOTTOM := 234.0
const SCANNER_RECT := Rect2(88.0, 3.0, 144.0, 29.0)

const SHIP_ACCEL_X := 340.0
const SHIP_MAX_VX := 310.0
const SHIP_DRAG_X := 2.4
const SHIP_VY := 132.0

# Terrain & Stars
var _terrain: Array[float] = []   # 64 samples across WORLD_W (step = 20px)
var _stars: Array[Dictionary] = []
var _planet_alive := true

# Camera & Player
var _cam_x := 0.0
var _cam_lead := 74.0
var _ship_pos := Vector2(640.0, 130.0)
var _ship_vel := Vector2.ZERO
var _facing := 1                  # +1 right, -1 left
var _thrusting := false
var _fire_cd := 0.0
var _smart_bombs := 3
var _bomb_flash := 0.0
var _carrying_human: Dictionary = {}
var _alive := true
var _respawn_timer := 0.0
var _invuln_timer := 0.0

# Wave state
var _wave_clear_timer := 0.0
var _abduct_sfx_cd := 0.0

# Entities
var _humans: Array[Dictionary] = []   # {x, y, state: "walk"/"abducted"/"falling"/"carried"/"dead", fall_start_y, dir}
var _enemies: Array[Dictionary] = []  # {kind, x, y, vx, vy, state, target_h, shot_cd, anim}
var _lasers: Array[Dictionary] = []   # {x, y, dir, len, age}
var _eshots: Array[Dictionary] = []   # {x, y, vx, vy, life, is_mine}
var _sparks: Array[Dictionary] = []
var _popups: Array[Dictionary] = []


func _ready() -> void:
	_init_stars()


func start_new_game() -> void:
	begin_session(GAME_ID, 3)
	_init_sfx()
	_smart_bombs = 3
	_planet_alive = true
	_generate_terrain()
	_spawn_humans()
	_start_wave(1, true)


func debug_jump_stage(delta: int = 1) -> void:
	var target := maxi(1, _stage + delta)
	if not _planet_alive:
		_planet_alive = true
		_generate_terrain()
		_spawn_humans()
	_start_wave(target, false)


func _init_sfx() -> void:
	if sfx == null:
		return
	# F Minor (F4 = 349.23 Hz: F, G, Ab, Bb, C, Db, Eb, F)
	var f4 := 349.23
	var sc := RetroSFX.build_scale(f4, RetroSFX.SCALE_MINOR)
	var f3 := f4 * 0.5
	var c4 := RetroSFX.note_hz(f3, 7)
	var ab4 := sc[2]
	var bb4 := sc[3]
	var c5 := sc[4]
	var db5 := sc[5]
	var eb5 := sc[6]
	var f5 := sc[7]
	var ab5 := ab4 * 2.0
	var c6 := c5 * 2.0
	var db6 := db5 * 2.0
	var T := -1.0

	sfx.add_sweep("sg_laser", 0.085, f5, f3, 0.28, "pulse25", 0.22)
	sfx.add_noise("sg_explode", 0.26, 2600.0, 220.0, 116.54, 0.42)
	sfx.add_noise("sg_die", 0.65, 1900.0, 95.0, 58.27, 0.55)
	sfx.add_noise("sg_smartbomb", 0.55, 3200.0, 140.0, 87.31, 0.56)
	sfx.add_arpeggio("sg_abduct", [c6, db6, c6, db6], 0.055, 0.24, "square")
	sfx.add_arpeggio("sg_catch", [f4, ab4, c5, f5], 0.045, 0.28, "pulse25")
	sfx.add_arpeggio("sg_save", [c5, f5, ab5, c6], 0.055, 0.30, "pulse25")
	sfx.add_arpeggio("sg_mutate", [f5, db5, bb4, ab4, f4], 0.045, 0.26, "poly5")
	sfx.add_jingle(
		"sg_intro",
		[f4, ab4, c5, f5, eb5, c5, T, f5, T],
		[f3, 0.0, c4, 0.0, f3, 0.0, T, f3, T],
		0.068, 0.26
	)
	sfx.add_jingle(
		"sg_wave_clear",
		[f4, ab4, c5, f5, T, ab5, f5, T, T],
		[f3, 0.0, c4, f3, T, c4, f3, T, T],
		0.068, 0.28
	)


func _init_stars() -> void:
	_stars.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 198102
	for i in 72:
		var c: Color = P8.WHITE if i % 8 == 0 else (P8.LIGHT_GRAY if i % 3 == 0 else P8.DARK_GRAY)
		_stars.append({
			"x": float(rng.randi_range(0, int(WORLD_W) - 1)),
			"y": float(rng.randi_range(int(PLAY_TOP) + 4, 178)),
			"col": c,
		})


func _generate_terrain() -> void:
	_terrain.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 8104
	var samples := 64
	_terrain.resize(samples)
	for i in samples:
		var a := float(i) * TAU / float(samples)
		var ridge := sin(a * 3.0) * 14.0 + cos(a * 7.0) * 9.0 + float(rng.randi_range(-7, 7))
		_terrain[i] = clampf(212.0 + ridge, 184.0, 230.0)


func _terrain_y_at(wx: float) -> float:
	if not _planet_alive or _terrain.is_empty():
		return PLAY_BOTTOM
	var x := fposmod(wx, WORLD_W)
	var step := WORLD_W / float(_terrain.size())
	var idx := int(x / step) % _terrain.size()
	var nxt := (idx + 1) % _terrain.size()
	var t := fmod(x, step) / step
	return lerpf(_terrain[idx], _terrain[nxt], t)


func _wrap_x(wx: float) -> float:
	return fposmod(wx, WORLD_W)


func _wrapped_dx(from_x: float, to_x: float) -> float:
	var d := fposmod(to_x - from_x + WORLD_W * 0.5, WORLD_W) - WORLD_W * 0.5
	return d


func _world_to_screen_x(wx: float) -> float:
	return _wrapped_dx(_cam_x, wx) + 160.0


func _spawn_humans() -> void:
	_humans.clear()
	for i in 10:
		var hx := _wrap_x(64.0 + float(i) * (WORLD_W / 10.0) + randf_range(-24.0, 24.0))
		_humans.append({
			"x": hx,
			"y": _terrain_y_at(hx) - 3.0,
			"state": "walk",
			"fall_start_y": 0.0,
			"dir": 1.0 if i % 2 == 0 else -1.0,
		})


func _start_wave(wave_num: int, play_intro: bool) -> void:
	_stage = wave_num
	if wave_num > 1:
		_smart_bombs = mini(5, _smart_bombs + 1)
	_ship_pos = Vector2(640.0, 126.0)
	_ship_vel = Vector2.ZERO
	_facing = 1
	_cam_lead = 74.0
	_cam_x = _wrap_x(_ship_pos.x + _cam_lead)
	_carrying_human = {}
	_alive = true
	_invuln_timer = 1.6
	_wave_clear_timer = 0.0
	_lasers.clear()
	_eshots.clear()
	_enemies.clear()
	_sparks.clear()
	_popups.clear()

	# Spawn Landers (Stage 1+), plus Wave 2+ Bombers & Pods
	var lander_count := mini(8 + wave_num * 2, 18)
	for i in lander_count:
		var ex := _wrap_x(_ship_pos.x + randf_range(180.0, WORLD_W - 180.0))
		var ey := randf_range(PLAY_TOP + 12.0, 118.0)
		var kind := "mutant" if not _planet_alive else "lander"
		_enemies.append(_make_enemy(kind, ex, ey))

	if wave_num >= 2:
		var bomber_count := mini(2 + wave_num - 2, 5)
		for i in bomber_count:
			var bx := _wrap_x(_ship_pos.x + randf_range(220.0, WORLD_W - 220.0))
			_enemies.append(_make_enemy("bomber", bx, randf_range(PLAY_TOP + 18.0, 150.0)))
		var pod_count := mini(1 + (wave_num - 2), 4)
		for i in pod_count:
			var px := _wrap_x(_ship_pos.x + randf_range(260.0, WORLD_W - 260.0))
			_enemies.append(_make_enemy("pod", px, randf_range(PLAY_TOP + 18.0, 140.0)))

	show_banner("ATTACK WAVE %d" % wave_num, 1.5)
	if play_intro and sfx:
		sfx.play("sg_intro", 0.0, -3.5)
	queue_redraw()


func _make_enemy(kind: String, x: float, y: float) -> Dictionary:
	var vx := randf_range(28.0, 46.0) * (1.0 if randf() < 0.5 else -1.0)
	if kind == "mutant":
		vx *= 1.9
	elif kind == "swarmer":
		vx *= 2.1
	return {
		"kind": kind,
		"x": _wrap_x(x),
		"y": y,
		"vx": vx,
		"vy": randf_range(-18.0, 18.0),
		"state": "patrol",
		"target_h": null,
		"shot_cd": randf_range(1.4, 3.2),
		"anim": randf_range(0.0, TAU),
	}


func _process(delta: float) -> void:
	step_common_timers(delta)
	_step_particles(delta)
	if _bomb_flash > 0.0:
		_bomb_flash = maxf(0.0, _bomb_flash - delta * 2.8)
	if _invuln_timer > 0.0:
		_invuln_timer = maxf(0.0, _invuln_timer - delta)
	if _abduct_sfx_cd > 0.0:
		_abduct_sfx_cd = maxf(0.0, _abduct_sfx_cd - delta)

	if _game_over:
		queue_redraw()
		return

	if _wave_clear_timer > 0.0:
		_wave_clear_timer -= delta
		if _wave_clear_timer <= 0.0:
			_start_wave(_stage + 1, false)
		queue_redraw()
		return

	if not _alive:
		_respawn_timer -= delta
		if _respawn_timer <= 0.0:
			if _lives <= 0:
				trigger_game_over(GAME_ID)
			else:
				_alive = true
				_invuln_timer = 2.0
				_ship_vel = Vector2.ZERO
				_eshots.clear()
		queue_redraw()
		return

	_step_player(delta)
	_step_lasers(delta)
	_step_humans(delta)
	_step_enemies(delta)
	_step_enemy_shots(delta)

	# Check wave clear!
	if _enemies.is_empty() and _alive:
		var survivors := _count_living_humans()
		var bonus := survivors * 100
		if bonus > 0:
			add_score(bonus)
		_wave_clear_timer = 2.0
		show_banner("WAVE CLEAR! +%d" % bonus, 1.8)
		if sfx:
			sfx.play("sg_wave_clear", 0.0, -3.0)

	queue_redraw()


func _step_player(delta: float) -> void:
	var ix := Input.get_axis("arcade_left", "arcade_right")
	var iy := Input.get_axis("arcade_up", "arcade_down")
	var st := ArcadeManager.get_left_stick()
	if absf(st.x) > 0.16:
		ix = clampf(ix + st.x, -1.0, 1.0)
	if absf(st.y) > 0.16:
		iy = clampf(iy + st.y, -1.0, 1.0)

	_thrusting = absf(ix) > 0.12
	if _thrusting:
		mark_acted()
		_facing = 1 if ix > 0.0 else -1
		_ship_vel.x = clampf(_ship_vel.x + ix * SHIP_ACCEL_X * delta, -SHIP_MAX_VX, SHIP_MAX_VX)
	else:
		_ship_vel.x = lerpf(_ship_vel.x, 0.0, minf(1.0, delta * SHIP_DRAG_X))

	if absf(iy) > 0.12:
		mark_acted()
		_ship_vel.y = iy * SHIP_VY
	else:
		_ship_vel.y = lerpf(_ship_vel.y, 0.0, minf(1.0, delta * 10.0))

	_ship_pos.x = _wrap_x(_ship_pos.x + _ship_vel.x * delta)
	_ship_pos.y = clampf(_ship_pos.y + _ship_vel.y * delta, PLAY_TOP + 6.0, PLAY_BOTTOM - 6.0)

	# Smooth Williams Defender lead camera (gives wide forward sightline!)
	var target_lead := 74.0 * float(_facing)
	_cam_lead = lerpf(_cam_lead, target_lead, minf(1.0, delta * 5.2))
	_cam_x = _wrap_x(_ship_pos.x + _cam_lead)

	# Fire iconic Defender streak laser (tap Z / A — intentional tapping, no hold-spam!)
	if _fire_cd > 0.0:
		_fire_cd -= delta
	if Input.is_action_just_pressed("arcade_a") and _fire_cd <= 0.0 and _lasers.size() < 6:
		mark_acted()
		var sx := _wrap_x(_ship_pos.x + float(_facing) * 9.0)
		_lasers.append({
			"x": sx,
			"y": _ship_pos.y,
			"dir": _facing,
			"speed": maxf(260.0, absf(_ship_vel.x) + 180.0),
			"dist": 0.0,
			"seed": randi(),
		})
		_fire_cd = 0.055
		if sfx:
			sfx.play("sg_laser", 0.0, -7.0)

	# Smart Bomb (X / B): obliterates every visible enemy on screen!
	if Input.is_action_just_pressed("arcade_b") and _smart_bombs > 0:
		mark_acted()
		_smart_bombs -= 1
		_bomb_flash = 1.0
		_shake = 0.9
		_eshots.clear()
		for i in range(_enemies.size() - 1, -1, -1):
			var sx := _world_to_screen_x(float(_enemies[i]["x"]))
			if sx >= -10.0 and sx <= 330.0:
				_destroy_enemy(i, false, false)
		show_banner("SMART BOMB!", 0.9)
		if sfx:
			sfx.play("sg_smartbomb", 0.0, -2.0)
		rumble(0.55, 0.80, 0.28)


func _step_lasers(delta: float) -> void:
	for i in range(_lasers.size() - 1, -1, -1):
		var l: Dictionary = _lasers[i]
		# Authentic Defender laser: accelerates dramatically as it stretches away from the ship!
		var spd := minf(920.0, float(l["speed"]) + 1500.0 * delta)
		l["speed"] = spd
		var step_dist := spd * delta
		l["dist"] = float(l["dist"]) + step_dist
		l["x"] = _wrap_x(float(l["x"]) + float(l["dir"]) * step_dist)
		var lx := float(l["x"])
		var ly := float(l["y"])
		# Travels cleanly off the visible screen edge, capped so you can't snipe off-screen via radar
		var sx := _world_to_screen_x(lx)
		var tail_len := minf(float(l["dist"]), 116.0)
		var tail_end_sx := sx - float(l["dir"]) * tail_len
		if (float(l["dir"]) > 0.0 and tail_end_sx > 326.0) or (float(l["dir"]) < 0.0 and tail_end_sx < -6.0) or float(l["dist"]) > 480.0:
			_lasers.remove_at(i)
			continue

		# Only register hits while the leading bolt is on-screen (or within 20px of the edge)
		if sx < -20.0 or sx > 340.0:
			continue

		var hit := false
		for j in range(_enemies.size() - 1, -1, -1):
			var e: Dictionary = _enemies[j]
			# Check collision along the leading 28px of the blazing beam
			var rel := _wrapped_dx(lx, float(e["x"])) * float(l["dir"])
			if rel <= 8.0 and rel >= -28.0 and absf(ly - float(e["y"])) <= 8.0:
				_destroy_enemy(j, true)
				hit = true
				break
		if hit:
			_lasers.remove_at(i)


func _destroy_enemy(idx: int, allow_split: bool, play_sfx: bool = true) -> void:
	var e: Dictionary = _enemies[idx]
	var kind := str(e["kind"])
	var ex := float(e["x"])
	var ey := float(e["y"])

	# Release any abducted humanoid!
	if e["target_h"] is Dictionary:
		var h: Dictionary = e["target_h"]
		if str(h["state"]) == "abducted":
			h["state"] = "falling"
			h["fall_start_y"] = float(h["y"])

	_enemies.remove_at(idx)

	var pts := 150
	var cols: Array[Color] = [P8.WHITE, P8.GREEN, P8.YELLOW]
	if kind == "mutant":
		pts = 150
		cols = [P8.WHITE, P8.RED, P8.PINK]
	elif kind == "bomber":
		pts = 250
		cols = [P8.WHITE, P8.BLUE, P8.YELLOW]
	elif kind == "pod":
		pts = 1000
		cols = [P8.WHITE, P8.PINK, P8.YELLOW]
		if allow_split:
			for k in 3:
				_enemies.append(_make_enemy("swarmer", ex + randf_range(-8.0, 8.0), ey + randf_range(-8.0, 8.0)))
	elif kind == "swarmer":
		pts = 150
		cols = [P8.WHITE, P8.ORANGE, P8.RED]

	add_score(pts)
	_spawn_burst(ex, ey, cols, 10, 62.0, 0.34)
	_spawn_popup(ex, ey - 6.0, "+%d" % pts, cols[1])
	if play_sfx and sfx:
		sfx.play("sg_explode", 0.0, -5.0)
	if play_sfx:
		rumble(0.16, 0.10, 0.06)


func _step_humans(delta: float) -> void:
	for h in _humans:
		var st := str(h["state"])
		if st == "dead":
			continue
		if st == "walk":
			h["x"] = _wrap_x(float(h["x"]) + float(h["dir"]) * 6.0 * delta)
			h["y"] = _terrain_y_at(float(h["x"])) - 3.0
		elif st == "falling":
			h["y"] = float(h["y"]) + 44.0 * delta
			# Can the player catch this falling humanoid mid-air?!
			if _alive and _carrying_human.is_empty():
				if absf(_wrapped_dx(_ship_pos.x, float(h["x"]))) < 12.0 and absf(_ship_pos.y - float(h["y"])) < 12.0:
					h["state"] = "carried"
					_carrying_human = h
					add_score(500)
					_spawn_popup(float(h["x"]), float(h["y"]) - 8.0, "CATCH +500", P8.YELLOW)
					if sfx:
						sfx.play("sg_catch", 0.0, -3.0)
					continue
			var gy := _terrain_y_at(float(h["x"])) - 3.0
			if float(h["y"]) >= gy:
				h["y"] = gy
				var drop_dist := gy - float(h["fall_start_y"])
				if drop_dist > 78.0:
					h["state"] = "dead"
					_spawn_burst(float(h["x"]), gy, [P8.RED, P8.ORANGE, P8.WHITE], 8, 45.0, 0.35)
					_check_planet_lost()
				else:
					h["state"] = "walk"
					add_score(250)
					_spawn_popup(float(h["x"]), gy - 8.0, "SAVED +250", P8.GREEN)
					if sfx:
						sfx.play("sg_save", 0.0, -4.0)
		elif st == "carried":
			h["x"] = _ship_pos.x
			h["y"] = _ship_pos.y + 8.0
			var gy := _terrain_y_at(float(h["x"])) - 3.0
			if float(h["y"]) >= gy - 2.0:
				h["y"] = gy
				h["state"] = "walk"
				_carrying_human = {}
				add_score(500)
				_spawn_popup(float(h["x"]), gy - 8.0, "SAFE +500", P8.GREEN)
				if sfx:
					sfx.play("sg_save", 0.0, -2.5)


func _count_living_humans() -> int:
	var n := 0
	for h in _humans:
		if str(h["state"]) != "dead":
			n += 1
	return n


func _check_planet_lost() -> void:
	if not _planet_alive or _count_living_humans() > 0:
		return
	_planet_alive = false
	_shake = 1.0
	_bomb_flash = 0.85
	show_banner("PLANET LOST!", 1.8)
	if sfx:
		sfx.play("sg_smartbomb", 0.0, -1.0)
	# All remaining Landers mutate!
	for e in _enemies:
		if str(e["kind"]) == "lander":
			e["kind"] = "mutant"
			e["state"] = "patrol"
			e["target_h"] = null


func _step_enemies(delta: float) -> void:
	for e in _enemies:
		var kind := str(e["kind"])
		var ex := float(e["x"])
		var ey := float(e["y"])
		e["anim"] = float(e["anim"]) + delta * 6.0

		if kind == "lander":
			var st := str(e["state"])
			if st == "patrol":
				ex = _wrap_x(ex + float(e["vx"]) * delta)
				var hover_y := _terrain_y_at(ex) - 56.0 + sin(float(e["anim"])) * 16.0
				ey = lerpf(ey, clampf(hover_y, PLAY_TOP + 12.0, 170.0), minf(1.0, delta * 1.6))
				# Look for a walking human below to abduct!
				if _planet_alive and randf() < 0.008:
					for h in _humans:
						if str(h["state"]) == "walk" and absf(_wrapped_dx(ex, float(h["x"]))) < 38.0:
							e["state"] = "descend"
							e["target_h"] = h
							break
			elif st == "descend":
				var h: Dictionary = e["target_h"]
				if str(h["state"]) != "walk":
					e["state"] = "patrol"
					e["target_h"] = null
				else:
					var dx := _wrapped_dx(ex, float(h["x"]))
					ex = _wrap_x(ex + clampf(dx * 2.5, -52.0, 52.0) * delta)
					ey += 34.0 * delta
					if absf(dx) < 6.0 and ey >= float(h["y"]) - 8.0:
						h["state"] = "abducted"
						e["state"] = "abduct"
						if _abduct_sfx_cd <= 0.0 and sfx:
							sfx.play("sg_abduct", 0.0, -5.0)
							_abduct_sfx_cd = 1.4
			elif st == "abduct":
				var h: Dictionary = e["target_h"]
				if str(h["state"]) != "abducted":
					e["state"] = "patrol"
					e["target_h"] = null
				else:
					ey -= 26.0 * delta
					h["x"] = ex
					h["y"] = ey + 8.0
					if ey <= PLAY_TOP + 8.0:
						# Humanoid consumed -> MUTANT!
						h["state"] = "dead"
						e["kind"] = "mutant"
						e["state"] = "patrol"
						e["target_h"] = null
						_spawn_burst(ex, ey, [P8.RED, P8.PINK, P8.WHITE], 12, 60.0, 0.4)
						if sfx:
							sfx.play("sg_mutate", 0.0, -3.5)
						_check_planet_lost()
		elif kind == "mutant":
			# Fast erratic hunter chasing player ship!
			var dx := _wrapped_dx(ex, _ship_pos.x)
			var dy := _ship_pos.y - ey
			ex = _wrap_x(ex + (signf(dx) * 86.0) * delta)
			ey = clampf(ey + (signf(dy) * 58.0 + sin(float(e["anim"]) * 3.0) * 44.0) * delta, PLAY_TOP + 8.0, PLAY_BOTTOM - 14.0)
		elif kind == "bomber":
			ex = _wrap_x(ex + float(e["vx"]) * delta)
			ey = clampf(ey + sin(float(e["anim"]) * 0.7) * 28.0 * delta, PLAY_TOP + 12.0, 175.0)
		elif kind == "pod":
			ex = _wrap_x(ex + float(e["vx"]) * 0.65 * delta)
			ey = clampf(ey + cos(float(e["anim"]) * 0.5) * 22.0 * delta, PLAY_TOP + 14.0, 165.0)
		elif kind == "swarmer":
			var dx := _wrapped_dx(ex, _ship_pos.x)
			var dy := _ship_pos.y - ey
			ex = _wrap_x(ex + clampf(dx * 1.4, -108.0, 108.0) * delta)
			ey = clampf(ey + clampf(dy * 1.5, -72.0, 72.0) * delta, PLAY_TOP + 8.0, PLAY_BOTTOM - 12.0)

		e["x"] = ex
		e["y"] = ey

		# Enemy shooting / mine-laying (only when near visible screen)
		var sx := _world_to_screen_x(ex)
		if sx >= 0.0 and sx <= 320.0:
			var scd := float(e["shot_cd"]) - delta
			if scd <= 0.0:
				if kind == "bomber":
					scd = randf_range(1.6, 2.6)
					if _eshots.size() < 12:
						_eshots.append({"x": ex, "y": ey, "vx": 0.0, "vy": 0.0, "life": 4.2, "is_mine": true})
				elif kind != "pod":
					scd = randf_range(1.3, 2.5) if kind == "mutant" else randf_range(2.2, 3.8)
					if _eshots.size() < 10:
						var aim := Vector2(_wrapped_dx(ex, _ship_pos.x), _ship_pos.y - ey).normalized()
						var spd := 98.0 if kind == "mutant" else 76.0
						_eshots.append({"x": ex, "y": ey, "vx": aim.x * spd, "vy": aim.y * spd, "life": 2.4, "is_mine": false})
			e["shot_cd"] = scd

		# Ship collision
		if _invuln_timer <= 0.0 and absf(_wrapped_dx(ex, _ship_pos.x)) < 10.0 and absf(ey - _ship_pos.y) < 8.0:
			_kill_player()
			return


func _step_enemy_shots(delta: float) -> void:
	for i in range(_eshots.size() - 1, -1, -1):
		var es: Dictionary = _eshots[i]
		es["life"] = float(es["life"]) - delta
		es["x"] = _wrap_x(float(es["x"]) + float(es["vx"]) * delta)
		es["y"] = float(es["y"]) + float(es["vy"]) * delta
		if float(es["life"]) <= 0.0 or float(es["y"]) < PLAY_TOP or float(es["y"]) > PLAY_BOTTOM:
			_eshots.remove_at(i)
			continue
		if _invuln_timer <= 0.0 and absf(_wrapped_dx(float(es["x"]), _ship_pos.x)) < 7.0 and absf(float(es["y"]) - _ship_pos.y) < 6.0:
			_eshots.remove_at(i)
			_kill_player()
			return


func _kill_player() -> void:
	if not _alive:
		return
	_alive = false
	_lives -= 1
	_respawn_timer = 1.6
	_shake = 1.0
	if not _carrying_human.is_empty():
		_carrying_human["state"] = "falling"
		_carrying_human["fall_start_y"] = float(_carrying_human["y"])
		_carrying_human = {}
	_spawn_burst(_ship_pos.x, _ship_pos.y, [P8.WHITE, P8.YELLOW, P8.ORANGE, P8.RED], 24, 82.0, 0.65)
	if sfx:
		sfx.play("sg_die", 0.0, -2.0)
	rumble(0.60, 0.90, 0.35)


func _spawn_burst(wx: float, wy: float, cols: Array[Color], count: int, speed: float, life: float) -> void:
	for i in count:
		var a := randf() * TAU
		var s := randf_range(speed * 0.3, speed)
		_sparks.append({
			"x": wx,
			"y": wy,
			"vx": cos(a) * s,
			"vy": sin(a) * s,
			"col": cols[i % cols.size()],
			"age": 0.0,
			"life": life * randf_range(0.65, 1.15),
		})


func _spawn_popup(wx: float, wy: float, text: String, col: Color) -> void:
	_popups.append({"x": wx, "y": wy, "text": text, "col": col, "age": 0.0, "life": 0.85})


func _step_particles(delta: float) -> void:
	for i in range(_sparks.size() - 1, -1, -1):
		var s: Dictionary = _sparks[i]
		s["age"] = float(s["age"]) + delta
		if float(s["age"]) >= float(s["life"]):
			_sparks.remove_at(i)
		else:
			s["x"] = _wrap_x(float(s["x"]) + float(s["vx"]) * delta)
			s["y"] = float(s["y"]) + float(s["vy"]) * delta
	for i in range(_popups.size() - 1, -1, -1):
		var p: Dictionary = _popups[i]
		p["age"] = float(p["age"]) + delta
		p["y"] = float(p["y"]) - 14.0 * delta
		if float(p["age"]) >= float(p["life"]):
			_popups.remove_at(i)


# --- Rendering (Strict 320x240 PICO-8, Horizontal 4:3 + Top Scanner Radar) ---

func _draw() -> void:
	var bg_col: Color = P8.WHITE if (_bomb_flash > 0.55 and int(_bomb_flash * 24.0) % 2 == 0) else P8.BLACK
	draw_rect(Rect2(0, 0, 320, 240), bg_col, true)
	apply_shake_transform(3.5)

	# Parallax starfield
	for st in _stars:
		var sx := _world_to_screen_x(float(st["x"]))
		if sx >= 0.0 and sx <= 320.0:
			draw_rect(Rect2(floorf(sx), float(st["y"]), 1, 1), st["col"], true)

	# Alien mountain range (vanishes if planet is lost!)
	if _planet_alive and not _terrain.is_empty():
		var prev := Vector2(-20.0, _terrain_y_at(_cam_x - 180.0))
		for px in range(-10, 336, 10):
			var wx := _wrap_x(_cam_x - 160.0 + float(px))
			var cur := Vector2(float(px), _terrain_y_at(wx))
			draw_line(prev, cur, P8.ORANGE, 1.0, false)
			draw_line(prev + Vector2(0, 1), cur + Vector2(0, 1), P8.BROWN, 1.0, false)
			prev = cur

	# Humanoids
	for h in _humans:
		if str(h["state"]) == "dead":
			continue
		var hx := _world_to_screen_x(float(h["x"]))
		if hx < -8.0 or hx > 328.0:
			continue
		var hy := floorf(float(h["y"]))
		draw_rect(Rect2(floorf(hx - 1), hy - 4, 2, 2), P8.PEACH, true)
		draw_rect(Rect2(floorf(hx - 1), hy - 2, 2, 3), P8.PINK, true)
		draw_rect(Rect2(floorf(hx - 1), hy + 1, 1, 2), P8.BLUE, true)
		draw_rect(Rect2(floorf(hx), hy + 1, 1, 2), P8.BLUE, true)

	# Iconic 1981 Defender Lasers: white head + unified single-color strobing irregular dashed tail
	var strobe_palette := [P8.PINK, P8.YELLOW, P8.BLUE, P8.GREEN, P8.ORANGE, P8.WHITE]
	var frame_idx := int(_anim_time * 15.0)
	var tail_col: Color = strobe_palette[frame_idx % strobe_palette.size()]
	var dash_pattern := [14, 4, 7, 3, 18, 5, 5, 3, 11, 6, 4, 4, 15, 5]
	for l in _lasers:
		var lx := _world_to_screen_x(float(l["x"]))
		var ly := floorf(float(l["y"]))
		var d := float(l["dir"])
		var tail_len := minf(float(l["dist"]), 116.0)
		var lseed := int(l.get("seed", 0))

		# Solid white leading projectile head (6px)
		var head_x := lx - 6.0 if d > 0.0 else lx
		draw_rect(Rect2(floorf(head_x), ly, 6.0, 1.0), P8.WHITE, true)

		# Irregular dashed tail: every dash flashes the exact same bright color each frame
		var cursor := 7.0
		var pat_i := lseed % dash_pattern.size()
		while cursor < tail_len:
			var seg_len := minf(float(dash_pattern[pat_i % dash_pattern.size()]), tail_len - cursor)
			var seg_x := (lx - cursor - seg_len) if d > 0.0 else (lx + cursor)
			if seg_x + seg_len >= 0.0 and seg_x <= 320.0:
				draw_rect(Rect2(floorf(seg_x), ly, ceilf(seg_len), 1.0), tail_col, true)
			var gap_len := float(dash_pattern[(pat_i + 1) % dash_pattern.size()])
			cursor += seg_len + gap_len
			pat_i += 2

	# Enemies
	_draw_enemies()

	# Enemy shots & Bomber mines
	var pulse := int(_anim_time * 14.0) % 2 == 0
	for es in _eshots:
		var sx := _world_to_screen_x(float(es["x"]))
		if sx < -6.0 or sx > 326.0:
			continue
		var sy := floorf(float(es["y"]))
		if bool(es["is_mine"]):
			var mc: Color = P8.WHITE if pulse else P8.YELLOW
			draw_rect(Rect2(floorf(sx - 2), sy, 5, 1), mc, true)
			draw_rect(Rect2(floorf(sx), sy - 2, 1, 5), mc, true)
		else:
			draw_rect(Rect2(floorf(sx - 1), sy - 1, 3, 3), P8.WHITE if pulse else P8.RED, true)

	# Player Starfighter
	if _alive and (_invuln_timer <= 0.0 or int(_anim_time * 16.0) % 2 == 0):
		_draw_ship(Vector2(floorf(_world_to_screen_x(_ship_pos.x)), floorf(_ship_pos.y)), _facing, _thrusting)

	# Sparks & Popups
	for s in _sparks:
		var sx := _world_to_screen_x(float(s["x"]))
		if sx < -4.0 or sx > 324.0:
			continue
		var sz := 2.0 if float(s["age"]) < float(s["life"]) * 0.5 else 1.0
		draw_rect(Rect2(floorf(sx), floorf(float(s["y"])), sz, sz), s["col"], true)
	for pop in _popups:
		var px := _world_to_screen_x(float(pop["x"]))
		if px >= -24.0 and px <= 344.0:
			draw_string(SILKSCREEN, Vector2(floorf(px - 28.0), floorf(float(pop["y"]))), str(pop["text"]), HORIZONTAL_ALIGNMENT_CENTER, 56.0, 8, pop["col"])

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_draw_hud_and_scanner()
	draw_boxed_banner(108.0, P8.BLUE, P8.WHITE)


func _draw_enemies() -> void:
	var pulse := int(_anim_time * 10.0) % 2 == 0
	for e in _enemies:
		var sx := _world_to_screen_x(float(e["x"]))
		if sx < -12.0 or sx > 332.0:
			continue
		var x := floorf(sx)
		var y := floorf(float(e["y"]))
		var kind := str(e["kind"])
		if kind == "lander":
			draw_rect(Rect2(x - 3, y - 4, 6, 4), P8.GREEN, true)
			draw_rect(Rect2(x - 5, y - 1, 10, 3), P8.GREEN, true)
			draw_rect(Rect2(x - 2, y - 2, 4, 2), P8.YELLOW if pulse else P8.DARK_GREEN, true)
			draw_rect(Rect2(x - 4, y + 2, 2, 2), P8.GREEN, true)
			draw_rect(Rect2(x + 2, y + 2, 2, 2), P8.GREEN, true)
		elif kind == "mutant":
			var mc: Color = P8.RED if pulse else P8.PINK
			draw_rect(Rect2(x - 4, y - 4, 8, 5), mc, true)
			draw_rect(Rect2(x - 2, y - 2, 4, 2), P8.YELLOW, true)
			draw_rect(Rect2(x - 5, y + 1, 2, 3), P8.GREEN, true)
			draw_rect(Rect2(x + 3, y + 1, 2, 3), P8.GREEN, true)
		elif kind == "bomber":
			draw_rect(Rect2(x - 4, y - 4, 8, 8), P8.BLUE, true)
			draw_rect(Rect2(x - 2, y - 2, 4, 4), P8.YELLOW if pulse else P8.PINK, true)
		elif kind == "pod":
			var pc: Color = P8.PINK if pulse else P8.WHITE
			draw_line(Vector2(x - 4, y - 4), Vector2(x + 4, y + 4), pc, 1.0, false)
			draw_line(Vector2(x + 4, y - 4), Vector2(x - 4, y + 4), pc, 1.0, false)
			draw_rect(Rect2(x - 1, y - 1, 3, 3), P8.YELLOW, true)
		else:  # swarmer: high-contrast aggressive red/orange homing dart with flashing eye & fins
			var body_col: Color = P8.RED if pulse else P8.ORANGE
			var eye_col: Color = P8.WHITE if pulse else P8.YELLOW
			draw_rect(Rect2(x - 4, y - 1, 8, 2), body_col, true)
			draw_rect(Rect2(x - 2, y - 3, 4, 6), P8.RED, true)
			draw_rect(Rect2(x - 3, y - 2, 6, 4), body_col, true)
			draw_rect(Rect2(x - 1, y - 1, 2, 2), eye_col, true)
			# Flickering outer stinger pixels so they never read as passive sparks
			var fin_y := -4.0 if pulse else 3.0
			draw_rect(Rect2(x - 3, y + fin_y, 1, 1), P8.YELLOW, true)
			draw_rect(Rect2(x + 2, y - fin_y - 1.0, 1, 1), P8.YELLOW, true)


func _draw_ship(pos: Vector2, dir: int, thrust: bool) -> void:
	var d := float(dir)
	if thrust:
		var flen := 6.0 if int(_anim_time * 28.0) % 2 == 0 else 9.0
		draw_rect(Rect2(pos.x - d * (6.0 + flen) if d > 0.0 else pos.x + 6.0, pos.y - 1.0, flen, 2.0), P8.ORANGE, true)
		draw_rect(Rect2(pos.x - d * 9.0 if d > 0.0 else pos.x + 6.0, pos.y, 3.0, 1.0), P8.YELLOW, true)
	# Sleek Williams Defender horizontal starfighter
	draw_rect(Rect2(pos.x - 5.0, pos.y - 2.0, 10.0, 4.0), P8.WHITE, true)
	draw_rect(Rect2(pos.x + (5.0 if d > 0.0 else -9.0), pos.y - 1.0, 4.0, 2.0), P8.BLUE, true)
	draw_rect(Rect2(pos.x + (-6.0 if d > 0.0 else 3.0), pos.y - 4.0, 3.0, 2.0), P8.RED, true)
	draw_rect(Rect2(pos.x - 1.0, pos.y - 2.0, 3.0, 2.0), P8.BLUE, true)


func _draw_hud_and_scanner() -> void:
	draw_rect(Rect2(0, 0, 320, PLAY_TOP), P8.BLACK, true)
	draw_line(Vector2(0, PLAY_TOP), Vector2(320, PLAY_TOP), P8.BLUE, 1.0, false)

	# Left of scanner: SCORE / HI / SHIPS / SMART BOMBS
	draw_string(SILKSCREEN, Vector2(4, 10), "%06d" % _score, HORIZONTAL_ALIGNMENT_LEFT, 80.0, 8, P8.WHITE)
	draw_string(SILKSCREEN, Vector2(4, 20), "HI %06d" % _best, HORIZONTAL_ALIGNMENT_LEFT, 80.0, 8, P8.INDIGO)
	for i in mini(maxi(_lives - 1, 0), 4):
		draw_rect(Rect2(4 + i * 10, 26, 7, 3), P8.WHITE, true)
		draw_rect(Rect2(4 + i * 10, 25, 2, 1), P8.RED, true)
	for i in mini(_smart_bombs, 4):
		draw_rect(Rect2(50 + i * 8, 25, 5, 5), P8.YELLOW, true)
		draw_rect(Rect2(51 + i * 8, 26, 3, 3), P8.ORANGE, true)

	# --- Iconic Center Live Scanner Radar ---
	draw_rect(SCANNER_RECT, P8.BLACK, true)
	draw_rect(SCANNER_RECT, P8.BLUE, false, 1.0)
	var sc_cx := SCANNER_RECT.position.x + SCANNER_RECT.size.x * 0.5
	var sc_w := SCANNER_RECT.size.x
	var sc_y := SCANNER_RECT.position.y
	var sc_h := SCANNER_RECT.size.y

	# Miniature terrain across full 4-screen world
	if _planet_alive:
		for k in range(0, int(sc_w), 3):
			var u := (float(k) / sc_w - 0.5) * WORLD_W
			var ty := _terrain_y_at(_cam_x + u)
			var ry := sc_y + clampf((ty - PLAY_TOP) / (PLAY_BOTTOM - PLAY_TOP), 0.0, 1.0) * (sc_h - 2.0)
			draw_rect(Rect2(SCANNER_RECT.position.x + float(k), floorf(ry), 2, 1), P8.BROWN, true)

	# Visible 320px viewport bracket on scanner (1/4 of scanner width = 36px)
	var vp_w := sc_w * (320.0 / WORLD_W)
	var vp_x := sc_cx - vp_w * 0.5
	draw_rect(Rect2(vp_x, sc_y + 1, vp_w, sc_h - 2), P8.DARK_GRAY, false, 1.0)

	# Humanoids on scanner
	for h in _humans:
		if str(h["state"]) == "dead":
			continue
		var rx := sc_cx + (_wrapped_dx(_cam_x, float(h["x"])) / WORLD_W) * sc_w
		var ry := sc_y + clampf((float(h["y"]) - PLAY_TOP) / (PLAY_BOTTOM - PLAY_TOP), 0.0, 1.0) * (sc_h - 3.0)
		var hcol: Color = P8.WHITE if str(h["state"]) == "abducted" and int(_anim_time * 12.0) % 2 == 0 else P8.PINK
		draw_rect(Rect2(floorf(rx), floorf(ry), 1, 2), hcol, true)

	# Enemies on scanner
	for e in _enemies:
		var rx := sc_cx + (_wrapped_dx(_cam_x, float(e["x"])) / WORLD_W) * sc_w
		var ry := sc_y + clampf((float(e["y"]) - PLAY_TOP) / (PLAY_BOTTOM - PLAY_TOP), 0.0, 1.0) * (sc_h - 3.0)
		var kind := str(e["kind"])
		var ecol: Color = P8.GREEN if kind == "lander" else (P8.RED if kind == "mutant" else (P8.YELLOW if kind == "bomber" else P8.PINK))
		if kind == "lander" and str(e["state"]) == "abduct" and int(_anim_time * 14.0) % 2 == 0:
			ecol = P8.RED
		draw_rect(Rect2(floorf(rx), floorf(ry), 2, 2), ecol, true)

	# Player ship dot on scanner
	if _alive:
		var prx := sc_cx + (_wrapped_dx(_cam_x, _ship_pos.x) / WORLD_W) * sc_w
		var pry := sc_y + clampf((_ship_pos.y - PLAY_TOP) / (PLAY_BOTTOM - PLAY_TOP), 0.0, 1.0) * (sc_h - 3.0)
		draw_rect(Rect2(floorf(prx - 1), floorf(pry), 3, 2), P8.WHITE, true)

	# Right of scanner: WAVE + HUMANS count
	draw_string(SILKSCREEN, Vector2(238, 10), "WAVE %02d" % _stage, HORIZONTAL_ALIGNMENT_RIGHT, 78.0, 8, P8.BLUE)
	var h_left := _count_living_humans()
	draw_string(SILKSCREEN, Vector2(238, 22), "HUM %02d" % h_left, HORIZONTAL_ALIGNMENT_RIGHT, 78.0, 8, P8.PEACH if h_left > 0 else P8.RED)
	draw_string(SILKSCREEN, Vector2(238, 32), "BOMB %d" % _smart_bombs, HORIZONTAL_ALIGNMENT_RIGHT, 78.0, 8, P8.YELLOW if _smart_bombs > 0 else P8.DARK_GRAY)
