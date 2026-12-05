extends Node2D

const BRICK_SCRIPT := preload("res://games/breakout/brick.gd")
const BALL_SCRIPT := preload("res://games/breakout/ball.gd")
const POWERUP_SCRIPT := preload("res://games/breakout/powerup.gd")
const FX_BURST_SCRIPT := preload("res://shared/fx_burst.gd")
const GAME_ID := "breakout"

const ROW_COLORS := [
	Color(1.0, 0.32, 0.42),   # Red
	Color(1.0, 0.56, 0.22),   # Orange
	Color(1.0, 0.84, 0.25),   # Gold
	Color(0.35, 0.96, 0.52),  # Green
	Color(0.22, 0.92, 1.0),   # Cyan
	Color(0.76, 0.56, 1.0),   # Violet
]
const ROW_POINTS := [60, 50, 40, 30, 20, 10]

@onready var camera: Camera2D = $Camera2D
@onready var paddle: CharacterBody2D = $Paddle
@onready var bricks_layer: Node2D = $BricksLayer
@onready var balls_layer: Node2D = $BallsLayer
@onready var powerups_layer: Node2D = $PowerupsLayer
@onready var fx_layer: Node2D = $FxLayer
@onready var sfx: Node = $RetroSFX

@onready var score_label: Label = $HUD/Margin/TopBar/LeftBox/ScoreLabel
@onready var best_label: Label = $HUD/Margin/TopBar/LeftBox/BestLabel
@onready var lives_label: Label = $HUD/Margin/TopBar/LeftBox/LivesLabel
@onready var combo_label: Label = $HUD/Margin/TopBar/ComboLabel
@onready var stage_label: Label = $HUD/Margin/TopBar/StageLabel
@onready var banner_label: Label = $HUD/BannerLabel
@onready var controls_label: Label = $HUD/ControlsLabel
@onready var game_over_box: VBoxContainer = $HUD/GameOverCenter/GameOverBox
@onready var final_score_label: Label = $HUD/GameOverCenter/GameOverBox/FinalScoreLabel

var score := 0
var best_score := 0
var lives := 3
var stage := 0
var combo := 0
var _bricks_remaining := 0
var _game_over := false
var _shake_trauma := 0.0
var _banner_tween: Tween
var _controls_faded := false


func get_controls_help() -> Array:
	return [
		["ARROWS / D-PAD", "Move Paddle Left / Right"],
		["Z  /  A", "Launch Ball"],
		["X  /  B", "Hold for Speed Boost"],
	]


func _ready() -> void:
	randomize()
	best_score = ArcadeManager.get_best_score(GAME_ID)
	paddle.moved.connect(_on_player_acted)
	_build_walls()
	_start_new_game()


func _process(delta: float) -> void:
	var vp := get_viewport_rect().size
	var base_center := vp * 0.5
	if _shake_trauma > 0.0:
		_shake_trauma = maxf(0.0, _shake_trauma - delta * 2.6)
		var strength := _shake_trauma * _shake_trauma * 14.0
		camera.position = base_center + Vector2(
			randf_range(-strength, strength),
			randf_range(-strength, strength)
		)
	else:
		camera.position = base_center

	# Keep any unlaunched ball glued cleanly on top of the paddle
	for b in balls_layer.get_children():
		if b.stuck_to_paddle:
			b.position = paddle.position + Vector2(0, -18.0)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.35):
		controls_label.text = "D-PAD / STICK: MOVE   •   A: LAUNCH   •   B: BOOST   •   START: PAUSE"
	elif event is InputEventKey and event.pressed:
		controls_label.text = "ARROWS: MOVE   •   Z: LAUNCH   •   X: BOOST   •   ESC: PAUSE"

	if _game_over:
		if event.is_action_pressed("arcade_a") or (event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_R):
			_start_new_game()
		return

	if event.is_action_pressed("arcade_a") or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		for b in balls_layer.get_children():
			if b.stuck_to_paddle:
				var aim := randf_range(-0.32, 0.32)
				b.launch(aim, 470.0 + (stage - 1) * 24.0)
				sfx.play("laser", 0.05, -2.0)
				_on_player_acted()


func _build_walls() -> void:
	var vp := get_viewport_rect().size
	var specs := [
		[Vector2(vp.x * 0.5, -10.0), Vector2(vp.x + 40.0, 20.0)],
		[Vector2(-10.0, vp.y * 0.5), Vector2(20.0, vp.y + 40.0)],
		[Vector2(vp.x + 10.0, vp.y * 0.5), Vector2(20.0, vp.y + 40.0)],
	]
	for spec in specs:
		var wall := StaticBody2D.new()
		wall.collision_layer = 4
		wall.collision_mask = 0
		wall.position = spec[0]
		var shape := RectangleShape2D.new()
		shape.size = spec[1]
		var col := CollisionShape2D.new()
		col.shape = shape
		wall.add_child(col)
		add_child(wall)


