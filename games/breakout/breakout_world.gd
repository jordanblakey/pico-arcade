extends Node2D
## 320x240 PICO-8 Breakout world running inside LowResViewport.

signal game_over_triggered(score: int, best: int, rank: int)
signal player_acted

const P8 := preload("res://shared/pico8.gd")
const SILKSCREEN_FONT := preload("res://shared/fonts/Silkscreen-Regular.ttf")
const BRICK_SCRIPT := preload("res://games/breakout/brick.gd")
const BALL_SCRIPT := preload("res://games/breakout/ball.gd")
const POWERUP_SCRIPT := preload("res://games/breakout/powerup.gd")
const PIXEL_BURST_SCRIPT := preload("res://shared/pixel_burst.gd")
const GAME_ID := "breakout"
const VIEW_SIZE := Vector2(320.0, 240.0)

const ROW_COLORS := [P8.RED, P8.ORANGE, P8.YELLOW, P8.GREEN, P8.BLUE, P8.PINK]
const ROW_POINTS := [60, 50, 40, 30, 20, 10]

@onready var camera: Camera2D = $Camera2D
@onready var paddle: CharacterBody2D = $Paddle
@onready var bricks_layer: Node2D = $BricksLayer
@onready var balls_layer: Node2D = $BallsLayer
@onready var powerups_layer: Node2D = $PowerupsLayer
@onready var fx_layer: Node2D = $FxLayer
@onready var hud_draw: Node2D = $HudOverlay

var sfx: Node
var score := 0
var best_score := 0
var lives := 3
var stage := 0
var combo := 0
var banner_text := ""
var banner_color: Color = P8.BLUE
var _banner_timer := 0.0
var _bricks_remaining := 0
var _game_over := false
var _shake_trauma := 0.0


func _ready() -> void:
	best_score = ArcadeManager.get_best_score(GAME_ID)
	paddle.moved.connect(func() -> void: player_acted.emit())
	hud_draw.draw.connect(_draw_hud)
	_build_walls()


func start_new_game() -> void:
	for layer in [bricks_layer, balls_layer, powerups_layer, fx_layer]:
		for child in layer.get_children():
			child.queue_free()

	score = 0
	best_score = ArcadeManager.get_best_score(GAME_ID)
	lives = 3
	stage = 0
	combo = 0
	_bricks_remaining = 0
	_game_over = false
	_shake_trauma = 0.0
	_banner_timer = 0.0

	paddle.reset_paddle(Vector2(160.0, 222.0))
	_start_next_stage()


func launch_stuck_balls() -> void:
	if _game_over:
		return
	for b in balls_layer.get_children():
		if b.stuck_to_paddle:
			var aim := randf_range(-0.28, 0.28)
			b.launch(aim, 148.0 + (stage - 1) * 9.0)
			if sfx:
				sfx.play("brick_launch", 0.0, -2.0)
			player_acted.emit()


func _process(delta: float) -> void:
	var base_center := VIEW_SIZE * 0.5
	if _shake_trauma > 0.0:
		_shake_trauma = maxf(0.0, _shake_trauma - delta * 2.6)
		var strength := _shake_trauma * _shake_trauma * 4.5
		camera.position = base_center + Vector2(
			floorf(randf_range(-strength, strength)),
			floorf(randf_range(-strength, strength))
		)
	else:
		camera.position = base_center

	for b in balls_layer.get_children():
		if b.stuck_to_paddle:
			b.position = paddle.position + Vector2(0, -6.5)

	if _banner_timer > 0.0:
		_banner_timer = maxf(0.0, _banner_timer - delta)
		hud_draw.queue_redraw()


