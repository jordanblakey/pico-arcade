extends ArcadeWorld
## 320x240 PICO-8 Blastman (1983 Hudson Soft Bomberman tribute in Bb Major).
## 19x13 maze, silky corner-sliding, chain-reaction bomb blasts, hidden power-ups
## (+BOMB, +FIRE, +SPEED) & Exit Portal, 3 enemy tiers, and bouncy Bb Major BGM!

const GAME_ID := "blastman"

const COLS := 19
const ROWS := 13
const TILE := 16.0
const GRID_X := 8.0      # 8..312 (304px wide)
const GRID_Y := 26.0     # 26..234 (208px tall)

# Cell types: 0 = empty, 1 = steel pillar, 2 = soft brick
const STAGE_THEMES: Array[Dictionary] = [
	{"floor": P8.DARK_GREEN, "blade": P8.GREEN},      # Stage 1: Classic Meadow
	{"floor": P8.DARK_BLUE, "blade": P8.INDIGO},      # Stage 2: Midnight Cavern
	{"floor": P8.DARK_PURPLE, "blade": P8.INDIGO},    # Stage 3: Plum Ruins
	{"floor": P8.DARK_GRAY, "blade": P8.INDIGO},      # Stage 4: Ashen Courtyard
	{"floor": P8.INDIGO, "blade": P8.DARK_BLUE},      # Stage 5: Indigo Night
]

var _grid: Array = []
var _exit_cell := Vector2i(1, 1)
var _exit_revealed := false
var _powerups: Array[Dictionary] = []
var _grass_details: Array[Dictionary] = []  # {cell, kind: "bomb"/"fire"/"speed", revealed}

# Player state
var _p_pos := Vector2.ZERO
var _p_dir := Vector2i.DOWN
var _max_bombs := 1
var _fire_range := 2
var _move_speed := 68.0
var _alive := true
var _death_timer := 0.0
var _invuln_timer := 0.0
var _clear_timer := 0.0
var _stage_time := 180.0
var _fast_forward := false
var _walk_anim := 0.0

# Entities
var _bombs: Array[Dictionary] = []     # {cell, fuse, range, pass_player}
var _flames: Array[Dictionary] = []    # {cell, timer, is_center}
var _enemies: Array[Dictionary] = []   # {kind, pos, dir, speed, anim, col}
var _sparks: Array[Dictionary] = []
var _popups: Array[Dictionary] = []
var _bgm_player: AudioStreamPlayer = null
var _bgm_normal_stream: AudioStream = null
var _bgm_fast_stream: AudioStream = null
var _ff_player: AudioStreamPlayer = null
var _bgm_thread: Thread = null
var _bgm_lead: Array = []
var _bgm_bass: Array = []
var _bgm_harm: Array = []

static var _cached_bgm_normal: AudioStream = null
static var _cached_bgm_fast: AudioStream = null


func start_new_game() -> void:
	begin_session(GAME_ID, 3)
	_init_sfx()
	_max_bombs = 1
	_fire_range = 2
	_move_speed = 68.0
	_start_stage(1)


func debug_jump_stage(delta: int = 1) -> void:
	_start_stage(maxi(1, _stage + delta))


