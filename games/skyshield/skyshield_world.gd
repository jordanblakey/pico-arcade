extends Node2D
## True 320x240 (4:3) PICO-8 Sky Shield — 3 missile batteries, 6 cities, MIRV warheads,
## Stage 2+ Smart Bombs & Bomber Satellite, 1:1 Mouse + Gamepad crosshair, and F# Harmonic Minor Pico-POKEY audio.

signal game_over_triggered(score: int, best: int, rank: int)
signal player_acted

const P8 := preload("res://shared/pico8.gd")
const SILKSCREEN := preload("res://shared/fonts/Silkscreen-Regular.ttf")
const GAME_ID := "skyshield"

const GROUND_Y := 222.0
const BATTERY_XS := [24.0, 160.0, 296.0]
const CITY_XS := [62.0, 94.0, 126.0, 194.0, 226.0, 258.0]
const BONUS_CITY_STEP := 10000

# Wave terrain palettes: [ground_fill, ground_top, city_col]
const WAVE_PALETTES := [
	[P8.BROWN, P8.ORANGE, P8.BLUE],
	[P8.DARK_PURPLE, P8.PINK, P8.YELLOW],
	[P8.DARK_GREEN, P8.GREEN, P8.BLUE],
	[P8.DARK_BLUE, P8.BLUE, P8.ORANGE],
]

var sfx: Node

var _score := 0
var _best := 0
var _wave := 1
var _next_bonus_city := BONUS_CITY_STEP
var _game_over := false
var _acted := false
var _audio_ready := false
var _anim_time := 0.0
var _shake := 0.0

# Defense infrastructure
var _cities: Array[bool] = [true, true, true, true, true, true]
var _batteries: Array[int] = [10, 10, 10]   # Ammo per battery (0 = empty or destroyed)
var _battery_alive: Array[bool] = [true, true, true]

# Crosshair (dual 1:1 Mouse + Gamepad/Keyboard)
var _cursor := Vector2(160.0, 110.0)
var _fire_cd := 0.0

# Active combat entities
var _interceptors: Array[Dictionary] = []   # Player shots flying to target
var _blasts: Array[Dictionary] = []         # Expanding/contracting blast domes
var _missiles: Array[Dictionary] = []       # Incoming warheads & smart bombs
var _bomber: Dictionary = {}                # Stage 2+ high-altitude bomber satellite
var _sparks: Array[Dictionary] = []
var _popups: Array[Dictionary] = []

# Wave spawning & tally state
var _missiles_to_spawn := 0
var _spawn_timer := 0.0
var _bomber_timer := 9.0
var _tally_active := false
var _tally_timer := 0.0
var _tally_step_t := 0.0
var _tally_missiles_left := 0
var _tally_cities_left := 0
var _tally_bonus_earned := 0
var _banner_text := ""
var _banner_timer := 0.0


func _init_audio() -> void:
	if _audio_ready or sfx == null:
		return
	_audio_ready = true
	# Self-contained F# Harmonic Minor (F#, G#, A, B, C#, D, F, F#) Pico-POKEY bank
	var s3 := RetroSFX.build_scale(185.00, RetroSFX.SCALE_HARMONIC_MINOR)
	var s4 := RetroSFX.build_scale(369.99, RetroSFX.SCALE_HARMONIC_MINOR)
	var s5 := RetroSFX.build_scale(739.99, RetroSFX.SCALE_HARMONIC_MINOR)
	# Dramatic rising interceptor launch (hits the tense #7 leading tone!)
	sfx.add_arpeggio("ss_launch", [s4[0], s4[2], s4[4], s4[6], s4[7]], 0.018, 0.24, "pulse25")
	# Chain-intercept crystalline hit
	sfx.add_arpeggio("ss_chain", [s5[4], s5[6], s5[7]], 0.025, 0.28, "pulse25")
	# Blast dome rumble & city loss
	sfx.add_noise("ss_blast", 0.36, 1900.0, 160.0, 92.50, 0.44)
	sfx.add_noise("ss_city_hit", 0.65, 1600.0, 95.0, 46.25, 0.54)
	sfx.add_arpeggio("ss_city_drop", [s4[0], s3[6], s3[5], s3[4], s3[0]], 0.065, 0.28, "square")
	sfx.add_arpeggio("ss_empty", [s3[0]], 0.04, 0.22, "square")
	# Wave tally pips, wave clear, bonus city
	sfx.add_arpeggio("ss_tally_m", [s4[4]], 0.03, 0.22, "pulse25")
	sfx.add_arpeggio("ss_tally_c", [s4[7]], 0.05, 0.28, "pulse25")
	sfx.add_arpeggio("ss_wave_clear", [s4[0], s4[2], s4[4], s4[5], s4[6], s4[7]], 0.075, 0.32, "pulse25")
	sfx.add_arpeggio("ss_bonus_city", [s5[0], s5[2], s5[4], s5[6], s5[7]], 0.075, 0.32, "pulse25")


