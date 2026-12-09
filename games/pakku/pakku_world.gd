extends Node2D
## True 320x240 (4:3) PICO-8 Pakku Pakku — 4 authentic ghost AIs, pre-turn cornering, power pellets, bonus fruit.

signal game_over_triggered(score: int, best: int, rank: int)
signal player_acted

const P8 := preload("res://shared/pico8.gd")
const SILKSCREEN := preload("res://shared/fonts/Silkscreen-Regular.ttf")
const GAME_ID := "pakku"

const COLS := 27
const ROWS := 24
const TILE := 8.0
const ORIGIN := Vector2(52.0, 24.0)
const BEZEL_L := 50.0
const BEZEL_R := 270.0

const EXTRA_LIFE_SCORE := 10000
const PAKKU_START := Vector2i(13, 18)
const FRUIT_TILE := Vector2i(13, 14)
const HOUSE_EXIT := Vector2i(13, 8)
const HOUSE_CENTER := Vector2i(13, 11)
const TUNNEL_ROW := 11

# Symmetric 27x24 loop-only maze (zero dead ends):
# '#' wall, '.' pellet, 'O' power pellet, ' ' corridor, 'T' tunnel, '=' gate, 'G' ghost house, 'X' exterior void
const MAZE_TEMPLATE := [
	"###########################",
	"#............#............#",
	"#.####.#####.#.#####.####.#",
	"#O####.#####.#.#####.####O#",
	"#.........................#",
	"#.####.##.#######.##.####.#",
	"#......##....#....##......#",
	"######.##### # #####.######",
	"XXXXX#.##         ##.#XXXXX",
	"XXXXX#.## ###=### ##.#XXXXX",
	"######.## #GGGGG# ##.######",
	"TTTTTT.   #GGGGG#   .TTTTTT",
	"######.## #GGGGG# ##.######",
	"XXXXX#.## ####### ##.#XXXXX",
	"XXXXX#.##         ##.#XXXXX",
	"######.## ####### ##.######",
	"#............#............#",
	"#.####.#####.#.#####.####.#",
	"#O..##....... .......##..O#",
	"###.##.##.#######.##.##.###",
	"#......##....#....##......#",
	"#.##########.#.##########.#",
	"#.........................#",
	"###########################",
]

# Each stage after the classic layout opens a distinct set of connected routes.
const MAZE_LAYOUT_OPENINGS := [
	[],
	[Vector2i(4, 2), Vector2i(4, 3), Vector2i(10, 2), Vector2i(10, 3), Vector2i(16, 2), Vector2i(16, 3), Vector2i(22, 2), Vector2i(22, 3)],
	[Vector2i(3, 5), Vector2i(4, 5), Vector2i(5, 5), Vector2i(10, 5), Vector2i(13, 5), Vector2i(13, 6), Vector2i(16, 5), Vector2i(21, 5), Vector2i(22, 5), Vector2i(23, 5)],
	[Vector2i(3, 17), Vector2i(4, 17), Vector2i(4, 18), Vector2i(4, 19), Vector2i(10, 19), Vector2i(13, 19), Vector2i(13, 20), Vector2i(16, 19), Vector2i(22, 17), Vector2i(22, 18), Vector2i(22, 19), Vector2i(23, 17)],
	[Vector2i(4, 2), Vector2i(4, 3), Vector2i(13, 5), Vector2i(13, 6), Vector2i(22, 2), Vector2i(22, 3), Vector2i(4, 17), Vector2i(4, 18), Vector2i(4, 19), Vector2i(13, 19), Vector2i(13, 20), Vector2i(22, 17), Vector2i(22, 18), Vector2i(22, 19)],
]

# Authentic Pac-Man tie-break priority: UP, LEFT, DOWN, RIGHT
const DIRS := [Vector2i.UP, Vector2i.LEFT, Vector2i.DOWN, Vector2i.RIGHT]

const FRUITS := [
	{"name": "CHERRY", "pts": 100, "col": P8.RED},
	{"name": "BERRY", "pts": 300, "col": P8.PINK},
	{"name": "ORANGE", "pts": 500, "col": P8.ORANGE},
	{"name": "APPLE", "pts": 700, "col": P8.GREEN},
	{"name": "MELON", "pts": 1000, "col": P8.GREEN},
	{"name": "KEY", "pts": 2000, "col": P8.YELLOW},
]

# Scatter / Chase schedule (seconds): [mode, duration]
const WAVE_SCHEDULE := [
	["scatter", 7.0],
	["chase", 20.0],
	["scatter", 7.0],
	["chase", 20.0],
	["scatter", 5.0],
	["chase", 20.0],
	["scatter", 5.0],
	["chase", 9999.0],
]

func _build_stage_grid(stage: int) -> Array:
	var grid: Array = []
	for r in MAZE_TEMPLATE.size():
		var row: Array = []
		var line: String = MAZE_TEMPLATE[r]
		for c in line.length():
			row.append(line[c])
		grid.append(row)

	var layout_index := (maxi(stage, 1) - 1) % MAZE_LAYOUT_OPENINGS.size()
	for opening in MAZE_LAYOUT_OPENINGS[layout_index]:
		var tile: Vector2i = opening
		grid[tile.y][tile.x] = "."
	return grid

var sfx: Node

var _grid: Array = []          # 2D array of single-char strings
var _pellets_left := 0
var _pellets_eaten := 0
var _score := 0
var _best := 0
var _lives := 3
var _stage := 1
var _extra_life_awarded := false
var _game_over := false
var _acted := false

# State timers
var _ready_timer := 0.0
var _dying_timer := 0.0
var _clear_timer := 0.0
var _freeze_timer := 0.0
var _fright_timer := 0.0
var _fright_sfx_timer := 0.0
var _fright_combo := 0
var _mode_idx := 0
var _mode_timer := 0.0
var _global_mode := "scatter"
var _anim_time := 0.0
var _chomp_toggle := false

# Pakku state
var _pakku_pos := Vector2.ZERO
var _pakku_dir := Vector2i.LEFT
var _pakku_next_dir := Vector2i.LEFT
var _pakku_moving := false
var _mouth_phase := 0.0
var _consume_timer := 0.0

# Ghosts: Array of Dictionaries
var _ghosts: Array[Dictionary] = []

