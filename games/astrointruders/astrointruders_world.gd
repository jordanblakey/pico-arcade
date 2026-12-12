extends Node2D
## True 320x240 (4:3) PICO-8 Space Invaders — animated pixel aliens, destructible bunkers, UFO, accelerating tempo.

signal game_over_triggered(score: int, best: int, rank: int)
signal player_acted

const P8 := preload("res://shared/pico8.gd")
const SILKSCREEN := preload("res://shared/fonts/Silkscreen-Regular.ttf")
const PIXEL_BURST_SCRIPT := preload("res://shared/pixel_burst.gd")
const GAME_ID := "astrointruders"

# Original Pico Arcade 1-bit sci-fi intruder bitmaps (2 animation frames per tier)
const SPRITE_SQUID := [
	# Top Tier: Diamond Star-Drone (8x8)
	[
		"...##...",
		"..####..",
		".##..##.",
		"###..###",
		".######.",
		"..####..",
		".#....#.",
		"#......#",
	],
	[
		"...##...",
		"..####..",
		".######.",
		"##.##.##",
		".######.",
		"..####..",
		"..#..#..",
		"...##...",
	],
]
const SPRITE_CRAB := [
	# Middle Tier: Swept-Wing Plasma Mantis (11x8)
	[
		"#.........#",
		"##..###..##",
		"###########",
		".##.###.##.",
		"..#######..",
		"...#####...",
		"..#..#..#..",
		".#.......#.",
	],
	[
		"...#...#...",
		"..#######..",
		".##.###.##.",
		"###########",
		"##.#####.##",
		"#..#####..#",
		"...#...#...",
		"..#.....#..",
	],
]
const SPRITE_OCTOPUS := [
	# Bottom Tier: Armored Mech-Beetle (12x8)
	[
		"..########..",
		".##########.",
		"##.######.##",
		"##..####..##",
		"############",
		".###.##.###.",
		".#..####..#.",
		"#..........#",
	],
	[
		"..########..",
		".##########.",
		"##.######.##",
		"##..####..##",
		"############",
		".###.##.###.",
		"..##....##..",
		"...#....#...",
	],
]
const SPRITE_UFO := [
	"......####......",
	"....########....",
	"..##.######.##..",
	"################",
	".###.##..##.###.",
	"...##########...",
	".....#....#.....",
]
const SPRITE_CANNON := [
	".....#.....",
	"....###....",
	"....###....",
	".#########.",
	"###########",
	"###########",
	"###########",
]
const BUNKER_TEMPLATE := [
	"...############...",
	"..##############..",
	".################.",
	"##################",
	"##################",
	"##################",
	"##################",
	"##################",
	"######......######",
	"#####........#####",
	"#####........#####",
	"#####........#####",
]

const PLAY_LEFT := 70.0
const PLAY_RIGHT := 250.0
const PLAYER_Y := 218.0
const GROUND_Y := 230.0
const BUNKER_Y := 190.0
const BUNKER_XS := [94.0, 138.0, 182.0, 226.0]

var sfx: Node

var _score := 0
var _best := 0
var _lives := 3
var _wave := 0
var _alive := true
var _game_over := false
var _acted := false

var _player_x := 160.0
var _player_respawn_timer := 0.0
var _player_invuln := 0.0
var _fire_cd := 0.0

var _aliens: Array[Dictionary] = []
var _alien_dir := 1
var _alien_frame := 0
var _march_accum := 0.0
var _march_step_note := 0
var _alien_fire_timer := 1.0

var _player_shots: Array[Vector2] = []
var _enemy_shots: Array[Dictionary] = []
var _bunkers: Array[Dictionary] = []  # Each: {pos: Vector2, grid: Array[Array[bool]]}

var _ufo_active := false
var _ufo_pos := Vector2.ZERO
var _ufo_dir := 1
var _ufo_timer := 14.0

var _popups: Array[Dictionary] = []
var _banner_text := ""
var _banner_color: Color = P8.BLUE
var _banner_timer := 0.0
var _shake := 0.0
var _clock := 0.0
var _audio_ready := false


