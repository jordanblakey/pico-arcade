extends Node2D
## True 320x240 (4:3) Snake locked strictly to the PICO-8 16-color palette — zero alpha, zero gradients.

signal hud_changed(score: int, best: int, length: int, boosting: bool)
signal game_over_triggered(score: int, best: int, rank: int)
signal player_acted

const SILKSCREEN_FONT := preload("res://shared/fonts/Silkscreen-Regular.ttf")
const GAME_ID := "slither"

# Authentic PICO-8 16-color subset (100% opaque, zero alpha blending)
const P8_BLACK := Color("#000000")
const P8_DARK_BLUE := Color("#1d2b53")
const P8_DARK_PURPLE := Color("#7e2553")
const P8_DARK_GREEN := Color("#008751")
const P8_DARK_GRAY := Color("#5f574f")
const P8_LIGHT_GRAY := Color("#c2c3c7")
const P8_WHITE := Color("#fff1e8")
const P8_RED := Color("#ff004d")
const P8_ORANGE := Color("#ffa300")
const P8_YELLOW := Color("#ffec27")
const P8_GREEN := Color("#00e436")
const P8_BLUE := Color("#29adff")
const P8_PINK := Color("#ff77a8")

const CELL := 8
const COLS := 36       # 36 * 8 = 288 px wide
const ROWS := 24       # 24 * 8 = 192 px tall
const ORIGIN := Vector2(16, 36)  # Centered inside 320x240 with top HUD strip

const BASE_TICK := 0.135
const MIN_TICK := 0.068
const BOOST_MULT := 0.55
const BASE_HUNGER_SEC := 2.5
const HUNGER_PER_SEGMENT_SEC := 0.08
const NORMAL_HUNGER_MULT := 0.5
const BOOST_HUNGER_MULT := 0.9
const CRITICAL_HUNGER_SEC := 1.0
const HUNGER_WARN_INTERVAL := 0.6

var sfx: Node

var _snake: Array[Vector2i] = []
var _dir := Vector2i.RIGHT
var _input_queue: Array[Vector2i] = []
var _apple := Vector2i.ZERO
var _gold_apple := Vector2i(-1, -1)
var _gold_timer := 0.0
var _tick_accum := 0.0
var _frame_timer := 0.0
var _score := 0
var _best := 0
var _boosting := false
var _hunger_sec := 0.0
var _hunger_warn_timer := 0.0
var _ff_player: AudioStreamPlayer = null
var _alive := true
var _dying := false
var _death_pop_timer := 0.0
var _death_pop_interval := 0.045
var _death_finish_timer := 0.0
var _acted := false
var _stick_dir := Vector2i.ZERO
var _sparks: Array[Dictionary] = []  # Zero-alpha palette-stepped pixel sparks
var _audio_ready := false
var _eat_note_idx := 0


func _init_audio() -> void:
	if _audio_ready or sfx == null:
		return
	_audio_ready = true
	# Self-contained F Lydian (F, G, A, B, C, D, E, F) Pico-POKEY bank
	var s4 := RetroSFX.build_scale(349.23, RetroSFX.SCALE_LYDIAN)
	var s5 := RetroSFX.build_scale(698.46, RetroSFX.SCALE_LYDIAN)
	# Subtle directional turn plucks (F4, A4, B4 #4, C5)
	sfx.add_arpeggio("sl_turn_down", [s4[0]], 0.032, 0.16, "pulse25")
	sfx.add_arpeggio("sl_turn_left", [s4[2]], 0.032, 0.16, "pulse25")
	sfx.add_arpeggio("sl_turn_right", [s4[3]], 0.032, 0.16, "pulse25")
	sfx.add_arpeggio("sl_turn_up", [s4[4]], 0.032, 0.16, "pulse25")
	# Ascending F Lydian apple chimes
	for i in s5.size():
		sfx.add_arpeggio("sl_eat_%d" % i, [s5[i]], 0.075, 0.30, "pulse25")
	# Sparkling F Lydian Golden Apple fanfare & descending death sigh
	sfx.add_arpeggio("sl_gold", [s5[0], s5[2], s5[3], s5[4], s5[6], s5[7]], 0.055, 0.30, "pulse25")
	sfx.add_arpeggio("sl_hunger_warn", [s5[0], s5[0]], 0.055, 0.20, "square")
	sfx.add_arpeggio("sl_pop", [s5[0]], 0.025, 0.16, "pulse25")
	sfx.add_arpeggio("sl_die", [s4[4], s4[3], s4[2], s4[1], s4[0], 174.61], 0.075, 0.30, "square")