func _init_sfx() -> void:
	if sfx == null:
		return
	# Bb Major (Bb4 = 466.16 Hz: Bb, C, D, Eb, F, G, A, Bb)
	var bb4 := 466.16
	var sc := RetroSFX.build_scale(bb4, RetroSFX.SCALE_MAJOR)
	var bb2 := 116.54; var c3 := 130.81; var d3 := 146.83; var eb3 := 155.56; var f3 := 174.61; var g3 := 196.00; var a3 := 220.00
	var bb3 := 233.08; var d4 := 293.66; var eb4 := 311.13; var f4 := 349.23; var g4 := 392.00; var a4 := 440.00
	var c5 := sc[1]; var d5 := sc[2]; var eb5 := sc[3]; var f5 := sc[4]; var g5 := sc[5]; var a5 := sc[6]; var bb5 := sc[7]
	var T := -1.0

	sfx.add_sweep("bm_drop", 0.065, f4, bb3, 0.28, "square", 0.12)
	sfx.add_noise("bm_blast", 0.42, 2400.0, 150.0, bb2, 0.50)
	sfx.add_arpeggio("bm_powerup", [bb4, d5, f5, bb5], 0.045, 0.28, "pulse25")
	sfx.add_arpeggio("bm_kill", [d5, f5, bb5], 0.032, 0.24, "pulse25")
	sfx.add_arpeggio("bm_die", [bb4, a4, g4, f4, eb4, d4, bb3], 0.075, 0.30, "square")
	sfx.add_jingle(
		"bm_clear",
		[bb4, d5, f5, bb5, T, g5, bb5, T, T],
		[bb3, 0.0, f3, bb3, T, eb3, bb3, T, T],
		0.068, 0.28
	)

	# Bouncy 32-bar (128-step) Bb Major Bomberman-style chiptune BGM (pulse25 + 4-bit triangle + square)
	if _bgm_player == null:
		_bgm_player = AudioStreamPlayer.new()
		_bgm_player.volume_db = -13.0
		add_child(_bgm_player)
		var eighth := 60.0 / (152.0 * 2.0)
		var lead := [
			# 1. Section A (Main Theme — bouncy B♭ Major)
			bb4, d5, f5, d5,  g5, f5, eb5, d5,   c5, eb5, g5, eb5,  f5, T, d5, 0.0,
			bb4, d5, f5, bb5, a5, g5, f5, eb5,   d5, c5, d5, eb5,   f5, T, T, 0.0,
			# 2. Section B (Playful Answer)
			f5, d5, bb4, d5,  g5, eb5, c5, eb5,  a5, f5, c5, f5,    bb5, T, f5, 0.0,
			g5, f5, eb5, d5,  eb5, d5, c5, bb4,  c5, d5, eb5, f5,   bb4, T, T, 0.0,
			# 3. Section C (E♭ Major Lift)
			eb5, g5, bb5, g5, f5, d5, bb4, T,    c5, eb5, g5, f5,   eb5, d5, c5, 0.0,
			d5, f5, bb5, f5,  g5, eb5, c5, T,    f5, g5, a5, g5,    f5, T, T, 0.0,
			# 4. Section D (G Minor / C Minor Sneaky Break)
			g5, T, d5, g5,    bb5, a5, g5, f5,   eb5, T, c5, eb5,   g5, f5, eb5, d5,
			c5, eb5, g5, c5,  d5, f5, a5, f5,    g5, T, f5, eb5,    d5, T, T, 0.0,
			# 5. Section E (Sparse Quiet Verse — dynamic drop!)
			0.0, 0.0, bb4, d5, 0.0, 0.0, eb5, c5, 0.0, 0.0, d5, f5,  0.0, 0.0, c5, 0.0,
			0.0, 0.0, bb4, f5, 0.0, 0.0, g5, eb5, 0.0, 0.0, f5, d5,  c5, T, 0.0, 0.0,
			# 6. Section F (Rising Arpeggio Build)
			bb4, d5, f5, bb5, c5, eb5, g5, c5,   d5, f5, bb5, d5,   eb5, g5, bb5, g5,
			f5, a5, c5, f5,   g5, bb5, d5, g5,   a5, f5, c5, a4,    f5, T, T, 0.0,
			# 7. Section G (Heroic Fanfare)
			bb5, T, f5, d5,   bb5, T, g5, eb5,   c5, eb5, g5, bb5,  a5, T, f5, 0.0,
			d5, f5, bb5, d5,  eb5, g5, c5, eb5,  f5, d5, bb4, c5,   d5, T, T, 0.0,
			# 8. Section H (Half-Time Breakdown)
			g5, T, T, T,      f5, T, eb5, d5,    c5, T, T, T,       eb5, T, d5, c5,
			bb4, T, T, T,     d5, T, f5, g5,     f5, T, T, T,       c5, T, T, 0.0,
			# 9. Section I (Driving F7 -> B♭ Climax)
			f5, c5, f5, g5,   a5, g5, f5, eb5,   d5, bb4, d5, f5,   bb5, T, g5, 0.0,
			eb5, g5, bb5, g5, f5, d5, c5, eb5,   d5, f5, a5, c5,    bb5, T, T, 0.0,
			# 10. Section J (Triumphant Finale & Turnaround)
			bb5, a5, g5, f5,  g5, f5, eb5, d5,   eb5, f5, g5, eb5,  f5, T, d5, 0.0,
			bb4, d5, f5, g5,  f5, eb5, d5, c5,   d5, f5, c5, eb5,   bb4, T, T, 0.0,
		]
		var bass := [
			# 1. Section A
			bb2, f3, bb2, f3,  eb3, bb2, eb3, bb2, c3, g3, c3, g3,   f3, c3, bb2, 0.0,
			bb2, f3, bb2, f3,  eb3, bb2, eb3, bb2, bb2, f3, c3, g3,  f3, c3, f3, 0.0,
			# 2. Section B
			bb2, f3, bb2, f3,  eb3, bb2, eb3, bb2, f3, c3, f3, c3,   bb2, f3, bb2, 0.0,
			eb3, bb2, eb3, bb2, c3, g3, c3, g3,    f3, c3, f3, c3,   bb2, f3, bb2, 0.0,
			# 3. Section C
			eb3, bb2, eb3, bb2, bb2, f3, bb2, f3,  c3, g3, c3, g3,   f3, c3, f3, 0.0,
			bb2, f3, bb2, f3,  eb3, bb2, eb3, bb2, f3, c3, a3, f3,   f3, c3, f3, 0.0,
			# 4. Section D
			g3, d3, g3, d3,    g3, d3, f3, d3,     c3, g3, c3, g3,    eb3, bb2, d3, g3,
			c3, g3, c3, g3,    d3, a3, d3, a3,     eb3, bb2, c3, g3,  d3, a3, d3, 0.0,
			# 5. Section E (Sparse Bass)
			bb2, 0.0, f3, 0.0, eb3, 0.0, bb2, 0.0, bb2, 0.0, f3, 0.0, f3, 0.0, c3, 0.0,
			bb2, 0.0, f3, 0.0, eb3, 0.0, bb2, 0.0, f3, 0.0, c3, 0.0,  f3, 0.0, 0.0, 0.0,
			# 6. Section F
			bb2, f3, bb2, f3,  c3, g3, c3, g3,     d3, a3, d3, a3,    eb3, bb2, eb3, bb2,
			f3, c3, f3, c3,    g3, d3, g3, d3,     f3, c3, a3, f3,    f3, c3, f3, 0.0,
			# 7. Section G
			bb2, f3, bb2, f3,  eb3, bb2, eb3, bb2, c3, g3, c3, g3,    f3, c3, f3, 0.0,
			bb2, f3, bb2, f3,  eb3, bb2, eb3, bb2, f3, c3, f3, c3,    bb2, f3, bb2, 0.0,
			# 8. Section H
			g3, d3, g3, d3,    eb3, bb2, eb3, bb2, c3, g3, c3, g3,    f3, c3, f3, 0.0,
			bb2, f3, bb2, f3,  eb3, bb2, eb3, bb2, f3, c3, f3, c3,    f3, c3, f3, 0.0,
			# 9. Section I
			f3, c3, f3, c3,    f3, c3, a3, c3,     bb2, f3, bb2, f3,  bb2, f3, eb3, bb2,
			eb3, bb2, eb3, bb2, d3, f3, c3, f3,    f3, c3, f3, c3,    bb2, f3, bb2, 0.0,
			# 10. Section J
			bb2, f3, d3, f3,   eb3, bb2, eb3, bb2, c3, g3, eb3, g3,   f3, c3, bb2, 0.0,
			bb2, f3, bb2, f3,  eb3, bb2, eb3, bb2, f3, c3, f3, c3,    bb2, f3, bb2, 0.0,
		]
		var harm := [
			# 1. Section A
			d4, 0.0, f4, 0.0,  eb4, 0.0, g4, 0.0,  eb4, 0.0, g4, 0.0, a4, T, f4, 0.0,
			d4, 0.0, f4, 0.0,  g4, 0.0, eb4, 0.0,  f4, 0.0, eb4, 0.0, a4, T, T, 0.0,
			# 2. Section B
			d4, 0.0, f4, 0.0,  eb4, 0.0, g4, 0.0,  f4, 0.0, a4, 0.0,  d5, T, bb4, 0.0,
			eb4, 0.0, g4, 0.0, g4, 0.0, eb4, 0.0,  a4, 0.0, c5, 0.0,  d4, T, T, 0.0,
			# 3. Section C
			g4, 0.0, bb4, 0.0, d4, 0.0, f4, T,     eb4, 0.0, g4, 0.0, a4, 0.0, f4, 0.0,
			f4, 0.0, d5, 0.0,  eb4, 0.0, g4, T,    a4, 0.0, c5, 0.0,  a4, T, T, 0.0,
			# 4. Section D
			bb4, T, g4, 0.0,   d5, 0.0, bb4, 0.0,  g4, T, eb4, 0.0,   bb4, 0.0, g4, 0.0,
			eb4, 0.0, g4, 0.0, f4, 0.0, a4, 0.0,   bb4, T, g4, 0.0,   f4, T, T, 0.0,
			# 5. Section E (Sparse)
			0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0,
			0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0,
			# 6. Section F
			d4, 0.0, f4, 0.0,  eb4, 0.0, g4, 0.0,  f4, 0.0, bb4, 0.0, g4, 0.0, eb4, 0.0,
			a4, 0.0, c5, 0.0,  bb4, 0.0, d5, 0.0,  c5, 0.0, a4, 0.0,  a4, T, T, 0.0,
			# 7. Section G
			d5, T, bb4, 0.0,   g4, T, eb4, 0.0,    eb4, 0.0, g4, 0.0, f4, T, a4, 0.0,
			f4, 0.0, bb4, 0.0, g4, 0.0, eb4, 0.0,  a4, 0.0, f4, 0.0,  f4, T, T, 0.0,
			# 8. Section H
			bb4, T, T, T,      g4, T, T, 0.0,      eb4, T, T, T,      f4, T, T, 0.0,
			d4, T, T, T,       g4, T, T, 0.0,      a4, T, T, T,       a4, T, T, 0.0,
			# 9. Section I
			a4, 0.0, f4, 0.0,  c5, 0.0, a4, 0.0,   f4, 0.0, d4, 0.0,  d5, T, bb4, 0.0,
			g4, 0.0, eb4, 0.0, d4, 0.0, eb4, 0.0,  f4, 0.0, c5, 0.0,  d5, T, T, 0.0,
			# 10. Section J
			d5, 0.0, bb4, 0.0, eb4, 0.0, g4, 0.0,  g4, 0.0, bb4, 0.0, a4, T, f4, 0.0,
			d4, 0.0, f4, 0.0,  g4, 0.0, eb4, 0.0,  f4, 0.0, a4, 0.0,  d4, T, T, 0.0,
		]
		_bgm_lead = lead
		_bgm_bass = bass
		_bgm_harm = harm
		if _cached_bgm_normal != null:
			_bgm_normal_stream = _cached_bgm_normal
			_bgm_fast_stream = _cached_bgm_fast
			_bgm_player.stream = _bgm_normal_stream
		elif not OS.has_feature("web"):
			var sfx_ref: RetroSFX = sfx
			_bgm_thread = Thread.new()
			_bgm_thread.start(func() -> void:
				var norm: AudioStream = sfx_ref.make_music_loop(lead, bass, eighth, 0.22, harm)
				_cached_bgm_normal = norm
				call_deferred("_on_bgm_normal_ready", norm)
				var fast_eighth := 60.0 / (192.0 * 2.0)
				var fast: AudioStream = sfx_ref.make_music_loop(lead, bass, fast_eighth, 0.22, harm)
				_cached_bgm_fast = fast
				call_deferred("_on_bgm_fast_ready", fast)
			)
		else:
			_bgm_normal_stream = sfx.make_music_loop(lead, bass, eighth, 0.22, harm)
			_cached_bgm_normal = _bgm_normal_stream
			_bgm_player.stream = _bgm_normal_stream

	if _ff_player == null:
		_ff_player = AudioStreamPlayer.new()
		_ff_player.volume_db = -17.0
		add_child(_ff_player)
		_ff_player.stream = sfx.make_music_loop([bb5, f5, d5 * 2.0, f5], [], 0.032, 0.14)


