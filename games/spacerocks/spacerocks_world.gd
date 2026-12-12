extends Node2D
## 320x240 PICO-8 Asteroids world running inside the LowResViewport.

signal game_over_triggered(score: int, best: int, rank: int)
signal player_acted

const P8 := preload("res://shared/pico8.gd")
const SILKSCREEN_FONT := preload("res://shared/fonts/Silkscreen-Regular.ttf")
const BULLET_SCENE := preload("res://games/spacerocks/bullet.tscn")
const ASTEROID_SCENE := preload("res://games/spacerocks/rock.tscn")
const UFO_SCRIPT := preload("res://games/spacerocks/ufo.gd")
const PIXEL_BURST_SCRIPT := preload("res://shared/pixel_burst.gd")
const GAME_ID := "spacerocks"
const EXTRA_LIFE_STEP := 5000
const VIEW_SIZE := Vector2(320.0, 240.0)

@onready var camera: Camera2D = $Camera2D
@onready var ship: Area2D = $Ship
@onready var asteroids_layer: Node2D = $AsteroidsLayer
@onready var bullets_layer: Node2D = $BulletsLayer
@onready var fx_layer: Node2D = $FxLayer
@onready var hud_draw: Node2D = $HudOverlay

var sfx: Node
var score := 0
var best_score := 0
var lives := 3
var wave := 0
var banner_text := ""
var banner_color: Color = P8.BLUE
var _banner_timer := 0.0
var _next_extra_life := EXTRA_LIFE_STEP
var _asteroids_remaining := 0
var _game_over := false
var _shake_trauma := 0.0
var _active_ufo: Area2D = null
var _ufo_timer := 16.0
var _ufo_shots: Array[Dictionary] = []
var _popups: Array[Dictionary] = []
var _beat_timer := 0.0
var _beat_toggle := false
var _wave_elapsed := 0.0
var _thrust_sfx_timer := 0.0


func _ready() -> void:
	best_score = ArcadeManager.get_best_score(GAME_ID)
	ship.fired.connect(_on_ship_fired)
	ship.hit_by_asteroid.connect(_on_ship_hit)
	ship.hyperspaced.connect(_on_ship_hyperspaced)
	ship.player_acted.connect(func() -> void: player_acted.emit())
	hud_draw.draw.connect(_draw_hud)


func start_new_game() -> void:
	for layer in [asteroids_layer, bullets_layer, fx_layer]:
		for child in layer.get_children():
			child.queue_free()

	score = 0
	best_score = ArcadeManager.get_best_score(GAME_ID)
	lives = 3
	wave = 0
	_next_extra_life = EXTRA_LIFE_STEP
	_asteroids_remaining = 0
	_game_over = false
	_shake_trauma = 0.0
	_banner_timer = 0.0
	if is_instance_valid(_active_ufo):
		_active_ufo.queue_free()
	_active_ufo = null
	_ufo_timer = randf_range(14.0, 20.0)
	_ufo_shots.clear()
	_popups.clear()
	_beat_timer = 0.5
	_beat_toggle = false
	_wave_elapsed = 0.0
	_thrust_sfx_timer = 0.0

	ship.respawn(VIEW_SIZE * 0.5, 2.2)
	_start_next_wave()
	hud_draw.queue_redraw()


func _process(delta: float) -> void:
	var base_center := VIEW_SIZE * 0.5
	if _shake_trauma > 0.0:
		_shake_trauma = maxf(0.0, _shake_trauma - delta * 2.5)
		var strength := _shake_trauma * _shake_trauma * 5.0
		camera.position = base_center + Vector2(
			floorf(randf_range(-strength, strength)),
			floorf(randf_range(-strength, strength))
		)
	else:
		camera.position = base_center

	if _banner_timer > 0.0:
		_banner_timer = maxf(0.0, _banner_timer - delta)
		hud_draw.queue_redraw()

	_update_ufo_and_shots(delta)

	# A-Minor 2-note accelerating heartbeat (A2 <-> G2) + low A1 ship thrust rumble
	if not _game_over and ship.alive:
		_wave_elapsed += delta
		_beat_timer -= delta
		if _beat_timer <= 0.0:
			var tempo := maxf(0.24, 0.78 - _wave_elapsed * 0.012 - float(wave - 1) * 0.04)
			_beat_timer = tempo
			if sfx:
				sfx.play("ast_beat_0" if _beat_toggle else "ast_beat_1", 0.0, -4.0)
			_beat_toggle = not _beat_toggle

		if ship._is_thrusting:
			_thrust_sfx_timer -= delta
			if _thrust_sfx_timer <= 0.0:
				_thrust_sfx_timer = 0.095
				if sfx:
					sfx.play("ast_thrust", 0.03, -4.0)
		else:
			_thrust_sfx_timer = 0.0


