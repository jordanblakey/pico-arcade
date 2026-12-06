extends Node2D
## True 320x240 (4:3) PICO-8 Crawler — splitting segments, 4-HP mushroom field,
## diving Spider, mushroom-dropping Flea, poison Scorpion, and dual Mouse + Gamepad controls.

signal game_over_triggered(score: int, best: int, rank: int)
signal player_acted

const P8 := preload("res://shared/pico8.gd")
const SILKSCREEN := preload("res://shared/fonts/Silkscreen-Regular.ttf")
const GAME_ID := "crawler"

const COLS := 24
const ROWS := 29
const TILE := 8.0
const ORIGIN := Vector2(64.0, 4.0)
const PLAY_LEFT := 64.0
const PLAY_RIGHT := 256.0
const PLAYER_MIN_ROW := 23
const EXTRA_LIFE_STEP := 12000

# Wave PICO-8 color themes: [crawler_body, crawler_head, mush_cap, mush_stem]
const WAVE_THEMES := [
	[P8.GREEN, P8.RED, P8.ORANGE, P8.PEACH],
	[P8.YELLOW, P8.PINK, P8.BLUE, P8.WHITE],
	[P8.PINK, P8.YELLOW, P8.GREEN, P8.PEACH],
	[P8.BLUE, P8.ORANGE, P8.RED, P8.YELLOW],
	[P8.ORANGE, P8.GREEN, P8.PINK, P8.WHITE],
]

var sfx: Node

# Mushroom grid: Dictionary[Vector2i, Dictionary{"hp": int, "poison": bool}]
var _mushrooms: Dictionary = {}
# Crawler segments: Array[Dictionary]
var _segments: Array[Dictionary] = []
var _shots: Array[Vector2] = []
var _sparks: Array[Dictionary] = []
var _popups: Array[Dictionary] = []

# Special enemies
var _spider: Dictionary = {}
var _flea: Dictionary = {}
var _scorpion: Dictionary = {}
var _spider_timer := 6.0
var _flea_timer := 4.0
var _scorpion_timer := 12.0
var _crawler_sfx_timer := 0.0
var _audio_ready := false


func _init_audio() -> void:
	if _audio_ready or sfx == null:
		return
	_audio_ready = true
	# Self-contained G Diminished (G, A, Bb, C, Db, Eb, E, F#, G) Pico-POKEY bank
	var s2 := RetroSFX.build_scale(98.00, RetroSFX.SCALE_DIMINISHED)
	var s4 := RetroSFX.build_scale(392.00, RetroSFX.SCALE_DIMINISHED)
	var s5 := RetroSFX.build_scale(783.99, RetroSFX.SCALE_DIMINISHED)
	# Fast downward G-Diminished arpeggio zap (every micro-step locked in-scale!)
	sfx.add_arpeggio("cr_shot", [s5[8], s5[6], s5[4], s5[2], s5[0], s4[4], s4[0]], 0.015, 0.30, "pulse25")
	# Ultra-fast scale-locked arpeggio thump (starts low on G2, whips up Gdim at the end)
	sfx.add_arpeggio("cr_step", [s2[0], s2[0], s2[2] * 2.0, s4[4]], 0.015, 0.28, "square")
	# Fast descending G-Diminished scale cascade for the Flea drop
	sfx.add_arpeggio("cr_flea", [s4[5], s4[4], s4[2], s4[0], s2[5] * 2.0, s2[4] * 2.0, s2[2] * 2.0, s2[0] * 2.0, s2[0], s2[0]], 0.058, 0.38, "square")
	sfx.add_arpeggio("cr_mush", [s4[0]], 0.032, 0.22, "square")
	sfx.add_noise("cr_seg_body", 0.15, 2800.0, 420.0, s2[2] * 2.0, 0.36)
	sfx.add_noise("cr_seg_head", 0.18, 3400.0, 480.0, s2[4] * 2.0, 0.40)
	sfx.add_arpeggio("cr_spider", [s4[2], s4[4], s4[0], s4[5]], 0.055, 0.22, "pulse25")
	sfx.add_arpeggio("cr_spider_kill", [s4[0], s4[2], s4[4], s4[6]], 0.055, 0.30, "pulse25")
	sfx.add_arpeggio("cr_flea_hit", [s4[4]], 0.045, 0.24, "square")
	sfx.add_noise("cr_flea_kill", 0.20, 3000.0, 380.0, s2[2] * 2.0, 0.38)
	sfx.add_arpeggio("cr_scorpion", [s2[0] * 2.0, s2[4] * 2.0], 0.06, 0.22, "square")
	sfx.add_arpeggio("cr_scorpion_kill", [s4[0], s4[4], s4[6], s5[0], s5[4]], 0.055, 0.30, "pulse25")
	sfx.add_arpeggio("cr_wave_clear", [s4[0], s4[2], s4[4], s4[6], s5[0]], 0.075, 0.30, "pulse25")
	sfx.add_arpeggio("cr_extra_life", [s4[0], s4[2], s4[4], s4[7], s5[0]], 0.08, 0.32, "pulse25")
	sfx.add_noise("cr_die", 0.70, 1800.0, 110.0, s2[0], 0.56)

