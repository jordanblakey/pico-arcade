extends Node2D

const BULLET_SCENE := preload("res://games/asteroids/bullet.tscn")
const ASTEROID_SCENE := preload("res://games/asteroids/asteroid.tscn")
const FX_BURST_SCRIPT := preload("res://games/asteroids/fx_burst.gd")
const BEST_SCORE_PATH := "user://asteroids_best.cfg"
const EXTRA_LIFE_STEP := 5000

@onready var camera: Camera2D = $Camera2D
@onready var ship: Area2D = $Ship
@onready var asteroids_layer: Node2D = $AsteroidsLayer
@onready var bullets_layer: Node2D = $BulletsLayer
@onready var fx_layer: Node2D = $FxLayer
@onready var sfx: Node = $RetroSFX

@onready var score_label: Label = $HUD/Margin/TopBar/LeftBox/ScoreLabel
@onready var best_label: Label = $HUD/Margin/TopBar/LeftBox/BestLabel
@onready var lives_display: Control = $HUD/Margin/TopBar/LeftBox/LivesDisplay
@onready var wave_label: Label = $HUD/Margin/TopBar/WaveLabel
@onready var banner_label: Label = $HUD/BannerLabel
@onready var controls_label: Label = $HUD/ControlsLabel
@onready var game_over_box: VBoxContainer = $HUD/GameOverCenter/GameOverBox
@onready var final_score_label: Label = $HUD/GameOverCenter/GameOverBox/FinalScoreLabel

var score := 0
var best_score := 0
var lives := 3
var wave := 0
var _next_extra_life := EXTRA_LIFE_STEP
var _asteroids_remaining := 0
var _game_over := false
var _shake_trauma := 0.0
var _banner_tween: Tween
var _controls_faded := false


func _ready() -> void:
	randomize()
	_load_best_score()
	ship.fired.connect(_on_ship_fired)
	ship.hit_by_asteroid.connect(_on_ship_hit)
	ship.hyperspaced.connect(_on_ship_hyperspaced)
	ship.player_acted.connect(_on_player_acted)
	_start_new_game()


func _process(delta: float) -> void:
	var vp := get_viewport_rect().size
	var base_center := vp * 0.5
	if _shake_trauma > 0.0:
		_shake_trauma = maxf(0.0, _shake_trauma - delta * 2.4)
		var strength := _shake_trauma * _shake_trauma * 16.0
		camera.position = base_center + Vector2(
			randf_range(-strength, strength),
			randf_range(-strength, strength)
		)
	else:
		camera.position = base_center


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.35):
		controls_label.text = "L-STICK / D-PAD ROTATE   •   RT / D-PAD UP THRUST   •   A / RB FIRE   •   B / LB HYPERSPACE   •   START HUB"
	elif event is InputEventKey and event.pressed:
		controls_label.text = "A/D or LEFT/RIGHT ROTATE   •   W/UP THRUST   •   SPACE / CLICK FIRE   •   SHIFT HYPERSPACE   •   ESC HUB"

	if _game_over:
		if event is InputEventKey and event.pressed and not event.echo:
			if event.physical_keycode == KEY_SPACE or event.physical_keycode == KEY_R or event.physical_keycode == KEY_ENTER:
				_start_new_game()
		elif event is InputEventJoypadButton and event.pressed:
			if event.button_index == JOY_BUTTON_A or event.button_index == JOY_BUTTON_X:
				_start_new_game()


func _start_new_game() -> void:
	for child in asteroids_layer.get_children():
		child.queue_free()
	for child in bullets_layer.get_children():
		child.queue_free()
	for child in fx_layer.get_children():
		child.queue_free()

	score = 0
	lives = 3
	wave = 0
	_next_extra_life = EXTRA_LIFE_STEP
	_asteroids_remaining = 0
	_game_over = false
	_shake_trauma = 0.0
	game_over_box.visible = false

	_update_hud()
	ship.respawn(get_viewport_rect().size * 0.5, 2.2)
	_start_next_wave()


func _start_next_wave() -> void:
	wave += 1
	_update_hud()
	_show_banner("WAVE %d" % wave, Color(0.22, 0.96, 1.0))

	var count := mini(3 + wave, 11)
	var speed_scale := 1.0 + (wave - 1) * 0.08
	var vp := get_viewport_rect().size
	var safe_pos := ship.position if ship.alive else vp * 0.5

	for i in count:
		var spawn_pos := _pick_safe_spawn(vp, safe_pos, 210.0)
		_spawn_asteroid(spawn_pos, 0, speed_scale)  # 0 == Size.LARGE


func _pick_safe_spawn(vp: Vector2, avoid: Vector2, min_dist: float) -> Vector2:
	for _attempt in 25:
		var edge := randi() % 4
		var p := Vector2.ZERO
		match edge:
			0: p = Vector2(randf() * vp.x, randf_range(0.0, 50.0))
			1: p = Vector2(randf() * vp.x, randf_range(vp.y - 50.0, vp.y))
			2: p = Vector2(randf_range(0.0, 50.0), randf() * vp.y)
			_: p = Vector2(randf_range(vp.x - 50.0, vp.x), randf() * vp.y)
		if p.distance_to(avoid) >= min_dist:
			return p
	return Vector2(40.0, 40.0)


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
	sfx.play("laser", 0.08, -2.0)
	_rumble(0.18, 0.0, 0.05)


