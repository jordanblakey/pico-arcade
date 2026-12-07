extends ArcadeWorld
## 320x240 PICO-8 Tank Duel (1977 Combat / Wii Tanks evolution in G Mixolydian).
## Direct 8-way drive + X/B strafe-lock (plus optional Mouse / Right-Stick turret aim in 1P),
## real grid BFS pathfinding & shell-dodging CPU AI, 3-HP shields, and billiard ricochets!

const GAME_ID := "tankduel"

const ARENA_RECT := Rect2(8.0, 24.0, 304.0, 208.0)
const CELL := 8.0
const GRID_W := 38            # 304 / 8
const GRID_H := 26            # 208 / 8
const TANK_RADIUS := 6.5
const TANK_SPEED := 78.0
const SHELL_SPEED := 205.0
const MAX_BOUNCES := 3
const VS_WIN_SCORE := 5

const ARENA_NAMES := ["FORTRESS", "LABYRINTH", "CITADEL"]

# Mode selector state
var _in_mode_select := true
var _mode_cursor := 0         # 0 = 1P ARCADE, 1 = 2P LOCAL
var _two_player := false

# Arena & BFS Navigation Grid
var _walls: Array[Rect2] = []
var _arena_idx := 0
var _blocked: PackedByteArray = PackedByteArray()
var _dist_map: PackedInt32Array = PackedInt32Array()
var _bfs_timer := 0.0

# Optional 1P Mouse Turret Aim
var _mouse_aim_active := false
var _mouse_aim_pos := Vector2(160.0, 120.0)
var _mouse_fire_queued := false

# Match / Round state
var _p1_wins := 0
var _p2_wins := 0
var _round_timer := 0.0
var _vs_winner := ""
var _stick_nav_latched := false

# Entities
var _tanks: Array[Dictionary] = []
var _shells: Array[Dictionary] = []
var _sparks: Array[Dictionary] = []
var _popups: Array[Dictionary] = []
var _p1_vel := Vector2.ZERO


func start_new_game() -> void:
	begin_session(GAME_ID, 3)
	_init_sfx()
	_in_mode_select = true
	_mode_cursor = 0
	_two_player = false
	_vs_winner = ""
	_p1_wins = 0
	_p2_wins = 0
	_mouse_aim_active = false
	_mouse_fire_queued = false
	_tanks.clear()
	_shells.clear()
	_sparks.clear()
	_popups.clear()
	_build_arena(0)
	queue_redraw()


func debug_jump_stage(delta: int = 1) -> void:
	if _in_mode_select:
		_in_mode_select = false
		_two_player = false
	_start_stage(maxi(1, _stage + delta))


func handle_mouse_input(event: InputEvent, vp_pos: Vector2) -> void:
	if _in_mode_select or _two_player or _game_over:
		return
	if event is InputEventMouseMotion:
		_mouse_aim_pos = vp_pos
		if event.relative.length() > 2.5:
			_mouse_aim_active = true
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_mouse_aim_pos = vp_pos
		_mouse_aim_active = true
		_mouse_fire_queued = true
		mark_acted()


func _init_sfx() -> void:
	if sfx == null:
		return
	# G Mixolydian (G4 = 392.00 Hz: G, A, B, C, D, E, F, G)
	var g4 := 392.00
	var g2 := 98.00
	var g3 := 196.00
	var d3 := 146.83
	var b4 := 493.88
	var d5 := 587.33
	var f5 := 698.46
	var g5 := 783.99
	var T := -1.0

	sfx.add_sweep("td_fire", 0.085, g3, g2, 0.36, "square", 0.16)
	sfx.add_arpeggio("td_bounce", [d5, g5], 0.020, 0.22, "pulse25")
	sfx.add_arpeggio("td_armor", [b4, d5], 0.028, 0.24, "poly5")
	sfx.add_noise("td_hit", 0.45, 2100.0, 140.0, g2, 0.50)
	sfx.add_jingle(
		"td_stage",
		[g4, g4, b4, d5, T, f5, d5, g5, T, T],
		[g3, 0.0, d3, g3, T, d3, d3, g3, T, T],
		0.068, 0.28
	)


func _build_arena(idx: int) -> void:
	_arena_idx = idx % 3
	_walls.clear()
	match _arena_idx:
		0:  # FORTRESS (Symmetric C-bunkers + center cover)
			_walls.append(Rect2(56, 88, 10, 80))
			_walls.append(Rect2(56, 88, 24, 10))
			_walls.append(Rect2(56, 158, 24, 10))

			_walls.append(Rect2(254, 88, 10, 80))
			_walls.append(Rect2(240, 88, 24, 10))
			_walls.append(Rect2(240, 158, 24, 10))

			_walls.append(Rect2(144, 52, 32, 12))
			_walls.append(Rect2(144, 192, 32, 12))
			_walls.append(Rect2(150, 118, 20, 20))
		1:  # LABYRINTH (Ricochet corridors)
			_walls.append(Rect2(64, 56, 12, 50))
			_walls.append(Rect2(64, 150, 12, 50))
			_walls.append(Rect2(244, 56, 12, 50))
			_walls.append(Rect2(244, 150, 12, 50))

			_walls.append(Rect2(116, 88, 88, 10))
			_walls.append(Rect2(116, 158, 88, 10))
			_walls.append(Rect2(155, 24, 10, 32))
			_walls.append(Rect2(155, 200, 10, 32))
		_:  # CITADEL (Corner bastions + twin pillars)
			_walls.append(Rect2(52, 52, 34, 10))
			_walls.append(Rect2(52, 194, 34, 10))
			_walls.append(Rect2(234, 52, 34, 10))
			_walls.append(Rect2(234, 194, 34, 10))

			_walls.append(Rect2(116, 104, 18, 48))
			_walls.append(Rect2(186, 104, 18, 48))

	_bake_nav_grid()