func _init_audio() -> void:
	if _audio_ready or sfx == null:
		return
	_audio_ready = true
	# Self-contained C Phrygian (C, Db, Eb, F, G, Ab, Bb) Pico-POKEY bank
	var s2 := RetroSFX.build_scale(65.41, RetroSFX.SCALE_PHRYGIAN)
	var s3 := RetroSFX.build_scale(130.81, RetroSFX.SCALE_PHRYGIAN)
	var s5 := RetroSFX.build_scale(523.25, RetroSFX.SCALE_PHRYGIAN)
	# Menacing 4-note descending Phrygian bass march: F2 -> Eb2 -> Db2 -> C2
	sfx.add_arpeggio("inv_march_0", [s2[3]], 0.075, 0.40, "square")
	sfx.add_arpeggio("inv_march_1", [s2[2]], 0.075, 0.40, "square")
	sfx.add_arpeggio("inv_march_2", [s2[1]], 0.075, 0.40, "square")
	sfx.add_arpeggio("inv_march_3", [s2[0]], 0.075, 0.40, "square")
	sfx.add_arpeggio("inv_laser", [s5[4] * 2.0, s5[3] * 2.0, s5[1] * 2.0, s5[7], s5[4], s5[0]], 0.016, 0.28, "pulse25")
	# Tiered alien hits in C Phrygian triad (bottom C3, mid Eb3, top G3)
	sfx.add_noise("inv_hit_0", 0.16, 2600.0, 420.0, s3[0], 0.36)
	sfx.add_noise("inv_hit_1", 0.16, 3000.0, 480.0, s3[2], 0.36)
	sfx.add_noise("inv_hit_2", 0.16, 3400.0, 540.0, s3[4], 0.36)
	sfx.add_arpeggio("inv_ufo", [s5[1], s5[0], s5[1], s5[0]], 0.055, 0.24, "pulse25")
	sfx.add_arpeggio("inv_ufo_hit", [s5[0], s5[1], s5[3], s5[4], s5[7]], 0.06, 0.30, "pulse25")
	sfx.add_arpeggio("inv_clear", [s5[0], s5[2], s5[4], s5[5], s5[4], s5[7]], 0.075, 0.32, "pulse25")
	sfx.add_noise("inv_die", 0.72, 1800.0, 110.0, s2[0], 0.56)


func start_new_game() -> void:
	_init_audio()
	for c in get_children():
		c.queue_free()

	_score = 0
	_best = ArcadeManager.get_best_score(GAME_ID)
	_lives = 3
	_wave = 0
	_alive = true
	_game_over = false
	_player_x = 160.0
	_player_respawn_timer = 0.0
	_player_invuln = 0.0
	_fire_cd = 0.0
	_player_shots.clear()
	_enemy_shots.clear()
	_popups.clear()
	_ufo_active = false
	_ufo_timer = randf_range(12.0, 18.0)

	_build_bunkers()
	_start_next_wave()


func debug_jump_stage(delta: int) -> void:
	_wave = maxi(0, _wave + delta - 1)
	_start_next_wave()


func _start_next_wave() -> void:
	_wave += 1
	_player_shots.clear()
	_enemy_shots.clear()
	_aliens.clear()
	_alien_dir = 1
	_alien_frame = 0
	_march_accum = 0.0
	_alien_fire_timer = maxf(0.45, 1.15 - (_wave - 1) * 0.1)

	# Refresh bunkers every 2 waves (classic arcade breather)
	if _wave > 1 and _wave % 2 == 1:
		_build_bunkers()

	var start_y := minf(34.0 + (_wave - 1) * 8.0, 68.0)
	var cols := 11
	var rows := 5
	var spacing_x := 13.5
	var spacing_y := 15.0
	var start_x := 160.0 - float(cols - 1) * spacing_x * 0.5

	for r in rows:
		var tier := 0 if r == 0 else (1 if r <= 2 else 2)
		var pts := 30 if tier == 0 else (20 if tier == 1 else 10)
		var col: Color = P8.PINK if tier == 0 else (P8.BLUE if tier == 1 else P8.GREEN)
		for c in cols:
			_aliens.append({
				"pos": Vector2(start_x + c * spacing_x, start_y + r * spacing_y),
				"tier": tier,
				"pts": pts,
				"color": col,
				"col": c,
				"row": r,
			})

	_show_banner("WAVE %d" % _wave, P8.WHITE)
	queue_redraw()