func debug_jump_stage(delta: int) -> void:
	for a in asteroids_layer.get_children():
		a.queue_free()
	_asteroids_remaining = 0
	wave = maxi(0, wave + delta - 1)
	_start_next_wave()


func _start_next_wave() -> void:
	wave += 1
	_wave_elapsed = 0.0
	_show_banner("WAVE %d" % wave, P8.BLUE)

	var count := mini(3 + wave, 11)
	var speed_scale := 1.0 + (wave - 1) * 0.08
	var safe_pos := ship.position if ship.alive else VIEW_SIZE * 0.5

	for i in count:
		var spawn_pos := _pick_safe_spawn(safe_pos, 72.0)
		_spawn_asteroid(spawn_pos, 0, speed_scale)
	hud_draw.queue_redraw()


func _pick_safe_spawn(avoid: Vector2, min_dist: float) -> Vector2:
	for _attempt in 25:
		var edge := randi() % 4
		var p := Vector2.ZERO
		match edge:
			0: p = Vector2(randf() * VIEW_SIZE.x, randf_range(0.0, 20.0))
			1: p = Vector2(randf() * VIEW_SIZE.x, randf_range(VIEW_SIZE.y - 20.0, VIEW_SIZE.y))
			2: p = Vector2(randf_range(0.0, 20.0), randf() * VIEW_SIZE.y)
			_: p = Vector2(randf_range(VIEW_SIZE.x - 20.0, VIEW_SIZE.x), randf() * VIEW_SIZE.y)
		if p.distance_to(avoid) >= min_dist:
			return p
	return Vector2(16.0, 16.0)


func _spawn_asteroid(pos: Vector2, size_tier: int, speed_scale: float) -> void:
	var asteroid := ASTEROID_SCENE.instantiate()
	asteroid.setup(pos, size_tier, speed_scale)
	asteroid.destroyed.connect(_on_asteroid_destroyed)
	asteroids_layer.call_deferred("add_child", asteroid)
	_asteroids_remaining += 1


func _on_ship_fired(pos: Vector2, direction: Vector2, ship_velocity: Vector2) -> void:
	var bullet := BULLET_SCENE.instantiate()
	bullet.setup(pos, direction, ship_velocity)
	bullets_layer.add_child(bullet)
	if sfx:
		sfx.play("ast_laser", 0.0, -2.0)
	_rumble(0.18, 0.0, 0.05)


func _on_ship_hyperspaced(old_pos: Vector2, new_pos: Vector2) -> void:
	_spawn_burst(old_pos, [P8.WHITE, P8.BLUE, P8.DARK_BLUE], 10, 55.0, 0.30)
	_spawn_burst(new_pos, [P8.WHITE, P8.PINK, P8.DARK_PURPLE], 12, 65.0, 0.35)
	if sfx:
		sfx.play("ast_hyperspace", 0.0)


func _on_asteroid_destroyed(pos: Vector2, asteroid_size: int, points: int, _color: Color) -> void:
	_asteroids_remaining = maxi(0, _asteroids_remaining - 1)
	score += points
	best_score = maxi(best_score, score)

	if score >= _next_extra_life:
		_next_extra_life += EXTRA_LIFE_STEP
		lives += 1
		if sfx:
			sfx.play("ast_extra_life", 0.0, 1.0)
		_show_banner("EXTRA LIFE!", P8.GREEN)

	match asteroid_size:
		0:
			if sfx: sfx.play("ast_rock_lg", 0.02)
			_add_trauma(0.45)
			_rumble(0.35, 0.45, 0.16)
			_spawn_burst(pos, [P8.WHITE, P8.BLUE, P8.INDIGO, P8.DARK_BLUE], 14, 72.0, 0.42)
			_split_asteroid(pos, 1)
		1:
			if sfx: sfx.play("ast_rock_md", 0.02)
			_add_trauma(0.30)
			_rumble(0.25, 0.25, 0.11)
			_spawn_burst(pos, [P8.WHITE, P8.PINK, P8.RED, P8.DARK_PURPLE], 10, 62.0, 0.34)
			_split_asteroid(pos, 2)
		_:
			if sfx: sfx.play("ast_rock_sm", 0.02)
			_add_trauma(0.18)
			_rumble(0.20, 0.10, 0.07)
			_spawn_burst(pos, [P8.WHITE, P8.YELLOW, P8.ORANGE, P8.RED], 8, 55.0, 0.28)

	hud_draw.queue_redraw()

	if _asteroids_remaining == 0 and not _game_over:
		if sfx:
			sfx.play("ast_wave_clear", 0.0)
		get_tree().create_timer(1.3).timeout.connect(func() -> void:
			if not _game_over and _asteroids_remaining == 0:
				_start_next_wave()
		)