func start_new_game() -> void:
	_init_audio()
	_score = 0
	_best = ArcadeManager.get_best_score(GAME_ID)
	_wave = 1
	_next_bonus_city = BONUS_CITY_STEP
	_game_over = false
	_acted = false
	_cities = [true, true, true, true, true, true]
	_cursor = Vector2(160.0, 110.0)
	_fire_cd = 0.0
	_sparks.clear()
	_popups.clear()
	_start_wave()
	queue_redraw()


func debug_jump_stage(delta: int) -> void:
	_wave = maxi(1, _wave + delta)
	_start_wave()
	queue_redraw()


func _start_wave() -> void:
	_batteries = [10, 10, 10]
	_battery_alive = [true, true, true]
	_interceptors.clear()
	_blasts.clear()
	_missiles.clear()
	_bomber.clear()
	_tally_active = false
	_missiles_to_spawn = mini(8 + _wave * 3, 28)
	_spawn_timer = 0.85
	_bomber_timer = randf_range(7.0, 12.0)
	_banner_text = "WAVE %d" % _wave
	_banner_timer = 1.25


func handle_mouse_input(event: InputEvent, vp_pos: Vector2) -> void:
	if _game_over:
		return
	if event is InputEventMouseMotion:
		_cursor = _clamp_cursor(vp_pos)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_cursor = _clamp_cursor(vp_pos)
		_mark_acted()
		if not _tally_active:
			_fire_interceptor(_cursor)


func _process(delta: float) -> void:
	_anim_time += delta
	_shake = maxf(0.0, _shake - delta * 2.8)
	if _banner_timer > 0.0:
		_banner_timer = maxf(0.0, _banner_timer - delta)
	_update_fx(delta)

	if _game_over:
		queue_redraw()
		return

	_update_cursor_input(delta)

	if _tally_active:
		_update_tally(delta)
		queue_redraw()
		return

	_update_spawning(delta)
	_update_bomber(delta)
	_update_interceptors(delta)
	_update_blasts(delta)
	_update_missiles(delta)

	# Wave complete when all incoming threats and active blasts clear
	if _missiles_to_spawn <= 0 and _missiles.is_empty() and _bomber.is_empty() and _interceptors.is_empty() and _blasts.is_empty():
		if _count_living_cities() <= 0:
			_trigger_game_over()
		else:
			_begin_tally()

	queue_redraw()


func _update_cursor_input(delta: float) -> void:
	var ix := Input.get_axis("arcade_left", "arcade_right")
	var iy := Input.get_axis("arcade_up", "arcade_down")
	var st := ArcadeManager.get_left_stick()
	var sx := st.x
	var sy := st.y
	if Vector2(sx, sy).length() > 0.2:
		ix = clampf(ix + sx, -1.0, 1.0)
		iy = clampf(iy + sy, -1.0, 1.0)

	if absf(ix) > 0.05 or absf(iy) > 0.05:
		_mark_acted()
		var mv := Vector2(ix, iy)
		if mv.length() > 1.0:
			mv = mv.normalized()
		_cursor = _clamp_cursor(_cursor + mv * 285.0 * delta)

	_fire_cd = maxf(0.0, _fire_cd - delta)
	if not _tally_active and _fire_cd <= 0.0 and Input.is_action_just_pressed("arcade_a"):
		_mark_acted()
		_fire_interceptor(_cursor)


func _fire_interceptor(target: Vector2) -> void:
	# Pick closest living battery with ammo remaining
	var best_idx := -1
	var best_dist := INF
	for i in 3:
		if _battery_alive[i] and _batteries[i] > 0:
			var dist := absf(target.x - float(BATTERY_XS[i]))
			if dist < best_dist:
				best_dist = dist
				best_idx = i

	if best_idx == -1:
		if sfx:
			sfx.play("ss_empty", 0.0, -2.0)
		return

	_batteries[best_idx] -= 1
	_fire_cd = 0.09
	var origin := Vector2(float(BATTERY_XS[best_idx]), GROUND_Y - 6.0)
	# Center battery fires faster interceptors (authentic 1980 Missile Command!)
	var spd := 260.0 if best_idx == 1 else 198.0
	_interceptors.append({
		"start": origin,
		"pos": origin,
		"target": target,
		"spd": spd,
	})
	if sfx:
		sfx.play("ss_launch", 0.0, -3.0)


