extends ArcadeWorld
## Line Cut (1981 Taito Qix-inspired abstract territory-claiming laser arcade)
## Strict 320x240 PICO-8 palette, C Octatonic Pico-POKEY audio, Fast (1x) & Slow (2x) cuts,
## Fuse burn when stalled, Sparx perimeter chasers, and Stage 3+ Split-Qix bonus!

const GAME_ID := "linecut"

const COLS := 72
const ROWS := 50
const TILE := 4.0
const GRID_X := 16.0  # 16..304 (288px)
const GRID_Y := 30.0  # 30..230 (200px)
const GOAL_PCT := 75

# Cell states: 0 = open, 1 = border/perimeter, 2 = claimed fast (1x), 3 = claimed slow (2x), 4 = active trail
const STAGE_THEMES: Array[Dictionary] = [
	{"fast": P8.DARK_BLUE, "slow": P8.RED, "border": P8.WHITE},       # Stage 1: Classic Qix Blue/Red
	{"fast": P8.DARK_GREEN, "slow": P8.ORANGE, "border": P8.YELLOW},  # Stage 2: Emerald/Amber
	{"fast": P8.DARK_PURPLE, "slow": P8.PINK, "border": P8.BLUE},     # Stage 3: Neon Plum
	{"fast": P8.INDIGO, "slow": P8.RED, "border": P8.GREEN},          # Stage 4: Cyber Indigo
]

var _grid: PackedByteArray = PackedByteArray()
var _total_interior := 1
var _claimed_cells := 0
var _claimed_pct := 0

var _alive := true
var _death_timer := 0.0
var _clear_timer := 0.0
var _invuln_timer := 0.0

# Player marker state (grid coordinates)
var _p_cell := Vector2i(36, 49)
var _p_move_accum := 0.0
var _drawing := false
var _draw_slow := false
var _trail: Array[Vector2i] = []
var _trail_start := Vector2i.ZERO
var _draw_sfx_timer := 0.0

# Fuse burns along active trail if player stalls while drawing
var _stall_timer := 0.0
var _fuse_active := false
var _fuse_idx := 0
var _fuse_accum := 0.0

# Entities
var _qixes: Array[Dictionary] = []   # {p1, p2, v1, v2, history: Array[Array]}
var _sparx: Array[Dictionary] = []   # {cell, dir, accum, cw}
var _sparks: Array[Dictionary] = []
var _popups: Array[Dictionary] = []

# Audio
var _bgm_player: AudioStreamPlayer = null
var _bgm_stream: AudioStream = null
var _bgm_thread: Thread = null

static var _cached_bgm: AudioStream = null


func start_new_game() -> void:
	begin_session(GAME_ID, 3)
	_init_sfx()
	_start_stage(1)


func debug_jump_stage(delta: int = 1) -> void:
	_start_stage(maxi(1, _stage + delta))


func _idx(c: Vector2i) -> int:
	return c.y * COLS + c.x


func _in_bounds(c: Vector2i) -> bool:
	return c.x >= 0 and c.x < COLS and c.y >= 0 and c.y < ROWS


func _cell_to_world(c: Vector2i) -> Vector2:
	return Vector2(GRID_X + (float(c.x) + 0.5) * TILE, GRID_Y + (float(c.y) + 0.5) * TILE)


func _world_to_cell(p: Vector2) -> Vector2i:
	return Vector2i(
		clampi(int((p.x - GRID_X) / TILE), 0, COLS - 1),
		clampi(int((p.y - GRID_Y) / TILE), 0, ROWS - 1)
	)