# Bonus fruit & floating score popups & pixel sparks
var _fruit_active := false
var _fruit_timer := 0.0
var _fruit_spawns_done := 0
var _popups: Array[Dictionary] = []
var _sparks: Array[Dictionary] = []
var _audio_ready := false


func _init_audio() -> void:
	if _audio_ready or sfx == null:
		return
	_audio_ready = true
	# Self-contained C Major (C, D, E, F, G, A, B, C) Pico-POKEY bank matching pakku_jingle
	var s4 := RetroSFX.build_scale(261.63, RetroSFX.SCALE_MAJOR)
	var s5 := RetroSFX.build_scale(523.25, RetroSFX.SCALE_MAJOR)
	# Throaty 3-step C-Major square chomp (C4 <-> G4 <-> E5)
	sfx.add_arpeggio("pk_chomp_a", [s4[0], s4[4], s5[2]], 0.020, 0.24, "square")
	sfx.add_arpeggio("pk_chomp_b", [s5[2], s4[4], s4[0]], 0.020, 0.24, "square")
	sfx.add_arpeggio("pk_power", [s4[0], s4[2], s4[4], s5[0]], 0.055, 0.26, "pulse25")
	sfx.add_arpeggio("pk_fright_pulse", [s4[0], s4[4], s5[0], s4[4]], 0.036, 0.22, "square")
	sfx.add_arpeggio("pk_fright_warn", [s4[4], s5[0], s5[2], s5[4]], 0.026, 0.24, "pulse25")
	sfx.add_arpeggio("pk_eat_ghost", [s4[2], s4[4], s5[0], s5[2], s5[4], s5[7]], 0.032, 0.30, "pulse25")
	sfx.add_arpeggio("pk_fruit", [s5[0], s5[2], s5[4], s5[7]], 0.06, 0.28, "pulse25")
	sfx.add_arpeggio("pk_clear", [s5[0], s5[2], s5[4], s5[5], s5[4], s5[7]], 0.075, 0.30, "pulse25")
	sfx.add_arpeggio("pk_die", [s5[0], s4[6], s4[5], s4[4], s4[2], s4[1], s4[0]], 0.085, 0.30, "square")
	sfx.add_arpeggio("pk_extra_life", [s5[0], s5[2], s5[4], s5[6], s5[7]], 0.08, 0.32, "pulse25")


func start_new_game() -> void:
	_init_audio()
	_score = 0
	_best = ArcadeManager.get_best_score(GAME_ID)
	_lives = 3
	_stage = 1
	_extra_life_awarded = false
	_game_over = false
	_acted = false
	_popups.clear()
	_sparks.clear()
	_load_stage()
	queue_redraw()


func debug_jump_stage(delta: int) -> void:
	_stage = maxi(1, _stage + delta)
	_load_stage()
	queue_redraw()


func _load_stage() -> void:
	_grid = _build_stage_grid(_stage)
	_pellets_left = 0
	_pellets_eaten = 0
	_fruit_active = false
	_fruit_timer = 0.0
	_fruit_spawns_done = 0
	_clear_timer = 0.0
	for r in ROWS:
		for c in COLS:
			var ch: String = _grid[r][c]
			if ch == "." or ch == "O":
				_pellets_left += 1
	_reset_positions(2.35)
	if sfx:
		sfx.play("pakku_jingle", 0.0, 0.0)


func _reset_positions(ready_dur: float) -> void:
	_pakku_pos = _tile_center(PAKKU_START)
	_pakku_dir = Vector2i.LEFT
	_pakku_next_dir = Vector2i.LEFT
	_pakku_moving = false
	_mouth_phase = 0.0
	_consume_timer = 0.0
	_fright_timer = 0.0
	_fright_combo = 0
	_dying_timer = 0.0
	_freeze_timer = 0.0
	_ready_timer = ready_dur
	_mode_idx = 0
	_global_mode = WAVE_SCHEDULE[0][0]
	_mode_timer = float(WAVE_SCHEDULE[0][1])

	var release_scale := maxf(0.4, 1.0 - float(_stage - 1) * 0.14)
	_ghosts = [
		{
			"id": 0, "name": "BLINKY", "color": P8.RED,
			"scatter": Vector2i(COLS - 2, 0),
			"pos": _tile_center(HOUSE_EXIT),
			"dir": Vector2i.LEFT, "state": "active",
			"release_t": 0.0, "release_dots": 0,
			"last_tile": Vector2i(-99, -99),
			"frightened": false,
		},
		{
			"id": 1, "name": "PINKY", "color": P8.PINK,
			"scatter": Vector2i(1, 0),
			"pos": _tile_center(Vector2i(13, 11)),
			"dir": Vector2i.UP, "state": "house",
			"release_t": 0.6 * release_scale, "release_dots": 0,
			"last_tile": Vector2i(-99, -99),
			"frightened": false,
		},
		{
			"id": 2, "name": "INKY", "color": P8.BLUE,
			"scatter": Vector2i(COLS - 2, ROWS - 1),
			"pos": _tile_center(Vector2i(11, 11)),
			"dir": Vector2i.UP, "state": "house",
			"release_t": 4.0 * release_scale, "release_dots": 24,
			"last_tile": Vector2i(-99, -99),
			"frightened": false,
		},
		{
			"id": 3, "name": "CLYDE", "color": P8.ORANGE,
			"scatter": Vector2i(1, ROWS - 1),
			"pos": _tile_center(Vector2i(15, 11)),
			"dir": Vector2i.UP, "state": "house",
			"release_t": 8.0 * release_scale, "release_dots": 52,
			"last_tile": Vector2i(-99, -99),
			"frightened": false,
		},
	]


func _process(delta: float) -> void:
	_anim_time += delta
	_consume_timer = maxf(0.0, _consume_timer - delta)
	_update_sparks_and_popups(delta)

	if _game_over:
		queue_redraw()
		return

	_read_player_input()

	if _freeze_timer > 0.0:
		_freeze_timer -= delta
		queue_redraw()
		return

	if _clear_timer > 0.0:
		_clear_timer -= delta
		if _clear_timer <= 0.0:
			_stage += 1
			_load_stage()
		queue_redraw()
		return

	if _dying_timer > 0.0:
		_dying_timer -= delta
		if _dying_timer <= 0.0:
			_lives -= 1
			if _lives <= 0:
				_trigger_game_over()
			else:
				_reset_positions(1.1)
		queue_redraw()
		return

	if _ready_timer > 0.0:
		_ready_timer -= delta
		queue_redraw()
		return

	_update_mode_timers(delta)
	_update_pakku(delta)
	_update_fruit(delta)
	_update_ghosts(delta)
	_check_ghost_collisions()
	queue_redraw()