func _on_bgm_normal_ready(stream: AudioStream) -> void:
	_bgm_normal_stream = stream
	if not is_inside_tree():
		return
	if _bgm_player != null and _bgm_player.stream == null:
		_bgm_player.stream = _bgm_normal_stream
		if _alive and _clear_timer <= 0.0 and not _bgm_player.playing:
			_bgm_player.play()


func _on_bgm_fast_ready(stream: AudioStream) -> void:
	_bgm_fast_stream = stream


func _exit_tree() -> void:
	if _bgm_thread != null and _bgm_thread.is_started():
		_bgm_thread.wait_to_finish()
		_bgm_thread = null


func _start_stage(stage_num: int) -> void:
	_stage = stage_num
	_stage_time = 180.0
	_clear_timer = 0.0
	_alive = true
	_death_timer = 0.0
	_invuln_timer = 1.6
	_bombs.clear()
	_flames.clear()
	_enemies.clear()
	_sparks.clear()
	_popups.clear()
	_powerups.clear()
	_grass_details.clear()
	_exit_revealed = false

	var flower_cols: Array[Color] = [P8.YELLOW, P8.WHITE, P8.PINK]
	for _i in 85:
		var gx := GRID_X + float(randi_range(int(TILE), int((COLS - 1) * TILE) - 4))
		var gy := GRID_Y + float(randi_range(int(TILE), int((ROWS - 1) * TILE) - 4))
		var is_flower := randf() < 0.16
		_grass_details.append({
			"pos": Vector2(gx, gy),
			"flower": is_flower,
			"col": flower_cols[randi() % flower_cols.size()] if is_flower else P8.GREEN,
		})

	_build_maze(stage_num)
	_p_pos = _cell_center(Vector2i(1, 1))
	_p_dir = Vector2i.DOWN

	show_banner("STAGE %d" % _stage, 1.3)
	if _bgm_player != null:
		if _bgm_normal_stream != null and _bgm_player.stream != _bgm_normal_stream:
			_bgm_player.stream = _bgm_normal_stream
		if not _bgm_player.playing:
			_bgm_player.play()
	if _ff_player != null and _ff_player.playing:
		_ff_player.stop()
	queue_redraw()