func _on_ship_hyperspaced(old_pos: Vector2, new_pos: Vector2) -> void:
	_spawn_burst(old_pos, Color(0.22, 0.96, 1.0), 14, 180.0, 36.0, 0.35)
	_spawn_burst(new_pos, Color(1.0, 0.35, 0.88), 16, 200.0, 44.0, 0.42)
	sfx.play("hyperspace", 0.05)


func _on_asteroid_destroyed(pos: Vector2, asteroid_size: int, points: int, color: Color) -> void:
	_asteroids_remaining = maxi(0, _asteroids_remaining - 1)
	score += points
	if score > best_score:
		best_score = score
		_save_best_score()

	if score >= _next_extra_life:
		_next_extra_life += EXTRA_LIFE_STEP
		lives += 1
		sfx.play("extra_life", 0.02, 1.0)
		_show_banner("EXTRA LIFE!", Color(0.45, 1.0, 0.55))

	_update_hud()

	# Audio, screen shake, rumble, and particle burst scaled by rock size
	match asteroid_size:
		0:  # LARGE -> split into 2 MEDIUM
			sfx.play("explosion_large", 0.08)
			_add_trauma(0.42)
			_rumble(0.35, 0.45, 0.16)
			_spawn_burst(pos, color, 20, 230.0, 60.0, 0.58)
			_split_asteroid(pos, 1)
		1:  # MEDIUM -> split into 2 SMALL
			sfx.play("explosion_medium", 0.10)
			_add_trauma(0.28)
			_rumble(0.25, 0.25, 0.11)
			_spawn_burst(pos, color, 14, 200.0, 40.0, 0.45)
			_split_asteroid(pos, 2)
		_:  # SMALL -> boom!
			sfx.play("explosion_small", 0.12)
			_add_trauma(0.18)
			_rumble(0.20, 0.10, 0.07)
			_spawn_burst(pos, color, 10, 175.0, 28.0, 0.35)

	if _asteroids_remaining == 0 and not _game_over:
		sfx.play("wave_clear", 0.02)
		get_tree().create_timer(1.3).timeout.connect(func() -> void:
			if not _game_over and _asteroids_remaining == 0:
				_start_next_wave()
		)


func _split_asteroid(pos: Vector2, next_size: int) -> void:
	var speed_scale := 1.0 + (wave - 1) * 0.08
	for i in 2:
		var jitter := Vector2.from_angle(randf() * TAU) * 12.0
		_spawn_asteroid(pos + jitter, next_size, speed_scale)


func _on_ship_hit() -> void:
	if not ship.alive or _game_over:
		return
	var death_pos := ship.position
	ship.destroy()
	lives -= 1
	_update_hud()
	_add_trauma(0.85)
	_rumble(0.65, 0.85, 0.42)
	sfx.play("ship_explode", 0.04, 2.0)
	_spawn_burst(death_pos, Color(0.22, 0.96, 1.0), 28, 300.0, 82.0, 0.78)
	_spawn_burst(death_pos, Color(1.0, 0.62, 0.2), 18, 220.0, 50.0, 0.6)

	if lives <= 0:
		_trigger_game_over()
	else:
		get_tree().create_timer(1.4).timeout.connect(func() -> void:
			if not _game_over:
				ship.respawn(get_viewport_rect().size * 0.5, 2.8)
		)


func _trigger_game_over() -> void:
	_game_over = true
	final_score_label.text = "SCORE  %06d    •    BEST  %06d" % [score, best_score]
	game_over_box.visible = true


func _spawn_burst(pos: Vector2, color: Color, count: int, speed: float, ring_r: float, duration: float) -> void:
	var fx: Node2D = FX_BURST_SCRIPT.new()
	fx.setup(pos, color, count, speed, ring_r, duration)
	fx_layer.add_child(fx)


func _add_trauma(amount: float) -> void:
	_shake_trauma = minf(1.0, _shake_trauma + amount)


func _rumble(weak: float, strong: float, duration: float) -> void:
	if Input.get_connected_joypads().size() > 0:
		Input.start_joy_vibration(0, weak, strong, duration)


func _update_hud() -> void:
	score_label.text = "SCORE  %06d" % score
	best_label.text = "BEST   %06d" % best_score
	wave_label.text = "WAVE %d" % maxi(wave, 1)
	lives_display.lives = lives


func _show_banner(text: String, color: Color) -> void:
	if _banner_tween and _banner_tween.is_valid():
		_banner_tween.kill()
	banner_label.text = text
	banner_label.modulate = Color(color.r, color.g, color.b, 0.0)
	banner_label.visible = true
	_banner_tween = create_tween()
	_banner_tween.tween_property(banner_label, "modulate:a", 1.0, 0.18)
	_banner_tween.tween_interval(1.0)
	_banner_tween.tween_property(banner_label, "modulate:a", 0.0, 0.45)


func _on_player_acted() -> void:
	if _controls_faded:
		return
	_controls_faded = true
	var t := create_tween()
	t.tween_interval(3.0)
	t.tween_property(controls_label, "modulate:a", 0.22, 1.5)


func _load_best_score() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(BEST_SCORE_PATH) == OK:
		best_score = int(cfg.get_value("asteroids", "best_score", 0))


func _save_best_score() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("asteroids", "best_score", best_score)
	cfg.save(BEST_SCORE_PATH)