func start_new_game() -> void:
	_init_audio()
	_eat_note_idx = 0
	_sparks.clear()
	_best = ArcadeManager.get_best_score(GAME_ID)
	_score = 0
	_alive = true
	_dying = false
	_death_pop_timer = 0.0
	_death_finish_timer = 0.0
	_dir = Vector2i.RIGHT
	_input_queue.clear()
	_tick_accum = 0.0
	_gold_apple = Vector2i(-1, -1)
	_gold_timer = 0.0

	var start := Vector2i(floori(COLS * 0.5), floori(ROWS * 0.5))
	_snake = [start, start + Vector2i(-1, 0), start + Vector2i(-2, 0), start + Vector2i(-3, 0)]
	_hunger_sec = _max_hunger_sec()
	_hunger_warn_timer = 0.0
	_spawn_apple()
	hud_changed.emit(_score, _best, _snake.size(), false)
	queue_redraw()


func handle_input(event: InputEvent) -> void:
	if not _alive:
		return

	if event.is_action_pressed("arcade_up"):
		_queue_dir(Vector2i.UP)
	elif event.is_action_pressed("arcade_down"):
		_queue_dir(Vector2i.DOWN)
	elif event.is_action_pressed("arcade_left"):
		_queue_dir(Vector2i.LEFT)
	elif event.is_action_pressed("arcade_right"):
		_queue_dir(Vector2i.RIGHT)
	elif event is InputEventJoypadMotion and (event.axis == JOY_AXIS_LEFT_X or event.axis == JOY_AXIS_LEFT_Y):
		var st := ArcadeManager.get_left_stick()
		var sx := st.x
		var sy := st.y
		var d := Vector2i.ZERO
		if absf(sx) > 0.5 or absf(sy) > 0.5:
			if absf(sx) > absf(sy):
				d = Vector2i.LEFT if sx < 0.0 else Vector2i.RIGHT
			else:
				d = Vector2i.UP if sy < 0.0 else Vector2i.DOWN
		if d != Vector2i.ZERO and d != _stick_dir:
			_queue_dir(d)
		if (absf(sx) < 0.3 and absf(sy) < 0.3) or d != Vector2i.ZERO:
			_stick_dir = d


func _queue_dir(next_dir: Vector2i) -> void:
	var ref_dir := _input_queue[_input_queue.size() - 1] if _input_queue.size() > 0 else _dir
	if next_dir == ref_dir or next_dir == -ref_dir:
		return
	if _input_queue.size() < 2:
		_input_queue.append(next_dir)
	if not _acted:
		_acted = true
		player_acted.emit()