func _build_maze(stage_num: int) -> void:
	_grid.clear()
	var soft_cells: Array[Vector2i] = []
	for r in ROWS:
		var row: Array[int] = []
		row.resize(COLS)
		for c in COLS:
			if r == 0 or r == ROWS - 1 or c == 0 or c == COLS - 1:
				row[c] = 1  # Steel border
			elif r % 2 == 0 and c % 2 == 0:
				row[c] = 1  # Classic alternating steel pillars
			else:
				# Keep top-left player safe spawn zone clear: (1,1), (2,1), (1,2)
				var is_safe := (c == 1 and r == 1) or (c == 2 and r == 1) or (c == 1 and r == 2)
				if not is_safe and randf() < 0.44:
					row[c] = 2  # Destructible brick soft-block
					soft_cells.append(Vector2i(c, r))
				else:
					row[c] = 0
		_grid.append(row)

	# Hide Exit Portal + 2 Power-Ups under random soft-blocks!
	soft_cells.shuffle()
	if soft_cells.size() >= 1:
		_exit_cell = soft_cells.pop_back()
	else:
		_exit_cell = Vector2i(COLS - 2, ROWS - 2)
		_exit_revealed = true

	var pu_kinds := ["bomb", "fire", "speed"]
	for i in mini(2, soft_cells.size()):
		var k: String = pu_kinds[(stage_num + i - 1) % pu_kinds.size()]
		_powerups.append({"cell": soft_cells.pop_back(), "kind": k, "revealed": false})

	# Spawn enemies in open cells away from player spawn
	var open_cells: Array[Vector2i] = []
	for r in range(1, ROWS - 1):
		for c in range(1, COLS - 1):
			if int(_grid[r][c]) == 0 and (c + r) >= 6:
				open_cells.append(Vector2i(c, r))
	open_cells.shuffle()

	var enemy_count := mini(4 + stage_num, 10)
	for i in mini(enemy_count, open_cells.size()):
		var cell := open_cells[i]
		var kind := "ballom"
		var spd := 30.0
		var col: Color = P8.ORANGE
		if stage_num >= 3 and i == 0:
			kind = "pass"
			spd = 46.0
			col = P8.RED
		elif stage_num >= 2 and i < 2:
			kind = "onil"
			spd = 39.0
			col = P8.BLUE
		var dirs: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
		_enemies.append({
			"kind": kind,
			"pos": _cell_center(cell),
			"dir": dirs[randi() % 4],
			"speed": spd,
			"anim": randf_range(0.0, TAU),
			"col": col,
		})


func _cell_center(c: Vector2i) -> Vector2:
	return Vector2(GRID_X + (float(c.x) + 0.5) * TILE, GRID_Y + (float(c.y) + 0.5) * TILE)


func _world_to_cell(p: Vector2) -> Vector2i:
	return Vector2i(
		clampi(int((p.x - GRID_X) / TILE), 0, COLS - 1),
		clampi(int((p.y - GRID_Y) / TILE), 0, ROWS - 1)
	)


func _is_cell_solid(c: Vector2i, ignore_pass_bombs: bool = false) -> bool:
	if c.x < 0 or c.x >= COLS or c.y < 0 or c.y >= ROWS:
		return true
	if int(_grid[c.y][c.x]) != 0:
		return true
	for b in _bombs:
		if Vector2i(b["cell"]) == c:
			if ignore_pass_bombs and bool(b["pass_player"]):
				continue
			return true
	return false


func _process(delta: float) -> void:
	step_common_timers(delta)
	_fast_forward = _alive and _clear_timer <= 0.0 and Input.is_action_pressed("arcade_b")
	if _ff_player != null:
		if _fast_forward and not _ff_player.playing:
			_ff_player.play()
		elif not _fast_forward and _ff_player.playing:
			_ff_player.stop()
	var sim_delta := delta * (2.0 if _fast_forward else 1.0)
	_step_particles(sim_delta)
	if _invuln_timer > 0.0:
		_invuln_timer = maxf(0.0, _invuln_timer - sim_delta)

	if _game_over:
		queue_redraw()
		return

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
				_invuln_timer = 2.0
				_p_pos = _cell_center(Vector2i(1, 1))
				if _stage_time <= 0.0:
					_stage_time = 180.0
				if _bgm_player != null and not _bgm_player.playing:
					_bgm_player.play()
		queue_redraw()
		return

	_stage_time = maxf(0.0, _stage_time - sim_delta)
	if _stage_time <= 30.0 and _bgm_fast_stream == null and _cached_bgm_fast == null and OS.has_feature("web") and sfx != null and not _bgm_lead.is_empty():
		var fast_eighth := 60.0 / (192.0 * 2.0)
		_bgm_fast_stream = sfx.make_music_loop(_bgm_lead, _bgm_bass, fast_eighth, 0.22, _bgm_harm)
		_cached_bgm_fast = _bgm_fast_stream
	if _bgm_player != null and _bgm_normal_stream != null and _bgm_fast_stream != null:
		var want_stream: AudioStream = _bgm_fast_stream if _stage_time <= 30.0 else _bgm_normal_stream
		if _bgm_player.stream != want_stream:
			var seek_frac := 0.0
			if _bgm_player.playing and _bgm_player.stream != null:
				var old_len := _bgm_player.stream.get_length()
				if old_len > 0.0:
					seek_frac = clampf(_bgm_player.get_playback_position() / old_len, 0.0, 0.99)
			_bgm_player.stream = want_stream
			_bgm_player.play(seek_frac * want_stream.get_length())
	if _stage_time <= 0.0:
		_kill_player()
		queue_redraw()
		return

	_step_player(sim_delta)
	_step_bombs(sim_delta)
	_step_flames(sim_delta)
	_step_enemies(sim_delta)
	queue_redraw()