func _start_new_game() -> void:
	for layer in [bricks_layer, balls_layer, powerups_layer, fx_layer]:
		for child in layer.get_children():
			child.queue_free()

	score = 0
	lives = 3
	stage = 0
	combo = 0
	_bricks_remaining = 0
	_game_over = false
	_shake_trauma = 0.0
	game_over_box.visible = false

	paddle.reset_paddle(Vector2(576.0, 598.0))
	_update_hud()
	_start_next_stage()


func _start_next_stage() -> void:
	for layer in [bricks_layer, balls_layer, powerups_layer]:
		for child in layer.get_children():
			child.queue_free()

	stage += 1
	combo = 0
	_bricks_remaining = 0
	paddle.reset_paddle(Vector2(576.0, 598.0))
	_build_stage_bricks(stage)
	_spawn_ball(true)
	_update_hud()
	_show_banner("STAGE %d" % stage, Color(0.22, 0.96, 1.0))


func _build_stage_bricks(stage_num: int) -> void:
	var cols := 12
	var rows := 6
	var brick_w := 80.0
	var brick_h := 24.0
	var gap_x := 8.0
	var gap_y := 8.0
	var total_w := cols * brick_w + (cols - 1) * gap_x
	var start_x := (1152.0 - total_w) * 0.5 + brick_w * 0.5
	var start_y := 102.0
	var pattern := (stage_num - 1) % 5

	for r in rows:
		for c in cols:
			if not _pattern_has_brick(pattern, r, c, rows, cols):
				continue
			var pos := Vector2(start_x + c * (brick_w + gap_x), start_y + r * (brick_h + gap_y))
			var col: Color = ROW_COLORS[r % ROW_COLORS.size()]
			var pts: int = ROW_POINTS[r % ROW_POINTS.size()]
			var hp := 1
			if stage_num >= 2 and r == 0:
				hp = 2
				pts = 100
			elif stage_num >= 4 and r == 1 and (c % 2 == 0):
				hp = 2
				pts = 80
			_spawn_brick(pos, Vector2(brick_w, brick_h), col, pts, hp)


func _pattern_has_brick(pattern: int, r: int, c: int, rows: int, cols: int) -> bool:
	match pattern:
		0:  # Classic full Atari rainbow wall
			return true
		1:  # Diamond / pyramid fortress
			var dist := absf(float(c) - float(cols - 1) * 0.5)
			return dist <= float(r) + 2.5
		2:  # Twin towers with power corridors
			return c != 3 and c != 8
		3:  # Neon checkerboard
			return (r + c) % 2 == 0 or r == 0
		_:  # Core fortress
			return r == 0 or r == rows - 1 or c == 0 or c == cols - 1 or (r >= 2 and r <= 3 and c >= 4 and c <= 7)


func _spawn_brick(pos: Vector2, b_size: Vector2, col: Color, pts: int, hp: int) -> void:
	var brick: StaticBody2D = BRICK_SCRIPT.new()
	brick.collision_layer = 4
	brick.collision_mask = 0
	brick.setup(pos, b_size, col, pts, hp)
	brick.broken.connect(_on_brick_broken)
	brick.damaged.connect(_on_brick_damaged)
	bricks_layer.add_child(brick)
	_bricks_remaining += 1


func _spawn_ball(glued: bool = false, pos: Vector2 = Vector2.ZERO, angle: float = 0.0) -> void:
	var ball: CharacterBody2D = BALL_SCRIPT.new()
	ball.current_speed = 470.0 + (stage - 1) * 24.0
	ball.stuck_to_paddle = glued
	ball.position = paddle.position + Vector2(0, -18.0) if glued else pos
	ball.hit_paddle.connect(_on_ball_hit_paddle)
	ball.hit_wall.connect(_on_ball_hit_wall)
	ball.lost.connect(_on_ball_lost)
	balls_layer.call_deferred("add_child", ball)
	if not glued:
		ball.call_deferred("launch", angle, ball.current_speed)


func _on_ball_hit_paddle() -> void:
	combo = 0
	_update_hud()
	sfx.play("laser", 0.04, -5.0)
	_rumble(0.14, 0.0, 0.04)


func _on_ball_hit_wall() -> void:
	sfx.play("explosion_small", 0.15, -9.0)


func _on_brick_damaged(pos: Vector2, _color: Color) -> void:
	sfx.play("explosion_small", 0.05, -3.0)
	_spawn_burst(pos, Color(1, 1, 1), 6, 130.0, 20.0, 0.25)
	_add_trauma(0.14)
	_rumble(0.18, 0.10, 0.05)