func _bake_nav_grid() -> void:
	_blocked.resize(GRID_W * GRID_H)
	_dist_map.resize(GRID_W * GRID_H)
	for gy in GRID_H:
		for gx in GRID_W:
			var cx := ARENA_RECT.position.x + (float(gx) + 0.5) * CELL
			var cy := ARENA_RECT.position.y + (float(gy) + 0.5) * CELL
			var is_solid := _collides_walls(Vector2(cx, cy), TANK_RADIUS - 0.5)
			_blocked[gy * GRID_W + gx] = 1 if is_solid else 0


func _rebuild_bfs_from(world_pos: Vector2) -> void:
	for i in _dist_map.size():
		_dist_map[i] = 9999
	var sx := clampi(int((world_pos.x - ARENA_RECT.position.x) / CELL), 0, GRID_W - 1)
	var sy := clampi(int((world_pos.y - ARENA_RECT.position.y) / CELL), 0, GRID_H - 1)
	# If player is tucked flush against a wall/corner cell, snap BFS seed to nearest open cell!
	if _blocked[sy * GRID_W + sx] == 1:
		var found := false
		for rad in range(1, 4):
			for dy in range(-rad, rad + 1):
				for dx in range(-rad, rad + 1):
					var nx := sx + dx
					var ny := sy + dy
					if nx >= 0 and nx < GRID_W and ny >= 0 and ny < GRID_H and _blocked[ny * GRID_W + nx] == 0:
						sx = nx
						sy = ny
						found = true
						break
				if found:
					break
			if found:
				break
	var start_i := sy * GRID_W + sx
	_dist_map[start_i] = 0
	var queue: Array[int] = [start_i]
	var head := 0
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	while head < queue.size():
		var cur := queue[head]
		head += 1
		var cx := cur % GRID_W
		var cy := int(floorf(float(cur) / float(GRID_W)))
		var next_d := _dist_map[cur] + 1
		for d in dirs:
			var nx := cx + d.x
			var ny := cy + d.y
			if nx < 0 or nx >= GRID_W or ny < 0 or ny >= GRID_H:
				continue
			var ni := ny * GRID_W + nx
			if _blocked[ni] == 1 or _dist_map[ni] <= next_d:
				continue
			_dist_map[ni] = next_d
			queue.append(ni)


func _begin_match() -> void:
	_in_mode_select = false
	_two_player = (_mode_cursor == 1)
	_p1_wins = 0
	_p2_wins = 0
	_vs_winner = ""
	mark_acted()
	if _two_player:
		_start_vs_round(0)
	else:
		_start_stage(1)


func _start_stage(stage_num: int) -> void:
	_stage = stage_num
	_build_arena(stage_num - 1)
	_tanks.clear()
	_shells.clear()
	_round_timer = 0.0
	_bfs_timer = 0.0

	# Player 1 (Blue Tank on left with 3-HP shield!)
	_tanks.append(_make_tank(0, 1, false, 30.0, 128.0, 0.0, P8.BLUE, 3, "player"))

	# Gradual stage-by-stage difficulty ramp with distinct color-coded tank personalities!
	var roster: Array[String] = []
	if stage_num == 1:
		roster = ["scout"]
	elif stage_num == 2:
		roster = ["scout", "brawler"]
	elif stage_num == 3:
		roster = ["brawler", "sniper"]
	elif stage_num == 4:
		roster = ["brawler", "sniper", "heavy"]
	else:
		roster = ["sniper", "heavy", "brawler"]

	var enemy_spawns := [
		Vector2(290.0, 128.0),
		Vector2(290.0, 44.0),
		Vector2(290.0, 212.0),
	]
	for i in roster.size():
		var sp: Vector2 = enemy_spawns[i % enemy_spawns.size()]
		var role: String = roster[i]
		var col: Color = P8.PEACH
		var hp := 1
		if role == "brawler":
			col = P8.RED
			hp = 2
		elif role == "sniper":
			col = P8.PINK
			hp = 2
		elif role == "heavy":
			col = P8.YELLOW
			hp = 3
		_tanks.append(_make_tank(i + 1, 2, true, sp.x, sp.y, PI, col, hp, role))

	_rebuild_bfs_from(Vector2(30.0, 128.0))
	show_banner("STAGE %d: %s" % [_stage, ARENA_NAMES[_arena_idx]], 1.4)
	if sfx:
		sfx.play("td_stage", 0.0, -3.5)
	queue_redraw()


func _start_vs_round(arena_num: int) -> void:
	_build_arena(arena_num)
	_tanks.clear()
	_shells.clear()
	_round_timer = 0.0
	_tanks.append(_make_tank(0, 1, false, 30.0, 128.0, 0.0, P8.BLUE, 3))
	_tanks.append(_make_tank(1, 2, false, 290.0, 128.0, PI, P8.RED, 3))
	show_banner("ROUND %d - %s" % [_p1_wins + _p2_wins + 1, ARENA_NAMES[_arena_idx]], 1.2)
	if sfx:
		sfx.play("td_stage", 0.0, -4.0)
	queue_redraw()


func _make_tank(id: int, team: int, is_cpu: bool, x: float, y: float, angle: float, col: Color, hp: int, role: String = "brawler") -> Dictionary:
	return {
		"id": id,
		"team": team,
		"is_cpu": is_cpu,
		"role": role,
		"x": x,
		"y": y,
		"hull_angle": angle,
		"aim_angle": angle,
		"hp": hp,
		"max_hp": hp,
		"invuln": 0.0,
		"fire_cd": 1.10 if is_cpu else 0.0,
		"spin_timer": 0.0,
		"alive": true,
		"col": col,
		"tread": 0.0,
		"strafe_sign": 1.0 if id % 2 == 0 else -1.0,
		"strafe_timer": randf_range(1.2, 2.4),
		"dodge_cd": 0.0,
		"dodge_active": 0.0,
		"dodge_dir": Vector2.ZERO,
	}