func _read_player_input() -> void:
	var wanted := Vector2i.ZERO
	if Input.is_action_pressed("arcade_up"):
		wanted = Vector2i.UP
	elif Input.is_action_pressed("arcade_down"):
		wanted = Vector2i.DOWN
	elif Input.is_action_pressed("arcade_left"):
		wanted = Vector2i.LEFT
	elif Input.is_action_pressed("arcade_right"):
		wanted = Vector2i.RIGHT
	else:
		var st := ArcadeManager.get_left_stick()
		var sx := st.x
		var sy := st.y
		if Vector2(sx, sy).length() > 0.4:
			if absf(sx) > absf(sy):
				wanted = Vector2i.RIGHT if sx > 0.0 else Vector2i.LEFT
			else:
				wanted = Vector2i.DOWN if sy > 0.0 else Vector2i.UP

	if wanted != Vector2i.ZERO:
		_pakku_next_dir = wanted
		if not _acted:
			_acted = true
			player_acted.emit()


func _update_mode_timers(delta: float) -> void:
	if _fright_timer > 0.0:
		_fright_timer -= delta
		if _fright_timer > 0.0:
			_fright_sfx_timer -= delta
			if _fright_sfx_timer <= 0.0:
				var warn := _fright_timer < 2.0
				_fright_sfx_timer = 0.16 if warn else 0.24
				if sfx:
					sfx.play("pk_fright_warn" if warn else "pk_fright_pulse", 0.0, -5.0 if warn else -6.0)
		if _fright_timer <= 0.0:
			_fright_timer = 0.0
			_fright_combo = 0
			for g in _ghosts:
				g["frightened"] = false
	else:
		_mode_timer -= delta
		if _mode_timer <= 0.0 and _mode_idx < WAVE_SCHEDULE.size() - 1:
			_mode_idx += 1
			_global_mode = WAVE_SCHEDULE[_mode_idx][0]
			_mode_timer = float(WAVE_SCHEDULE[_mode_idx][1])
			_reverse_active_ghosts()


func _reverse_active_ghosts() -> void:
	for g in _ghosts:
		if g["state"] == "active":
			var rev: Vector2i = -Vector2i(g["dir"])
			var cur_tile := _world_to_tile(g["pos"])
			if _is_ghost_walkable(cur_tile + rev, false):
				g["dir"] = rev
				g["last_tile"] = Vector2i(-99, -99)


func _update_pakku(delta: float) -> void:
	var spd := minf(68.0 + float(_stage - 1) * 3.0, 84.0)
	var cur_tile := _world_to_tile(_pakku_pos)
	var center := _tile_center(cur_tile)

	# Immediate 180-degree reversal anywhere in a corridor
	if _pakku_next_dir == -_pakku_dir and _pakku_next_dir != Vector2i.ZERO:
		_pakku_dir = _pakku_next_dir

	# Cornering / pre-turn snap when passing near tile center
	if _pakku_next_dir != _pakku_dir and _pakku_next_dir != Vector2i.ZERO:
		if _pakku_pos.distance_to(center) <= 2.4:
			if _is_pakku_walkable(cur_tile + _pakku_next_dir):
				_pakku_pos = center
				_pakku_dir = _pakku_next_dir

	# Move along current direction
	var next_tile := cur_tile + _pakku_dir
	var can_move := _is_pakku_walkable(next_tile)
	var step := Vector2(_pakku_dir) * spd * delta

	if can_move:
		_pakku_pos += step
		# Keep aligned to corridor axis
		if _pakku_dir.x != 0:
			_pakku_pos.y = move_toward(_pakku_pos.y, center.y, spd * delta)
		else:
			_pakku_pos.x = move_toward(_pakku_pos.x, center.x, spd * delta)
		_pakku_moving = true
	else:
		# Advance up to tile center and stop cleanly
		var before := _pakku_pos
		_pakku_pos = _pakku_pos.move_toward(center, spd * delta)
		_pakku_moving = _pakku_pos.distance_to(before) > 0.01

	# Horizontal warp tunnel wrap
	var left_edge := ORIGIN.x - TILE * 0.5
	var right_edge := ORIGIN.x + float(COLS) * TILE + TILE * 0.5
	if _pakku_pos.x < left_edge:
		_pakku_pos.x = right_edge
	elif _pakku_pos.x > right_edge:
		_pakku_pos.x = left_edge

	if _consume_timer > 0.0:
		_mouth_phase += delta * 26.0
	else:
		_mouth_phase = 0.0

	# Eat pellet or power pellet at current tile
	var eat_tile := _world_to_tile(_pakku_pos)
	if _in_bounds(eat_tile):
		var cell: String = _grid[eat_tile.y][eat_tile.x]
		if cell == "." or cell == "O":
			_consume_timer = 0.14
			_spawn_munch_particles(_pakku_pos, 3)
			_grid[eat_tile.y][eat_tile.x] = " "
			_pellets_left -= 1
			_pellets_eaten += 1
			if cell == ".":
				_add_score(10)
				if sfx:
					sfx.play("pk_chomp_a" if _chomp_toggle else "pk_chomp_b", 0.0, -4.0)
					_chomp_toggle = not _chomp_toggle
			else:
				_add_score(50)
				_start_frightened()
				if sfx:
					sfx.play("pk_power", 0.0, -1.0)

			# Spawn bonus fruit at 70 and 150 pellets eaten
			if (_pellets_eaten == 70 and _fruit_spawns_done == 0) or (_pellets_eaten == 150 and _fruit_spawns_done == 1):
				_fruit_spawns_done += 1
				_fruit_active = true
				_fruit_timer = 9.5

			if _pellets_left <= 0:
				_clear_timer = 1.6
				_fruit_active = false
				if sfx:
					sfx.play("pk_clear", 0.0, 0.0)