func _step_player(delta: float) -> void:
	var ix := Input.get_axis("arcade_left", "arcade_right")
	var iy := Input.get_axis("arcade_up", "arcade_down")
	var st := ArcadeManager.get_left_stick()
	if absf(st.x) > 0.25:
		ix = st.x
	if absf(st.y) > 0.25:
		iy = st.y

	# 4-way dominant axis with classic Bomberman silky corner-sliding!
	var move_dir := Vector2i.ZERO
	if absf(ix) > 0.25 or absf(iy) > 0.25:
		mark_acted()
		if absf(ix) >= absf(iy):
			move_dir = Vector2i(1 if ix > 0.0 else -1, 0)
		else:
			move_dir = Vector2i(0, 1 if iy > 0.0 else -1)
		_p_dir = move_dir
		_walk_anim += delta * 12.0
		if _walk_anim >= 4.0:
			_walk_anim -= 4.0

		var cur_cell := _world_to_cell(_p_pos)
		var cc := _cell_center(cur_cell)
		var step := _move_speed * delta
		if move_dir.x != 0:
			var next_c := cur_cell + move_dir
			if not _is_cell_solid(next_c, true):
				# Smoothly align Y toward row center while moving horizontally
				_p_pos.y = move_toward(_p_pos.y, cc.y, step * 1.15)
				_p_pos.x += float(move_dir.x) * step
			else:
				# Stop cleanly at tile center if blocked
				if (move_dir.x > 0 and _p_pos.x < cc.x) or (move_dir.x < 0 and _p_pos.x > cc.x):
					_p_pos.x = move_toward(_p_pos.x, cc.x, step)
		else:
			var next_c := cur_cell + move_dir
			if not _is_cell_solid(next_c, true):
				_p_pos.x = move_toward(_p_pos.x, cc.x, step * 1.15)
				_p_pos.y += float(move_dir.y) * step
			else:
				if (move_dir.y > 0 and _p_pos.y < cc.y) or (move_dir.y < 0 and _p_pos.y > cc.y):
					_p_pos.y = move_toward(_p_pos.y, cc.y, step)
	else:
		_walk_anim = 0.0

	# Update bomb pass-through flag once player leaves the bomb's cell
	var pcell := _world_to_cell(_p_pos)
	for b in _bombs:
		if bool(b["pass_player"]) and Vector2i(b["cell"]) != pcell:
			b["pass_player"] = false

	# Drop Bomb (Z / A)
	if Input.is_action_just_pressed("arcade_a") and _bombs.size() < _max_bombs:
		var has_here := false
		for b in _bombs:
			if Vector2i(b["cell"]) == pcell:
				has_here = true
				break
		if not has_here:
			mark_acted()
			_bombs.append({"cell": pcell, "fuse": 2.2, "range": _fire_range, "pass_player": true})
			if sfx:
				sfx.play("bm_drop", 0.0, -5.0)

	# Collect revealed power-ups!
	for i in range(_powerups.size() - 1, -1, -1):
		var pu: Dictionary = _powerups[i]
		if bool(pu["revealed"]) and Vector2i(pu["cell"]) == pcell:
			var kind := str(pu["kind"])
			var txt := "+1 BOMB!"
			if kind == "bomb":
				_max_bombs = mini(6, _max_bombs + 1)
			elif kind == "fire":
				_fire_range = mini(6, _fire_range + 1)
				txt = "+1 FIRE!"
			else:
				_move_speed = minf(104.0, _move_speed + 10.0)
				txt = "+SPEED!"
			add_score(200)
			_spawn_popup(_cell_center(pcell), txt, P8.YELLOW)
			_spawn_burst(_cell_center(pcell), [P8.WHITE, P8.YELLOW, P8.GREEN], 10, 50.0, 0.35)
			if sfx:
				sfx.play("bm_powerup", 0.0, -3.0)
			_powerups.remove_at(i)

	# Enter Exit Portal once all enemies are defeated!
	if _exit_revealed and _enemies.is_empty() and pcell == _exit_cell:
		_clear_timer = 1.6
		var time_bonus := int(_stage_time) * 5
		add_score(500 + time_bonus)
		show_banner("STAGE CLEAR!", 1.5)
		if _bgm_player != null:
			_bgm_player.stop()
		if sfx:
			sfx.play("bm_clear", 0.0, -2.5)


func _step_bombs(delta: float) -> void:
	var to_explode: Array[int] = []
	for i in _bombs.size():
		_bombs[i]["fuse"] = float(_bombs[i]["fuse"]) - delta
		if float(_bombs[i]["fuse"]) <= 0.0:
			to_explode.append(i)
	to_explode.reverse()
	for idx in to_explode:
		if idx < _bombs.size():
			_detonate_bomb(idx)


func _detonate_bomb(idx: int) -> void:
	var b: Dictionary = _bombs[idx]
	_bombs.remove_at(idx)
	var origin: Vector2i = b["cell"]
	var rng: int = int(b["range"])
	_shake = maxf(_shake, 0.55)
	if sfx:
		sfx.play("bm_blast", 0.0, -3.5)
	rumble(0.35, 0.55, 0.16)

	_add_flame(origin, true)
	var dirs: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
	for d in dirs:
		for step in range(1, rng + 1):
			var c := origin + d * step
			if c.x < 0 or c.x >= COLS or c.y < 0 or c.y >= ROWS:
				break
			var cell_val: int = int(_grid[c.y][c.x])
			if cell_val == 1:
				break  # Steel pillar blocks blast
			_add_flame(c, false)
			if cell_val == 2:
				# Break soft brick & reveal any hidden Exit or Power-Up underneath!
				_grid[c.y][c.x] = 0
				add_score(10)
				_spawn_burst(_cell_center(c), [P8.ORANGE, P8.BROWN, P8.YELLOW], 7, 46.0, 0.28)
				if c == _exit_cell:
					_exit_revealed = true
				for pu in _powerups:
					if Vector2i(pu["cell"]) == c:
						pu["revealed"] = true
				break  # Blast stops at first soft brick
			# Chain-reaction: detonate any other bomb caught in the flame!
			for j in range(_bombs.size() - 1, -1, -1):
				if Vector2i(_bombs[j]["cell"]) == c:
					_detonate_bomb(j)
					break