func _process(delta: float) -> void:
	_frame_timer += delta
	_update_sparks(delta)

	if not _alive:
		_boosting = false
		if _ff_player != null and _ff_player.playing:
			_ff_player.stop()
		if _dying:
			if not _snake.is_empty():
				_death_pop_timer += delta
				while _death_pop_timer >= _death_pop_interval and not _snake.is_empty():
					_death_pop_timer -= _death_pop_interval
					var seg: Vector2i = _snake.pop_back()
					if _snake.is_empty():
						_spawn_pixel_burst(_cell_center(seg), [P8_WHITE, P8_GREEN, P8_DARK_GREEN, P8_DARK_BLUE], 18, 78.0, 0.45)
					else:
						_spawn_pixel_burst(_cell_center(seg), [P8_WHITE, P8_GREEN, P8_DARK_GREEN], 6, 48.0, 0.24)
					if sfx:
						sfx.play("sl_pop", 0.0, -5.0)
			else:
				_death_finish_timer += delta
				if _death_finish_timer >= 0.16:
					_dying = false
					var rank := ArcadeManager.record_score(GAME_ID, _score)
					_best = ArcadeManager.get_best_score(GAME_ID)
					hud_changed.emit(_score, _best, 0, false)
					game_over_triggered.emit(_score, _best, rank)
		queue_redraw()
		return

	if _gold_apple.x >= 0:
		_gold_timer -= delta
		if _gold_timer <= 0.0:
			_gold_apple = Vector2i(-1, -1)

	var boosting := (Input.is_action_pressed("arcade_a") or Input.is_action_pressed("arcade_b")) and _hunger_sec > 0.0
	_boosting = boosting
	_hunger_warn_timer = maxf(0.0, _hunger_warn_timer - delta)
	_hunger_sec = maxf(0.0, _hunger_sec - delta * (BOOST_HUNGER_MULT if boosting else NORMAL_HUNGER_MULT))
	if _hunger_sec <= 0.0:
		_die()
		return
	if _hunger_sec <= CRITICAL_HUNGER_SEC and _hunger_warn_timer <= 0.0:
		if sfx:
			sfx.play("sl_hunger_warn", 0.0, -4.0)
		_hunger_warn_timer = HUNGER_WARN_INTERVAL
	if _ff_player == null and sfx != null:
		_ff_player = AudioStreamPlayer.new()
		_ff_player.volume_db = -17.0
		add_child(_ff_player)
		# F Lydian tape-deck fast-forward whir (matches Blastman's shared FF feel!)
		_ff_player.stream = sfx.make_music_loop([698.46, 523.25, 880.00, 523.25], [], 0.032, 0.14)
	if _ff_player != null:
		if boosting and not _ff_player.playing:
			_ff_player.play()
		elif not boosting and _ff_player.playing:
			_ff_player.stop()
	var base := maxf(MIN_TICK, BASE_TICK - float(_snake.size() - 4) * 0.0022)
	var step_time := base * (BOOST_MULT if boosting else 1.0)

	_tick_accum += delta
	while _tick_accum >= step_time and _alive:
		_tick_accum -= step_time
		_step_snake(boosting)

	queue_redraw()


func _step_snake(boosting: bool) -> void:
	if _input_queue.size() > 0:
		var next_d: Vector2i = _input_queue.pop_front()
		if next_d != _dir:
			_dir = next_d
			if sfx:
				var tn := "sl_turn_up" if _dir == Vector2i.UP else ("sl_turn_down" if _dir == Vector2i.DOWN else ("sl_turn_left" if _dir == Vector2i.LEFT else "sl_turn_right"))
				sfx.play(tn, 0.0, -7.0)

	var next_head := _snake[0] + _dir

	# Wall collision
	if next_head.x < 0 or next_head.x >= COLS or next_head.y < 0 or next_head.y >= ROWS:
		_die()
		return

	var ate_apple := next_head == _apple
	var ate_gold := _gold_apple.x >= 0 and next_head == _gold_apple
	var growing := ate_apple or ate_gold

	# Self collision (tail vacates unless growing)
	var check_len := _snake.size() if growing else _snake.size() - 1
	for i in check_len:
		if _snake[i] == next_head:
			_die()
			return

	_snake.push_front(next_head)
	if not growing:
		_snake.pop_back()

	if ate_apple:
		_score += 10
		_hunger_sec = _max_hunger_sec()
		_best = maxi(_best, _score)
		_spawn_pixel_burst(_cell_center(_apple), [P8_WHITE, P8_YELLOW, P8_ORANGE, P8_RED], 8, 52.0, 0.28)
		if sfx:
			sfx.play("sl_eat_%d" % _eat_note_idx, 0.0, -1.0)
			_eat_note_idx = (_eat_note_idx + 1) % 8
		_rumble(0.18, 0.0, 0.05)
		_spawn_apple()
		if _gold_apple.x < 0 and randf() < 0.22:
			_spawn_gold_apple()

	if ate_gold:
		_score += 50
		_hunger_sec = _max_hunger_sec()
		_best = maxi(_best, _score)
		_spawn_pixel_burst(_cell_center(_gold_apple), [P8_WHITE, P8_YELLOW, P8_ORANGE, P8_DARK_PURPLE], 14, 72.0, 0.36)
		_gold_apple = Vector2i(-1, -1)
		if sfx:
			sfx.play("sl_gold", 0.0, -1.0)
		_rumble(0.30, 0.25, 0.10)

	hud_changed.emit(_score, _best, _snake.size(), boosting)


func _max_hunger_sec() -> float:
	return BASE_HUNGER_SEC + float(_snake.size()) * HUNGER_PER_SEGMENT_SEC