var _score := 0
var _best := 0
var _lives := 3
var _wave := 1
var _next_extra_life := EXTRA_LIFE_STEP
var _game_over := false
var _acted := false
var _anim_time := 0.0
var _shake := 0.0
var _banner_text := ""
var _banner_timer := 0.0

# Player blaster
var _player_pos := Vector2.ZERO
var _player_alive := true
var _respawn_timer := 0.0
var _invuln_timer := 0.0
var _fire_cd := 0.0

# Dual input state (Mouse trackball OR Keyboard/Gamepad)
var _use_mouse := false
var _mouse_target := Vector2.ZERO
var _mouse_firing := false


func start_new_game() -> void:
	_init_audio()
	_score = 0
	_best = ArcadeManager.get_best_score(GAME_ID)
	_lives = 3
	_wave = 1
	_next_extra_life = EXTRA_LIFE_STEP
	_game_over = false
	_acted = false
	_player_alive = true
	_respawn_timer = 0.0
	_invuln_timer = 1.5
	_fire_cd = 0.0
	_use_mouse = false
	_mouse_firing = false
	_shots.clear()
	_sparks.clear()
	_popups.clear()
	_spider.clear()
	_flea.clear()
	_scorpion.clear()

	_player_pos = _tile_center(Vector2i(12, ROWS - 2))
	_mouse_target = _player_pos
	_generate_mushrooms()
	_spawn_wave()
	queue_redraw()


func handle_mouse_input(event: InputEvent, vp_pos: Vector2) -> void:
	if _game_over:
		return
	if event is InputEventMouseMotion:
		_use_mouse = true
		_mouse_target = _clamp_player_zone(vp_pos)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_use_mouse = true
		_mouse_target = _clamp_player_zone(vp_pos)
		_mouse_firing = event.pressed
		_mark_acted()


func _generate_mushrooms() -> void:
	_mushrooms.clear()
	var count := 30
	for _i in count:
		var c := randi_range(1, COLS - 2)
		var r := randi_range(1, ROWS - 4)
		var cell := Vector2i(c, r)
		# Keep spawn column near player clear
		if r >= PLAYER_MIN_ROW and absi(c - 12) <= 2:
			continue
		_mushrooms[cell] = {"hp": 4, "poison": false}


func debug_jump_stage(delta: int) -> void:
	_wave = maxi(1, _wave + delta)
	_spider.clear()
	_flea.clear()
	_scorpion.clear()
	_spawn_wave()
	queue_redraw()


func _spawn_wave() -> void:
	_segments.clear()
	_spider_timer = randf_range(5.0, 8.0)
	_flea_timer = randf_range(3.5, 6.0)
	_scorpion_timer = randf_range(10.0, 16.0)

	var solo_heads := mini(_wave - 1, 5)
	var chain_len := maxi(12 - solo_heads, 6)
	var start_dir := 1 if randi() % 2 == 0 else -1
	var start_col := 1 if start_dir == 1 else COLS - 2

	for i in chain_len:
		var offset_x := -float(start_dir) * float(i) * TILE
		var pos := _tile_center(Vector2i(start_col, 0)) + Vector2(offset_x, 0.0)
		_segments.append({
			"pos": pos,
			"dir": start_dir,
			"row": 0,
			"target_y": pos.y,
			"dropping": false,
			"poison_dive": false,
			"is_head": (i == 0),
			"chain_id": 0,
			"order": i,
			"last_col": -99,
		})

	for h in solo_heads:
		var hc := randi_range(2, COLS - 3)
		var hd := 1 if randi() % 2 == 0 else -1
		var hp := _tile_center(Vector2i(hc, 0))
		_segments.append({
			"pos": hp,
			"dir": hd,
			"row": 0,
			"target_y": hp.y,
			"dropping": false,
			"poison_dive": false,
			"is_head": true,
			"chain_id": h + 1,
			"order": 0,
			"last_col": -99,
		})

	_banner_text = "WAVE %d" % _wave
	_banner_timer = 1.25


func _process(delta: float) -> void:
	_anim_time += delta
	_shake = maxf(0.0, _shake - delta * 3.0)
	if _banner_timer > 0.0:
		_banner_timer = maxf(0.0, _banner_timer - delta)
	_update_fx(delta)

	if _game_over:
		queue_redraw()
		return

	if not _player_alive:
		_respawn_timer -= delta
		if _respawn_timer <= 0.0:
			_heal_mushrooms_bonus()
			_player_alive = true
			_invuln_timer = 2.0
			_player_pos = _tile_center(Vector2i(12, ROWS - 2))
			_mouse_target = _player_pos
			_spider.clear()
			_flea.clear()
			_scorpion.clear()
			_spawn_wave()
		queue_redraw()
		return

	if _invuln_timer > 0.0:
		_invuln_timer = maxf(0.0, _invuln_timer - delta)

	_update_player(delta)
	_update_shots(delta)
	_update_segments(delta)
	_update_special_enemies(delta)
	_check_player_hazards()

	if _segments.is_empty():
		_wave += 1
		if sfx:
			sfx.play("cr_wave_clear", 0.0, 0.0)
		_spawn_wave()

	queue_redraw()