func _build_bunkers() -> void:
	_bunkers.clear()
	for bx in BUNKER_XS:
		var grid: Array = []
		for row_str in BUNKER_TEMPLATE:
			var r_arr: Array[bool] = []
			for i in row_str.length():
				r_arr.append(row_str[i] == "#")
			grid.append(r_arr)
		_bunkers.append({
			"pos": Vector2(bx - 9.0, BUNKER_Y),
			"grid": grid,
		})


func _process(delta: float) -> void:
	_clock += delta
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - delta * 3.0)
	if _banner_timer > 0.0:
		_banner_timer = maxf(0.0, _banner_timer - delta)

	# Update floating UFO score popups
	for i in range(_popups.size() - 1, -1, -1):
		_popups[i]["age"] = float(_popups[i]["age"]) + delta
		_popups[i]["pos"] = Vector2(_popups[i]["pos"]) + Vector2(0, -14.0 * delta)
		if float(_popups[i]["age"]) >= 0.85:
			_popups.remove_at(i)

	if _game_over:
		queue_redraw()
		return

	# Handle player respawn pause
	if not _alive:
		_player_respawn_timer -= delta
		if _player_respawn_timer <= 0.0:
			_alive = true
			_player_x = 160.0
			_player_invuln = 2.0
		queue_redraw()
		return

	if _player_invuln > 0.0:
		_player_invuln = maxf(0.0, _player_invuln - delta)

	_update_player(delta)
	_update_player_shots(delta)
	_update_aliens(delta)
	_update_enemy_shots(delta)
	_update_ufo(delta)

	if _aliens.is_empty():
		if sfx:
			sfx.play("inv_clear", 0.0)
		_start_next_wave()

	queue_redraw()


func _update_player(delta: float) -> void:
	var dir := Input.get_axis("arcade_left", "arcade_right")
	var stick_x := ArcadeManager.get_left_stick().x
	if absf(stick_x) > 0.2:
		dir = clampf(dir + stick_x, -1.0, 1.0)

	if absf(dir) > 0.01:
		_player_x = clampf(_player_x + dir * 96.0 * delta, PLAY_LEFT + 8.0, PLAY_RIGHT - 8.0)
		_mark_acted()

	_fire_cd = maxf(0.0, _fire_cd - delta)
	var wants_fire := Input.is_action_pressed("arcade_a") or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	if wants_fire and _fire_cd <= 0.0 and _player_shots.size() < 2:
		_fire_cd = 0.22
		_player_shots.append(Vector2(_player_x, PLAYER_Y - 5.0))
		if sfx:
			sfx.play("inv_laser", 0.0, -3.0)
		_rumble(0.14, 0.0, 0.04)
		_mark_acted()


func _update_player_shots(delta: float) -> void:
	for i in range(_player_shots.size() - 1, -1, -1):
		var p := _player_shots[i] + Vector2(0, -230.0 * delta)
		_player_shots[i] = p

		if p.y < 6.0:
			_spawn_burst(Vector2(p.x, 8.0), [P8.WHITE, P8.RED], 4, 30.0, 0.16)
			_player_shots.remove_at(i)
			continue

		# Hit bunker from below?
		if _damage_bunker_at(p, 2):
			_player_shots.remove_at(i)
			continue

		# Hit UFO?
		if _ufo_active and absf(p.x - _ufo_pos.x) <= 9.0 and absf(p.y - _ufo_pos.y) <= 5.0:
			var bonus_table := [50, 100, 150, 300]
			var bonus: int = bonus_table[randi() % bonus_table.size()]
			_add_score(bonus)
			_spawn_burst(_ufo_pos, [P8.WHITE, P8.YELLOW, P8.ORANGE, P8.RED], 16, 75.0, 0.42)
			_popups.append({"pos": _ufo_pos, "text": "+%d" % bonus, "age": 0.0})
			_ufo_active = false
			_ufo_timer = randf_range(14.0, 22.0)
			_shake = maxf(_shake, 0.45)
			if sfx:
				sfx.play("inv_ufo_hit", 0.0, 0.0)
			_rumble(0.35, 0.40, 0.15)
			_player_shots.remove_at(i)
			continue

		# Shoot down enemy bolt mid-air?
		var hit_bolt := false
		for j in range(_enemy_shots.size() - 1, -1, -1):
			var ep: Vector2 = _enemy_shots[j]["pos"]
			if absf(p.x - ep.x) <= 3.5 and absf(p.y - ep.y) <= 5.0:
				_spawn_burst(p, [P8.WHITE, P8.YELLOW, P8.ORANGE], 6, 40.0, 0.2)
				_enemy_shots.remove_at(j)
				_player_shots.remove_at(i)
				hit_bolt = true
				break
		if hit_bolt:
			continue

		# Hit an alien?
		var hit_alien := false
		for a_idx in range(_aliens.size() - 1, -1, -1):
			var a: Dictionary = _aliens[a_idx]
			var ap: Vector2 = a["pos"]
			if absf(p.x - ap.x) <= 6.5 and absf(p.y - ap.y) <= 5.0:
				_add_score(int(a["pts"]))
				_spawn_burst(ap, [P8.WHITE, a["color"], P8.DARK_BLUE], 10, 58.0, 0.28)
				var tier := 2 if int(a["pts"]) >= 30 else (1 if int(a["pts"]) >= 20 else 0)
				if sfx:
					sfx.play("inv_hit_%d" % tier, 0.0, -2.0)
				_rumble(0.20, 0.12, 0.06)
				_aliens.remove_at(a_idx)
				_player_shots.remove_at(i)
				hit_alien = true
				break
		if hit_alien:
			continue