func _update_spawning(delta: float) -> void:
	if _missiles_to_spawn <= 0:
		return
	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		var salvo := mini(_missiles_to_spawn, randi_range(1, mini(3, 1 + int(_wave * 0.5))))
		for _i in salvo:
			_spawn_enemy_missile()
			_missiles_to_spawn -= 1
		var base_cd := maxf(0.85, 2.25 - float(_wave - 1) * 0.16)
		_spawn_timer = randf_range(base_cd * 0.75, base_cd * 1.25)


func _spawn_enemy_missile(forced_start: Vector2 = Vector2.ZERO, is_split_child: bool = false) -> void:
	var start := forced_start if forced_start != Vector2.ZERO else Vector2(randf_range(14.0, 306.0), 18.0)
	var target_x := _pick_ground_target_x()
	var target := Vector2(target_x, GROUND_Y)
	var spd := minf(24.0 + float(_wave - 1) * 3.8 + randf_range(-2.5, 4.0), 54.0)
	var is_smart := (not is_split_child) and _wave >= 2 and randf() < minf(0.10 + float(_wave - 2) * 0.035, 0.25)
	var can_split := (not is_split_child) and (not is_smart) and randf() < minf(0.18 + float(_wave - 1) * 0.05, 0.45)

	_missiles.append({
		"start": start,
		"pos": start,
		"target": target,
		"vel": (target - start).normalized() * spd,
		"spd": spd,
		"smart": is_smart,
		"split_y": randf_range(66.0, 128.0) if can_split else 999.0,
	})


func _pick_ground_target_x() -> float:
	var targets: Array[float] = []
	for i in 6:
		if _cities[i]:
			targets.append(float(CITY_XS[i]))
	for i in 3:
		if _battery_alive[i]:
			targets.append(float(BATTERY_XS[i]))
	if targets.is_empty():
		return randf_range(24.0, 296.0)
	return targets[randi() % targets.size()]


func _update_bomber(delta: float) -> void:
	if _wave < 2:
		return
	if _bomber.is_empty():
		if _missiles_to_spawn > 0:
			_bomber_timer -= delta
			if _bomber_timer <= 0.0:
				var from_left := randi() % 2 == 0
				var is_sat := _wave >= 3 and randi() % 2 == 0
				_bomber = {
					"pos": Vector2(-12.0 if from_left else 332.0, randf_range(38.0, 84.0)),
					"vx": (34.0 if is_sat else 40.0) * (1.0 if from_left else -1.0),
					"drop_t": randf_range(1.6, 2.8),
					"kind": "sat" if is_sat else "jet",
				}
	else:
		var bp: Vector2 = _bomber["pos"] + Vector2(float(_bomber["vx"]) * delta, 0.0)
		_bomber["pos"] = bp
		_bomber["drop_t"] = float(_bomber["drop_t"]) - delta
		if float(_bomber["drop_t"]) <= 0.0 and bp.x > 24.0 and bp.x < 296.0:
			_bomber["drop_t"] = randf_range(2.2, 3.6)
			_spawn_enemy_missile(bp, true)
		if bp.x < -16.0 or bp.x > 336.0:
			_bomber.clear()
			_bomber_timer = randf_range(9.0, 14.0)


func _update_interceptors(delta: float) -> void:
	for i in range(_interceptors.size() - 1, -1, -1):
		var it: Dictionary = _interceptors[i]
		var pos: Vector2 = it["pos"]
		var tgt: Vector2 = it["target"]
		var next_pos := pos.move_toward(tgt, float(it["spd"]) * delta)
		it["pos"] = next_pos
		if next_pos.distance_to(tgt) <= 1.2:
			_spawn_blast(tgt, 25.0, true)
			_interceptors.remove_at(i)


func _spawn_blast(pos: Vector2, max_r: float, is_player: bool) -> void:
	_blasts.append({
		"pos": pos,
		"r": 2.0,
		"max_r": max_r,
		"age": 0.0,
		"dur": 0.92 if is_player else 0.72,
		"player": is_player,
	})
	if sfx:
		sfx.play("ss_blast", 0.0, -3.0 if is_player else 0.0)