func _init_sfx() -> void:
	if sfx == null:
		return
	# C Octatonic / Half-Whole Diminished (C4 = 261.63 Hz: C, Db, Eb, E, Gb, G, A, Bb, C)
	var c2 := 65.41; var eb2 := 77.78; var gb2 := 92.50; var a2 := 110.00
	var c3 := 130.81; var db3 := 138.59; var eb3 := 155.56; var e3 := 164.81; var gb3 := 185.00; var g3 := 196.00; var a3 := 220.00; var bb3 := 233.08
	var c4 := 261.63; var db4 := 277.18; var eb4 := 311.13; var e4 := 329.63; var gb4 := 369.99; var g4 := 392.00; var a4 := 440.00; var bb4 := 466.16
	var c5 := 523.25; var eb5 := 622.25; var gb5 := 739.99; var a5 := 880.00
	var T := -1.0

	sfx.add_sweep("lc_fast", 0.032, g4, c5, 0.14, "pulse25", 0.08)
	sfx.add_sweep("lc_slow", 0.045, eb4, gb4, 0.16, "square", 0.08)
	sfx.add_arpeggio("lc_claim", [c4, eb4, gb4, c5], 0.035, 0.25, "pulse25")
	sfx.add_arpeggio("lc_claim_2x", [c4, e4, g4, bb4, c5, eb5], 0.032, 0.28, "pulse25")
	sfx.add_noise("lc_fuse", 0.06, 2600.0, 900.0, gb3, 0.20)
	sfx.add_arpeggio("lc_die", [c5, bb4, a4, gb4, eb4, db4, c4], 0.072, 0.30, "square")
	sfx.add_jingle(
		"lc_clear",
		[c5, eb5, gb5, a5, T, gb5, a5, c5 * 2.0, T, T],
		[c3, 0.0, eb3, gb3, T, a3, gb3, c4, T, T],
		0.068, 0.28
	)

	if _bgm_player == null:
		_bgm_player = AudioStreamPlayer.new()
		_bgm_player.volume_db = -15.0
		add_child(_bgm_player)
		var step := 60.0 / (144.0 * 2.0)
		var lead := [
			# Hypnotic abstract octatonic synth pulse
			c4, eb4, gb4, eb4,  a4, gb4, eb4, c4,   db4, e4, g4, e4,    bb4, g4, e4, db4,
			c4, gb4, eb4, a4,   gb4, c5, a4, gb4,   eb4, g4, bb4, g4,   e4, T, 0.0, 0.0,
			eb4, gb4, a4, c5,   bb4, g4, e4, db4,   c4, e4, gb4, a4,    g4, eb4, c4, 0.0,
			gb4, a4, c5, eb5,   c5, a4, gb4, eb4,   db4, eb4, gb4, a4,  c4, T, T, 0.0,
		]
		var bass := [
			c2, c3, eb2, eb3,   gb2, gb3, a2, a3,   c2, c3, e3, db3,    g3, e3, db3, c3,
			c2, c3, gb2, gb3,   eb2, eb3, a2, a3,   eb2, eb3, g3, bb3,  e3, db3, c3, 0.0,
			eb2, eb3, gb2, gb3, a2, a3, g3, e3,     c2, c3, gb2, gb3,   eb2, eb3, c3, 0.0,
			gb2, gb3, a2, a3,   c3, a2, gb2, eb2,   db3, eb3, gb3, a3,  c2, c3, c2, 0.0,
		]
		var harm := [
			g3, 0.0, bb3, 0.0,  c4, 0.0, eb4, 0.0,  g3, 0.0, bb3, 0.0,  db4, 0.0, e4, 0.0,
			eb4, 0.0, c4, 0.0,  a3, 0.0, gb3, 0.0,  bb3, 0.0, g3, 0.0,  e3, T, 0.0, 0.0,
			gb3, 0.0, a3, 0.0,  c4, 0.0, bb3, 0.0,  eb4, 0.0, c4, 0.0,  g3, 0.0, eb3, 0.0,
			a3, 0.0, c4, 0.0,   eb4, 0.0, gb4, 0.0, e4, 0.0, db4, 0.0,  c4, T, T, 0.0,
		]
		if _cached_bgm != null:
			_bgm_stream = _cached_bgm
			_bgm_player.stream = _bgm_stream
		elif not OS.has_feature("web"):
			var sfx_ref: RetroSFX = sfx
			_bgm_thread = Thread.new()
			_bgm_thread.start(func() -> void:
				var norm: AudioStream = sfx_ref.make_music_loop(lead, bass, step, 0.18, harm)
				_cached_bgm = norm
				call_deferred("_on_bgm_ready", norm)
			)
		else:
			_bgm_stream = sfx.make_music_loop(lead, bass, step, 0.18, harm)
			_cached_bgm = _bgm_stream
			_bgm_player.stream = _bgm_stream


func _on_bgm_ready(stream: AudioStream) -> void:
	_bgm_stream = stream
	if not is_inside_tree():
		return
	if _bgm_player != null and _bgm_player.stream == null:
		_bgm_player.stream = _bgm_stream
		if _alive and _clear_timer <= 0.0 and not _bgm_player.playing:
			_bgm_player.play()