func _update_player(delta: float) -> void:
	var ix := Input.get_axis("arcade_left", "arcade_right")
	var iy := Input.get_axis("arcade_up", "arcade_down")
	var st := ArcadeManager.get_left_stick()
	var sx := st.x
	var sy := st.y
	if Vector2(sx, sy).length() > 0.22:
		ix = clampf(ix + sx, -1.0, 1.0)
		iy = clampf(iy + sy, -1.0, 1.0)

	if absf(ix) > 0.05 or absf(iy) > 0.05:
		_use_mouse = false
		_mark_acted()
		var move_vec := Vector2(ix, iy)
		if move_vec.length() > 1.0:
			move_vec = move_vec.normalized()
		var desired := _clamp_player_zone(_player_pos + move_vec * 235.0 * delta)
		_move_player_swept(desired)
	elif _use_mouse:
		_move_player_swept(_clamp_player_zone(_mouse_target))

	_fire_cd = maxf(0.0, _fire_cd - delta)
	var wants_fire := Input.is_action_pressed("arcade_a") or _mouse_firing
	if wants_fire and _fire_cd <= 0.0 and _shots.size() < 1:
		_fire_cd = 0.04
		_shots.append(_player_pos + Vector2(0.0, -5.0))
		_mark_acted()
		if sfx:
			sfx.play("cr_shot", 0.0, -1.0)


func _update_shots(delta: float) -> void:
	for i in range(_shots.size() - 1, -1, -1):
		var p := _shots[i] + Vector2(0.0, -420.0 * delta)
		_shots[i] = p
		if p.y < ORIGIN.y:
			_shots.remove_at(i)
			continue

		# Check Crawler segments
		var hit_seg := false
		for s_idx in range(_segments.size() - 1, -1, -1):
			var seg: Dictionary = _segments[s_idx]
			if p.distance_to(seg["pos"]) < 5.2:
				_destroy_segment(s_idx)
				_shots.remove_at(i)
				hit_seg = true
				break
		if hit_seg:
			continue

		# Check Spider
		if not _spider.is_empty() and p.distance_to(_spider["pos"]) < 6.5:
			var dist := _player_pos.distance_to(_spider["pos"])
			var pts := 900 if dist < 34.0 else (600 if dist < 68.0 else 300)
			_add_score(pts)
			_popups.append({"pos": _spider["pos"], "text": "%d" % pts, "col": P8.YELLOW, "age": 0.0})
			_spawn_sparks(_spider["pos"], P8.PINK, 14)
			_spider.clear()
			_spider_timer = randf_range(6.0, 10.0)
			_shots.remove_at(i)
			if sfx:
				sfx.play("cr_spider_kill", 0.0, -1.0)
			continue

		# Check Flea (2 HP)
		if not _flea.is_empty() and p.distance_to(_flea["pos"]) < 5.5:
			_flea["hp"] = int(_flea["hp"]) - 1
			_shots.remove_at(i)
			if int(_flea["hp"]) <= 0:
				_add_score(200)
				_popups.append({"pos": _flea["pos"], "text": "200", "col": P8.GREEN, "age": 0.0})
				_spawn_sparks(_flea["pos"], P8.GREEN, 10)
				_flea.clear()
				_flea_timer = randf_range(5.0, 8.0)
				if sfx:
					sfx.play("cr_flea_kill", 0.0, -2.0)
			else:
				_flea["spd"] = 148.0
				_spawn_sparks(_flea["pos"], P8.WHITE, 5)
				if sfx:
					sfx.play("cr_flea_hit", 0.0, -2.0)
			continue

		# Check Scorpion
		if not _scorpion.is_empty() and p.distance_to(_scorpion["pos"]) < 6.5:
			_add_score(1000)
			_popups.append({"pos": _scorpion["pos"], "text": "1000", "col": P8.ORANGE, "age": 0.0})
			_spawn_sparks(_scorpion["pos"], P8.ORANGE, 14)
			_scorpion.clear()
			_scorpion_timer = randf_range(12.0, 18.0)
			_shots.remove_at(i)
			if sfx:
				sfx.play("cr_scorpion_kill", 0.0, -1.0)
			continue

		# Check Mushroom
		var cell := _world_to_tile(p)
		if _mushrooms.has(cell):
			var m: Dictionary = _mushrooms[cell]
			m["hp"] = int(m["hp"]) - 1
			_spawn_sparks(_tile_center(cell), P8.PEACH, 4)
			if int(m["hp"]) <= 0:
				_mushrooms.erase(cell)
				_add_score(1)
			_shots.remove_at(i)
			if sfx:
				sfx.play("cr_mush", 0.0, -6.0)


func _destroy_segment(idx: int) -> void:
	var seg: Dictionary = _segments[idx]
	var cid: int = int(seg["chain_id"])
	var seg_order: int = int(seg["order"])
	var sp: Vector2 = seg["pos"]
	var pts := 100 if bool(seg["is_head"]) else 10
	_add_score(pts)
	_spawn_sparks(sp, P8.YELLOW if bool(seg["is_head"]) else P8.GREEN, 10)
	_rumble(0.18, 0.12, 0.05)
	if sfx:
		sfx.play("cr_seg_head" if bool(seg["is_head"]) else "cr_seg_body", 0.0, -2.0)

	# Leave a fresh mushroom behind on that tile
	var cell := _world_to_tile(sp)
	if _in_bounds(cell) and cell.y < ROWS - 1:
		_mushrooms[cell] = {"hp": 4, "poison": false}

	# Promote the segment directly behind this one into a new independent head!
	for other in _segments:
		if int(other["chain_id"]) == cid and int(other["order"]) == seg_order + 1:
			other["is_head"] = true
			other["last_col"] = -99
			break

	_segments.remove_at(idx)