func _start_frightened() -> void:
	var dur := maxf(2.2, 7.0 - float(_stage - 1) * 0.75)
	_fright_timer = dur
	_fright_sfx_timer = 0.26
	_fright_combo = 0
	for g in _ghosts:
		if g["state"] == "active":
			g["frightened"] = true
			var rev: Vector2i = -Vector2i(g["dir"])
			var cur_tile := _world_to_tile(g["pos"])
			if _is_ghost_walkable(cur_tile + rev, false):
				g["dir"] = rev
				g["last_tile"] = Vector2i(-99, -99)


func _update_fruit(delta: float) -> void:
	if not _fruit_active:
		return
	_fruit_timer -= delta
	if _fruit_timer <= 0.0:
		_fruit_active = false
		return
	var fpos := _tile_center(FRUIT_TILE)
	if _pakku_pos.distance_to(fpos) < 6.0:
		_fruit_active = false
		var fdata: Dictionary = FRUITS[mini(_stage - 1, FRUITS.size() - 1)]
		var pts: int = int(fdata["pts"])
		_add_score(pts)
		_popups.append({"pos": fpos, "text": "%d" % pts, "col": P8.PINK, "age": 0.0})
		_spawn_sparks(fpos, P8.YELLOW, 10)
		if sfx:
			sfx.play("pk_fruit", 0.0, 0.0)


func _update_ghosts(delta: float) -> void:
	var base_spd := minf(60.0 + float(_stage - 1) * 3.5, 80.0)
	var exit_pos := _tile_center(HOUSE_EXIT)
	var center_pos := _tile_center(HOUSE_CENTER)

	for g in _ghosts:
		var state: String = g["state"]
		var gp: Vector2 = g["pos"]

		if state == "house":
			g["release_t"] = float(g["release_t"]) - delta
			# Gentle bob inside ghost house
			gp.y = center_pos.y + sin(_anim_time * 6.0 + float(g["id"]) * 1.4) * 2.0
			g["pos"] = gp
			if float(g["release_t"]) <= 0.0 or _pellets_eaten >= int(g["release_dots"]):
				g["state"] = "exiting"
			continue

		if state == "exiting":
			if absf(gp.x - center_pos.x) > 0.6:
				gp.x = move_toward(gp.x, center_pos.x, 42.0 * delta)
				g["dir"] = Vector2i.RIGHT if center_pos.x > gp.x else Vector2i.LEFT
			else:
				gp.x = center_pos.x
				gp.y = move_toward(gp.y, exit_pos.y, 42.0 * delta)
				g["dir"] = Vector2i.UP
				if gp.y <= exit_pos.y + 0.2:
					gp = exit_pos
					g["state"] = "active"
					g["dir"] = Vector2i.LEFT
					g["last_tile"] = Vector2i(-99, -99)
					g["frightened"] = _fright_timer > 0.0
			g["pos"] = gp
			continue

		if state == "entering":
			gp = gp.move_toward(center_pos, 96.0 * delta)
			g["pos"] = gp
			if gp.distance_to(center_pos) < 0.6:
				g["pos"] = center_pos
				g["frightened"] = false
				g["state"] = "exiting"
			continue

		# Active or Eaten (eyes) navigation
		var is_eaten := (state == "eaten")
		var is_fright: bool = bool(g["frightened"]) and not is_eaten
		var cur_tile := _world_to_tile(gp)
		var in_tunnel := cur_tile.y == TUNNEL_ROW and (cur_tile.x <= 4 or cur_tile.x >= COLS - 5)

		var spd := base_spd
		if is_eaten:
			spd = 128.0
		elif is_fright:
			spd = base_spd * 0.56
		elif in_tunnel:
			spd = base_spd * 0.55

		# If eyes reached ghost house gate, duck inside to revive
		if is_eaten and gp.distance_to(exit_pos) <= 3.0:
			g["pos"] = exit_pos
			g["state"] = "entering"
			continue

		var tc := _tile_center(cur_tile)
		if gp.distance_to(tc) <= maxf(1.8, spd * delta * 0.85) and cur_tile != g["last_tile"]:
			g["last_tile"] = cur_tile
			var chosen := _choose_ghost_dir(g, cur_tile, is_eaten, is_fright)
			if chosen != g["dir"]:
				gp = tc
				g["pos"] = tc
				g["dir"] = chosen

		var dir: Vector2i = g["dir"]
		gp += Vector2(dir) * spd * delta
		if dir.x != 0:
			gp.y = move_toward(gp.y, tc.y, spd * delta)
		else:
			gp.x = move_toward(gp.x, tc.x, spd * delta)

		# Warp tunnel wrap
		var left_edge := ORIGIN.x - TILE * 0.5
		var right_edge := ORIGIN.x + float(COLS) * TILE + TILE * 0.5
		if gp.x < left_edge:
			gp.x = right_edge
			g["last_tile"] = Vector2i(-99, -99)
		elif gp.x > right_edge:
			gp.x = left_edge
			g["last_tile"] = Vector2i(-99, -99)

		g["pos"] = gp


func _choose_ghost_dir(g: Dictionary, tile: Vector2i, is_eaten: bool, is_fright: bool) -> Vector2i:
	var cur_dir: Vector2i = g["dir"]
	var valid: Array[Vector2i] = []
	for d in DIRS:
		if d == -cur_dir:
			continue
		if _is_ghost_walkable(tile + d, false):
			valid.append(d)

	if valid.is_empty():
		return -cur_dir

	if is_fright:
		return valid[randi() % valid.size()]

	var target: Vector2i = HOUSE_EXIT if is_eaten else _get_ghost_target(g)
	var best_dir: Vector2i = valid[0]
	var best_dist := INF
	for d in valid:
		var nt := tile + d
		var dist := Vector2(nt - target).length_squared()
		if dist < best_dist:
			best_dist = dist
			best_dir = d
	return best_dir


func _get_ghost_target(g: Dictionary) -> Vector2i:
	if _global_mode == "scatter":
		return g["scatter"]

	var p_tile := _world_to_tile(_pakku_pos)
	var gid: int = int(g["id"])
	match gid:
		0:  # Blinky: direct chase
			return p_tile
		1:  # Pinky: 4 tiles ahead of Pakku
			return p_tile + _pakku_dir * 4
		2:  # Inky: vector from Blinky through 2 tiles ahead of Pakku, doubled
			var ahead := p_tile + _pakku_dir * 2
			var blinky_tile := _world_to_tile(_ghosts[0]["pos"])
			return blinky_tile + (ahead - blinky_tile) * 2
		_:  # Clyde: chases if >8 tiles away, retreats to scatter corner if close
			var g_tile := _world_to_tile(g["pos"])
			if Vector2(g_tile - p_tile).length() > 8.0:
				return p_tile
			return g["scatter"]