func _exit_tree() -> void:
	if _bgm_thread != null and _bgm_thread.is_started():
		_bgm_thread.wait_to_finish()
		_bgm_thread = null


func _start_stage(stage_num: int) -> void:
	_stage = stage_num
	_alive = true
	_death_timer = 0.0
	_clear_timer = 0.0
	_invuln_timer = 1.4
	_sparks.clear()
	_popups.clear()

	# Initialize empty grid with outer 1-cell border
	_grid.resize(COLS * ROWS)
	_grid.fill(0)
	for x in COLS:
		_grid[x] = 1
		_grid[(ROWS - 1) * COLS + x] = 1
	for y in ROWS:
		_grid[y * COLS] = 1
		_grid[y * COLS + (COLS - 1)] = 1

	_total_interior = (COLS - 2) * (ROWS - 2)
	_claimed_cells = 0
	_claimed_pct = 0

	_p_cell = Vector2i(int(COLS / 2.0), ROWS - 1)
	_p_move_accum = 0.0
	_cancel_trail()

	# Spawn Qix entity (2 Qixes on Stage 3+ for Split-Qix bonus!)
	_qixes.clear()
	var q_count := 2 if _stage >= 3 else 1
	var q_spd := 48.0 + float(_stage - 1) * 8.0
	for i in q_count:
		var cx := GRID_X + float(COLS) * TILE * (0.35 if i == 0 and q_count == 2 else (0.65 if i == 1 else 0.5))
		var cy := GRID_Y + float(ROWS) * TILE * 0.45
		var a1 := randf() * TAU
		var a2 := randf() * TAU
		_qixes.append({
			"p1": Vector2(cx - 14.0, cy - 10.0),
			"p2": Vector2(cx + 14.0, cy + 10.0),
			"v1": Vector2(cos(a1), sin(a1)) * q_spd,
			"v2": Vector2(cos(a2), sin(a2)) * q_spd,
			"history": [],
		})

	# Spawn Sparx patrolling top border in opposite directions
	_sparx.clear()
	var s_count := mini(2 + int((_stage - 1) / 2.0), 4)
	for i in s_count:
		var sx := int(COLS * (0.25 if i % 2 == 0 else 0.75))
		var sy := 0 if i < 2 else int(ROWS * 0.5)
		var sc := Vector2i(sx, sy) if i < 2 else Vector2i(0 if i == 2 else COLS - 1, sy)
		_sparx.append({
			"cell": sc,
			"dir": Vector2i.RIGHT if i % 2 == 0 else Vector2i.LEFT,
			"accum": 0.0,
			"cw": (i % 2 == 0),
		})

	show_banner("STAGE %d" % _stage, 1.3)
	if _bgm_player != null and _bgm_stream != null and not _bgm_player.playing:
		_bgm_player.play()
	queue_redraw()


func _cancel_trail() -> void:
	for c in _trail:
		if _in_bounds(c) and _grid[_idx(c)] == 4:
			_grid[_idx(c)] = 0
	_trail.clear()
	_drawing = false
	_draw_slow = false
	_stall_timer = 0.0
	_fuse_active = false
	_fuse_idx = 0
	_fuse_accum = 0.0


func _process(delta: float) -> void:
	step_common_timers(delta)
	_step_particles(delta)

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
				_invuln_timer = 1.6
				_cancel_trail()
				if _grid[_idx(_p_cell)] != 1:
					_p_cell = _trail_start
				if _bgm_player != null and _bgm_stream != null and not _bgm_player.playing:
					_bgm_player.play()
		queue_redraw()
		return

	if _invuln_timer > 0.0:
		_invuln_timer = maxf(0.0, _invuln_timer - delta)

	_step_player(delta)
	_step_qixes(delta)
	_step_sparx(delta)
	queue_redraw()