func _die() -> void:
	if not _alive or _dying:
		return
	_alive = false
	_dying = true
	_death_pop_timer = 0.0
	_death_finish_timer = 0.0
	_death_pop_interval = clampf(0.45 / maxf(1.0, float(_snake.size())), 0.018, 0.055)
	if sfx:
		sfx.play("sl_die", 0.0, 0.0)
	_rumble(0.60, 0.75, 0.35)
	hud_changed.emit(_score, _best, _snake.size(), false)


func _spawn_pixel_burst(pos: Vector2, ramp: Array[Color], count: int, max_spd: float, duration: float) -> void:
	for i in count:
		var angle := (float(i) / float(count)) * TAU + randf_range(-0.25, 0.25)
		var spd := randf_range(max_spd * 0.35, max_spd)
		_sparks.append({
			"pos": pos,
			"vel": Vector2.from_angle(angle) * spd,
			"age": 0.0,
			"dur": duration * randf_range(0.75, 1.15),
			"ramp": ramp,
		})


func _update_sparks(delta: float) -> void:
	for i in range(_sparks.size() - 1, -1, -1):
		var s: Dictionary = _sparks[i]
		s["age"] = float(s["age"]) + delta
		if float(s["age"]) >= float(s["dur"]):
			_sparks.remove_at(i)
		else:
			s["pos"] = Vector2(s["pos"]) + Vector2(s["vel"]) * delta
			s["vel"] = Vector2(s["vel"]) * pow(0.22, delta)


func _spawn_apple() -> void:
	_apple = _pick_empty_cell()


func _spawn_gold_apple() -> void:
	var c := _pick_empty_cell()
	if c != _apple:
		_gold_apple = c
		_gold_timer = 6.0


func _pick_empty_cell() -> Vector2i:
	for _attempt in 200:
		var p := Vector2i(randi() % COLS, randi() % ROWS)
		if not _snake.has(p) and p != _apple and p != _gold_apple:
			return p
	for y in ROWS:
		for x in COLS:
			var p := Vector2i(x, y)
			if not _snake.has(p) and p != _apple and p != _gold_apple:
				return p
	return Vector2i.ZERO


func _cell_center(cell: Vector2i) -> Vector2:
	return ORIGIN + Vector2(cell.x * CELL + CELL * 0.5, cell.y * CELL + CELL * 0.5)


func _rumble(weak: float, strong: float, duration: float) -> void:
	if Input.get_connected_joypads().size() > 0:
		Input.start_joy_vibration(0, weak, strong, duration)