func _split_asteroid(pos: Vector2, next_size: int) -> void:
	var speed_scale := 1.0 + (wave - 1) * 0.08
	for i in 2:
		var jitter := Vector2.from_angle(randf() * TAU) * 5.0
		_spawn_asteroid(pos + jitter, next_size, speed_scale)


func _on_ship_hit() -> void:
	if not ship.alive or _game_over:
		return
	var death_pos := ship.position
	ship.destroy()
	lives -= 1
	hud_draw.queue_redraw()
	_add_trauma(0.85)
	_rumble(0.65, 0.85, 0.42)
	if sfx:
		sfx.play("ship_explode", 0.04, 2.0)
	_spawn_burst(death_pos, [P8.WHITE, P8.YELLOW, P8.ORANGE, P8.RED], 20, 88.0, 0.55)
	_spawn_burst(death_pos, [P8.WHITE, P8.BLUE, P8.DARK_BLUE], 12, 62.0, 0.45)

	if lives <= 0:
		_game_over = true
		var rank := ArcadeManager.record_score(GAME_ID, score)
		best_score = ArcadeManager.get_best_score(GAME_ID)
		hud_draw.queue_redraw()
		game_over_triggered.emit(score, best_score, rank)
	else:
		get_tree().create_timer(1.4).timeout.connect(func() -> void:
			if not _game_over:
				ship.respawn(VIEW_SIZE * 0.5, 2.8)
		)


func _spawn_burst(pos: Vector2, ramp: Array[Color], count: int, speed: float, duration: float) -> void:
	var fx: Node2D = PIXEL_BURST_SCRIPT.new()
	fx.setup(pos, ramp, count, speed, duration)
	fx_layer.add_child(fx)


func _add_trauma(amount: float) -> void:
	_shake_trauma = minf(1.0, _shake_trauma + amount)


func _rumble(weak: float, strong: float, duration: float) -> void:
	if Input.get_connected_joypads().size() > 0:
		Input.start_joy_vibration(0, weak, strong, duration)


func _show_banner(text: String, color: Color) -> void:
	banner_text = text
	banner_color = color
	_banner_timer = 1.4
	hud_draw.queue_redraw()


func _update_ufo_and_shots(delta: float) -> void:
	var dirty := false

	# Update floating score popups (+200 / +1000)
	for i in range(_popups.size() - 1, -1, -1):
		_popups[i]["age"] = float(_popups[i]["age"]) + delta
		_popups[i]["pos"] = Vector2(_popups[i]["pos"]) + Vector2(0, -14.0 * delta)
		dirty = true
		if float(_popups[i]["age"]) >= 0.85:
			_popups.remove_at(i)

	# Update UFO enemy shots
	for i in range(_ufo_shots.size() - 1, -1, -1):
		var s: Dictionary = _ufo_shots[i]
		s["age"] = float(s["age"]) + delta
		var p: Vector2 = Vector2(s["pos"]) + Vector2(s["vel"]) * delta
		if p.x < 0.0: p.x += VIEW_SIZE.x
		elif p.x > VIEW_SIZE.x: p.x -= VIEW_SIZE.x
		if p.y < 0.0: p.y += VIEW_SIZE.y
		elif p.y > VIEW_SIZE.y: p.y -= VIEW_SIZE.y
		s["pos"] = p
		dirty = true

		if float(s["age"]) >= 1.35:
			_ufo_shots.remove_at(i)
			continue
		if ship.alive and ship._invuln_timer <= 0.0 and p.distance_to(ship.position) <= 5.5:
			_ufo_shots.remove_at(i)
			_on_ship_hit()
			continue

	# Spawn UFO periodically (slightly faster if player stalls with 1-2 rocks left)
	if not _game_over and not is_instance_valid(_active_ufo):
		var rate := 1.6 if _asteroids_remaining <= 2 else 1.0
		_ufo_timer -= delta * rate
		if _ufo_timer <= 0.0:
			_spawn_ufo()

	if dirty:
		hud_draw.queue_redraw()