func _check_ghost_collisions() -> void:
	for g in _ghosts:
		if g["state"] != "active":
			continue
		if _pakku_pos.distance_to(g["pos"]) < 5.8:
			if bool(g["frightened"]):
				g["state"] = "eaten"
				g["frightened"] = false
				g["last_tile"] = Vector2i(-99, -99)
				_fright_combo += 1
				var pts := 200 * int(pow(2, mini(_fright_combo - 1, 3)))
				_add_score(pts)
				_freeze_timer = 0.35
				_popups.append({"pos": g["pos"], "text": "%d" % pts, "col": P8.BLUE, "age": 0.0})
				_spawn_sparks(g["pos"], P8.WHITE, 12)
				_rumble(0.30, 0.40, 0.12)
				if sfx:
					sfx.play("pk_eat_ghost", 0.0, 0.0)
				return
			else:
				_dying_timer = 1.15
				_spawn_sparks(_pakku_pos, P8.YELLOW, 16)
				_rumble(0.60, 0.80, 0.35)
				if sfx:
					sfx.play("pk_die", 0.0, 0.0)
				return


func _add_score(pts: int) -> void:
	_score += pts
	_best = maxi(_best, _score)
	if not _extra_life_awarded and _score >= EXTRA_LIFE_SCORE:
		_extra_life_awarded = true
		_lives += 1
		_popups.append({"pos": _pakku_pos, "text": "1UP!", "col": P8.GREEN, "age": 0.0})
		if sfx:
			sfx.play("pk_extra_life", 0.0, 0.0)


func _trigger_game_over() -> void:
	_game_over = true
	var rank := ArcadeManager.record_score(GAME_ID, _score)
	_best = ArcadeManager.get_best_score(GAME_ID)
	game_over_triggered.emit(_score, _best, rank)


func _spawn_sparks(pos: Vector2, col: Color, count: int) -> void:
	for i in count:
		var ang := (float(i) / float(count)) * TAU + randf_range(-0.3, 0.3)
		var spd := randf_range(24.0, 68.0)
		_sparks.append({
			"pos": pos,
			"vel": Vector2.from_angle(ang) * spd,
			"col": col,
			"age": 0.0,
			"life": randf_range(0.22, 0.42),
		})


func _spawn_munch_particles(pos: Vector2, count: int) -> void:
	for i in count:
		var ang := randf_range(-PI, PI)
		var spd := randf_range(10.0, 24.0)
		_sparks.append({
			"pos": pos + Vector2(randf_range(-2.0, 2.0), randf_range(-2.0, 2.0)),
			"vel": Vector2.from_angle(ang) * spd,
			"col": P8.PEACH,
			"age": 0.0,
			"life": randf_range(0.10, 0.18),
			"fixed_one": true,
		})


func _update_sparks_and_popups(delta: float) -> void:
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
		if float(p["age"]) >= 0.85:
			_popups.remove_at(i)


func _rumble(weak: float, strong: float, duration: float) -> void:
	if Input.get_connected_joypads().size() > 0:
		Input.start_joy_vibration(0, weak, strong, duration)


# --- Grid helpers ---

func _tile_center(t: Vector2i) -> Vector2:
	return ORIGIN + Vector2((float(t.x) + 0.5) * TILE, (float(t.y) + 0.5) * TILE)


func _world_to_tile(p: Vector2) -> Vector2i:
	var local := p - ORIGIN
	return Vector2i(int(floorf(local.x / TILE)), int(floorf(local.y / TILE)))


func _in_bounds(t: Vector2i) -> bool:
	return t.x >= 0 and t.x < COLS and t.y >= 0 and t.y < ROWS


func _cell_at(t: Vector2i) -> String:
	if t.y == TUNNEL_ROW and (t.x < 0 or t.x >= COLS):
		return "T"
	if not _in_bounds(t):
		return "#"
	return _grid[t.y][t.x]


func _is_pakku_walkable(t: Vector2i) -> bool:
	var ch := _cell_at(t)
	return ch == "." or ch == "O" or ch == " " or ch == "T"


func _is_ghost_walkable(t: Vector2i, allow_gate: bool) -> bool:
	var ch := _cell_at(t)
	if ch == "." or ch == "O" or ch == " " or ch == "T":
		return true
	if allow_gate and (ch == "=" or ch == "G"):
		return true
	return false


# --- Rendering (Strict 320x240 PICO-8, zero alpha!) ---