func _draw() -> void:
	# 320x240 PICO-8 solid background
	draw_rect(Rect2(0, 0, 320, 240), P8_BLACK, true)

	# 2-color PICO-8 checkerboard playfield (Black + Dark Blue)
	var board_rect := Rect2(ORIGIN, Vector2(COLS * CELL, ROWS * CELL))
	draw_rect(board_rect, P8_BLACK, true)
	for y in ROWS:
		for x in COLS:
			if (x + y) % 2 == 0:
				draw_rect(Rect2(ORIGIN.x + x * CELL, ORIGIN.y + y * CELL, CELL, CELL), P8_DARK_BLUE, true)

	# Solid 1px PICO-8 Sky Blue playfield border
	draw_rect(board_rect.grow(1.0), P8_BLUE, false, 1.0)

	# Regular Apple (strict PICO-8 Red + White shine + Green stem, subtle 2-frame bob)
	var ap := ORIGIN + Vector2(_apple.x * CELL, _apple.y * CELL)
	var bob := 1 if int(_frame_timer * 4.0) % 2 == 0 else 0
	draw_rect(Rect2(ap.x + 1, ap.y + 2 - bob, 6, 5), P8_RED, true)
	draw_rect(Rect2(ap.x + 2, ap.y + 2 - bob, 1, 2), P8_WHITE, true)
	draw_rect(Rect2(ap.x + 3, ap.y + 1 - bob, 2, 1), P8_GREEN, true)

	# Bonus Golden Apple (strict PICO-8 Yellow / Orange alternating flash — zero alpha!)
	if _gold_apple.x >= 0:
		if _gold_timer > 1.8 or int(_frame_timer * 14.0) % 2 == 0:
			var gp := ORIGIN + Vector2(_gold_apple.x * CELL, _gold_apple.y * CELL)
			var g_col := P8_YELLOW if int(_frame_timer * 8.0) % 2 == 0 else P8_ORANGE
			draw_rect(Rect2(gp.x + 1, gp.y + 1, 6, 6), g_col, true)
			draw_rect(Rect2(gp.x + 2, gp.y + 2, 2, 2), P8_WHITE, true)

	# Snake body: strict 2-tone PICO-8 Greens (zero gradient!)
	for i in range(_snake.size() - 1, -1, -1):
		var seg := _snake[i]
		var sp := ORIGIN + Vector2(seg.x * CELL, seg.y * CELL)
		if i == 0:
			# Bright Green head + Dark Green 1px chin shadow + Black pixel eyes
			draw_rect(Rect2(sp.x + 1, sp.y + 1, 6, 6), P8_GREEN, true)
			if _dir == Vector2i.RIGHT:
				draw_rect(Rect2(sp.x + 5, sp.y + 2, 1, 1), P8_BLACK, true)
				draw_rect(Rect2(sp.x + 5, sp.y + 5, 1, 1), P8_BLACK, true)
			elif _dir == Vector2i.LEFT:
				draw_rect(Rect2(sp.x + 2, sp.y + 2, 1, 1), P8_BLACK, true)
				draw_rect(Rect2(sp.x + 2, sp.y + 5, 1, 1), P8_BLACK, true)
			elif _dir == Vector2i.UP:
				draw_rect(Rect2(sp.x + 2, sp.y + 2, 1, 1), P8_BLACK, true)
				draw_rect(Rect2(sp.x + 5, sp.y + 2, 1, 1), P8_BLACK, true)
			else:
				draw_rect(Rect2(sp.x + 2, sp.y + 5, 1, 1), P8_BLACK, true)
				draw_rect(Rect2(sp.x + 5, sp.y + 5, 1, 1), P8_BLACK, true)
		else:
			# Alternating solid Green / Dark Green segments (classic 8-bit banded look)
			var body_col := P8_GREEN if i % 2 == 1 else P8_DARK_GREEN
			draw_rect(Rect2(sp.x + 1, sp.y + 1, 6, 6), body_col, true)

	# Zero-alpha palette-stepped pixel sparks (step through PICO-8 ramp + shrink 2x2 -> 1x1)
	for s in _sparks:
		var t := clampf(float(s["age"]) / float(s["dur"]), 0.0, 0.999)
		var ramp: Array[Color] = s["ramp"]
		var col: Color = ramp[int(t * ramp.size())]
		var sz := 2 if t < 0.55 else 1
		var p: Vector2 = s["pos"]
		draw_rect(Rect2(floorf(p.x), floorf(p.y), sz, sz), col, true)

	# Top 320x240 HUD in Silkscreen at exact native 8px bitmap size (zero fractional scaling!)
	draw_string(SILKSCREEN_FONT, Vector2(16, 22), "SCORE %06d" % _score, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, P8_WHITE)
	draw_string(SILKSCREEN_FONT, Vector2(130, 22), "HI %06d" % _best, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, P8_BLUE)
	draw_string(SILKSCREEN_FONT, Vector2(212, 22), "HUNGER", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, P8_YELLOW)
	var hunger_width := 28.0 * clampf(_hunger_sec / _max_hunger_sec(), 0.0, 1.0)
	draw_rect(Rect2(264, 16, 28, 6), P8_DARK_GRAY, true)
	draw_rect(Rect2(264, 16, hunger_width, 6), P8_YELLOW if _hunger_sec > 0.5 else P8_RED, true)
	draw_string(SILKSCREEN_FONT, Vector2(296, 22), "%02d" % _snake.size(), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, P8_GREEN)

	# Shared 2px rainbow Fast-Forward / Turbo screen frame (consistent with Blastman!)
	if _boosting:
		var rainbow: Array[Color] = [P8_RED, P8_ORANGE, P8_YELLOW, P8_GREEN, P8_BLUE, P8_PINK]
		var fcol: Color = rainbow[int(_frame_timer * 18.0) % rainbow.size()]
		draw_rect(Rect2(0, 0, 320, 2), fcol, true)
		draw_rect(Rect2(0, 238, 320, 2), fcol, true)
		draw_rect(Rect2(0, 0, 2, 240), fcol, true)
		draw_rect(Rect2(318, 0, 2, 240), fcol, true)