func _update_aliens(delta: float) -> void:
	if _aliens.is_empty():
		return

	# Iconic Space Invaders acceleration as remaining alien count drops!
	# Projectile speeds are unaffected — only the formation march & heartbeat accelerate.
	var ratio := float(_aliens.size() - 1) / 54.0
	var max_interval := maxf(0.32, 0.72 - float(_wave - 1) * 0.05)
	var base_interval := lerpf(0.035, max_interval, pow(ratio, 0.85))
	_march_accum += delta
	if _march_accum >= base_interval:
		_march_accum = 0.0
		_step_aliens()

	# Bottom-most aliens in random columns fire bolts
	_alien_fire_timer -= delta
	if _alien_fire_timer <= 0.0:
		var max_shots := mini(2 + _wave, 5)
		if _enemy_shots.size() < max_shots:
			_fire_random_alien_bolt()
		_alien_fire_timer = randf_range(maxf(0.32, 0.75 - _wave * 0.06), maxf(0.65, 1.35 - _wave * 0.08))


func _step_aliens() -> void:
	_alien_frame = 1 - _alien_frame
	if sfx:
		sfx.play("inv_march_%d" % _march_step_note, 0.0, -2.0)
	_march_step_note = (_march_step_note + 1) % 4

	var step_x := 3.0 * float(_alien_dir)
	var hit_edge := false
	for a in _aliens:
		var nx := Vector2(a["pos"]).x + step_x
		if nx < PLAY_LEFT + 8.0 or nx > PLAY_RIGHT - 8.0:
			hit_edge = true
			break

	if hit_edge:
		_alien_dir = -_alien_dir
		for a in _aliens:
			a["pos"] = Vector2(a["pos"]) + Vector2(0, 8.0)
	else:
		for a in _aliens:
			a["pos"] = Vector2(a["pos"]) + Vector2(step_x, 0)

	# Erode bunkers if aliens march through them; trigger invasion Game Over at player line
	for a in _aliens:
		var ap: Vector2 = a["pos"]
		if ap.y >= BUNKER_Y - 4.0:
			_damage_bunker_at(ap + Vector2(0, 4.0), 4)
		if ap.y >= PLAYER_Y - 6.0:
			_trigger_game_over()
			return


func _fire_random_alien_bolt() -> void:
	# Find bottom-most alien per column
	var bottoms: Dictionary = {}
	for a in _aliens:
		var c: int = a["col"]
		if not bottoms.has(c) or Vector2(a["pos"]).y > Vector2(bottoms[c]["pos"]).y:
			bottoms[c] = a
	var candidates := bottoms.values()
	if candidates.is_empty():
		return
	var shooter: Dictionary = candidates[randi() % candidates.size()]
	_enemy_shots.append({
		"pos": Vector2(shooter["pos"]) + Vector2(0, 5.0),
		"spd": 98.0 + _wave * 8.0,
		"zig": randi() % 2 == 0,
	})