func _add_flame(cell: Vector2i, is_center: bool) -> void:
	_flames.append({"cell": cell, "timer": 0.42, "is_center": is_center})


func _step_flames(delta: float) -> void:
	var pcell := _world_to_cell(_p_pos)
	for i in range(_flames.size() - 1, -1, -1):
		var f: Dictionary = _flames[i]
		f["timer"] = float(f["timer"]) - delta
		var fcell: Vector2i = f["cell"]
		# Hurt player if caught in active flame
		if _alive and _invuln_timer <= 0.0 and pcell == fcell:
			_kill_player()
		# Blast enemies caught in flame!
		for j in range(_enemies.size() - 1, -1, -1):
			var e: Dictionary = _enemies[j]
			if _world_to_cell(Vector2(e["pos"])) == fcell:
				var kind := str(e["kind"])
				var pts := 400 if kind == "pass" else (200 if kind == "onil" else 100)
				add_score(pts)
				_spawn_burst(Vector2(e["pos"]), [P8.WHITE, e["col"], P8.YELLOW], 10, 56.0, 0.35)
				_spawn_popup(Vector2(e["pos"]), "+%d" % pts, P8.YELLOW)
				if sfx:
					sfx.play("bm_kill", 0.0, -4.0)
				_enemies.remove_at(j)
		if float(f["timer"]) <= 0.0:
			_flames.remove_at(i)


func _step_enemies(delta: float) -> void:
	var dirs: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
	for e in _enemies:
		e["anim"] = float(e["anim"]) + delta * 8.0
		var pos: Vector2 = e["pos"]
		var cur_dir: Vector2i = e["dir"]
		var spd: float = float(e["speed"])
		var cell := _world_to_cell(pos)
		var cc := _cell_center(cell)

		var before := (pos - cc).dot(Vector2(cur_dir))
		var next_pos := pos + Vector2(cur_dir) * spd * delta
		var after := (next_pos - cc).dot(Vector2(cur_dir))
		var hit_center := before <= 0.0 and after >= 0.0
		var blocked_ahead := _is_cell_solid(cell + cur_dir, false)

		if (blocked_ahead and after >= 0.0) or (hit_center and randf() < 0.35):
			# Choose a valid open direction
			var options: Array[Vector2i] = []
			for d in dirs:
				if not _is_cell_solid(cell + d, false):
					options.append(d)
			if not options.is_empty():
				var kind := str(e["kind"])
				if (kind == "onil" or kind == "pass") and randf() < (0.75 if kind == "pass" else 0.45):
					# Pick direction closest to player!
					var best_d := options[0]
					var best_dist := INF
					for d in options:
						var dist := _cell_center(cell + d).distance_to(_p_pos)
						if dist < best_dist:
							best_dist = dist
							best_d = d
					e["dir"] = best_d
				else:
					# Prefer not reversing unless dead end
					var non_rev: Array[Vector2i] = []
					for d in options:
						if d != -cur_dir:
							non_rev.append(d)
					var pool: Array[Vector2i] = non_rev if not non_rev.is_empty() else options
					e["dir"] = pool[randi() % pool.size()]
				pos = cc
			else:
				e["dir"] = -cur_dir
		else:
			pos = next_pos

		e["pos"] = pos

		if _alive and _invuln_timer <= 0.0 and pos.distance_to(_p_pos) < 10.5:
			_kill_player()
			return


func _kill_player() -> void:
	if not _alive:
		return
	_alive = false
	_lives -= 1
	_death_timer = 1.4
	_shake = 0.85
	_spawn_burst(_p_pos, [P8.WHITE, P8.BLUE, P8.RED, P8.YELLOW], 18, 64.0, 0.50)
	if _bgm_player != null:
		_bgm_player.stop()
	if sfx:
		sfx.play("bm_die", 0.0, -3.0)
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


# --- Rendering (Strict 320x240 PICO-8, Classic Bomberman Arena) ---