func _step_player(delta: float) -> void:
	var ix := Input.get_axis("arcade_left", "arcade_right")
	var iy := Input.get_axis("arcade_up", "arcade_down")
	var st := ArcadeManager.get_left_stick()
	if absf(st.x) > 0.25:
		ix = st.x
	if absf(st.y) > 0.25:
		iy = st.y

	var want_dir := Vector2i.ZERO
	var sec_dir := Vector2i.ZERO
	if absf(ix) > 0.25 or absf(iy) > 0.25:
		mark_acted()
		if absf(ix) >= absf(iy):
			want_dir = Vector2i(1 if ix > 0.0 else -1, 0)
			# Deliberate diagonal / T-junction pre-turn (>= ~25 deg off primary axis, avoids 5-15 deg stick drift)
			if absf(iy) >= 0.35 and absf(iy) >= absf(ix) * 0.45:
				sec_dir = Vector2i(0, 1 if iy > 0.0 else -1)
		else:
			want_dir = Vector2i(0, 1 if iy > 0.0 else -1)
			if absf(ix) >= 0.35 and absf(ix) >= absf(iy) * 0.45:
				sec_dir = Vector2i(1 if ix > 0.0 else -1, 0)

	var hold_fast := Input.is_action_pressed("arcade_a")
	var hold_slow := Input.is_action_pressed("arcade_b")
	var can_draw := hold_fast or hold_slow
	var rate := 13.0 if (_drawing and _draw_slow) or (not _drawing and hold_slow) else 24.0

	var moved := false
	if want_dir != Vector2i.ZERO:
		_p_move_accum += delta * rate
		while _p_move_accum >= 1.0:
			_p_move_accum -= 1.0
			# If holding a deliberate diagonal (D-pad 45 deg or stick >= 25 deg) while on border,
			# immediately take the perpendicular T-junction or cut when we reach it!
			if not _drawing and sec_dir != Vector2i.ZERO:
				var snxt := _p_cell + sec_dir
				if _in_bounds(snxt):
					var snv := _grid[_idx(snxt)]
					if snv == 1:
						_p_cell = snxt
						moved = true
						continue
					elif snv == 0 and can_draw:
						_drawing = true
						_draw_slow = hold_slow
						_trail_start = _p_cell
						_trail.clear()
						_p_cell = snxt
						_grid[_idx(snxt)] = 4
						_trail.append(snxt)
						moved = true
						continue
			var nxt := _p_cell + want_dir
			var in_b := _in_bounds(nxt)
			var nv := _grid[_idx(nxt)] if in_b else 255
			if not _drawing:
				if in_b and nv == 1:
					_p_cell = nxt
					moved = true
				elif in_b and nv == 0 and can_draw:
					# Start drawing a new laser cut into open space!
					_drawing = true
					_draw_slow = hold_slow
					_trail_start = _p_cell
					_trail.clear()
					_p_cell = nxt
					_grid[_idx(nxt)] = 4
					_trail.append(nxt)
					moved = true
				else:
					# Corner-assist: if within 1-2 dots of a perpendicular border/cut path, slide toward it!
					var assist := _find_corner_assist(want_dir, can_draw)
					if assist != Vector2i.ZERO:
						_p_cell += assist
						moved = true
					else:
						break
			else:
				if not in_b:
					break
				if nv == 0:
					_p_cell = nxt
					_grid[_idx(nxt)] = 4
					_trail.append(nxt)
					moved = true
				elif nv == 1:
					# Completed cut! Flood-fill and claim territory!
					_p_cell = nxt
					moved = true
					_complete_cut()
					break
				else:
					break
	else:
		_p_move_accum = 0.0

	if _drawing:
		if moved:
			_stall_timer = 0.0
			_fuse_active = false
			_draw_sfx_timer -= delta
			if _draw_sfx_timer <= 0.0:
				_draw_sfx_timer = 0.075 if _draw_slow else 0.055
				if sfx:
					sfx.play("lc_slow" if _draw_slow else "lc_fast", 0.0, -7.0)
		else:
			_stall_timer += delta
			if _stall_timer >= 0.45 and not _fuse_active:
				_fuse_active = true
				_fuse_idx = 0
				_fuse_accum = 0.0
			if _fuse_active:
				_fuse_accum += delta * 18.0
				while _fuse_accum >= 1.0:
					_fuse_accum -= 1.0
					_fuse_idx += 1
					if sfx and _fuse_idx % 2 == 0:
						sfx.play("lc_fuse", 0.0, -6.0)
					if _fuse_idx >= _trail.size():
						_kill_player()
						return