func _update_enemy_shots(delta: float) -> void:
	for i in range(_enemy_shots.size() - 1, -1, -1):
		var s: Dictionary = _enemy_shots[i]
		var p: Vector2 = Vector2(s["pos"]) + Vector2(0, float(s["spd"]) * delta)
		s["pos"] = p

		if p.y >= GROUND_Y:
			_spawn_burst(Vector2(p.x, GROUND_Y - 1.0), [P8.GREEN, P8.DARK_GREEN], 4, 24.0, 0.16)
			_enemy_shots.remove_at(i)
			continue

		if _damage_bunker_at(p, 2):
			_enemy_shots.remove_at(i)
			continue

		if _player_invuln <= 0.0 and absf(p.x - _player_x) <= 6.0 and absf(p.y - PLAYER_Y) <= 4.5:
			_enemy_shots.remove_at(i)
			_kill_player()
			return


func _update_ufo(delta: float) -> void:
	if _ufo_active:
		_ufo_pos.x += float(_ufo_dir) * 48.0 * delta
		if _ufo_pos.x < PLAY_LEFT - 14.0 or _ufo_pos.x > PLAY_RIGHT + 14.0:
			_ufo_active = false
			_ufo_timer = randf_range(14.0, 22.0)
	else:
		_ufo_timer -= delta
		if _ufo_timer <= 0.0 and _aliens.size() >= 6:
			_ufo_active = true
			_ufo_dir = 1 if randi() % 2 == 0 else -1
			_ufo_pos = Vector2(PLAY_LEFT - 10.0 if _ufo_dir == 1 else PLAY_RIGHT + 10.0, 18.0)
			if sfx:
				sfx.play("inv_ufo", 0.0, -4.0)


func _kill_player() -> void:
	_alive = false
	_lives -= 1
	_shake = 0.85
	_spawn_burst(Vector2(_player_x, PLAYER_Y), [P8.WHITE, P8.YELLOW, P8.ORANGE, P8.RED], 18, 75.0, 0.50)
	if sfx:
		sfx.play("inv_die", 0.0, 1.0)
	_rumble(0.60, 0.80, 0.38)
	if _lives <= 0:
		_trigger_game_over()
	else:
		_player_respawn_timer = 1.2


func _trigger_game_over() -> void:
	_game_over = true
	_alive = false
	var rank := ArcadeManager.record_score(GAME_ID, _score)
	_best = ArcadeManager.get_best_score(GAME_ID)
	game_over_triggered.emit(_score, _best, rank)


func _damage_bunker_at(world_pos: Vector2, radius: int) -> bool:
	for b in _bunkers:
		var bp: Vector2 = b["pos"]
		var grid: Array = b["grid"]
		var lx := int(floorf(world_pos.x - bp.x))
		var ly := int(floorf(world_pos.y - bp.y))
		if lx >= 0 and lx < 18 and ly >= 0 and ly < 12 and grid[ly][lx]:
			# Carve a tiny jagged pixel crater
			for dy in range(-radius, radius + 1):
				for dx in range(-radius, radius + 1):
					var nx := lx + dx
					var ny := ly + dy
					if nx >= 0 and nx < 18 and ny >= 0 and ny < 12:
						if dx * dx + dy * dy <= radius * radius + (randi() % 2):
							grid[ny][nx] = false
			return true
	return false


func _add_score(pts: int) -> void:
	_score += pts
	_best = maxi(_best, _score)


func _spawn_burst(pos: Vector2, ramp: Array[Color], count: int, speed: float, duration: float) -> void:
	var fx: Node2D = PIXEL_BURST_SCRIPT.new()
	fx.setup(pos, ramp, count, speed, duration)
	add_child(fx)


func _show_banner(text: String, color: Color) -> void:
	_banner_text = text
	_banner_color = color
	_banner_timer = 1.2


func _mark_acted() -> void:
	if not _acted:
		_acted = true
		player_acted.emit()


func _rumble(weak: float, strong: float, duration: float) -> void:
	if Input.get_connected_joypads().size() > 0:
		Input.start_joy_vibration(0, weak, strong, duration)


func _draw_bitmap(center: Vector2, rows: Array, col: Color) -> void:
	var h := rows.size()
	var w := String(rows[0]).length()
	var ox := floorf(center.x - w * 0.5)
	var oy := floorf(center.y - h * 0.5)
	for y in h:
		var line: String = rows[y]
		for x in w:
			if line[x] == "#":
				draw_rect(Rect2(ox + x, oy + y, 1, 1), col, true)