func _on_brick_broken(pos: Vector2, points: int, color: Color) -> void:
	_bricks_remaining = maxi(0, _bricks_remaining - 1)
	combo += 1
	var mult := mini(combo, 8)
	score += points * mult
	best_score = maxi(best_score, score)
	_update_hud()

	var pitch_boost := minf(combo * 0.06, 0.55)
	sfx.play("explosion_small", 0.03, -2.0 + pitch_boost)
	_spawn_burst(pos, color, 12, 185.0, 32.0, 0.36)
	_add_trauma(0.16)
	_rumble(0.22, 0.12, 0.06)

	# Chance to drop a neon power-up
	if randf() < 0.17:
		_spawn_powerup(pos)

	if _bricks_remaining == 0 and not _game_over:
		sfx.play("wave_clear", 0.02)
		_show_banner("STAGE CLEAR!", Color(0.45, 1.0, 0.55))
		get_tree().create_timer(1.4).timeout.connect(func() -> void:
			if not _game_over and _bricks_remaining == 0:
				_start_next_stage()
		)


func _spawn_powerup(pos: Vector2) -> void:
	var roll := randf()
	var kind := 0  # WIDE
	if roll < 0.12:
		kind = 2  # LIFE (rare)
	elif roll < 0.55:
		kind = 1  # MULTI
	var pu: Area2D = POWERUP_SCRIPT.new()
	pu.setup(pos, kind)
	pu.collected.connect(_on_powerup_collected)
	powerups_layer.call_deferred("add_child", pu)


func _on_powerup_collected(kind: int, pos: Vector2) -> void:
	if _game_over:
		return
	sfx.play("extra_life", 0.04, -1.0)
	_rumble(0.25, 0.25, 0.10)
	match kind:
		0:  # WIDE
			paddle.activate_wide(12.0)
			_spawn_burst(pos, Color(0.22, 0.96, 1.0), 14, 170.0, 36.0, 0.4)
			_show_banner("WIDE PADDLE!", Color(0.22, 0.96, 1.0))
		1:  # MULTI
			_spawn_burst(pos, Color(1.0, 0.42, 0.88), 16, 190.0, 42.0, 0.42)
			_show_banner("MULTIBALL!", Color(1.0, 0.42, 0.88))
			var active_balls := balls_layer.get_children()
			var origin := paddle.position + Vector2(0, -20.0)
			if active_balls.size() > 0:
				origin = active_balls[0].position
			if active_balls.size() < 6:
				_spawn_ball(false, origin, -0.42)
				_spawn_ball(false, origin, 0.42)
		_:  # LIFE
			lives += 1
			_update_hud()
			_spawn_burst(pos, Color(0.45, 1.0, 0.55), 16, 190.0, 42.0, 0.42)
			_show_banner("EXTRA LIFE!", Color(0.45, 1.0, 0.55))


func _on_ball_lost(lost_ball: CharacterBody2D) -> void:
	if _game_over or _bricks_remaining == 0:
		return
	for b in balls_layer.get_children():
		if b != lost_ball and not b.is_queued_for_deletion():
			return

	lives -= 1
	combo = 0
	_update_hud()
	_add_trauma(0.65)
	_rumble(0.55, 0.70, 0.32)
	sfx.play("ship_explode", 0.05)

	if lives <= 0:
		_trigger_game_over()
	else:
		_spawn_ball(true)


func _trigger_game_over() -> void:
	_game_over = true
	for p in powerups_layer.get_children():
		p.queue_free()
	var made_board := ArcadeManager.record_score(GAME_ID, score)
	best_score = ArcadeManager.get_best_score(GAME_ID)
	_update_hud()
	var suffix := "   •   NEW TOP 3!" if made_board else ""
	final_score_label.text = "SCORE  %06d    •    BEST  %06d%s" % [score, best_score, suffix]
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
	lives_label.text = "BALLS  %d" % maxi(lives, 0)
	stage_label.text = "STAGE %d" % maxi(stage, 1)
	if combo >= 2:
		combo_label.text = "COMBO x%d" % mini(combo, 8)
		combo_label.visible = true
	else:
		combo_label.visible = false


func _show_banner(text: String, color: Color) -> void:
	if _banner_tween and _banner_tween.is_valid():
		_banner_tween.kill()
	banner_label.text = text
	banner_label.modulate = Color(color.r, color.g, color.b, 0.0)
	banner_label.visible = true
	_banner_tween = create_tween()
	_banner_tween.tween_property(banner_label, "modulate:a", 1.0, 0.16)
	_banner_tween.tween_interval(0.9)
	_banner_tween.tween_property(banner_label, "modulate:a", 0.0, 0.4)


func _on_player_acted() -> void:
	if _controls_faded:
		return
	_controls_faded = true
	var t := create_tween()
	t.tween_interval(3.0)
	t.tween_property(controls_label, "modulate:a", 0.22, 1.5)