func _find_corner_assist(want_dir: Vector2i, can_draw: bool) -> Vector2i:
	var p1 := Vector2i(-want_dir.y, want_dir.x)
	var p2 := -p1
	var perps: Array[Vector2i] = [p1, p2]
	for dist in range(1, 3):
		for pd in perps:
			var valid_slide := true
			for step_d in range(1, dist + 1):
				var sc: Vector2i = _p_cell + pd * step_d
				if not _in_bounds(sc) or _grid[_idx(sc)] != 1:
					valid_slide = false
					break
			if not valid_slide:
				continue
			var turn_cell: Vector2i = _p_cell + pd * dist + want_dir
			if _in_bounds(turn_cell):
				var tv := _grid[_idx(turn_cell)]
				if tv == 1 or (tv == 0 and can_draw):
					return pd
	return Vector2i.ZERO


func _complete_cut() -> void:
	# Convert trail cells to border (1)
	var fill_val: int = 3 if _draw_slow else 2
	var was_slow := _draw_slow
	for c in _trail:
		_grid[_idx(c)] = 1
	_trail.clear()
	_drawing = false
	_draw_slow = false
	_stall_timer = 0.0
	_fuse_active = false

	# BFS from each Qix to mark all open cells reachable by any Qix
	var visited := PackedByteArray()
	visited.resize(COLS * ROWS)
	visited.fill(0)

	var qix_regions: Array[int] = []
	var region_id := 0
	var dirs: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]

	for q in _qixes:
		var qc := _world_to_cell((Vector2(q["p1"]) + Vector2(q["p2"])) * 0.5)
		if not _in_bounds(qc) or _grid[_idx(qc)] != 0:
			qc = _find_nearest_open(qc)
		if qc == Vector2i(-1, -1):
			continue
		if visited[_idx(qc)] != 0:
			qix_regions.append(int(visited[_idx(qc)]))
			continue
		region_id += 1
		qix_regions.append(region_id)
		var queue: Array[Vector2i] = [qc]
		visited[_idx(qc)] = region_id
		var head := 0
		while head < queue.size():
			var cur := queue[head]
			head += 1
			for d in dirs:
				var nb := cur + d
				if _in_bounds(nb):
					var nidx := _idx(nb)
					if visited[nidx] == 0 and _grid[nidx] == 0:
						visited[nidx] = region_id
						queue.append(nb)

	# Claim every open cell NOT visited by any Qix
	var newly_claimed := 0
	for y in range(1, ROWS - 1):
		for x in range(1, COLS - 1):
			var idx := y * COLS + x
			if _grid[idx] == 0 and visited[idx] == 0:
				_grid[idx] = fill_val
				newly_claimed += 1

	# Convert interior border cells that no longer touch any open cell (0) in 8 directions
	# (8-connected check preserves every convex corner so the perimeter stays a continuous 4-connected loop!)
	for y in range(1, ROWS - 1):
		for x in range(1, COLS - 1):
			var idx := y * COLS + x
			if _grid[idx] == 1:
				var touches_open := false
				for dy in range(-1, 2):
					for dx in range(-1, 2):
						if dx == 0 and dy == 0:
							continue
						var nb := Vector2i(x + dx, y + dy)
						if _in_bounds(nb) and _grid[_idx(nb)] == 0:
							touches_open = true
							break
					if touches_open:
						break
				if not touches_open:
					_grid[idx] = fill_val
					newly_claimed += 1

	# If player landed on an interior border cell that just merged into claimed fill, snap to nearest active border
	if _grid[_idx(_p_cell)] != 1:
		_p_cell = _find_nearest_border(_p_cell)

	# Recompute total claimed percentage
	var total_filled := 0
	for y in range(1, ROWS - 1):
		for x in range(1, COLS - 1):
			var v := _grid[y * COLS + x]
			if v == 2 or v == 3:
				total_filled += 1
	_claimed_cells = total_filled
	var prev_pct := _claimed_pct
	_claimed_pct = int(floorf(float(_claimed_cells) / float(_total_interior) * 100.0))
	var delta_pct := maxi(1, _claimed_pct - prev_pct)

	if newly_claimed > 0:
		var pts := delta_pct * (200 if was_slow else 100)
		add_score(pts)
		var wp := _cell_to_world(_p_cell)
		_spawn_popup(wp + Vector2(0.0, -8.0), ("2X +%d" % pts) if was_slow else "+%d" % pts, P8.YELLOW if was_slow else P8.WHITE)
		var burst_cols: Array[Color] = [P8.YELLOW, P8.ORANGE, P8.WHITE]
		if not was_slow:
			burst_cols = [P8.BLUE, P8.WHITE, P8.PINK]
		_spawn_burst(wp, burst_cols, 10, 48.0, 0.35)
		if sfx:
			sfx.play("lc_claim_2x" if was_slow else "lc_claim", 0.0, -3.0)

	# Check Split-Qix Bonus (Stage 3+: 2 Qixes separated into different chambers!)
	var split_win := false
	if qix_regions.size() >= 2 and qix_regions[0] != qix_regions[1]:
		split_win = true
		add_score(2000)
		_spawn_popup(Vector2(160.0, 120.0), "SPLIT +2000!", P8.YELLOW)

	# Check Stage Clear (>= 75% or Split-Qix)
	if _claimed_pct >= GOAL_PCT or split_win:
		var over_bonus := maxi(0, _claimed_pct - GOAL_PCT) * 100
		if over_bonus > 0:
			add_score(over_bonus)
		_clear_timer = 1.9
		if _bgm_player != null:
			_bgm_player.stop()
		if sfx:
			sfx.play("lc_clear", 0.0, -2.0)
		show_banner("SPLIT CLEAR!" if split_win else "AREA %d%%!" % _claimed_pct, 1.7)