func _process(delta: float) -> void:
	step_common_timers(delta)
	_step_particles(delta)

	if _game_over:
		queue_redraw()
		return

	if _in_mode_select:
		_step_mode_select()
		queue_redraw()
		return

	if _vs_winner != "":
		if Input.is_action_just_pressed("arcade_a"):
			start_new_game()
		queue_redraw()
		return

	if _round_timer > 0.0:
		_round_timer -= delta
		for t in _tanks:
			if float(t["spin_timer"]) > 0.0:
				t["hull_angle"] = float(t["hull_angle"]) + 14.0 * delta
				t["aim_angle"] = float(t["aim_angle"]) + 14.0 * delta
		if _round_timer <= 0.0:
			_advance_after_round()
		queue_redraw()
		return

	# Refresh BFS distance field from P1 every 0.22s for smart obstacle-free CPU routing
	if not _two_player and not _tanks.is_empty() and bool(_tanks[0]["alive"]):
		_bfs_timer -= delta
		if _bfs_timer <= 0.0:
			_bfs_timer = 0.22
			_rebuild_bfs_from(Vector2(float(_tanks[0]["x"]), float(_tanks[0]["y"])))

	_step_tanks(delta)
	_step_shells(delta)
	queue_redraw()


func _step_mode_select() -> void:
	var st := ArcadeManager.get_left_stick()
	var stick_move := absf(st.y) > 0.55
	var moved := Input.is_action_just_pressed("arcade_up") or Input.is_action_just_pressed("arcade_down") or (stick_move and not _stick_nav_latched)
	_stick_nav_latched = stick_move
	if moved:
		_mode_cursor = 1 - _mode_cursor
		ArcadeManager.play_ui("move")
	if Input.is_action_just_pressed("arcade_a"):
		ArcadeManager.play_ui("confirm")
		_begin_match()


func _advance_after_round() -> void:
	if _two_player:
		if _p1_wins >= VS_WIN_SCORE:
			_vs_winner = "P1 BLUE WINS!"
			return
		elif _p2_wins >= VS_WIN_SCORE:
			_vs_winner = "P2 RED WINS!"
			return
		_start_vs_round((_p1_wins + _p2_wins) % 3)
	else:
		var p1_alive := false
		var enemies_alive := 0
		for t in _tanks:
			if bool(t["alive"]):
				if int(t["team"]) == 1:
					p1_alive = true
				else:
					enemies_alive += 1
		if not p1_alive:
			if _lives <= 0:
				trigger_game_over(GAME_ID)
			else:
				_start_stage(_stage)
		elif enemies_alive == 0:
			_start_stage(_stage + 1)