func _draw() -> void:
	draw_rect(Rect2(0, 0, 320, 240), P8.BLACK, true)

	# Maze & gameplay
	_draw_maze()
	_draw_pellets()
	_draw_fruit()

	# Ghosts (hidden while dying after brief pause)
	if _dying_timer <= 0.0 or _dying_timer > 0.85:
		for g in _ghosts:
			_draw_ghost(g)

	# Pakku
	if not _game_over:
		_draw_pakku()

	# Sparks & floating score popups
	for s in _sparks:
		var sp: Vector2 = s["pos"]
		var fixed_one: bool = bool(s.get("fixed_one", false))
		var sz := 1.0 if fixed_one else (2.0 if float(s["age"]) < float(s["life"]) * 0.5 else 1.0)
		draw_rect(Rect2(floorf(sp.x), floorf(sp.y), sz, sz), s["col"], true)

	for p in _popups:
		var pp: Vector2 = p["pos"]
		draw_string(SILKSCREEN, Vector2(floorf(pp.x - 16.0), floorf(pp.y)), str(p["text"]), HORIZONTAL_ALIGNMENT_CENTER, 32.0, 8, p["col"])

	# Arcade Cabinet Side Bezels (masking warp tunnels + side HUD)
	_draw_side_bezels()

	# READY! / STAGE CLEAR white-boxed banners (crisp legibility over maze)
	if _ready_timer > 0.0 and not _game_over:
		var box := Rect2(126, 132, 68, 16)
		draw_rect(box, P8.BLACK, true)
		draw_rect(box, P8.YELLOW, false, 1.0)
		draw_string(SILKSCREEN, Vector2(126, 143), "READY!", HORIZONTAL_ALIGNMENT_CENTER, 68.0, 8, P8.YELLOW)
	elif _clear_timer > 0.0:
		var box := Rect2(106, 132, 108, 16)
		draw_rect(box, P8.BLACK, true)
		draw_rect(box, P8.WHITE, false, 1.0)
		draw_string(SILKSCREEN, Vector2(106, 143), "STAGE CLEAR!", HORIZONTAL_ALIGNMENT_CENTER, 108.0, 8, P8.WHITE)

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_side_bezels() -> void:
	draw_rect(Rect2(0, 0, BEZEL_L, 240), P8.BLACK, true)
	draw_rect(Rect2(BEZEL_R, 0, 320.0 - BEZEL_R, 240), P8.BLACK, true)
	# Crisp 1980 yellow/orange cabinet trim + dark-blue inner playfield border
	draw_rect(Rect2(0, 0, 2, 240), P8.YELLOW, true)
	draw_rect(Rect2(2, 0, 1, 240), P8.ORANGE, true)
	draw_rect(Rect2(318, 0, 2, 240), P8.YELLOW, true)
	draw_rect(Rect2(317, 0, 1, 240), P8.ORANGE, true)
	draw_rect(Rect2(BEZEL_L - 1, 0, 1, 240), P8.DARK_BLUE, true)
	draw_rect(Rect2(BEZEL_R, 0, 1, 240), P8.DARK_BLUE, true)

	# --- Left Bezel: SCORE / HI / LIVES ---
	draw_string(SILKSCREEN, Vector2(5, 22), "SCORE", HORIZONTAL_ALIGNMENT_LEFT, 42.0, 8, P8.YELLOW)
	draw_string(SILKSCREEN, Vector2(5, 34), "%06d" % _score, HORIZONTAL_ALIGNMENT_LEFT, 44.0, 8, P8.WHITE)
	draw_string(SILKSCREEN, Vector2(5, 54), "HI", HORIZONTAL_ALIGNMENT_LEFT, 42.0, 8, P8.INDIGO)
	draw_string(SILKSCREEN, Vector2(5, 66), "%06d" % _best, HORIZONTAL_ALIGNMENT_LEFT, 44.0, 8, P8.LIGHT_GRAY)

	draw_string(SILKSCREEN, Vector2(5, 194), "LIVES", HORIZONTAL_ALIGNMENT_LEFT, 42.0, 8, P8.YELLOW)
	for i in mini(maxi(_lives - 1, 0), 4):
		var lx := 11.0 + float(i % 3) * 12.0
		var ly := 206.0 + float(int(float(i) / 3.0)) * 12.0
		_draw_mini_pakku(Vector2(lx, ly))

	# --- Right Bezel: PAKKU / LV / BONUS FRUIT ---
	draw_string(SILKSCREEN, Vector2(BEZEL_R + 5, 22), "PAKKU", HORIZONTAL_ALIGNMENT_LEFT, 44.0, 8, P8.YELLOW)
	draw_string(SILKSCREEN, Vector2(BEZEL_R + 5, 42), "STAGE", HORIZONTAL_ALIGNMENT_LEFT, 44.0, 8, P8.LIGHT_GRAY)
	draw_string(SILKSCREEN, Vector2(BEZEL_R + 5, 54), "%02d" % _stage, HORIZONTAL_ALIGNMENT_LEFT, 44.0, 8, P8.WHITE)

	var f_idx := mini(_stage - 1, FRUITS.size() - 1)
	var fdata: Dictionary = FRUITS[f_idx]
	draw_string(SILKSCREEN, Vector2(BEZEL_R + 5, 186), "BONUS", HORIZONTAL_ALIGNMENT_LEFT, 44.0, 8, P8.PINK)
	_draw_fruit_icon(Vector2(BEZEL_R + 24.0, 200.0), f_idx)
	draw_string(SILKSCREEN, Vector2(BEZEL_R + 3, 214), str(fdata["name"]), HORIZONTAL_ALIGNMENT_CENTER, 44.0, 8, fdata["col"])


func _draw_maze() -> void:
	var flash_white := _clear_timer > 0.0 and int(_clear_timer * 10.0) % 2 == 0
	var edge_col: Color = P8.WHITE if flash_white else P8.BLUE
	var fill_col: Color = P8.INDIGO if flash_white else P8.DARK_BLUE

	for r in ROWS:
		for c in COLS:
			var ch: String = _grid[r][c]
			var x := ORIGIN.x + float(c) * TILE
			var y := ORIGIN.y + float(r) * TILE
			if ch == "#":
				draw_rect(Rect2(x, y, TILE, TILE), fill_col, true)
				# Crisp 1px bright border along any walkable neighbor
				if _is_corridor_char(_cell_at(Vector2i(c, r - 1))):
					draw_rect(Rect2(x, y, TILE, 1.0), edge_col, true)
				if _is_corridor_char(_cell_at(Vector2i(c, r + 1))):
					draw_rect(Rect2(x, y + TILE - 1.0, TILE, 1.0), edge_col, true)
				if _is_corridor_char(_cell_at(Vector2i(c - 1, r))):
					draw_rect(Rect2(x, y, 1.0, TILE), edge_col, true)
				if _is_corridor_char(_cell_at(Vector2i(c + 1, r))):
					draw_rect(Rect2(x + TILE - 1.0, y, 1.0, TILE), edge_col, true)
			elif ch == "=":
				# Classic pink ghost house gate
				draw_rect(Rect2(x, y + 3.0, TILE, 2.0), P8.PINK, true)


func _is_corridor_char(ch: String) -> bool:
	return ch == "." or ch == "O" or ch == " " or ch == "T" or ch == "G" or ch == "="