func _draw() -> void:
	draw_rect(Rect2(0, 0, 320, 240), P8.BLACK, true)
	apply_shake_transform(3.5)

	# Stage-themed turf floor + subtle blades & flowers
	var theme: Dictionary = STAGE_THEMES[(_stage - 1) % STAGE_THEMES.size()]
	var floor_col: Color = theme["floor"]
	var blade_col: Color = theme["blade"]
	draw_rect(Rect2(GRID_X, GRID_Y, float(COLS) * TILE, float(ROWS) * TILE), floor_col, true)
	for g in _grass_details:
		var gp: Vector2 = g["pos"]
		if bool(g["flower"]):
			draw_rect(Rect2(gp.x + 4, gp.y - 2, 1, 2), blade_col, true)
			draw_rect(Rect2(gp.x - 3, gp.y + 3, 1, 2), blade_col, true)
			draw_rect(Rect2(gp.x, gp.y, 2, 2), g["col"], true)
		else:
			draw_rect(Rect2(gp.x, gp.y, 1, 2), blade_col, true)
			draw_rect(Rect2(gp.x + 2, gp.y + 1, 1, 1), blade_col, true)

	# Revealed Exit Portal (clear goal pad: dimmed/locked until enemies cleared, pulsing beacon when open)
	if _exit_revealed:
		var ec := _cell_center(_exit_cell)
		var ex := floorf(ec.x) - 6.0
		var ey := floorf(ec.y) - 6.0
		var open := _enemies.is_empty()
		var pulse := int(_anim_time * 8.0) % 2 == 0
		# Outer 12x12 frame
		draw_rect(Rect2(ex, ey, 12, 12), P8.BLACK, true)
		if open:
			var rim: Color = P8.WHITE if pulse else P8.YELLOW
			var rung: Color = P8.YELLOW if pulse else P8.ORANGE
			draw_rect(Rect2(ex + 1, ey + 1, 10, 10), rim, true)
			draw_rect(Rect2(ex + 2, ey + 2, 8, 8), P8.BLACK, true)
			# Crisp 2px ladder rungs + glowing light at the bottom
			draw_rect(Rect2(ex + 3, ey + 3, 6, 2), rung, true)
			draw_rect(Rect2(ex + 3, ey + 6, 6, 2), rung, true)
			draw_rect(Rect2(ex + 2, ey + 8, 8, 2), P8.YELLOW, true)
			draw_rect(Rect2(ex + 4, ey + 9, 4, 1), P8.WHITE, true)
		else:
			draw_rect(Rect2(ex + 1, ey + 1, 10, 10), P8.INDIGO, true)
			draw_rect(Rect2(ex + 2, ey + 2, 8, 8), P8.DARK_BLUE, true)
			# Crisp 2px ladder rungs + dim light at the bottom
			draw_rect(Rect2(ex + 3, ey + 3, 6, 2), P8.BLUE, true)
			draw_rect(Rect2(ex + 3, ey + 6, 6, 2), P8.BLUE, true)
			draw_rect(Rect2(ex + 3, ey + 9, 6, 1), P8.INDIGO, true)

	# Revealed Power-Ups
	for pu in _powerups:
		if not bool(pu["revealed"]):
			continue
		var pc := _cell_center(Vector2i(pu["cell"]))
		var px := floorf(pc.x)
		var py := floorf(pc.y)
		var kind := str(pu["kind"])
		var col: Color = P8.BLUE if kind == "bomb" else (P8.RED if kind == "fire" else P8.YELLOW)
		var rim: Color = P8.WHITE if int(_anim_time * 8.0) % 2 == 0 else col
		draw_rect(Rect2(px - 6, py - 6, 12, 12), rim, true)
		draw_rect(Rect2(px - 5, py - 5, 10, 10), P8.BLACK, true)
		var lbl := "B" if kind == "bomb" else ("F" if kind == "fire" else "S")
		draw_string(SILKSCREEN, Vector2(px - 5, py + 3), lbl, HORIZONTAL_ALIGNMENT_CENTER, 10.0, 8, col)

	# Steel Pillars & Destructible Brick Soft-Blocks
	for r in ROWS:
		for c in COLS:
			var v: int = int(_grid[r][c])
			if v == 0:
				continue
			var x := GRID_X + float(c) * TILE
			var y := GRID_Y + float(r) * TILE
			if v == 1:
				# Symmetric riveted steel pillar (softened navy outline)
				draw_rect(Rect2(x, y, TILE, TILE), P8.DARK_BLUE, true)
				draw_rect(Rect2(x + 1, y + 1, TILE - 2, TILE - 2), P8.DARK_GRAY, true)
				draw_rect(Rect2(x + 1, y + 1, TILE - 3, 1), P8.LIGHT_GRAY, true)
				draw_rect(Rect2(x + 1, y + 1, 1, TILE - 3), P8.LIGHT_GRAY, true)
				draw_rect(Rect2(x + 3, y + 3, TILE - 6, TILE - 6), P8.LIGHT_GRAY, true)
				# 4 corner rivets
				draw_rect(Rect2(x + 4, y + 4, 1, 1), P8.DARK_GRAY, true)
				draw_rect(Rect2(x + TILE - 5, y + 4, 1, 1), P8.DARK_GRAY, true)
				draw_rect(Rect2(x + 4, y + TILE - 5, 1, 1), P8.DARK_GRAY, true)
				draw_rect(Rect2(x + TILE - 5, y + TILE - 5, 1, 1), P8.DARK_GRAY, true)
			else:
				# Warm terracotta brick soft-block (softened mortar + bottom seam)
				draw_rect(Rect2(x + 1, y + 1, TILE - 2, TILE - 2), P8.BROWN, true)
				draw_rect(Rect2(x + 1, y + 1, TILE - 2, 2), P8.ORANGE, true)
				draw_rect(Rect2(x + 1, y + 7, TILE - 2, 1), P8.DARK_PURPLE, true)
				draw_rect(Rect2(x + 1, y + TILE - 2, TILE - 2, 1), P8.DARK_PURPLE, true)
				draw_rect(Rect2(x + 8, y + 1, 1, 6), P8.DARK_PURPLE, true)
				draw_rect(Rect2(x + 4, y + 8, 1, TILE - 9), P8.DARK_PURPLE, true)

	# Ticking Bombs
	for b in _bombs:
		var bc := _cell_center(Vector2i(b["cell"]))
		var pulse := int(_anim_time * 10.0) % 2 == 0
		var r := 6.0 if pulse else 5.0
		draw_circle(bc, r, P8.BLACK)
		draw_rect(Rect2(bc.x - 3, bc.y - 3, 2, 2), P8.LIGHT_GRAY, true)
		# Sparking fuse on top!
		draw_rect(Rect2(bc.x, bc.y - r - 2, 2, 2), P8.YELLOW if pulse else P8.RED, true)

	# Active Cross-Shaped Blast Flames
	for f in _flames:
		var fc := _cell_center(Vector2i(f["cell"]))
		var flicker := int(_anim_time * 24.0) % 2 == 0
		draw_rect(Rect2(fc.x - 7, fc.y - 7, 14, 14), P8.RED if flicker else P8.ORANGE, true)
		draw_rect(Rect2(fc.x - 5, fc.y - 5, 10, 10), P8.ORANGE if flicker else P8.YELLOW, true)
		draw_rect(Rect2(fc.x - 2, fc.y - 2, 4, 4), P8.WHITE, true)

	# Enemies (4-frame squash-and-stretch cycle anchored at base)
	for e in _enemies:
		var ep: Vector2 = e["pos"]
		var phase := int(float(e["anim"])) % 4
		var x := floorf(ep.x)
		var y := floorf(ep.y)
		var col: Color = e["col"]
		var hw := 5.0
		var top_y := -5.0
		var eye_y := -3.0
		if phase == 1:
			# Squash: wider, shorter
			hw = 6.0
			top_y = -3.0
			eye_y = -2.0
		elif phase == 3:
			# Stretch: narrower, taller
			hw = 4.0
			top_y = -7.0
			eye_y = -4.0
		var w := hw * 2.0
		var kind := str(e["kind"])
		draw_rect(Rect2(x - hw, y + top_y, w, 4.0 - top_y), col, true)
		draw_rect(Rect2(x - hw + 1.0, y + top_y - 1.0, w - 2.0, 2.0), col, true)
		if kind == "pass":
			# Yellow horns on top
			draw_rect(Rect2(x - hw + 1.0, y + top_y - 3.0, 2.0, 2.0), P8.YELLOW, true)
			draw_rect(Rect2(x + hw - 3.0, y + top_y - 3.0, 2.0, 2.0), P8.YELLOW, true)
		draw_rect(Rect2(x - 3.0, y + eye_y, 2.0, 3.0), P8.WHITE, true)
		draw_rect(Rect2(x + 1.0, y + eye_y, 2.0, 3.0), P8.WHITE, true)
		draw_rect(Rect2(x - 2.0, y + eye_y + 1.0, 1.0, 2.0), P8.BLACK, true)
		draw_rect(Rect2(x + 2.0, y + eye_y + 1.0, 1.0, 2.0), P8.BLACK, true)
		if kind == "onil" or kind == "pass":
			# Angry inward-slanted eyebrows cleanly above the eyes (never overlapping corneas)
			draw_rect(Rect2(x - 3.0, y + eye_y - 1.0, 2.0, 1.0), P8.BLACK, true)
			draw_rect(Rect2(x + 1.0, y + eye_y - 1.0, 2.0, 1.0), P8.BLACK, true)
			draw_rect(Rect2(x - 1.0, y + eye_y, 2.0, 1.0), P8.BLACK, true)

	# Blastman Player Sprite (4-frame walk cycle + directional facing)
	if _alive and (_invuln_timer <= 0.0 or int(_anim_time * 16.0) % 2 == 0):
		var px := floorf(_p_pos.x)
		var py := floorf(_p_pos.y)
		var walk_frame := int(_walk_anim) % 4
		var step_bob := -1.0 if (walk_frame == 1 or walk_frame == 3) else 0.0
		var l_foot_y := 3.0 if walk_frame == 1 else 4.0
		var r_foot_y := 3.0 if walk_frame == 3 else 4.0
		var l_arm_y := 2.0 if walk_frame == 1 else (0.0 if walk_frame == 3 else 1.0)
		var r_arm_y := 0.0 if walk_frame == 1 else (2.0 if walk_frame == 3 else 1.0)
		var face_x := float(_p_dir.x)

		# White helmet + antenna bobble
		draw_rect(Rect2(px - 1, py - 8 + step_bob, 2, 2), P8.PINK, true)
		draw_rect(Rect2(px - 4, py - 6 + step_bob, 8, 6), P8.WHITE, true)
		if _p_dir != Vector2i.UP:
			draw_rect(Rect2(px - 3 + face_x, py - 4 + step_bob, 6, 3), P8.PEACH, true)
			draw_rect(Rect2(px - 2 + face_x, py - 3 + step_bob, 1, 2), P8.BLACK, true)
			draw_rect(Rect2(px + 1 + face_x, py - 3 + step_bob, 1, 2), P8.BLACK, true)
		# Blue suit + swinging pink hands + alternating pink boots
		draw_rect(Rect2(px - 3, py + step_bob, 6, 4), P8.BLUE, true)
		draw_rect(Rect2(px - 5, py + l_arm_y + step_bob, 2, 2), P8.PINK, true)
		draw_rect(Rect2(px + 3, py + r_arm_y + step_bob, 2, 2), P8.PINK, true)
		draw_rect(Rect2(px - 4, py + l_foot_y, 3, 2), P8.PINK, true)
		draw_rect(Rect2(px + 1, py + r_foot_y, 3, 2), P8.PINK, true)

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
	if _fast_forward:
		var rainbow: Array[Color] = [P8.RED, P8.ORANGE, P8.YELLOW, P8.GREEN, P8.BLUE, P8.PINK]
		var fcol: Color = rainbow[int(_anim_time * 18.0) % rainbow.size()]
		draw_rect(Rect2(0, 0, 320, 2), fcol, true)
		draw_rect(Rect2(0, 238, 320, 2), fcol, true)
		draw_rect(Rect2(0, 0, 2, 240), fcol, true)
		draw_rect(Rect2(318, 0, 2, 240), fcol, true)
	draw_boxed_banner(108.0, P8.ORANGE, P8.WHITE)