func _step_tanks(delta: float) -> void:
	for t in _tanks:
		if float(t["spin_timer"]) > 0.0:
			t["spin_timer"] = maxf(0.0, float(t["spin_timer"]) - delta)
			t["hull_angle"] = float(t["hull_angle"]) + 14.0 * delta
			t["aim_angle"] = float(t["aim_angle"]) + 14.0 * delta
			continue
		if not bool(t["alive"]):
			continue

		if float(t["invuln"]) > 0.0:
			t["invuln"] = maxf(0.0, float(t["invuln"]) - delta)
		if float(t["fire_cd"]) > 0.0:
			t["fire_cd"] = maxf(0.0, float(t["fire_cd"]) - delta)

		var move_v := Vector2.ZERO
		var aim_override := Vector2.ZERO
		var lock_aim := false
		var want_fire := false

		if bool(t["is_cpu"]):
			var ai := _compute_cpu_ai(t, delta)
			move_v = ai["move"]
			aim_override = ai["aim"]
			want_fire = bool(ai["fire"])
		elif int(t["id"]) == 0:
			if _two_player:
				move_v.x = (1.0 if Input.is_physical_key_pressed(KEY_D) else 0.0) - (1.0 if Input.is_physical_key_pressed(KEY_A) else 0.0)
				move_v.y = (1.0 if Input.is_physical_key_pressed(KEY_S) else 0.0) - (1.0 if Input.is_physical_key_pressed(KEY_W) else 0.0)
				lock_aim = Input.is_physical_key_pressed(KEY_X)
				want_fire = Input.is_physical_key_pressed(KEY_SPACE) or Input.is_physical_key_pressed(KEY_Z)
				var pads := Input.get_connected_joypads()
				if pads.size() >= 1:
					var d0 := pads[0]
					var sx := Input.get_joy_axis(d0, JOY_AXIS_LEFT_X)
					var sy := Input.get_joy_axis(d0, JOY_AXIS_LEFT_Y)
					if Vector2(sx, sy).length() > 0.22:
						move_v = Vector2(sx, sy)
					if Input.is_joy_button_pressed(d0, JOY_BUTTON_DPAD_LEFT): move_v.x = -1.0
					elif Input.is_joy_button_pressed(d0, JOY_BUTTON_DPAD_RIGHT): move_v.x = 1.0
					if Input.is_joy_button_pressed(d0, JOY_BUTTON_DPAD_UP): move_v.y = -1.0
					elif Input.is_joy_button_pressed(d0, JOY_BUTTON_DPAD_DOWN): move_v.y = 1.0
					var rx := Input.get_joy_axis(d0, JOY_AXIS_RIGHT_X)
					var ry := Input.get_joy_axis(d0, JOY_AXIS_RIGHT_Y)
					if Vector2(rx, ry).length() > 0.35:
						aim_override = Vector2(rx, ry)
					if Input.is_joy_button_pressed(d0, JOY_BUTTON_B):
						lock_aim = true
					if Input.is_joy_button_pressed(d0, JOY_BUTTON_A):
						want_fire = true
			else:
				# 1P Twin-Stick / WASD+Mouse: L-Stick/WASD drive, R-Stick/Mouse aim, RT/RB/Click/Z fire!
				move_v.x = Input.get_axis("arcade_left", "arcade_right")
				move_v.y = Input.get_axis("arcade_up", "arcade_down")
				var st := ArcadeManager.get_left_stick()
				if st.length() > 0.20:
					move_v = st
				lock_aim = Input.is_action_pressed("arcade_b")
				want_fire = Input.is_action_pressed("arcade_a") or _mouse_fire_queued or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
				_mouse_fire_queued = false

				# Check Right Stick aim + Right Trigger (RT) / Right Bumper (RB) fire on any connected gamepad
				for dev in Input.get_connected_joypads():
					var rs := Vector2(Input.get_joy_axis(dev, JOY_AXIS_RIGHT_X), Input.get_joy_axis(dev, JOY_AXIS_RIGHT_Y))
					if rs.length() > 0.30:
						aim_override = rs
						_mouse_aim_active = false
					if Input.get_joy_axis(dev, JOY_AXIS_TRIGGER_RIGHT) > 0.35 or Input.is_joy_button_pressed(dev, JOY_BUTTON_RIGHT_SHOULDER):
						want_fire = true
				if _mouse_aim_active and aim_override == Vector2.ZERO:
					aim_override = _mouse_aim_pos - Vector2(float(t["x"]), float(t["y"]))
		else:
			# P2 (2P Local): Arrow keys + Enter / Shift (or Pad 1)
			move_v.x = (1.0 if Input.is_physical_key_pressed(KEY_RIGHT) else 0.0) - (1.0 if Input.is_physical_key_pressed(KEY_LEFT) else 0.0)
			move_v.y = (1.0 if Input.is_physical_key_pressed(KEY_DOWN) else 0.0) - (1.0 if Input.is_physical_key_pressed(KEY_UP) else 0.0)
			lock_aim = Input.is_physical_key_pressed(KEY_SHIFT)
			want_fire = Input.is_physical_key_pressed(KEY_ENTER)
			var pads := Input.get_connected_joypads()
			if pads.size() >= 2:
				var d1 := pads[1]
				var sx := Input.get_joy_axis(d1, JOY_AXIS_LEFT_X)
				var sy := Input.get_joy_axis(d1, JOY_AXIS_LEFT_Y)
				if Vector2(sx, sy).length() > 0.22:
					move_v = Vector2(sx, sy)
				if Input.is_joy_button_pressed(d1, JOY_BUTTON_DPAD_LEFT): move_v.x = -1.0
				elif Input.is_joy_button_pressed(d1, JOY_BUTTON_DPAD_RIGHT): move_v.x = 1.0
				if Input.is_joy_button_pressed(d1, JOY_BUTTON_DPAD_UP): move_v.y = -1.0
				elif Input.is_joy_button_pressed(d1, JOY_BUTTON_DPAD_DOWN): move_v.y = 1.0
				var rx := Input.get_joy_axis(d1, JOY_AXIS_RIGHT_X)
				var ry := Input.get_joy_axis(d1, JOY_AXIS_RIGHT_Y)
				if Vector2(rx, ry).length() > 0.35:
					aim_override = Vector2(rx, ry)
				if Input.is_joy_button_pressed(d1, JOY_BUTTON_B):
					lock_aim = true
				if Input.is_joy_button_pressed(d1, JOY_BUTTON_A):
					want_fire = true

		# Apply direct 8-way movement with smooth wall sliding
		var old_x := float(t["x"])
		var old_y := float(t["y"])
		if move_v.length() > 0.12:
			if not bool(t["is_cpu"]):
				mark_acted()
			var dir := move_v.normalized()
			var spd := TANK_SPEED
			if bool(t["is_cpu"]):
				var role := str(t.get("role", "brawler"))
				var role_mult := 0.52 if role == "scout" else (0.50 if role == "heavy" else (0.64 if role == "sniper" else 0.62))
				spd *= minf(0.84, role_mult + float(_stage - 1) * 0.03)
			var step := dir * spd * delta
			var nx := old_x + step.x
			var ny := old_y + step.y
			if not _collides_walls(Vector2(nx, old_y), TANK_RADIUS):
				t["x"] = nx
			if not _collides_walls(Vector2(float(t["x"]), ny), TANK_RADIUS):
				t["y"] = ny
			t["hull_angle"] = lerp_angle(float(t["hull_angle"]), dir.angle(), minf(1.0, delta * 14.0))
			if not lock_aim and aim_override.length() < 0.1:
				t["aim_angle"] = lerp_angle(float(t["aim_angle"]), dir.angle(), minf(1.0, delta * 16.0))
			t["tread"] = float(t["tread"]) + delta * 14.0
		if int(t["id"]) == 0 and delta > 0.0001:
			_p1_vel = Vector2((float(t["x"]) - old_x) / delta, (float(t["y"]) - old_y) / delta)

		if aim_override.length() > 0.1:
			t["aim_angle"] = lerp_angle(float(t["aim_angle"]), aim_override.angle(), minf(1.0, delta * 18.0))

		if want_fire and float(t["fire_cd"]) <= 0.0 and _count_tank_shells(int(t["id"])) < 3:
			_fire_shell(t)