func _find_nearest_open(start: Vector2i) -> Vector2i:
	for rad in range(1, 20):
		for dy in range(-rad, rad + 1):
			for dx in range(-rad, rad + 1):
				var c := start + Vector2i(dx, dy)
				if _in_bounds(c) and _grid[_idx(c)] == 0:
					return c
	return Vector2i(-1, -1)


func _step_qixes(delta: float) -> void:
	for q in _qixes:
		var p1: Vector2 = q["p1"]
		var p2: Vector2 = q["p2"]
		var v1: Vector2 = q["v1"]
		var v2: Vector2 = q["v2"]

		# Slight erratic steering so Qix feels alive
		if randf() < 1.2 * delta:
			v1 = v1.rotated(randf_range(-0.65, 0.65))
		if randf() < 1.2 * delta:
			v2 = v2.rotated(randf_range(-0.65, 0.65))

		# Keep endpoints roughly 24-44px apart
		var diff := p2 - p1
		var dist := diff.length()
		if dist > 44.0 and dist > 0.01:
			var pull := diff.normalized() * 14.0 * delta
			v1 += pull
			v2 -= pull
		elif dist < 18.0 and dist > 0.01:
			var push := diff.normalized() * 14.0 * delta
			v1 -= push
			v2 += push

		var target_spd := 48.0 + float(_stage - 1) * 8.0
		v1 = v1.normalized() * target_spd
		v2 = v2.normalized() * target_spd

		var r1 := _bounce_qix_point(p1, v1, delta)
		p1 = r1[0]; v1 = r1[1]
		var r2 := _bounce_qix_point(p2, v2, delta)
		p2 = r2[0]; v2 = r2[1]

		q["p1"] = p1; q["v1"] = v1
		q["p2"] = p2; q["v2"] = v2

		var hist: Array = q["history"]
		hist.push_front([p1, p2])
		if hist.size() > 7:
			hist.pop_back()

		# Check collision between Qix segment (p1..p2) and active trail (4)
		if _drawing and _alive and _invuln_timer <= 0.0:
			for step_i in 9:
				var t := float(step_i) / 8.0
				var sp := p1.lerp(p2, t)
				var sc := _world_to_cell(sp)
				if _in_bounds(sc) and _grid[_idx(sc)] == 4:
					_kill_player()
					return


func _bounce_qix_point(p: Vector2, v: Vector2, delta: float) -> Array:
	var nx := p + Vector2(v.x * delta, 0.0)
	var cx := _world_to_cell(nx)
	if not _in_bounds(cx) or (_grid[_idx(cx)] != 0 and _grid[_idx(cx)] != 4):
		v.x = -v.x
	else:
		p.x = nx.x

	var ny := p + Vector2(0.0, v.y * delta)
	var cy := _world_to_cell(ny)
	if not _in_bounds(cy) or (_grid[_idx(cy)] != 0 and _grid[_idx(cy)] != 4):
		v.y = -v.y
	else:
		p.y = ny.y
	return [p, v]