func _draw_hud() -> void:
	draw_rect(Rect2(0, 0, 320, 24), P8.BLACK, true)
	draw_line(Vector2(0, 24), Vector2(320, 24), P8.DARK_GRAY, 1.0, false)
	draw_string(SILKSCREEN, Vector2(6, 10), "SCORE %06d" % _score, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, P8.WHITE)
	draw_string(SILKSCREEN, Vector2(106, 10), "HI %06d" % _best, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, P8.INDIGO)
	draw_string(SILKSCREEN, Vector2(236, 10), "STAGE %02d" % _stage, HORIZONTAL_ALIGNMENT_RIGHT, 78.0, 8, P8.ORANGE)

	draw_string(SILKSCREEN, Vector2(6, 21), "LIVES %d" % maxi(_lives, 0), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, P8.BLUE)
	draw_string(SILKSCREEN, Vector2(66, 21), "BOMBS %d" % _max_bombs, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, P8.YELLOW)
	draw_string(SILKSCREEN, Vector2(128, 21), "FIRE %d" % _fire_range, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, P8.ORANGE)
	draw_string(SILKSCREEN, Vector2(186, 21), "FOES %02d" % _enemies.size(), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, P8.RED if _enemies.size() > 0 else P8.GREEN)
	var t_col: Color = P8.WHITE if _stage_time > 30.0 else P8.RED
	draw_string(SILKSCREEN, Vector2(236, 21), "TIME %03d" % int(ceilf(_stage_time)), HORIZONTAL_ALIGNMENT_RIGHT, 78.0, 8, t_col)