func _compute_cpu_ai(t: Dictionary, delta: float) -> Dictionary:
	var target: Dictionary = {}
	for other in _tanks:
		if int(other["team"]) == 1 and bool(other["alive"]):
			target = other
			break
	if target.is_empty():
		return {"move": Vector2.ZERO, "aim": Vector2.ZERO, "fire": false}

	var tp := Vector2(float(t["x"]), float(t["y"]))
	var pp := Vector2(float(target["x"]), float(target["y"]))
	var to_p := pp - tp
	var dist := to_p.length()
	var role := str(t.get("role", "brawler"))

	# 1. Human-like Shell Dodging (brief 0.28s sidestep with a 1.8s cooldown so follow-up shots land!)
	var dodge_v := Vector2.ZERO
	t["dodge_cd"] = maxf(0.0, float(t.get("dodge_cd", 0.0)) - delta)
	t["dodge_active"] = maxf(0.0, float(t.get("dodge_active", 0.0)) - delta)
	if float(t["dodge_active"]) > 0.0:
		dodge_v = Vector2(t["dodge_dir"])
	elif (role == "brawler" or role == "sniper") and float(t["dodge_cd"]) <= 0.0:
		var dodge_range := 46.0 if role == "sniper" else 36.0
		for s in _shells:
			if int(s["team"]) == int(t["team"]):
				continue
			var sp := Vector2(float(s["x"]), float(s["y"]))
			var sv := Vector2(float(s["vx"]), float(s["vy"]))
			var rel := tp - sp
			if rel.length() < dodge_range and rel.dot(sv) > 0.0:
				var perp := Vector2(-sv.y, sv.x).normalized()
				var side := 1.0 if rel.dot(perp) >= 0.0 else -1.0
				t["dodge_dir"] = perp * side
				t["dodge_active"] = 0.26
				t["dodge_cd"] = 1.6 if role == "sniper" else 2.2
				dodge_v = Vector2(t["dodge_dir"])
				break

	# 2. Role-Based Tactical Movement
	var los := _has_line_of_sight(tp, pp)
	var move_v := Vector2.ZERO
	if dodge_v != Vector2.ZERO:
		move_v = dodge_v
	elif role == "sniper" and los:
		# Pink Sniper keeps distance & strafes cleanly while lining up bank shots!
		t["strafe_timer"] = float(t["strafe_timer"]) - delta
		if float(t["strafe_timer"]) <= 0.0:
			t["strafe_timer"] = randf_range(1.1, 2.0)
			t["strafe_sign"] = -float(t["strafe_sign"])
		var perp := Vector2(-to_p.y, to_p.x).normalized() * float(t["strafe_sign"])
		var retreat := -to_p.normalized() * (0.75 if dist < 120.0 else 0.15)
		move_v = (perp + retreat).normalized()
	elif role == "heavy":
		# Yellow Armored Juggernaut marches relentlessly down BFS paths toward you!
		move_v = to_p.normalized() if (los and dist > 48.0) else _bfs_step_dir(tp)
	elif los and dist < 125.0:
		t["strafe_timer"] = float(t["strafe_timer"]) - delta
		if float(t["strafe_timer"]) <= 0.0:
			t["strafe_timer"] = randf_range(0.9, 1.9)
			t["strafe_sign"] = -float(t["strafe_sign"])
		var perp := Vector2(-to_p.y, to_p.x).normalized() * float(t["strafe_sign"])
		var radial := to_p.normalized() * (-0.30 if dist < 64.0 else 0.30)
		move_v = (perp + radial).normalized()
	else:
		move_v = _bfs_step_dir(tp)

	# 3. Role-Based Lead Aiming & Bank Shots
	var shell_spd := _tank_shell_speed(t)
	var flight_t := clampf(dist / maxf(shell_spd, 1.0), 0.0, 0.85)
	var lead_factor := 0.0
	if role == "brawler":
		lead_factor = 0.45
	elif role == "heavy":
		lead_factor = 0.35
	elif role == "sniper":
		lead_factor = 0.80
	var pred_p := pp + _p1_vel * flight_t * lead_factor
	pred_p.x = clampf(pred_p.x, ARENA_RECT.position.x + 8.0, ARENA_RECT.end.x - 8.0)
	pred_p.y = clampf(pred_p.y, ARENA_RECT.position.y + 8.0, ARENA_RECT.end.y - 8.0)

	var aim_v := (pred_p - tp).normalized() if _has_line_of_sight(tp, pred_p) else to_p.normalized()
	var want_fire := false
	if los:
		want_fire = true
	elif role == "sniper" or role == "brawler":
		var bank_dir := _find_bank_shot_dir(tp, pred_p)
		if bank_dir != Vector2.ZERO:
			aim_v = bank_dir
			want_fire = true

	return {"move": move_v, "aim": aim_v, "fire": want_fire}


func _bfs_step_dir(pos: Vector2) -> Vector2:
	var gx := clampi(int((pos.x - ARENA_RECT.position.x) / CELL), 0, GRID_W - 1)
	var gy := clampi(int((pos.y - ARENA_RECT.position.y) / CELL), 0, GRID_H - 1)
	var best_d := _dist_map[gy * GRID_W + gx]
	var best_dir := Vector2.ZERO
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if dx == 0 and dy == 0:
				continue
			var nx := gx + dx
			var ny := gy + dy
			if nx < 0 or nx >= GRID_W or ny < 0 or ny >= GRID_H:
				continue
			var ni := ny * GRID_W + nx
			if _blocked[ni] == 1:
				continue
			if _dist_map[ni] < best_d:
				best_d = _dist_map[ni]
				best_dir = Vector2(float(dx), float(dy)).normalized()
	return best_dir