func _draw_pellets() -> void:
	var blink_on := int(_anim_time * 7.0) % 2 == 0
	for r in ROWS:
		for c in COLS:
			var ch: String = _grid[r][c]
			if ch == ".":
				var tc := _tile_center(Vector2i(c, r))
				draw_rect(Rect2(floorf(tc.x - 1.0), floorf(tc.y - 1.0), 2.0, 2.0), P8.PEACH, true)
			elif ch == "O":
				# Hungry Kid power-up face (animated chomping mouth!)
				var tc := _tile_center(Vector2i(c, r))
				var kx := floorf(tc.x)
				var ky := floorf(tc.y)
				draw_rect(Rect2(kx - 3.0, ky - 4.0, 6.0, 2.0), P8.BROWN, true) # Hair
				draw_rect(Rect2(kx - 3.0, ky - 2.0, 6.0, 5.0), P8.PEACH, true) # Face
				draw_rect(Rect2(kx - 2.0, ky - 1.0, 1.0, 1.0), P8.BLACK, true) # Left eye
				draw_rect(Rect2(kx + 1.0, ky - 1.0, 1.0, 1.0), P8.BLACK, true) # Right eye
				if blink_on:
					draw_rect(Rect2(kx - 2.0, ky + 1.0, 4.0, 2.0), P8.RED, true) # Wide-open hungry mouth!
				else:
					draw_rect(Rect2(kx - 1.0, ky + 1.0, 2.0, 1.0), P8.BLACK, true)


func _draw_fruit() -> void:
	if not _fruit_active:
		return
	var idx := mini(_stage - 1, FRUITS.size() - 1)
	_draw_fruit_icon(_tile_center(FRUIT_TILE), idx)


func _draw_fruit_icon(center: Vector2, idx: int) -> void:
	var x := floorf(center.x)
	var y := floorf(center.y)
	match idx:
		0:  # Cherry
			draw_rect(Rect2(x - 3, y, 3, 3), P8.RED, true)
			draw_rect(Rect2(x + 1, y + 1, 3, 3), P8.RED, true)
			draw_rect(Rect2(x - 2, y + 1, 1, 1), P8.WHITE, true)
			draw_rect(Rect2(x - 1, y - 3, 2, 3), P8.GREEN, true)
		1:  # Strawberry
			draw_rect(Rect2(x - 3, y - 1, 6, 4), P8.RED, true)
			draw_rect(Rect2(x - 2, y + 3, 4, 1), P8.RED, true)
			draw_rect(Rect2(x - 2, y - 3, 4, 2), P8.GREEN, true)
			draw_rect(Rect2(x - 1, y, 1, 1), P8.WHITE, true)
			draw_rect(Rect2(x + 1, y + 1, 1, 1), P8.WHITE, true)
		2:  # Orange
			draw_rect(Rect2(x - 3, y - 2, 6, 6), P8.ORANGE, true)
			draw_rect(Rect2(x - 1, y - 4, 2, 2), P8.GREEN, true)
			draw_rect(Rect2(x - 2, y - 1, 1, 1), P8.YELLOW, true)
		3, 4:  # Apple / Melon
			var c := P8.RED if idx == 3 else P8.GREEN
			draw_rect(Rect2(x - 3, y - 2, 6, 5), c, true)
			draw_rect(Rect2(x - 1, y - 4, 2, 2), P8.BROWN, true)
			draw_rect(Rect2(x - 2, y - 1, 1, 1), P8.WHITE, true)
		_:  # Key
			draw_rect(Rect2(x - 2, y - 3, 4, 3), P8.YELLOW, true)
			draw_rect(Rect2(x - 1, y, 2, 4), P8.LIGHT_GRAY, true)
			draw_rect(Rect2(x + 1, y + 2, 2, 1), P8.LIGHT_GRAY, true)


func _draw_pakku() -> void:
	var p := Vector2(floorf(_pakku_pos.x), floorf(_pakku_pos.y))
	if _consume_timer > 0.0 and int(_mouth_phase) % 4 == 0:
		p.y += 1.0
	if _dying_timer > 0.0:
		var prog := clampf(1.0 - (_dying_timer / 1.15), 0.0, 1.0)
		if prog > 0.85:
			return
		var half_gap := prog * PI
		_draw_pac_disc(p, 4.0, -PI * 0.5, half_gap, P8.GREEN)
		return

	var bob := -1.0 if (_consume_timer > 0.0 and int(_mouth_phase) % 2 == 1) else (-1.0 if int(_anim_time * 4.0) % 2 == 0 else 0.0)
	var dx := float(_pakku_dir.x)
	if _fright_timer > 0.0:
		# Powered-up! Morph into the Hungry Kid devouring junk food!
		var chomp := int(_anim_time * 12.0) % 2 == 0
		draw_rect(Rect2(p.x - 3, p.y - 5 + bob, 6, 2), P8.BROWN, true) # Hair
		draw_rect(Rect2(p.x - 4, p.y - 3 + bob, 8, 6), P8.PEACH, true) # Face
		draw_rect(Rect2(p.x - 2 + dx, p.y - 2 + bob, 1, 2), P8.BLACK, true)
		draw_rect(Rect2(p.x + 1 + dx, p.y - 2 + bob, 1, 2), P8.BLACK, true)
		if chomp:
			draw_rect(Rect2(p.x - 2 + dx, p.y + 1 + bob, 4, 2), P8.RED, true)
		else:
			draw_rect(Rect2(p.x - 1 + dx, p.y + 1 + bob, 2, 1), P8.BLACK, true)
		return

	# Crisp Green Apple Hero (stem + leaf + shine + directional eyes!)
	draw_rect(Rect2(p.x - 1, p.y - 5 + bob, 1, 2), P8.BROWN, true) # Stem
	draw_rect(Rect2(p.x, p.y - 5 + bob, 2, 1), P8.DARK_GREEN, true) # Leaf
	draw_rect(Rect2(p.x - 3, p.y - 3 + bob, 6, 6), P8.GREEN, true)
	draw_rect(Rect2(p.x - 4, p.y - 2 + bob, 8, 4), P8.GREEN, true)
	draw_rect(Rect2(p.x - 3, p.y - 2 + bob, 1, 2), P8.WHITE, true) # Shine
	draw_rect(Rect2(p.x - 2 + dx, p.y - 1 + bob, 1, 2), P8.BLACK, true)
	draw_rect(Rect2(p.x + 1 + dx, p.y - 1 + bob, 1, 2), P8.BLACK, true)