func _draw() -> void:
	var shake_off := Vector2.ZERO
	if _shake > 0.0:
		var s := _shake * _shake * 4.0
		shake_off = Vector2(floorf(randf_range(-s, s)), floorf(randf_range(-s, s)))

	draw_rect(Rect2(0, 0, 320, 240), P8.BLACK, true)

	# Ground line (inside 3:4 vertical playfield)
	draw_rect(Rect2(PLAY_LEFT + 2.0, GROUND_Y, PLAY_RIGHT - PLAY_LEFT - 4.0, 1), P8.GREEN, true)

	# Destructible pixel bunkers
	for b in _bunkers:
		var bp: Vector2 = Vector2(b["pos"]) + shake_off
		var grid: Array = b["grid"]
		for y in 12:
			for x in 18:
				if grid[y][x]:
					var bcol: Color = P8.GREEN if y < 3 else P8.DARK_GREEN
					draw_rect(Rect2(bp.x + x, bp.y + y, 1, 1), bcol, true)

	# Marching aliens
	for a in _aliens:
		var ap: Vector2 = Vector2(a["pos"]) + shake_off
		var sprites: Array = SPRITE_SQUID if int(a["tier"]) == 0 else (SPRITE_CRAB if int(a["tier"]) == 1 else SPRITE_OCTOPUS)
		_draw_bitmap(ap, sprites[_alien_frame], a["color"])

	# Mystery UFO
	if _ufo_active:
		var ucol: Color = P8.RED if int(_clock * 10.0) % 2 == 0 else P8.YELLOW
		_draw_bitmap(_ufo_pos + shake_off, SPRITE_UFO, ucol)

	# Player cannon (blinks during respawn invulnerability)
	if _alive:
		if _player_invuln <= 0.0 or int(_clock * 16.0) % 2 == 0:
			_draw_bitmap(Vector2(_player_x, PLAYER_Y) + shake_off, SPRITE_CANNON, P8.GREEN)

	# Player shots
	for p in _player_shots:
		draw_rect(Rect2(floorf(p.x), floorf(p.y - 3), 1, 5), P8.YELLOW, true)
		draw_rect(Rect2(floorf(p.x), floorf(p.y - 4), 1, 2), P8.WHITE, true)

	# Enemy bolts (animated zig-zag or plunger)
	var zoff := 1 if int(_clock * 14.0) % 2 == 0 else -1
	for s in _enemy_shots:
		var ep: Vector2 = s["pos"]
		if bool(s["zig"]):
			draw_rect(Rect2(floorf(ep.x + zoff), floorf(ep.y - 2), 1, 2), P8.ORANGE, true)
			draw_rect(Rect2(floorf(ep.x - zoff), floorf(ep.y), 1, 2), P8.YELLOW, true)
			draw_rect(Rect2(floorf(ep.x + zoff), floorf(ep.y + 2), 1, 2), P8.ORANGE, true)
		else:
			draw_rect(Rect2(floorf(ep.x), floorf(ep.y - 2), 1, 5), P8.RED, true)
			draw_rect(Rect2(floorf(ep.x - 1), floorf(ep.y + 1), 3, 1), P8.WHITE, true)

	# Floating UFO bonus popups
	for pop in _popups:
		var pp: Vector2 = pop["pos"]
		draw_string(SILKSCREEN, Vector2(floorf(pp.x - 16), floorf(pp.y)), str(pop["text"]), HORIZONTAL_ALIGNMENT_CENTER, 32.0, 8, P8.YELLOW)

	# Vertical 3:4 Arcade Side Bezels (masking UFO entry + side HUD & classic alien score legend)
	_draw_side_bezels()

	# Flashing wave banner with solid PICO-8 black box + white border so it pops over aliens
	if _banner_timer > 0.0:
		if _banner_timer > 0.35 or int(_banner_timer * 14.0) % 2 == 0:
			var bx := Rect2(96, 110, 128, 24)
			draw_rect(bx, P8.BLACK, true)
			draw_rect(bx, P8.WHITE, false, 1.0)
			draw_string(SILKSCREEN, Vector2(0, 128), _banner_text, HORIZONTAL_ALIGNMENT_CENTER, 320.0, 16, P8.WHITE)