func _step_sparx(delta: float) -> void:
	var rate := 14.0 + float(_stage - 1) * 2.0
	for s in _sparx:
		s["accum"] = float(s["accum"]) + delta * rate
		while float(s["accum"]) >= 1.0:
			s["accum"] = float(s["accum"]) - 1.0
			var cur: Vector2i = s["cell"]
			var d: Vector2i = s["dir"]
			var cw: bool = bool(s["cw"])
			# Try right/left turn along perimeter, straight, other turn, reverse
			var right_d := Vector2i(-d.y, d.x)
			var left_d := Vector2i(d.y, -d.x)
			var order: Array[Vector2i] = [right_d, d, left_d, -d]
			if not cw:
				order = [left_d, d, right_d, -d]
			for cand in order:
				var nxt := cur + cand
				if _in_bounds(nxt) and _grid[_idx(nxt)] == 1:
					s["cell"] = nxt
					s["dir"] = cand
					break
			# If Sparx got stranded inside claimed fill, snap to nearest safe border cell away from player
			if _grid[_idx(Vector2i(s["cell"]))] != 1:
				s["cell"] = _find_nearest_border(Vector2i(s["cell"]), 10)

		if _alive and _invuln_timer <= 0.0 and not _drawing:
			var sc: Vector2i = s["cell"]
			if absi(sc.x - _p_cell.x) <= 1 and absi(sc.y - _p_cell.y) <= 1:
				_kill_player()
				return


func _find_nearest_border(start: Vector2i, min_player_dist: int = 0) -> Vector2i:
	for rad in range(1, maxi(COLS, ROWS)):
		for dy in range(-rad, rad + 1):
			for dx in range(-rad, rad + 1):
				if absi(dx) != rad and absi(dy) != rad:
					continue
				var c := start + Vector2i(dx, dy)
				if _in_bounds(c) and _grid[_idx(c)] == 1:
					if min_player_dist <= 0 or (absi(c.x - _p_cell.x) + absi(c.y - _p_cell.y)) >= min_player_dist:
						return c
	return Vector2i(0, 0)