func _update_segments(delta: float) -> void:
	var spd := minf(76.0 + float(_wave - 1) * 9.0, 138.0)

	if not _segments.is_empty():
		_crawler_sfx_timer -= delta
		if _crawler_sfx_timer <= 0.0:
			_crawler_sfx_timer = maxf(0.13, 0.22 - float(_wave - 1) * 0.015)
			if sfx:
				sfx.play("cr_step", 0.0, -6.0)

	for seg in _segments:
		var pos: Vector2 = seg["pos"]

		if bool(seg["poison_dive"]):
			pos.y += spd * 1.15 * delta
			var cur_r := _world_to_tile(pos).y
			if cur_r >= PLAYER_MIN_ROW:
				seg["poison_dive"] = false
				seg["row"] = cur_r
				pos.y = _tile_center(Vector2i(0, cur_r)).y
				seg["last_col"] = -99
			seg["pos"] = pos
			continue

		if bool(seg["dropping"]):
			var ty: float = float(seg["target_y"])
			pos.y = move_toward(pos.y, ty, spd * 1.25 * delta)
			if absf(pos.y - ty) <= 0.2:
				pos.y = ty
				seg["dropping"] = false
				seg["last_col"] = -99
			seg["pos"] = pos
			continue

		var dir: int = int(seg["dir"])
		pos.x += float(dir) * spd * delta
		var cur_tile := _world_to_tile(pos)

		# Hit left/right boundary or mushroom ahead?
		var left_lim := ORIGIN.x + TILE * 0.5
		var right_lim := ORIGIN.x + float(COLS) * TILE - TILE * 0.5
		var hit_edge := (dir > 0 and pos.x >= right_lim) or (dir < 0 and pos.x <= left_lim)
		var hit_mush := false
		var hit_poison := false

		if not hit_edge and cur_tile.x != int(seg["last_col"]):
			var ahead := Vector2i(cur_tile.x + dir, int(seg["row"]))
			var tc_x := _tile_center(cur_tile).x
			if ((dir > 0 and pos.x >= tc_x) or (dir < 0 and pos.x <= tc_x)) and _mushrooms.has(ahead):
				hit_mush = true
				hit_poison = bool(_mushrooms[ahead]["poison"])
				pos.x = tc_x
				seg["last_col"] = cur_tile.x

		if hit_edge or hit_mush:
			pos.x = clampf(pos.x, left_lim, right_lim)
			seg["dir"] = -dir
			if hit_poison:
				seg["poison_dive"] = true
			else:
				var cur_row: int = int(seg["row"])
				var next_row := cur_row + 1
				if next_row >= ROWS:
					# Bounce back upward inside player zone!
					next_row = PLAYER_MIN_ROW
				seg["row"] = next_row
				seg["target_y"] = _tile_center(Vector2i(0, next_row)).y
				seg["dropping"] = true

		seg["pos"] = pos