func _draw_side_bezels() -> void:
	draw_rect(Rect2(0, 0, PLAY_LEFT, 240), P8.BLACK, true)
	draw_rect(Rect2(PLAY_RIGHT, 0, 320.0 - PLAY_RIGHT, 240), P8.BLACK, true)
	# Crisp 1978 arcade cabinet side stripes + dark-blue playfield frame
	draw_rect(Rect2(0, 0, 2, 240), P8.GREEN, true)
	draw_rect(Rect2(2, 0, 1, 240), P8.DARK_GREEN, true)
	draw_rect(Rect2(318, 0, 2, 240), P8.GREEN, true)
	draw_rect(Rect2(317, 0, 1, 240), P8.DARK_GREEN, true)
	draw_rect(Rect2(PLAY_LEFT - 1, 0, 1, 240), P8.DARK_BLUE, true)
	draw_rect(Rect2(PLAY_RIGHT, 0, 1, 240), P8.DARK_BLUE, true)

	# --- Left Bezel: SCORE / HI / LIVES ---
	draw_string(SILKSCREEN, Vector2(6, 20), "SCORE", HORIZONTAL_ALIGNMENT_LEFT, 60.0, 8, P8.PINK)
	draw_string(SILKSCREEN, Vector2(6, 32), "%06d" % _score, HORIZONTAL_ALIGNMENT_LEFT, 60.0, 8, P8.WHITE)
	draw_string(SILKSCREEN, Vector2(6, 52), "HI", HORIZONTAL_ALIGNMENT_LEFT, 60.0, 8, P8.INDIGO)
	draw_string(SILKSCREEN, Vector2(6, 64), "%06d" % _best, HORIZONTAL_ALIGNMENT_LEFT, 60.0, 8, P8.LIGHT_GRAY)

	draw_string(SILKSCREEN, Vector2(6, 198), "SHIPS", HORIZONTAL_ALIGNMENT_LEFT, 60.0, 8, P8.GREEN)
	for i in mini(maxi(_lives - 1, 0), 4):
		var lx := 8.0 + float(i) * 14.0
		draw_rect(Rect2(lx, 208, 9, 3), P8.GREEN, true)
		draw_rect(Rect2(lx + 3, 206, 3, 2), P8.GREEN, true)

	# --- Right Bezel: Title / WAVE / Classic Alien Score Table ---
	draw_string(SILKSCREEN, Vector2(PLAY_RIGHT + 4, 20), "ASTRO", HORIZONTAL_ALIGNMENT_LEFT, 64.0, 8, P8.PINK)
	draw_string(SILKSCREEN, Vector2(PLAY_RIGHT + 4, 30), "INTRUDERS", HORIZONTAL_ALIGNMENT_LEFT, 64.0, 8, P8.BLUE)
	draw_string(SILKSCREEN, Vector2(PLAY_RIGHT + 6, 50), "WAVE", HORIZONTAL_ALIGNMENT_LEFT, 60.0, 8, P8.LIGHT_GRAY)
	draw_string(SILKSCREEN, Vector2(PLAY_RIGHT + 6, 62), "%02d" % maxi(_wave, 1), HORIZONTAL_ALIGNMENT_LEFT, 60.0, 8, P8.WHITE)

	# Classic 1978 upright cabinet alien point legend
	_draw_bitmap(Vector2(PLAY_RIGHT + 14, 102), SPRITE_UFO, P8.RED)
	draw_string(SILKSCREEN, Vector2(PLAY_RIGHT + 26, 105), "=???", HORIZONTAL_ALIGNMENT_LEFT, 40.0, 8, P8.YELLOW)
	_draw_bitmap(Vector2(PLAY_RIGHT + 14, 120), SPRITE_SQUID[0], P8.PINK)
	draw_string(SILKSCREEN, Vector2(PLAY_RIGHT + 26, 123), "=30", HORIZONTAL_ALIGNMENT_LEFT, 40.0, 8, P8.WHITE)
	_draw_bitmap(Vector2(PLAY_RIGHT + 14, 138), SPRITE_CRAB[0], P8.BLUE)
	draw_string(SILKSCREEN, Vector2(PLAY_RIGHT + 26, 141), "=20", HORIZONTAL_ALIGNMENT_LEFT, 40.0, 8, P8.WHITE)
	_draw_bitmap(Vector2(PLAY_RIGHT + 14, 156), SPRITE_OCTOPUS[0], P8.GREEN)
	draw_string(SILKSCREEN, Vector2(PLAY_RIGHT + 26, 159), "=10", HORIZONTAL_ALIGNMENT_LEFT, 40.0, 8, P8.WHITE)