func _find_bank_shot_dir(from_p: Vector2, target_p: Vector2) -> Vector2:
	# Test 4 mirrored wall reflections (top, bottom, left, right arena edges) for clever bank shots!
	var mirrors: Array[Vector2] = [
		Vector2(target_p.x, 2.0 * ARENA_RECT.position.y - target_p.y),
		Vector2(target_p.x, 2.0 * ARENA_RECT.end.y - target_p.y),
		Vector2(2.0 * ARENA_RECT.position.x - target_p.x, target_p.y),
		Vector2(2.0 * ARENA_RECT.end.x - target_p.x, target_p.y),
	]
	for mp in mirrors:
		var dir := (mp - from_p).normalized()
		# Quick 1-bounce ray simulation
		var p := from_p + dir * 10.0
		var v := dir * 8.0
		var bounces := 0
		for _step in 36:
			var nx := p.x + v.x
			var ny := p.y + v.y
			if _collides_walls(Vector2(nx, p.y), 2.0):
				v.x = -v.x
				bounces += 1
			else:
				p.x = nx
			if _collides_walls(Vector2(p.x, ny), 2.0):
				v.y = -v.y
				bounces += 1
			else:
				p.y = ny
			if bounces > 1:
				break
			if bounces == 1 and p.distance_to(target_p) < 12.0:
				return dir
	return Vector2.ZERO


func _has_line_of_sight(a: Vector2, b: Vector2) -> bool:
	var steps := 16
	for i in range(1, steps):
		var p := a.lerp(b, float(i) / float(steps))
		for w in _walls:
			if w.has_point(p):
				return false
	return true


func _collides_walls(pos: Vector2, r: float) -> bool:
	if pos.x - r < ARENA_RECT.position.x or pos.x + r > ARENA_RECT.end.x:
		return true
	if pos.y - r < ARENA_RECT.position.y or pos.y + r > ARENA_RECT.end.y:
		return true
	var box := Rect2(pos.x - r, pos.y - r, r * 2.0, r * 2.0)
	for w in _walls:
		if w.intersects(box):
			return true
	return false


func _count_tank_shells(owner_id: int) -> int:
	var n := 0
	for s in _shells:
		if int(s["owner_id"]) == owner_id:
			n += 1
	return n


func _tank_shell_speed(t: Dictionary) -> float:
	if not bool(t["is_cpu"]):
		return SHELL_SPEED
	var role := str(t.get("role", "brawler"))
	var base := 0.64 if role == "scout" else (0.86 if role == "sniper" else (0.76 if role == "heavy" else 0.72))
	return SHELL_SPEED * minf(0.92, base + float(_stage - 1) * 0.03)


func _fire_shell(t: Dictionary) -> void:
	var ang := float(t["aim_angle"])
	var dir := Vector2(cos(ang), sin(ang))
	var muzzle := Vector2(float(t["x"]), float(t["y"])) + dir * (TANK_RADIUS + 4.0)
	var spd := _tank_shell_speed(t)
	_shells.append({
		"owner_id": int(t["id"]),
		"team": int(t["team"]),
		"col": t["col"],
		"x": muzzle.x,
		"y": muzzle.y,
		"vx": dir.x * spd,
		"vy": dir.y * spd,
		"bounces": 0,
	})
	if bool(t["is_cpu"]):
		var role := str(t.get("role", "brawler"))
		var base_cd := 1.75 if role == "scout" else (1.55 if role == "sniper" else (1.15 if role == "heavy" else 1.40))
		t["fire_cd"] = maxf(0.85, base_cd - float(_stage - 1) * 0.08)
	else:
		t["fire_cd"] = 0.24
	_spawn_burst(muzzle, [P8.WHITE, P8.YELLOW], 4, 42.0, 0.14)
	if sfx:
		sfx.play("td_fire", 0.0, -6.5)


func _step_shells(delta: float) -> void:
	for i in range(_shells.size() - 1, -1, -1):
		var s: Dictionary = _shells[i]
		if bool(s.get("dead", false)):
			continue
		var x := float(s["x"])
		var y := float(s["y"])
		var vx := float(s["vx"])
		var vy := float(s["vy"])
		var bounced := false

		var nx := x + vx * delta
		if _collides_walls(Vector2(nx, y), 2.0):
			vx = -vx
			bounced = true
		else:
			x = nx

		var ny := y + vy * delta
		if _collides_walls(Vector2(x, ny), 2.0):
			vy = -vy
			bounced = true
		else:
			y = ny

		if bounced:
			var b := int(s["bounces"]) + 1
			if b > MAX_BOUNCES:
				_spawn_burst(Vector2(x, y), [P8.YELLOW, P8.ORANGE], 5, 36.0, 0.18)
				s["dead"] = true
				continue
			s["bounces"] = b
			_spawn_burst(Vector2(x, y), [P8.WHITE, P8.YELLOW], 4, 34.0, 0.14)
			if sfx:
				sfx.play("td_bounce", 0.0, -9.0)

		s["x"] = x
		s["y"] = y
		s["vx"] = vx
		s["vy"] = vy

		var hit_tank := false
		for t in _tanks:
			if not bool(t["alive"]) or float(t["spin_timer"]) > 0.0 or float(t["invuln"]) > 0.0:
				continue
			if int(t["team"]) == int(s["team"]):
				continue
			if Vector2(x, y).distance_to(Vector2(float(t["x"]), float(t["y"]))) <= TANK_RADIUS + 2.5:
				_hit_tank(t, int(s["bounces"]))
				hit_tank = true
				break
		if hit_tank:
			s["dead"] = true
			continue

		# Mid-air shell-vs-shell clashing (opposing shells cancel in a spark burst!)
		for j in range(i - 1, -1, -1):
			var o: Dictionary = _shells[j]
			if bool(o.get("dead", false)):
				continue
			if int(o["team"]) != int(s["team"]) and Vector2(x, y).distance_to(Vector2(float(o["x"]), float(o["y"]))) <= 6.0:
				_spawn_burst(Vector2(x, y), [P8.WHITE, P8.YELLOW, P8.ORANGE], 8, 48.0, 0.22)
				if sfx:
					sfx.play("td_bounce", 0.0, -6.0)
				s["dead"] = true
				o["dead"] = true
				break

	for i in range(_shells.size() - 1, -1, -1):
		if bool(_shells[i].get("dead", false)):
			_shells.remove_at(i)