func _build_walls() -> void:
	var specs := [
		[Vector2(160.0, 20.0), Vector2(328.0, 8.0)],    # Top wall right below HUD bar
		[Vector2(-4.0, 120.0), Vector2(8.0, 248.0)],    # Left wall
		[Vector2(324.0, 120.0), Vector2(8.0, 248.0)],   # Right wall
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


func debug_jump_stage(delta: int) -> void:
	stage = maxi(0, stage + delta - 1)
	_start_next_stage()


func _start_next_stage() -> void:
	for layer in [bricks_layer, balls_layer, powerups_layer]:
		for child in layer.get_children():
			child.queue_free()

	stage += 1
	combo = 0
	_bricks_remaining = 0
	paddle.reset_paddle(Vector2(160.0, 222.0))
	_build_stage_bricks(stage)
	_spawn_ball(true)
	_show_banner("STAGE %d" % stage, P8.BLUE)
	hud_draw.queue_redraw()


func _build_stage_bricks(stage_num: int) -> void:
	var cols := 12
	var rows := 6
	var brick_w := 22.0
	var brick_h := 8.0
	var gap_x := 2.0
	var gap_y := 2.0
	var total_w := cols * brick_w + (cols - 1) * gap_x
	var start_x := (VIEW_SIZE.x - total_w) * 0.5 + brick_w * 0.5
	var start_y := 38.0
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
		0: return true
		1:
			var dist := absf(float(c) - float(cols - 1) * 0.5)
			return dist <= float(r) + 2.5
		2: return c != 3 and c != 8
		3: return (r + c) % 2 == 0 or r == 0
		_: return r == 0 or r == rows - 1 or c == 0 or c == cols - 1 or (r >= 2 and r <= 3 and c >= 4 and c <= 7)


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
	ball.current_speed = 148.0 + (stage - 1) * 9.0
	ball.stuck_to_paddle = glued
	ball.position = paddle.position + Vector2(0, -6.5) if glued else pos
	ball.hit_paddle.connect(_on_ball_hit_paddle)
	ball.hit_wall.connect(_on_ball_hit_wall)
	ball.lost.connect(_on_ball_lost)
	balls_layer.call_deferred("add_child", ball)
	if not glued:
		ball.call_deferred("launch", angle, ball.current_speed)


func _on_ball_hit_paddle() -> void:
	combo = 0
	hud_draw.queue_redraw()
	if sfx:
		sfx.play("brick_paddle", 0.0, -2.0)
	_rumble(0.14, 0.0, 0.04)


func _on_ball_hit_wall(is_top: bool) -> void:
	if sfx:
		sfx.play("brick_wall_top" if is_top else "brick_wall_side", 0.0, -3.0)


func _on_brick_damaged(pos: Vector2, _color: Color) -> void:
	if sfx:
		sfx.play("brick_armor", 0.0, -2.0)
	_spawn_burst(pos, [P8.WHITE, P8.LIGHT_GRAY, P8.DARK_GRAY], 5, 45.0, 0.22)
	_add_trauma(0.14)
	_rumble(0.18, 0.10, 0.05)


func _on_brick_broken(pos: Vector2, points: int, color: Color) -> void:
	_bricks_remaining = maxi(0, _bricks_remaining - 1)
	combo += 1
	var mult := mini(combo, 8)
	score += points * mult
	best_score = maxi(best_score, score)
	hud_draw.queue_redraw()

	# Ascending major-scale tone from bottom row (0) up to top row (5)
	var row_from_bottom := clampi(5 - int(roundf((pos.y - 38.0) / 10.0)), 0, 5)
	if sfx:
		sfx.play("brick_%d" % row_from_bottom, 0.0, -1.0)
	_spawn_burst(pos, [P8.WHITE, color, P8.DARK_BLUE], 8, 55.0, 0.28)
	_add_trauma(0.16)
	_rumble(0.22, 0.12, 0.06)

	if randf() < 0.17:
		_spawn_powerup(pos)

	if _bricks_remaining == 0 and not _game_over:
		if sfx:
			sfx.play("brick_clear", 0.0)
		_show_banner("STAGE CLEAR!", P8.GREEN)
		get_tree().create_timer(1.4).timeout.connect(func() -> void:
			if not _game_over and _bricks_remaining == 0:
				_start_next_stage()
		)


func _spawn_powerup(pos: Vector2) -> void:
	var roll := randf()
	var kind := 0
	if roll < 0.12:
		kind = 2
	elif roll < 0.55:
		kind = 1
	var pu: Area2D = POWERUP_SCRIPT.new()
	pu.setup(pos, kind)
	pu.collected.connect(_on_powerup_collected)
	powerups_layer.call_deferred("add_child", pu)


func _on_powerup_collected(kind: int, pos: Vector2) -> void:
	if _game_over:
		return
	if sfx:
		sfx.play("brick_powerup", 0.0, -1.0)
	_rumble(0.25, 0.25, 0.10)
	match kind:
		0:
			paddle.activate_wide(12.0)
			_spawn_burst(pos, [P8.WHITE, P8.BLUE, P8.DARK_BLUE], 10, 58.0, 0.32)
			_show_banner("WIDE PADDLE!", P8.BLUE)
		1:
			_spawn_burst(pos, [P8.WHITE, P8.PINK, P8.DARK_PURPLE], 12, 62.0, 0.34)
			_show_banner("MULTIBALL!", P8.PINK)
			var active_balls := balls_layer.get_children()
			var origin := paddle.position + Vector2(0, -8.0)
			if active_balls.size() > 0:
				origin = active_balls[0].position
			if active_balls.size() < 6:
				_spawn_ball(false, origin, -0.42)
				_spawn_ball(false, origin, 0.42)
		_:
			lives += 1
			hud_draw.queue_redraw()
			_spawn_burst(pos, [P8.WHITE, P8.GREEN, P8.DARK_GREEN], 12, 62.0, 0.34)
			_show_banner("EXTRA LIFE!", P8.GREEN)


func _on_ball_lost(lost_ball: CharacterBody2D) -> void:
	if _game_over or _bricks_remaining == 0:
		return
	for b in balls_layer.get_children():
		if b != lost_ball and not b.is_queued_for_deletion():
			return

	lives -= 1
	combo = 0
	hud_draw.queue_redraw()
	_add_trauma(0.65)
	_rumble(0.55, 0.70, 0.32)
	if sfx:
		sfx.play("brick_lose", 0.0)

	if lives <= 0:
		_game_over = true
		for p in powerups_layer.get_children():
			p.queue_free()
		var rank := ArcadeManager.record_score(GAME_ID, score)
		best_score = ArcadeManager.get_best_score(GAME_ID)
		hud_draw.queue_redraw()
		game_over_triggered.emit(score, best_score, rank)
	else:
		_spawn_ball(true)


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
	_banner_timer = 1.2
	hud_draw.queue_redraw()


func _draw_hud() -> void:
	# Top HUD divider bar
	hud_draw.draw_rect(Rect2(0, 0, 320, 24), P8.BLACK, true)
	hud_draw.draw_line(Vector2(0, 24), Vector2(320, 24), P8.DARK_BLUE, 1.0, false)

	hud_draw.draw_string(SILKSCREEN_FONT, Vector2(6, 14), "SCORE %06d" % score, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, P8.WHITE)
	hud_draw.draw_string(SILKSCREEN_FONT, Vector2(90, 14), "HI %06d" % best_score, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, P8.INDIGO)
	if combo >= 2:
		hud_draw.draw_string(SILKSCREEN_FONT, Vector2(156, 14), "x%d" % mini(combo, 8), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, P8.YELLOW)
	hud_draw.draw_string(SILKSCREEN_FONT, Vector2(182, 14), "BALL %d" % maxi(lives, 0), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, P8.GREEN)
	hud_draw.draw_string(SILKSCREEN_FONT, Vector2(244, 14), "STAGE %d" % maxi(stage, 1), HORIZONTAL_ALIGNMENT_RIGHT, 70.0, 8, P8.BLUE)

	if _banner_timer > 0.0:
		if _banner_timer > 0.35 or int(_banner_timer * 14.0) % 2 == 0:
			hud_draw.draw_string(SILKSCREEN_FONT, Vector2(0, 146), banner_text, HORIZONTAL_ALIGNMENT_CENTER, 320.0, 16, banner_color)