func _spawn_ufo() -> void:
	var ufo: Area2D = UFO_SCRIPT.new()
	var is_small := (wave >= 2 and randf() < 0.45) or score >= 4000
	ufo.setup(1 if is_small else 0, ship)
	ufo.destroyed.connect(_on_ufo_destroyed)
	ufo.fired.connect(_on_ufo_fired)
	ufo.escaped.connect(_on_ufo_escaped)
	asteroids_layer.add_child(ufo)
	_active_ufo = ufo
	if sfx:
		sfx.play("ast_hyperspace", 0.0, -5.0)


func _on_ufo_fired(pos: Vector2, vel: Vector2) -> void:
	if _game_over:
		return
	_ufo_shots.append({"pos": pos, "vel": vel, "age": 0.0})
	if sfx:
		sfx.play("ast_ufo_laser", 0.0, -5.0)


func _on_ufo_destroyed(pos: Vector2, points: int, is_small: bool) -> void:
	_active_ufo = null
	_ufo_timer = randf_range(14.0, 22.0)
	score += points
	best_score = maxi(best_score, score)
	if score >= _next_extra_life:
		_next_extra_life += EXTRA_LIFE_STEP
		lives += 1
		if sfx:
			sfx.play("ast_extra_life", 0.0, 1.0)
		_show_banner("EXTRA LIFE!", P8.GREEN)
	_popups.append({"pos": pos, "text": "+%d" % points, "age": 0.0})
	var ramp: Array[Color]
	if is_small:
		ramp = [P8.WHITE, P8.PINK, P8.RED, P8.DARK_PURPLE]
	else:
		ramp = [P8.WHITE, P8.YELLOW, P8.ORANGE, P8.RED]
	_spawn_burst(pos, ramp, 16, 78.0, 0.45)
	_add_trauma(0.55)
	_rumble(0.45, 0.55, 0.20)
	if sfx:
		sfx.play("ast_rock_lg", 0.04, 1.0)
	hud_draw.queue_redraw()


func _on_ufo_escaped() -> void:
	_active_ufo = null
	_ufo_timer = randf_range(13.0, 20.0)


func _draw_hud() -> void:
	# UFO enemy plasma bolts (vivid pulsing green diamond — distinct from player's pink laser) + bonus popups
	for s in _ufo_shots:
		var sp: Vector2 = s["pos"]
		var sx := floorf(sp.x)
		var sy := floorf(sp.y)
		var pulse := int(floorf(float(s["age"]) * 18.0)) % 2 == 0
		var outer_col := P8.GREEN
		var core_col := P8.WHITE if pulse else P8.YELLOW
		hud_draw.draw_rect(Rect2(sx - 2, sy, 5, 1), outer_col, true)
		hud_draw.draw_rect(Rect2(sx, sy - 2, 1, 5), outer_col, true)
		hud_draw.draw_rect(Rect2(sx - 1, sy - 1, 3, 3), outer_col, true)
		hud_draw.draw_rect(Rect2(sx, sy, 1, 1), core_col, true)
	for pop in _popups:
		var pp: Vector2 = pop["pos"]
		hud_draw.draw_string(SILKSCREEN_FONT, Vector2(floorf(pp.x - 20), floorf(pp.y)), str(pop["text"]), HORIZONTAL_ALIGNMENT_CENTER, 40.0, 8, P8.YELLOW)

	hud_draw.draw_string(SILKSCREEN_FONT, Vector2(8, 14), "SCORE %06d" % score, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, P8.WHITE)
	hud_draw.draw_string(SILKSCREEN_FONT, Vector2(8, 24), "HI    %06d" % best_score, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, P8.INDIGO)
	hud_draw.draw_string(SILKSCREEN_FONT, Vector2(262, 14), "WAVE %d" % maxi(wave, 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, P8.BLUE)

	# Mini PICO-8 ships for remaining lives
	for i in maxi(lives, 0):
		var o := Vector2(12 + i * 10, 34)
		var pts := PackedVector2Array([
			o + Vector2(0, -4),
			o + Vector2(3, 3),
			o + Vector2(0, 1),
			o + Vector2(-3, 3),
			o + Vector2(0, -4),
		])
		hud_draw.draw_polyline(pts, P8.BLUE, 1.0, false)

	# Discrete flashing wave banner (no alpha!)
	if _banner_timer > 0.0:
		if _banner_timer > 0.4 or int(_banner_timer * 14.0) % 2 == 0:
			hud_draw.draw_string(SILKSCREEN_FONT, Vector2(0, 102), banner_text, HORIZONTAL_ALIGNMENT_CENTER, 320.0, 16, banner_color)