func _hit_tank(t: Dictionary, bounces: int) -> void:
	var pos := Vector2(float(t["x"]), float(t["y"]))
	var hp := int(t["hp"]) - 1
	t["hp"] = hp
	if hp > 0:
		t["invuln"] = 0.75 if not bool(t["is_cpu"]) else 0.15
		_shake = 0.35
		_spawn_burst(pos, [P8.WHITE, P8.YELLOW, P8.BLUE], 10, 56.0, 0.25)
		if sfx:
			sfx.play("td_armor", 0.0, -3.5)
		rumble(0.25, 0.35, 0.10)
		return

	t["alive"] = false
	t["spin_timer"] = 0.95
	_shake = 0.80
	_spawn_burst(pos, [P8.WHITE, P8.YELLOW, P8.ORANGE, P8.RED], 22, 74.0, 0.52)
	if sfx:
		sfx.play("td_hit", 0.0, -2.5)
	rumble(0.45, 0.70, 0.25)

	if _two_player:
		if int(t["team"]) == 2:
			_p1_wins += 1
			_spawn_popup(pos, "P1 SCORES!", P8.BLUE)
		else:
			_p2_wins += 1
			_spawn_popup(pos, "P2 SCORES!", P8.RED)
		_round_timer = 1.25
	else:
		if int(t["team"]) == 2:
			var pts := 250 + (150 if bounces > 0 else 0)
			add_score(pts)
			var txt := "BANK +%d!" % pts if bounces > 0 else "+%d" % pts
			_spawn_popup(pos, txt, P8.YELLOW if bounces > 0 else P8.WHITE)
			var left := 0
			for other in _tanks:
				if int(other["team"]) == 2 and bool(other["alive"]):
					left += 1
			if left == 0:
				_round_timer = 1.35
				show_banner("ARENA CLEAR!", 1.2)
		else:
			_lives -= 1
			_round_timer = 1.35
			show_banner("TANK DESTROYED!", 1.2)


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

	draw_rect(ARENA_RECT, P8.DARK_GREEN, true)
	draw_rect(Rect2(ARENA_RECT.position - Vector2(2, 2), ARENA_RECT.size + Vector2(4, 4)), P8.ORANGE, false, 2.0)

	for w in _walls:
		draw_rect(w, P8.BROWN, true)
		draw_rect(Rect2(w.position.x, w.position.y, w.size.x, 2), P8.ORANGE, true)
		draw_rect(Rect2(w.position.x, w.position.y, 2, w.size.y), P8.ORANGE, true)
		draw_rect(Rect2(w.position.x, w.end.y - 1, w.size.x, 1), P8.BLACK, true)

	for s in _shells:
		var sx := floorf(float(s["x"]))
		var sy := floorf(float(s["y"]))
		var b := int(s["bounces"])
		var scol: Color = s.get("col", P8.YELLOW)
		# Color identifies owner tank; size shrinks per bounce (5x5 -> 4x4 -> 3x3)
		var sz := 5.0 if b == 0 else (4.0 if b == 1 else 3.0)
		var half := floorf(sz * 0.5)
		draw_rect(Rect2(sx - half, sy - half, sz, sz), scol, true)
		var core := maxf(1.0, sz - 2.0)
		var chalf := floorf(core * 0.5)
		draw_rect(Rect2(sx - chalf, sy - chalf, core, core), P8.WHITE, true)

	for t in _tanks:
		if bool(t["alive"]) or float(t["spin_timer"]) > 0.0:
			_draw_tank(t)

	# Subtle 5x5 pixel reticle when aiming with mouse in 1P
	if _mouse_aim_active and not _two_player and not _in_mode_select and not _game_over:
		var mx := floorf(_mouse_aim_pos.x)
		var my := floorf(_mouse_aim_pos.y)
		draw_rect(Rect2(mx - 3, my, 2, 1), P8.YELLOW, true)
		draw_rect(Rect2(mx + 2, my, 2, 1), P8.YELLOW, true)
		draw_rect(Rect2(mx, my - 3, 1, 2), P8.YELLOW, true)
		draw_rect(Rect2(mx, my + 2, 1, 2), P8.YELLOW, true)

	for s in _sparks:
		var sp: Vector2 = s["pos"]
		var sz := 2.0 if float(s["age"]) < float(s["life"]) * 0.5 else 1.0
		draw_rect(Rect2(floorf(sp.x), floorf(sp.y), sz, sz), s["col"], true)
	for pop in _popups:
		var pp: Vector2 = pop["pos"]
		draw_string(SILKSCREEN, Vector2(floorf(pp.x - 36.0), floorf(pp.y)), str(pop["text"]), HORIZONTAL_ALIGNMENT_CENTER, 72.0, 8, pop["col"])

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_draw_hud()
	draw_boxed_banner(106.0, P8.YELLOW, P8.WHITE)

	if _in_mode_select:
		_draw_mode_selector()
	elif _vs_winner != "":
		var wbox := Rect2(56, 86, 208, 48)
		draw_rect(wbox, P8.BLACK, true)
		draw_rect(wbox, P8.YELLOW, false, 1.0)
		draw_string(SILKSCREEN, Vector2(56, 106), _vs_winner, HORIZONTAL_ALIGNMENT_CENTER, 208.0, 16, P8.YELLOW)
		draw_string(SILKSCREEN, Vector2(56, 124), "PRESS Z / A TO PLAY AGAIN", HORIZONTAL_ALIGNMENT_CENTER, 208.0, 8, P8.WHITE)