func _draw_mini_pakku(p: Vector2) -> void:
	var fp := Vector2(floorf(p.x), floorf(p.y))
	draw_rect(Rect2(fp.x - 1, fp.y - 4, 1, 2), P8.BROWN, true)
	draw_rect(Rect2(fp.x, fp.y - 4, 2, 1), P8.DARK_GREEN, true)
	draw_rect(Rect2(fp.x - 3, fp.y - 2, 6, 5), P8.GREEN, true)
	draw_rect(Rect2(fp.x - 2, fp.y - 1, 1, 1), P8.WHITE, true)


func _draw_pac_disc(center: Vector2, r: float, angle: float, half_mouth: float, col: Color) -> void:
	var pts := PackedVector2Array()
	pts.append(center)
	var steps := 12
	var start_a := angle + half_mouth
	var end_a := angle + TAU - half_mouth
	if end_a <= start_a:
		return
	for i in range(steps + 1):
		var a := lerpf(start_a, end_a, float(i) / float(steps))
		pts.append(center + Vector2.from_angle(a) * r)
	draw_colored_polygon(pts, col)


func _draw_ghost(g: Dictionary) -> void:
	var p := Vector2(floorf(Vector2(g["pos"]).x), floorf(Vector2(g["pos"]).y))
	var state: String = g["state"]
	var is_eaten := (state == "eaten" or state == "entering")
	var is_fright: bool = bool(g["frightened"]) and not is_eaten
	var gid: int = int(g["id"])
	var bob := -1.0 if int(_anim_time * 8.0 + float(gid)) % 2 == 0 else 0.0

	if not is_eaten:
		if is_fright:
			# Scared cold leftovers when Hungry Kid is chasing!
			var flashing := _fright_timer < 2.0 and int(_anim_time * 10.0) % 2 == 0
			var bcol: Color = P8.WHITE if flashing else P8.DARK_BLUE
			var fcol: Color = P8.RED if flashing else P8.PEACH
			draw_rect(Rect2(p.x - 3, p.y - 3 + bob, 6, 6), bcol, true)
			draw_rect(Rect2(p.x - 4, p.y - 2 + bob, 8, 4), bcol, true)
			draw_rect(Rect2(p.x - 2, p.y - 1 + bob, 1, 1), fcol, true)
			draw_rect(Rect2(p.x + 1, p.y - 1 + bob, 1, 1), fcol, true)
			draw_rect(Rect2(p.x - 2, p.y + 1 + bob, 4, 1), fcol, true)
			return

		# 4 Distinct Junk Food Chasers!
		match gid:
			0: # Red AI: Cheeseburger
				draw_rect(Rect2(p.x - 3, p.y - 4 + bob, 6, 2), P8.ORANGE, true) # Top bun
				draw_rect(Rect2(p.x - 4, p.y - 2 + bob, 8, 1), P8.RED, true)    # Ketchup/tomato
				draw_rect(Rect2(p.x - 4, p.y - 1 + bob, 8, 1), P8.YELLOW, true) # Cheese
				draw_rect(Rect2(p.x - 4, p.y + bob, 8, 2), P8.BROWN, true)      # Patty
				draw_rect(Rect2(p.x - 3, p.y + 2 + bob, 6, 2), P8.ORANGE, true) # Bottom bun
			1: # Pink AI: Frosted Pink Donut
				draw_rect(Rect2(p.x - 3, p.y - 4 + bob, 6, 8), P8.ORANGE, true)
				draw_rect(Rect2(p.x - 4, p.y - 3 + bob, 8, 6), P8.ORANGE, true)
				draw_rect(Rect2(p.x - 3, p.y - 4 + bob, 6, 5), P8.PINK, true)   # Pink frosting
				draw_rect(Rect2(p.x - 4, p.y - 3 + bob, 8, 4), P8.PINK, true)
				draw_rect(Rect2(p.x - 1, p.y - 1 + bob, 2, 2), P8.BLACK, true)  # Donut hole
				draw_rect(Rect2(p.x - 2, p.y - 3 + bob, 1, 1), P8.WHITE, true)  # Sprinkle
				draw_rect(Rect2(p.x + 2, p.y - 2 + bob, 1, 1), P8.YELLOW, true) # Sprinkle
			2: # Blue AI: Soda Cup + Straw
				draw_rect(Rect2(p.x, p.y - 6 + bob, 1, 3), P8.RED, true)        # Straw
				draw_rect(Rect2(p.x + 1, p.y - 6 + bob, 2, 1), P8.RED, true)    # Bent straw tip
				draw_rect(Rect2(p.x - 4, p.y - 3 + bob, 8, 1), P8.WHITE, true)  # Lid
				draw_rect(Rect2(p.x - 3, p.y - 2 + bob, 6, 6), P8.BLUE, true)   # Cup
				draw_rect(Rect2(p.x - 3, p.y + bob, 6, 1), P8.WHITE, true)      # Cup stripe
			_: # Orange AI: Pepperoni Pizza Slice
				draw_rect(Rect2(p.x - 4, p.y - 4 + bob, 8, 2), P8.ORANGE, true) # Crust
				draw_rect(Rect2(p.x - 3, p.y - 2 + bob, 6, 2), P8.YELLOW, true) # Cheese
				draw_rect(Rect2(p.x - 2, p.y + bob, 4, 2), P8.YELLOW, true)
				draw_rect(Rect2(p.x - 1, p.y + 2 + bob, 2, 2), P8.YELLOW, true)
				draw_rect(Rect2(p.x - 2, p.y - 1 + bob, 1, 1), P8.RED, true)    # Pepperoni
				draw_rect(Rect2(p.x + 1, p.y + bob, 1, 1), P8.RED, true)        # Pepperoni

	# Expressive directional eyes (on junk food & returning crumbs)
	var d: Vector2i = g["dir"]
	var px := 1 if d.x > 0 else 0
	var py := 1 if d.y > 0 else 0
	draw_rect(Rect2(p.x - 3, p.y - 2 + bob, 2, 2), P8.WHITE, true)
	draw_rect(Rect2(p.x + 1, p.y - 2 + bob, 2, 2), P8.WHITE, true)
	draw_rect(Rect2(p.x - 3 + px, p.y - 2 + py + bob, 1, 1), P8.BLACK, true)
	draw_rect(Rect2(p.x + 1 + px, p.y - 2 + py + bob, 1, 1), P8.BLACK, true)