func _update_special_enemies(delta: float) -> void:
	# 1. Spider (bounces in/out of player zone)
	if _spider.is_empty():
		_spider_timer -= delta
		if _spider_timer <= 0.0:
			var from_left := randi() % 2 == 0
			_spider = {
				"pos": Vector2(ORIGIN.x if from_left else ORIGIN.x + float(COLS) * TILE, _tile_center(Vector2i(0, PLAYER_MIN_ROW)).y),
				"vx": 56.0 if from_left else -56.0,
				"vy": 68.0,
				"turn_t": 0.45,
				"sfx_t": 0.0,
			}
	else:
		var sp: Vector2 = _spider["pos"]
		_spider["sfx_t"] = float(_spider["sfx_t"]) - delta
		if float(_spider["sfx_t"]) <= 0.0:
			_spider["sfx_t"] = 0.36
			if sfx:
				sfx.play("cr_spider", 0.0, -5.0)
		_spider["turn_t"] = float(_spider["turn_t"]) - delta
		if float(_spider["turn_t"]) <= 0.0:
			_spider["turn_t"] = randf_range(0.30, 0.65)
			_spider["vy"] = -float(_spider["vy"])
			if randf() < 0.35:
				_spider["vx"] = signf(float(_spider["vx"])) * randf_range(44.0, 74.0)
		sp += Vector2(float(_spider["vx"]), float(_spider["vy"])) * delta
		var min_y := ORIGIN.y + float(PLAYER_MIN_ROW - 2) * TILE
		var max_y := ORIGIN.y + float(ROWS - 1) * TILE
		if sp.y < min_y:
			sp.y = min_y
			_spider["vy"] = absf(float(_spider["vy"]))
		elif sp.y > max_y:
			sp.y = max_y
			_spider["vy"] = -absf(float(_spider["vy"]))
		_spider["pos"] = sp

		# Spider munches mushrooms it touches
		var sc := _world_to_tile(sp)
		if _mushrooms.has(sc):
			_mushrooms.erase(sc)

		if sp.x < ORIGIN.x - 10.0 or sp.x > ORIGIN.x + float(COLS) * TILE + 10.0:
			_spider.clear()
			_spider_timer = randf_range(5.5, 9.0)

	# 2. Flea (drops vertically when player zone has < 5 mushrooms)
	if _flea.is_empty():
		_flea_timer -= delta
		if _flea_timer <= 0.0 and _count_player_zone_mushrooms() < 5:
			var fc := randi_range(2, COLS - 3)
			_flea = {
				"pos": _tile_center(Vector2i(fc, 0)),
				"spd": 96.0,
				"hp": 2,
				"last_row": -1,
			}
			if sfx:
				sfx.play("cr_flea", 0.0, 1.0)
			_flea_timer = randf_range(5.0, 8.0)
	else:
		var fp: Vector2 = _flea["pos"] + Vector2(0.0, float(_flea["spd"]) * delta)
		_flea["pos"] = fp
		var ft := _world_to_tile(fp)
		if ft.y != int(_flea["last_row"]) and ft.y >= 1 and ft.y < ROWS - 2:
			_flea["last_row"] = ft.y
			if randf() < 0.28 and not _mushrooms.has(ft):
				_mushrooms[ft] = {"hp": 4, "poison": false}
		if fp.y > ORIGIN.y + float(ROWS) * TILE + 8.0:
			_flea.clear()

	# 3. Scorpion (Wave 2+, poisons mushrooms as it crosses upper rows)
	if _wave >= 2:
		if _scorpion.is_empty():
			_scorpion_timer -= delta
			if _scorpion_timer <= 0.0:
				var from_left := randi() % 2 == 0
				var sr := randi_range(3, PLAYER_MIN_ROW - 5)
				_scorpion = {
					"pos": Vector2(ORIGIN.x - 6.0 if from_left else ORIGIN.x + float(COLS) * TILE + 6.0, _tile_center(Vector2i(0, sr)).y),
					"vx": 68.0 if from_left else -68.0,
					"sfx_t": 0.0,
				}
		else:
			_scorpion["sfx_t"] = float(_scorpion["sfx_t"]) - delta
			if float(_scorpion["sfx_t"]) <= 0.0:
				_scorpion["sfx_t"] = 0.30
				if sfx:
					sfx.play("cr_scorpion", 0.0, -5.0)
			var scp: Vector2 = _scorpion["pos"] + Vector2(float(_scorpion["vx"]) * delta, 0.0)
			_scorpion["pos"] = scp
			var sct := _world_to_tile(scp)
			if _mushrooms.has(sct):
				_mushrooms[sct]["poison"] = true
			if scp.x < ORIGIN.x - 12.0 or scp.x > ORIGIN.x + float(COLS) * TILE + 12.0:
				_scorpion.clear()
				_scorpion_timer = randf_range(12.0, 18.0)


func _check_player_hazards() -> void:
	if _invuln_timer > 0.0:
		return
	for seg in _segments:
		if _player_pos.distance_to(seg["pos"]) < 6.0:
			_kill_player()
			return
	if not _spider.is_empty() and _player_pos.distance_to(_spider["pos"]) < 6.5:
		_kill_player()
		return
	if not _flea.is_empty() and _player_pos.distance_to(_flea["pos"]) < 6.0:
		_kill_player()
		return


func _kill_player() -> void:
	_player_alive = false
	_lives -= 1
	_shake = 0.75
	_spawn_sparks(_player_pos, P8.WHITE, 18)
	_spawn_sparks(_player_pos, P8.RED, 12)
	_rumble(0.65, 0.85, 0.35)
	if sfx:
		sfx.play("cr_die", 0.0, 0.0)
	if _lives <= 0:
		_game_over = true
		var rank := ArcadeManager.record_score(GAME_ID, _score)
		_best = ArcadeManager.get_best_score(GAME_ID)
		game_over_triggered.emit(_score, _best, rank)
	else:
		_respawn_timer = 1.3


func _heal_mushrooms_bonus() -> void:
	var healed := 0
	for cell in _mushrooms.keys():
		var m: Dictionary = _mushrooms[cell]
		if int(m["hp"]) < 4 or bool(m["poison"]):
			m["hp"] = 4
			m["poison"] = false
			healed += 1
	if healed > 0:
		_add_score(healed * 5)


func _count_player_zone_mushrooms() -> int:
	var n := 0
	for cell in _mushrooms.keys():
		if cell.y >= PLAYER_MIN_ROW:
			n += 1
	return n


func _add_score(pts: int) -> void:
	_score += pts
	_best = maxi(_best, _score)
	if _score >= _next_extra_life:
		_next_extra_life += EXTRA_LIFE_STEP
		_lives += 1
		_popups.append({"pos": _player_pos, "text": "1UP!", "col": P8.GREEN, "age": 0.0})
		if sfx:
			sfx.play("cr_extra_life", 0.0, 0.0)