func _update_blasts(delta: float) -> void:
	for i in range(_blasts.size() - 1, -1, -1):
		var b: Dictionary = _blasts[i]
		b["age"] = float(b["age"]) + delta
		var dur: float = float(b["dur"])
		var t := float(b["age"]) / dur
		if t >= 1.0:
			_blasts.remove_at(i)
			continue
		# Expand for first 52%, hold/contract for remaining 48%
		var max_r: float = float(b["max_r"])
		if t < 0.52:
			b["r"] = lerpf(2.0, max_r, t / 0.52)
		else:
			b["r"] = lerpf(max_r, 1.0, (t - 0.52) / 0.48)

		# Destroy Bomber Satellite if caught in blast
		if not _bomber.is_empty() and Vector2(b["pos"]).distance_to(_bomber["pos"]) <= float(b["r"]) + 5.0:
			var bp: Vector2 = _bomber["pos"]
			_add_score(100 * _wave_mult())
			_popups.append({"pos": bp, "text": "+%d" % (100 * _wave_mult()), "col": P8.YELLOW, "age": 0.0})
			_spawn_sparks(bp, P8.ORANGE, 14)
			_bomber.clear()
			if sfx:
				sfx.play("ss_chain", 0.0, 0.0)


func _update_missiles(delta: float) -> void:
	for i in range(_missiles.size() - 1, -1, -1):
		var m: Dictionary = _missiles[i]
		var pos: Vector2 = m["pos"]
		var vel: Vector2 = m["vel"]

		# Smart Bomb visibly jukes around nearby blasts, while direct blasts right on it still catch it
		if bool(m["smart"]):
			var dodge := Vector2.ZERO
			for b in _blasts:
				var diff := pos - Vector2(b["pos"])
				var dist := diff.length()
				var safe_r: float = float(b["r"]) + 13.0
				if dist < safe_r and dist > 0.1:
					dodge += diff.normalized() * 58.0
			if dodge != Vector2.ZERO:
				vel = (vel + dodge * delta * 5.2).normalized() * float(m["spd"])
			else:
				var to_t := (Vector2(m["target"]) - pos).normalized() * float(m["spd"])
				vel = vel.lerp(to_t, minf(1.0, delta * 3.0))
			m["vel"] = vel

		pos += vel * delta
		m["pos"] = pos

		# MIRV mid-air split!
		if pos.y >= float(m["split_y"]):
			m["split_y"] = 999.0
			_spawn_enemy_missile(pos, true)

		# Intercepted by any active blast dome?
		var intercepted := false
		for b in _blasts:
			if pos.distance_to(b["pos"]) <= float(b["r"]) + 2.5:
				var pts := (125 if bool(m["smart"]) else 25) * _wave_mult()
				_add_score(pts)
				_spawn_sparks(pos, P8.YELLOW, 8)
				_spawn_blast(pos, 15.0, true)
				if sfx:
					sfx.play("ss_chain", 0.0, -2.0)
				_missiles.remove_at(i)
				intercepted = true
				break
		if intercepted:
			continue

		# Impacted ground!
		if pos.y >= GROUND_Y:
			_on_ground_impact(pos)
			_missiles.remove_at(i)


func _on_ground_impact(pos: Vector2) -> void:
	_spawn_blast(pos, 18.0, false)
	_shake = maxf(_shake, 0.65)
	_rumble(0.55, 0.75, 0.24)

	var destroyed_something := false
	for i in 6:
		if _cities[i] and absf(pos.x - float(CITY_XS[i])) <= 13.0:
			_cities[i] = false
			_spawn_sparks(Vector2(float(CITY_XS[i]), GROUND_Y - 4.0), P8.RED, 16)
			destroyed_something = true
	for i in 3:
		if _battery_alive[i] and absf(pos.x - float(BATTERY_XS[i])) <= 14.0:
			_battery_alive[i] = false
			_batteries[i] = 0
			_spawn_sparks(Vector2(float(BATTERY_XS[i]), GROUND_Y - 4.0), P8.ORANGE, 14)
			destroyed_something = true

	if destroyed_something and sfx:
		sfx.play("ss_city_hit", 0.0, 0.0)
		sfx.play("ss_city_drop", 0.0, -2.0)