func _kill_player() -> void:
	if not _alive:
		return
	_alive = false
	_lives -= 1
	_death_timer = 1.35
	_shake = 0.85
	_spawn_burst(_cell_to_world(_p_cell), [P8.PINK, P8.YELLOW, P8.WHITE, P8.RED], 18, 68.0, 0.5)
	if _bgm_player != null:
		_bgm_player.stop()
	if sfx:
		sfx.play("lc_die", 0.0, -3.0)
	rumble(0.55, 0.80, 0.28)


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
	_popups.append({"pos": pos, "text": text, "col": col, "age": 0.0, "life": 0.95})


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
	var fast_col: Color = theme["fast"]
	var slow_col: Color = theme["slow"]
	var bord_col: Color = theme["border"]

	# 1. Draw Grid (claimed fills, perimeter border, active laser trail)
	for y in ROWS:
		var wy := GRID_Y + float(y) * TILE
		var row_off := y * COLS
		for x in COLS:
			var v := _grid[row_off + x]
			if v == 0:
				continue
			var wx := GRID_X + float(x) * TILE
			if v == 2:
				draw_rect(Rect2(wx, wy, TILE, TILE), fast_col, true)
			elif v == 3:
				draw_rect(Rect2(wx, wy, TILE, TILE), slow_col, true)
			elif v == 1:
				draw_rect(Rect2(wx + 1.0, wy + 1.0, TILE - 2.0, TILE - 2.0), bord_col, true)
			elif v == 4:
				var tcol: Color = P8.ORANGE if _draw_slow else P8.PINK
				draw_rect(Rect2(wx + 1.0, wy + 1.0, TILE - 2.0, TILE - 2.0), tcol, true)

	# 2. Burning Fuse Spark (if stalled while drawing)
	if _fuse_active and _fuse_idx < _trail.size():
		var fp := _cell_to_world(_trail[_fuse_idx])
		var fcol: Color = P8.YELLOW if int(_anim_time * 24.0) % 2 == 0 else P8.RED
		draw_rect(Rect2(floorf(fp.x) - 2.0, floorf(fp.y) - 2.0, 5.0, 5.0), fcol, true)
		draw_rect(Rect2(floorf(fp.x) - 1.0, floorf(fp.y) - 1.0, 3.0, 3.0), P8.WHITE, true)

	# 3. Qix Abstract Neon Ribbons
	var q_cols: Array[Color] = [P8.WHITE, P8.PINK, P8.YELLOW, P8.BLUE, P8.GREEN, P8.ORANGE, P8.INDIGO]
	for q in _qixes:
		var hist: Array = q["history"]
		for i in range(hist.size() - 1, -1, -1):
			var seg: Array = hist[i]
			var col: Color = q_cols[(i + int(_anim_time * 10.0)) % q_cols.size()]
			draw_line(seg[0], seg[1], col, 1.0, false)

	# 4. Sparx Perimeter Sparks
	for s in _sparx:
		var sp := _cell_to_world(Vector2i(s["cell"]))
		var sx := floorf(sp.x)
		var sy := floorf(sp.y)
		var flick := int(_anim_time * 16.0) % 2 == 0
		var scol: Color = P8.YELLOW if flick else P8.RED
		draw_rect(Rect2(sx - 3.0, sy, 7.0, 1.0), scol, true)
		draw_rect(Rect2(sx, sy - 3.0, 1.0, 7.0), scol, true)
		draw_rect(Rect2(sx - 1.0, sy - 1.0, 3.0, 3.0), P8.WHITE, true)

	# 5. Player Diamond Marker
	if _alive and (_invuln_timer <= 0.0 or int(_anim_time * 16.0) % 2 == 0):
		var pp := _cell_to_world(_p_cell)
		var px := floorf(pp.x)
		var py := floorf(pp.y)
		var mcol: Color = P8.ORANGE if (_drawing and _draw_slow) else (P8.PINK if _drawing else P8.WHITE)
		draw_rect(Rect2(px - 2.0, py - 2.0, 5.0, 5.0), mcol, true)
		draw_rect(Rect2(px - 1.0, py - 1.0, 3.0, 3.0), P8.BLACK, true)
		draw_rect(Rect2(px, py, 1.0, 1.0), P8.YELLOW, true)

	# 6. Sparks & Popups
	for s in _sparks:
		var sp: Vector2 = s["pos"]
		var sz := 2.0 if float(s["age"]) < float(s["life"]) * 0.5 else 1.0
		draw_rect(Rect2(floorf(sp.x), floorf(sp.y), sz, sz), s["col"], true)
	for pop in _popups:
		var pp: Vector2 = pop["pos"]
		draw_string(SILKSCREEN, Vector2(floorf(pp.x - 36.0), floorf(pp.y)), str(pop["text"]), HORIZONTAL_ALIGNMENT_CENTER, 72.0, 8, pop["col"])

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_draw_hud()
	draw_boxed_banner(108.0, P8.PINK, P8.WHITE)


func _draw_hud() -> void:
	draw_rect(Rect2(0, 0, 320, 24), P8.BLACK, true)
	draw_line(Vector2(0, 24), Vector2(320, 24), P8.DARK_GRAY, 1.0, false)
	draw_string(SILKSCREEN, Vector2(6, 10), "SCORE %06d" % _score, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, P8.WHITE)
	draw_string(SILKSCREEN, Vector2(106, 10), "HI %06d" % _best, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, P8.INDIGO)
	draw_string(SILKSCREEN, Vector2(236, 10), "STAGE %02d" % _stage, HORIZONTAL_ALIGNMENT_RIGHT, 78.0, 8, P8.PINK)

	draw_string(SILKSCREEN, Vector2(6, 21), "LIVES %d" % maxi(_lives, 0), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, P8.BLUE)
	var a_col: Color = P8.GREEN if _claimed_pct >= GOAL_PCT else P8.WHITE
	draw_string(SILKSCREEN, Vector2(88, 21), "AREA %02d%% / %d%%" % [_claimed_pct, GOAL_PCT], HORIZONTAL_ALIGNMENT_LEFT, -1, 8, a_col)
	if _drawing:
		draw_string(SILKSCREEN, Vector2(236, 21), "SLOW 2X" if _draw_slow else "FAST 1X", HORIZONTAL_ALIGNMENT_RIGHT, 78.0, 8, P8.ORANGE if _draw_slow else P8.PINK)