func _spawn_sparks(pos: Vector2, col: Color, count: int) -> void:
	for i in count:
		var ang := (float(i) / float(count)) * TAU + randf_range(-0.3, 0.3)
		var spd := randf_range(26.0, 82.0)
		_sparks.append({
			"pos": pos,
			"vel": Vector2.from_angle(ang) * spd,
			"col": col,
			"age": 0.0,
			"life": randf_range(0.20, 0.40),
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
		if float(p["age"]) >= 0.85:
			_popups.remove_at(i)


func _move_player_swept(target: Vector2) -> void:
	# Sub-step in 2px increments for true 1:1 trackball-like mouse tracking
	# without ever tunneling through mushrooms.
	var diff := target - _player_pos
	var dist := diff.length()
	if dist <= 0.01:
		return
	var steps := maxi(1, int(ceilf(dist / 2.0)))
	var step_v := diff / float(steps)
	for _i in steps:
		var try_x := Vector2(_player_pos.x + step_v.x, _player_pos.y)
		if not _hits_mushroom_box(try_x, 3.0):
			_player_pos.x = try_x.x
		var try_y := Vector2(_player_pos.x, _player_pos.y + step_v.y)
		if not _hits_mushroom_box(try_y, 3.0):
			_player_pos.y = try_y.y


func _clamp_player_zone(p: Vector2) -> Vector2:
	var min_x := ORIGIN.x + 4.0
	var max_x := ORIGIN.x + float(COLS) * TILE - 4.0
	var min_y := ORIGIN.y + float(PLAYER_MIN_ROW) * TILE + 4.0
	var max_y := ORIGIN.y + float(ROWS) * TILE - 4.0
	return Vector2(clampf(p.x, min_x, max_x), clampf(p.y, min_y, max_y))


func _hits_mushroom_box(p: Vector2, half: float) -> bool:
	var min_t := _world_to_tile(p - Vector2(half, half))
	var max_t := _world_to_tile(p + Vector2(half, half))
	for r in range(min_t.y, max_t.y + 1):
		for c in range(min_t.x, max_t.x + 1):
			if _mushrooms.has(Vector2i(c, r)):
				return true
	return false


func _tile_center(t: Vector2i) -> Vector2:
	return ORIGIN + Vector2((float(t.x) + 0.5) * TILE, (float(t.y) + 0.5) * TILE)


func _world_to_tile(p: Vector2) -> Vector2i:
	var local := p - ORIGIN
	return Vector2i(int(floorf(local.x / TILE)), int(floorf(local.y / TILE)))


func _in_bounds(t: Vector2i) -> bool:
	return t.x >= 0 and t.x < COLS and t.y >= 0 and t.y < ROWS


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

	var theme: Array = WAVE_THEMES[(_wave - 1) % WAVE_THEMES.size()]
	var seg_col: Color = theme[0]
	var head_col: Color = theme[1]
	var cap_col: Color = theme[2]
	var stem_col: Color = theme[3]

	# Subtle player-zone boundary ticks on inner playfield edges
	var pz_y := ORIGIN.y + float(PLAYER_MIN_ROW) * TILE
	draw_rect(Rect2(PLAY_LEFT + 1.0, pz_y, 3, 1), P8.DARK_BLUE, true)
	draw_rect(Rect2(PLAY_RIGHT - 4.0, pz_y, 3, 1), P8.DARK_BLUE, true)

	# Mushrooms (4 HP states visibly chipped)
	for cell in _mushrooms.keys():
		var m: Dictionary = _mushrooms[cell]
		var hp: int = int(m["hp"])
		var poison: bool = bool(m["poison"])
		var tc := _tile_center(cell)
		var mx := floorf(tc.x)
		var my := floorf(tc.y)
		var c_cap: Color = P8.PINK if poison else cap_col
		var c_stem: Color = P8.DARK_PURPLE if poison else stem_col

		# Cap
		draw_rect(Rect2(mx - 3, my - 3, 6, 2), c_cap, true)
		draw_rect(Rect2(mx - 2, my - 4, 4, 1), c_cap, true)
		if hp >= 2:
			draw_rect(Rect2(mx - 3, my - 1, 6, 1), c_cap, true)
		# Stem
		if hp >= 3:
			draw_rect(Rect2(mx - 1, my, 2, 2), c_stem, true)
		if hp >= 4:
			draw_rect(Rect2(mx - 2, my + 2, 4, 1), c_stem, true)

	# Crawler segments
	var leg_flip := int(_anim_time * 14.0) % 2 == 0
	for seg in _segments:
		var sp := Vector2(floorf(Vector2(seg["pos"]).x), floorf(Vector2(seg["pos"]).y))
		var is_h: bool = bool(seg["is_head"])
		var body_c: Color = head_col if is_h else seg_col
		draw_rect(Rect2(sp.x - 3, sp.y - 2, 6, 5), body_c, true)
		draw_rect(Rect2(sp.x - 2, sp.y - 3, 4, 1), body_c, true)
		# Animated legs
		var lx_off := -1.0 if leg_flip else 0.0
		draw_rect(Rect2(sp.x - 3 + lx_off, sp.y + 3, 2, 1), P8.YELLOW, true)
		draw_rect(Rect2(sp.x + 1 - lx_off, sp.y + 3, 2, 1), P8.YELLOW, true)
		if is_h:
			var eye_x := 1.0 if int(seg["dir"]) > 0 else -2.0
			draw_rect(Rect2(sp.x + eye_x, sp.y - 1, 2, 2), P8.WHITE, true)

	# Spider
	if not _spider.is_empty():
		var sp := Vector2(floorf(Vector2(_spider["pos"]).x), floorf(Vector2(_spider["pos"]).y))
		draw_rect(Rect2(sp.x - 3, sp.y - 2, 6, 4), P8.PINK, true)
		draw_rect(Rect2(sp.x - 2, sp.y - 1, 1, 1), P8.WHITE, true)
		draw_rect(Rect2(sp.x + 1, sp.y - 1, 1, 1), P8.WHITE, true)
		var ly := 1.0 if leg_flip else -1.0
		draw_rect(Rect2(sp.x - 5, sp.y + ly, 2, 2), P8.RED, true)
		draw_rect(Rect2(sp.x + 3, sp.y - ly, 2, 2), P8.RED, true)
		draw_rect(Rect2(sp.x - 4, sp.y - ly - 1, 1, 2), P8.RED, true)
		draw_rect(Rect2(sp.x + 3, sp.y + ly + 1, 1, 2), P8.RED, true)

	# Spore Beetle (mushroom-dropper)
	if not _flea.is_empty():
		var fp := Vector2(floorf(Vector2(_flea["pos"]).x), floorf(Vector2(_flea["pos"]).y))
		_draw_spore_beetle(fp, int(_flea.get("hp", 2)))

	# Blight Wasp (Wave 2+ mushroom-poisoner)
	if not _scorpion.is_empty():
		var scp := Vector2(floorf(Vector2(_scorpion["pos"]).x), floorf(Vector2(_scorpion["pos"]).y))
		var sdir := 1 if float(_scorpion["vx"]) >= 0.0 else -1
		_draw_blight_wasp(scp, sdir)

	# Player shots
	for s in _shots:
		draw_rect(Rect2(floorf(s.x), floorf(s.y - 4), 1, 5), P8.YELLOW, true)
		draw_rect(Rect2(floorf(s.x), floorf(s.y - 4), 1, 2), P8.WHITE, true)

	# Player bug-blaster turret
	if _player_alive and (_invuln_timer <= 0.0 or int(_anim_time * 16.0) % 2 == 0):
		_draw_player_turret(floorf(_player_pos.x), floorf(_player_pos.y))

	# Sparks & Popups
	for spk in _sparks:
		var sp: Vector2 = spk["pos"]
		var sz := 2.0 if float(spk["age"]) < float(spk["life"]) * 0.5 else 1.0
		draw_rect(Rect2(floorf(sp.x), floorf(sp.y), sz, sz), spk["col"], true)

	for pop in _popups:
		var pp: Vector2 = pop["pos"]
		draw_string(SILKSCREEN, Vector2(floorf(pp.x - 16.0), floorf(pp.y)), str(pop["text"]), HORIZONTAL_ALIGNMENT_CENTER, 32.0, 8, pop["col"])

	# Vertical 3:4 Arcade Side Bezels (masking entry/exit outside 64..256 + side HUD)
	_draw_side_bezels()

	# White-boxed wave banner
	if _banner_timer > 0.0 and not _game_over:
		var bx := Rect2(106, 108, 108, 22)
		draw_rect(bx, P8.BLACK, true)
		draw_rect(bx, P8.WHITE, false, 1.0)
		draw_string(SILKSCREEN, Vector2(106, 124), _banner_text, HORIZONTAL_ALIGNMENT_CENTER, 108.0, 16, P8.WHITE)

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_side_bezels() -> void:
	draw_rect(Rect2(0, 0, PLAY_LEFT, 240), P8.BLACK, true)
	draw_rect(Rect2(PLAY_RIGHT, 0, 320.0 - PLAY_RIGHT, 240), P8.BLACK, true)
	# Crisp 1981 red/orange cabinet trim + dark-blue inner playfield border
	draw_rect(Rect2(0, 0, 2, 240), P8.RED, true)
	draw_rect(Rect2(2, 0, 1, 240), P8.ORANGE, true)
	draw_rect(Rect2(318, 0, 2, 240), P8.RED, true)
	draw_rect(Rect2(317, 0, 1, 240), P8.ORANGE, true)
	draw_rect(Rect2(PLAY_LEFT - 1, 0, 1, 240), P8.DARK_BLUE, true)
	draw_rect(Rect2(PLAY_RIGHT, 0, 1, 240), P8.DARK_BLUE, true)

	# --- Left Bezel: SCORE / HI / LIVES ---
	draw_string(SILKSCREEN, Vector2(6, 20), "SCORE", HORIZONTAL_ALIGNMENT_LEFT, 54.0, 8, P8.RED)
	draw_string(SILKSCREEN, Vector2(6, 32), "%06d" % _score, HORIZONTAL_ALIGNMENT_LEFT, 54.0, 8, P8.WHITE)
	draw_string(SILKSCREEN, Vector2(6, 52), "HI", HORIZONTAL_ALIGNMENT_LEFT, 54.0, 8, P8.INDIGO)
	draw_string(SILKSCREEN, Vector2(6, 64), "%06d" % _best, HORIZONTAL_ALIGNMENT_LEFT, 54.0, 8, P8.LIGHT_GRAY)

	draw_string(SILKSCREEN, Vector2(6, 196), "LIVES", HORIZONTAL_ALIGNMENT_LEFT, 54.0, 8, P8.BLUE)
	for i in mini(maxi(_lives - 1, 0), 5):
		var lx := 8.0 + float(i) * 10.0
		draw_rect(Rect2(lx, 208, 2, 3), P8.BLUE, true)
		draw_rect(Rect2(lx + 5, 208, 2, 3), P8.BLUE, true)
		draw_rect(Rect2(lx + 1, 207, 5, 3), P8.WHITE, true)
		draw_rect(Rect2(lx + 3, 205, 1, 2), P8.YELLOW, true)

	# --- Right Bezel: CRAWLER / WAVE ---
	draw_string(SILKSCREEN, Vector2(PLAY_RIGHT + 6, 20), "CRAWLER", HORIZONTAL_ALIGNMENT_LEFT, 54.0, 8, P8.RED)
	draw_string(SILKSCREEN, Vector2(PLAY_RIGHT + 6, 40), "WAVE", HORIZONTAL_ALIGNMENT_LEFT, 54.0, 8, P8.LIGHT_GRAY)
	draw_string(SILKSCREEN, Vector2(PLAY_RIGHT + 6, 52), "%02d" % _wave, HORIZONTAL_ALIGNMENT_LEFT, 54.0, 8, P8.WHITE)


func _draw_player_turret(px: float, py: float) -> void:
	# Side stabilizer wings / treads
	draw_rect(Rect2(px - 5, py, 2, 4), P8.DARK_BLUE, true)
	draw_rect(Rect2(px + 3, py, 2, 4), P8.DARK_BLUE, true)
	draw_rect(Rect2(px - 4, py - 1, 2, 3), P8.BLUE, true)
	draw_rect(Rect2(px + 2, py - 1, 2, 3), P8.BLUE, true)
	# Central armored hull
	draw_rect(Rect2(px - 3, py - 2, 6, 5), P8.WHITE, true)
	draw_rect(Rect2(px - 2, py + 2, 4, 2), P8.LIGHT_GRAY, true)
	# Visor cockpit + laser barrel
	draw_rect(Rect2(px - 2, py - 1, 4, 1), P8.RED, true)
	draw_rect(Rect2(px - 1, py - 4, 2, 2), P8.YELLOW, true)
	draw_rect(Rect2(px - 1, py - 5, 2, 1), P8.WHITE, true)


func _draw_spore_beetle(fp: Vector2, hp: int) -> void:
	var x := fp.x
	var y := fp.y
	var wing_up := int(floorf(_anim_time * 22.0)) % 2 == 0
	var injured := hp <= 1
	var shell_col := (P8.ORANGE if wing_up else P8.YELLOW) if injured else P8.GREEN
	# Fluttering side wings
	var wy := y - 2.0 if wing_up else y
	draw_rect(Rect2(x - 5, wy, 2, 2), P8.WHITE, true)
	draw_rect(Rect2(x + 3, wy, 2, 2), P8.WHITE, true)
	# Domed beetle carapace + wing seam + highlight
	draw_rect(Rect2(x - 3, y - 3, 6, 5), shell_col, true)
	draw_rect(Rect2(x - 2, y - 4, 4, 1), shell_col, true)
	draw_rect(Rect2(x, y - 3, 1, 4), P8.DARK_GREEN if not injured else P8.RED, true)
	draw_rect(Rect2(x - 2, y - 2, 1, 1), P8.WHITE, true)
	# Glowing spore belly + downward pincers
	draw_rect(Rect2(x - 1, y + 2, 2, 1), P8.YELLOW, true)
	draw_rect(Rect2(x - 3, y + 2, 1, 2), P8.RED, true)
	draw_rect(Rect2(x + 2, y + 2, 1, 2), P8.RED, true)


func _draw_blight_wasp(scp: Vector2, dir: int) -> void:
	var x := scp.x
	var y := scp.y
	var d := float(dir)
	var flap := int(floorf(_anim_time * 24.0)) % 2 == 0
	# Rapidly buzzing top wings
	var wy := y - 4.0 if flap else y - 2.0
	draw_rect(Rect2(x - 2, wy, 4, 2), P8.WHITE if flap else P8.LIGHT_GRAY, true)
	# Striped wasp body (orange + yellow bands)
	draw_rect(Rect2(x - 4, y - 1, 8, 3), P8.ORANGE, true)
	draw_rect(Rect2(x - 2, y - 1, 1, 3), P8.YELLOW, true)
	draw_rect(Rect2(x + 1, y - 1, 1, 3), P8.YELLOW, true)
	# Venomous glowing stinger at rear
	var tail_x := x - (6.0 if dir > 0 else -4.0)
	draw_rect(Rect2(tail_x, y, 2, 2), P8.PINK, true)
	draw_rect(Rect2(tail_x - d, y + 1, 1, 1), P8.RED, true)
	# Fierce head + eye + antenna at front
	var head_x := x + (3.0 if dir > 0 else -5.0)
	draw_rect(Rect2(head_x, y - 2, 2, 3), P8.RED, true)
	draw_rect(Rect2(head_x + (1.0 if dir > 0 else 0.0), y - 1, 1, 1), P8.WHITE, true)
	draw_rect(Rect2(head_x + d, y - 3, 1, 1), P8.YELLOW, true)