func _begin_tally() -> void:
	_tally_active = true
	_tally_timer = 0.0
	_tally_step_t = 0.25
	_tally_missiles_left = _batteries[0] + _batteries[1] + _batteries[2]
	_tally_cities_left = _count_living_cities()
	_tally_bonus_earned = 0
	if sfx:
		sfx.play("ss_wave_clear", 0.0, 0.0)


func _update_tally(delta: float) -> void:
	_tally_timer += delta
	_tally_step_t -= delta
	if _tally_step_t > 0.0:
		return

	if _tally_missiles_left > 0:
		_tally_missiles_left -= 1
		var pts := 5 * _wave_mult()
		_tally_bonus_earned += pts
		_add_score(pts)
		_tally_step_t = 0.045
		if sfx:
			sfx.play("ss_tally_m", 0.0, -4.0)
	elif _tally_cities_left > 0:
		_tally_cities_left -= 1
		var pts := 100 * _wave_mult()
		_tally_bonus_earned += pts
		_add_score(pts)
		_tally_step_t = 0.20
		if sfx:
			sfx.play("ss_tally_c", 0.0, -1.0)
	elif _tally_timer >= 2.2:
		_wave += 1
		_start_wave()


func _wave_mult() -> int:
	return mini(1 + int((_wave - 1) * 0.5), 6)


func _count_living_cities() -> int:
	var n := 0
	for c in _cities:
		if c:
			n += 1
	return n


func _add_score(pts: int) -> void:
	_score += pts
	_best = maxi(_best, _score)
	if _score >= _next_bonus_city:
		_next_bonus_city += BONUS_CITY_STEP
		# Rebuild one destroyed city if any are down!
		for i in 6:
			if not _cities[i]:
				_cities[i] = true
				_popups.append({"pos": Vector2(float(CITY_XS[i]), GROUND_Y - 14.0), "text": "CITY!", "col": P8.GREEN, "age": 0.0})
				if sfx:
					sfx.play("ss_bonus_city", 0.0, 0.0)
				break


func _trigger_game_over() -> void:
	_game_over = true
	var rank := ArcadeManager.record_score(GAME_ID, _score)
	_best = ArcadeManager.get_best_score(GAME_ID)
	game_over_triggered.emit(_score, _best, rank)


func _clamp_cursor(p: Vector2) -> Vector2:
	return Vector2(clampf(p.x, 6.0, 314.0), clampf(p.y, 20.0, GROUND_Y - 12.0))