func _draw_tank(t: Dictionary) -> void:
	var pos := Vector2(floorf(float(t["x"])), floorf(float(t["y"])))
	var inv_blink := float(t["invuln"]) > 0.0 and int(_anim_time * 18.0) % 2 == 0
	var spin_blink := float(t["spin_timer"]) > 0.0 and int(_anim_time * 18.0) % 2 == 0
	var col: Color = P8.WHITE if (inv_blink or spin_blink) else t["col"]

	# 1. Hull & animated treads
	draw_set_transform(pos, float(t["hull_angle"]), Vector2.ONE)
	draw_rect(Rect2(-6, -6, 12, 3), P8.BLACK, true)
	draw_rect(Rect2(-6, 3, 12, 3), P8.BLACK, true)
	var tread_off := int(float(t["tread"])) % 3
	for k in range(-5 + tread_off, 5, 3):
		draw_rect(Rect2(k, -6, 1, 2), P8.DARK_GRAY, true)
		draw_rect(Rect2(k, 4, 1, 2), P8.DARK_GRAY, true)
	draw_rect(Rect2(-5, -4, 10, 8), col, true)

	# 2. Independent rotating turret & cannon barrel!
	draw_set_transform(pos, float(t["aim_angle"]), Vector2.ONE)
	draw_rect(Rect2(-3, -2, 6, 4), P8.WHITE, true)
	draw_rect(Rect2(-2, -1, 4, 2), col, true)
	draw_rect(Rect2(2, -1, 8, 2), col, true)
	draw_rect(Rect2(8, -1, 2, 2), P8.WHITE, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 3. Tiny crisp shield pips above damaged multi-HP tanks
	var hp := int(t["hp"])
	var max_hp := int(t["max_hp"])
	if bool(t["alive"]) and max_hp > 1:
		var total_w := float(max_hp * 4 - 1)
		var sx := pos.x - total_w * 0.5
		for i in max_hp:
			var pcol: Color = P8.GREEN if i < hp else P8.DARK_GRAY
			draw_rect(Rect2(floorf(sx + float(i) * 4.0), pos.y - 10.0, 3, 2), pcol, true)


func _draw_hud() -> void:
	draw_rect(Rect2(0, 0, 320, 22), P8.BLACK, true)
	if _two_player:
		draw_string(SILKSCREEN, Vector2(10, 14), "P1 BLUE: %d" % _p1_wins, HORIZONTAL_ALIGNMENT_LEFT, 100.0, 8, P8.BLUE)
		draw_string(SILKSCREEN, Vector2(110, 14), "FIRST TO %d" % VS_WIN_SCORE, HORIZONTAL_ALIGNMENT_CENTER, 100.0, 8, P8.YELLOW)
		draw_string(SILKSCREEN, Vector2(210, 14), "P2 RED: %d" % _p2_wins, HORIZONTAL_ALIGNMENT_RIGHT, 100.0, 8, P8.RED)
	else:
		draw_string(SILKSCREEN, Vector2(6, 14), "SCORE %06d" % _score, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, P8.WHITE)
		draw_string(SILKSCREEN, Vector2(102, 14), "HI %06d" % _best, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, P8.INDIGO)
		draw_string(SILKSCREEN, Vector2(180, 14), "TANKS %d" % maxi(_lives, 0), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, P8.BLUE)
		draw_string(SILKSCREEN, Vector2(244, 14), "STAGE %02d" % _stage, HORIZONTAL_ALIGNMENT_RIGHT, 70.0, 8, P8.YELLOW)


func _draw_mode_selector() -> void:
	var box := Rect2(44, 58, 232, 118)
	draw_rect(box, P8.BLACK, true)
	draw_rect(box, P8.YELLOW, false, 2.0)
	draw_string(SILKSCREEN, Vector2(44, 78), "TANK DUEL", HORIZONTAL_ALIGNMENT_CENTER, 232.0, 16, P8.YELLOW)
	draw_string(SILKSCREEN, Vector2(44, 92), "SELECT MODE", HORIZONTAL_ALIGNMENT_CENTER, 232.0, 8, P8.LIGHT_GRAY)

	var opts := [
		["1P ARCADE (VS CPU)", "8-WAY DRIVE • MOUSE/STICK AIM"],
		["2P LOCAL VERSUS", "WASD+SPC / ARROWS+ENT / 2 PADS"],
	]
	for i in 2:
		var ry := 104.0 + float(i) * 32.0
		var sel := _mode_cursor == i
		var row := Rect2(58, ry, 204, 26)
		draw_rect(row, P8.DARK_BLUE if sel else P8.BLACK, true)
		draw_rect(row, P8.YELLOW if sel else P8.DARK_GRAY, false, 1.0)
		draw_string(SILKSCREEN, Vector2(58, ry + 11), opts[i][0], HORIZONTAL_ALIGNMENT_CENTER, 204.0, 8, P8.YELLOW if sel else P8.WHITE)
		draw_string(SILKSCREEN, Vector2(58, ry + 21), opts[i][1], HORIZONTAL_ALIGNMENT_CENTER, 204.0, 8, P8.LIGHT_GRAY if sel else P8.DARK_GRAY)