func _spawn_sparks(pos: Vector2, col: Color, count: int) -> void:
	for i in count:
		var ang := (float(i) / float(count)) * TAU + randf_range(-0.3, 0.3)
		var spd := randf_range(24.0, 74.0)
		_sparks.append({
			"pos": pos,
			"vel": Vector2.from_angle(ang) * spd,
			"col": col,
			"age": 0.0,
			"life": randf_range(0.24, 0.45),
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
		if float(p["age"]) >= 0.95:
			_popups.remove_at(i)


func _mark_acted() -> void:
	if not _acted:
		_acted = true
		player_acted.emit()


func _rumble(weak: float, strong: float, duration: float) -> void:
	if Input.get_connected_joypads().size() > 0:
		Input.start_joy_vibration(0, weak, strong, duration)


# --- Rendering (Strict 320x240 PICO-8, zero alpha!) ---

func _draw() -> void:
	draw_rect(Rect2(0, 0, 320, 240), P8.BLACK, true)

	var shake_off := Vector2.ZERO
	if _shake > 0.0:
		var mag := _shake * _shake * 3.5
		shake_off = Vector2(roundf(randf_range(-mag, mag)), roundf(randf_range(-mag, mag)))
	draw_set_transform(shake_off, 0.0, Vector2.ONE)

	var pal: Array = WAVE_PALETTES[(_wave - 1) % WAVE_PALETTES.size()]
	var ground_col: Color = pal[0]
	var ridge_col: Color = pal[1]
	var city_col: Color = pal[2]

	# Top HUD
	draw_string(SILKSCREEN, Vector2(6, 14), "SCORE %06d" % _score, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, P8.WHITE)
	draw_string(SILKSCREEN, Vector2(114, 14), "HI %06d" % _best, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, P8.INDIGO)
	draw_string(SILKSCREEN, Vector2(244, 14), "WAVE %d" % _wave, HORIZONTAL_ALIGNMENT_RIGHT, 70.0, 8, ridge_col)

	# Terrain floor + 3 elevated battery mounds
	draw_rect(Rect2(0, GROUND_Y, 320, 18), ground_col, true)
	draw_rect(Rect2(0, GROUND_Y, 320, 2), ridge_col, true)
	for bx in BATTERY_XS:
		draw_rect(Rect2(bx - 16.0, GROUND_Y - 5.0, 32.0, 5.0), ground_col, true)
		draw_rect(Rect2(bx - 12.0, GROUND_Y - 7.0, 24.0, 2.0), ridge_col, true)

	# 6 Pixel Cities (varied silhouettes + rooftop spires)
	for i in 6:
		_draw_city(float(CITY_XS[i]), i, _cities[i], city_col)

	# 3 Battery ammo pyramids (10 missiles arranged 1 + 2 + 3 + 4)
	var pyramid_offsets := [
		Vector2(0, -6),
		Vector2(-3, -3), Vector2(3, -3),
		Vector2(-6, 0), Vector2(0, 0), Vector2(6, 0),
		Vector2(-9, 3), Vector2(-3, 3), Vector2(3, 3), Vector2(9, 3),
	]
	for b_i in 3:
		var bx := float(BATTERY_XS[b_i])
		if not _battery_alive[b_i]:
			draw_string(SILKSCREEN, Vector2(bx - 16.0, GROUND_Y + 12.0), "OUT", HORIZONTAL_ALIGNMENT_CENTER, 32.0, 8, P8.RED)
			continue
		var ammo := _batteries[b_i]
		for m_i in ammo:
			var mo: Vector2 = pyramid_offsets[m_i]
			draw_rect(Rect2(bx + mo.x - 1.0, GROUND_Y + 6.0 + mo.y, 2, 3), P8.WHITE, true)
			draw_rect(Rect2(bx + mo.x - 1.0, GROUND_Y + 5.0 + mo.y, 2, 1), P8.YELLOW, true)

	# Incoming enemy missile trails + warheads
	for m in _missiles:
		var mp: Vector2 = m["pos"]
		if bool(m["smart"]):
			_draw_smart_bomb(mp)
		else:
			draw_line(m["start"], mp, P8.RED, 1.0, false)
			draw_rect(Rect2(floorf(mp.x - 1), floorf(mp.y - 1), 2, 2), P8.WHITE, true)

	# Stage 2+ Bomber Jet / Orbital Satellite
	if not _bomber.is_empty():
		var bp := Vector2(floorf(Vector2(_bomber["pos"]).x), floorf(Vector2(_bomber["pos"]).y))
		var dir := 1 if float(_bomber["vx"]) >= 0.0 else -1
		if str(_bomber.get("kind", "jet")) == "sat":
			_draw_satellite(bp)
		else:
			_draw_bomber_jet(bp, dir)

	# Player interceptors + locked target X markers
	for it in _interceptors:
		var ip: Vector2 = it["pos"]
		var tgt: Vector2 = it["target"]
		draw_line(it["start"], ip, P8.BLUE, 1.0, false)
		draw_rect(Rect2(floorf(ip.x - 1), floorf(ip.y - 1), 2, 2), P8.WHITE, true)
		# Crisp integer-snapped 5x5 pixel target X (always 100% symmetric!)
		var tx := floorf(tgt.x)
		var ty := floorf(tgt.y)
		draw_rect(Rect2(tx, ty, 1, 1), P8.YELLOW, true)
		for d in [-2.0, -1.0, 1.0, 2.0]:
			draw_rect(Rect2(tx + d, ty + d, 1, 1), P8.YELLOW, true)
			draw_rect(Rect2(tx + d, ty - d, 1, 1), P8.YELLOW, true)

	# Iconic 1980 Missile Command strobe-cycling PICO-8 blast domes (zero alpha!)
	var strobe_ring := [P8.WHITE, P8.YELLOW, P8.PINK, P8.BLUE]
	var strobe_core := [P8.YELLOW, P8.WHITE, P8.RED, P8.ORANGE]
	var strobe_idx := int(_anim_time * 24.0)
	for b_idx in _blasts.size():
		var b: Dictionary = _blasts[b_idx]
		var bp: Vector2 = b["pos"]
		var r: float = float(b["r"])
		var outer: Color = strobe_ring[(strobe_idx + b_idx) % strobe_ring.size()]
		var inner: Color = strobe_core[(strobe_idx + b_idx) % strobe_core.size()]
		draw_circle(bp, r, outer)
		if r > 5.0:
			draw_circle(bp, r * 0.52, inner)

	# Sparks & Popups
	for s in _sparks:
		var sp: Vector2 = s["pos"]
		var sz := 2.0 if float(s["age"]) < float(s["life"]) * 0.5 else 1.0
		draw_rect(Rect2(floorf(sp.x), floorf(sp.y), sz, sz), s["col"], true)
	for pop in _popups:
		var pp: Vector2 = pop["pos"]
		draw_string(SILKSCREEN, Vector2(floorf(pp.x - 20.0), floorf(pp.y)), str(pop["text"]), HORIZONTAL_ALIGNMENT_CENTER, 40.0, 8, pop["col"])

	# Crosshair
	if not _game_over and not _tally_active:
		var cx := floorf(_cursor.x)
		var cy := floorf(_cursor.y)
		draw_rect(Rect2(cx - 5, cy, 3, 1), P8.WHITE, true)
		draw_rect(Rect2(cx + 3, cy, 3, 1), P8.WHITE, true)
		draw_rect(Rect2(cx, cy - 5, 1, 3), P8.WHITE, true)
		draw_rect(Rect2(cx, cy + 3, 1, 3), P8.WHITE, true)
		draw_rect(Rect2(cx, cy, 1, 1), P8.YELLOW, true)

	# End-of-wave bonus tally box
	if _tally_active:
		var box := Rect2(86, 86, 148, 52)
		draw_rect(box, P8.BLACK, true)
		draw_rect(box, P8.YELLOW, false, 1.0)
		draw_string(SILKSCREEN, Vector2(86, 102), "WAVE %d CLEAR!" % _wave, HORIZONTAL_ALIGNMENT_CENTER, 148.0, 8, P8.YELLOW)
		draw_string(SILKSCREEN, Vector2(86, 118), "BONUS +%d" % _tally_bonus_earned, HORIZONTAL_ALIGNMENT_CENTER, 148.0, 8, P8.WHITE)
		draw_string(SILKSCREEN, Vector2(86, 130), "x%d MULTIPLIER" % _wave_mult(), HORIZONTAL_ALIGNMENT_CENTER, 148.0, 8, P8.BLUE)
	elif _banner_timer > 0.0 and not _game_over:
		var bx := Rect2(106, 104, 108, 22)
		draw_rect(bx, P8.BLACK, true)
		draw_rect(bx, P8.WHITE, false, 1.0)
		draw_string(SILKSCREEN, Vector2(106, 120), _banner_text, HORIZONTAL_ALIGNMENT_CENTER, 108.0, 16, P8.WHITE)

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_city(cx: float, idx: int, alive: bool, city_col: Color) -> void:
	if alive:
		var tall_h := 10.0 if idx % 2 == 0 else 9.0
		var left_h := 5.0 if idx % 3 != 0 else 6.0
		var right_h := 7.0 if idx % 2 == 1 else 6.0
		# Three stepped towers + rooftop spire
		draw_rect(Rect2(cx - 8, GROUND_Y - left_h, 4, left_h), city_col, true)
		draw_rect(Rect2(cx - 3, GROUND_Y - tall_h, 5, tall_h), city_col, true)
		draw_rect(Rect2(cx + 3, GROUND_Y - right_h, 5, right_h), city_col, true)
		draw_rect(Rect2(cx - 1, GROUND_Y - tall_h - 2, 1, 2), P8.LIGHT_GRAY, true)
		# Warm lit windows
		draw_rect(Rect2(cx - 2, GROUND_Y - tall_h + 2, 1, 1), P8.YELLOW, true)
		draw_rect(Rect2(cx, GROUND_Y - tall_h + 4, 1, 1), P8.YELLOW, true)
		draw_rect(Rect2(cx - 2, GROUND_Y - tall_h + 6, 1, 1), P8.WHITE, true)
		draw_rect(Rect2(cx + 4, GROUND_Y - right_h + 2, 1, 1), P8.YELLOW, true)
		draw_rect(Rect2(cx + 6, GROUND_Y - right_h + 4, 1, 1), P8.WHITE, true)
		draw_rect(Rect2(cx - 7, GROUND_Y - left_h + 2, 1, 1), P8.WHITE, true)
	else:
		# Jagged crumbled rubble
		draw_rect(Rect2(cx - 7, GROUND_Y - 2, 14, 2), P8.DARK_GRAY, true)
		draw_rect(Rect2(cx - 4, GROUND_Y - 3, 3, 1), P8.DARK_GRAY, true)
		draw_rect(Rect2(cx + 2, GROUND_Y - 3, 2, 1), P8.BROWN, true)


func _draw_smart_bomb(mp: Vector2) -> void:
	var x := floorf(mp.x)
	var y := floorf(mp.y)
	var phase := int(floorf(_anim_time * 18.0)) % 3
	var tip_col := P8.WHITE if phase == 0 else (P8.YELLOW if phase == 1 else P8.PINK)
	# Crisp 5x5 diamond/crosshair seeker (100% integer-snapped pixels)
	draw_rect(Rect2(x, y - 2, 1, 5), tip_col, true)
	draw_rect(Rect2(x - 2, y, 5, 1), tip_col, true)
	draw_rect(Rect2(x - 1, y - 1, 3, 3), P8.PINK, true)
	draw_rect(Rect2(x, y, 1, 1), P8.RED if phase != 0 else P8.WHITE, true)


func _draw_bomber_jet(bp: Vector2, dir: int) -> void:
	var x := bp.x
	var y := bp.y
	var d := float(dir)
	# Animated flickering jet exhaust behind tail
	var flame := int(floorf(_anim_time * 20.0)) % 2 == 0
	var tail_x := x - d * 7.0
	draw_rect(Rect2(tail_x - (2.0 if dir > 0 else 0.0), y, 3, 2), P8.YELLOW if flame else P8.ORANGE, true)
	if flame:
		draw_rect(Rect2(tail_x - (4.0 if dir > 0 else -2.0), y, 2, 1), P8.RED, true)
	# Raised swept tail fin
	draw_rect(Rect2(x - d * 6.0 - 1.0, y - 4.0, 3, 4), P8.RED, true)
	draw_rect(Rect2(x - d * 5.0 - 1.0, y - 2.0, 2, 2), P8.PINK, true)
	# Sleek main fuselage
	draw_rect(Rect2(x - 6.0, y - 1.0, 12, 3), P8.PINK, true)
	draw_rect(Rect2(x - 4.0, y - 2.0, 8, 1), P8.LIGHT_GRAY, true)
	# Pointed nose cone
	var nose_x := x + (6.0 if dir > 0 else -8.0)
	draw_rect(Rect2(nose_x, y, 2, 2), P8.WHITE, true)
	# Swept delta wing & underbelly bomb bay
	draw_rect(Rect2(x - 3.0, y + 2.0, 6, 2), P8.ORANGE, true)
	draw_rect(Rect2(x - 1.0 - d, y + 4.0, 3, 1), P8.RED, true)
	# Glowing cockpit canopy
	var cab_x := x + (2.0 if dir > 0 else -4.0)
	draw_rect(Rect2(cab_x, y - 2.0, 2, 2), P8.BLUE, true)
	draw_rect(Rect2(cab_x + (1.0 if dir > 0 else 0.0), y - 2.0, 1, 1), P8.WHITE, true)


func _draw_satellite(bp: Vector2) -> void:
	var x := bp.x
	var y := bp.y
	var blink := int(floorf(_anim_time * 12.0)) % 2 == 0
	# Flanking solar-panel wing arrays
	draw_rect(Rect2(x - 9.0, y - 2.0, 5, 5), P8.BLUE, true)
	draw_rect(Rect2(x + 5.0, y - 2.0, 5, 5), P8.BLUE, true)
	draw_rect(Rect2(x - 7.0, y - 2.0, 1, 5), P8.DARK_BLUE, true)
	draw_rect(Rect2(x + 7.0, y - 2.0, 1, 5), P8.DARK_BLUE, true)
	draw_rect(Rect2(x - 4.0, y, 9, 1), P8.LIGHT_GRAY, true)
	# Central armored core sphere
	draw_rect(Rect2(x - 3.0, y - 3.0, 7, 7), P8.RED, true)
	draw_rect(Rect2(x - 2.0, y - 2.0, 5, 5), P8.PINK, true)
	draw_rect(Rect2(x - 1.0, y - 1.0, 2, 2), P8.WHITE if blink else P8.YELLOW, true)
	# Top & bottom blinking sensor dishes
	var ant_col := P8.YELLOW if blink else P8.WHITE
	draw_rect(Rect2(x, y - 5.0, 1, 2), ant_col, true)
	draw_rect(Rect2(x, y + 4.0, 1, 2), ant_col, true)
