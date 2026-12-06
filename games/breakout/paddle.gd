extends CharacterBody2D
## 320x240 PICO-8 Breakout paddle with X/B speed boost and WIDE power-up.

signal moved

const P8 := preload("res://shared/pico8.gd")
const PLAY_LEFT := 64.0
const PLAY_RIGHT := 256.0

@export var base_speed: float = 240.0
@export var boost_mult: float = 1.40
@export var base_width: float = 32.0
@export var wide_width: float = 50.0
@export var paddle_height: float = 6.0

var current_width: float = 32.0
var _target_width: float = 32.0
var _wide_timer := 0.0
var _boosting := false
var _col_shape: RectangleShape2D


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	_col_shape = RectangleShape2D.new()
	_col_shape.size = Vector2(current_width, paddle_height)
	var col := CollisionShape2D.new()
	col.shape = _col_shape
	add_child(col)
	queue_redraw()


func reset_paddle(spawn_pos: Vector2) -> void:
	position = spawn_pos
	_wide_timer = 0.0
	_target_width = base_width
	current_width = base_width
	_col_shape.size = Vector2(current_width, paddle_height)
	queue_redraw()


func activate_wide(duration: float = 12.0) -> void:
	_wide_timer = duration
	_target_width = wide_width


func get_paddle_half_width() -> float:
	return current_width * 0.5


func _physics_process(delta: float) -> void:
	if _wide_timer > 0.0:
		_wide_timer = maxf(0.0, _wide_timer - delta)
		if _wide_timer == 0.0:
			_target_width = base_width

	if not is_equal_approx(current_width, _target_width):
		current_width = lerpf(current_width, _target_width, minf(1.0, delta * 12.0))
		_col_shape.size = Vector2(current_width, paddle_height)

	var dir := Input.get_axis("arcade_left", "arcade_right")
	var raw_x := ArcadeManager.get_left_stick().x
	const STICK_DEADZONE := 0.12
	if absf(raw_x) > STICK_DEADZONE:
		var mag := (absf(raw_x) - STICK_DEADZONE) / (1.0 - STICK_DEADZONE)
		# Smooth analog curve so gentle tilts give fine micro-positioning while full tilt hits 100% speed
		var curved := signf(raw_x) * pow(clampf(mag, 0.0, 1.0), 1.85)
		dir = clampf(dir + curved, -1.0, 1.0)

	_boosting = Input.is_action_pressed("arcade_b") and absf(dir) > 0.05
	var spd := base_speed * (boost_mult if _boosting else 1.0)

	if absf(dir) > 0.01:
		position.x += dir * spd * delta
		moved.emit()

	var half_w := current_width * 0.5
	position.x = clampf(position.x, PLAY_LEFT + 2.0 + half_w, PLAY_RIGHT - 2.0 - half_w)
	queue_redraw()


func _draw() -> void:
	var half_w := floorf(current_width * 0.5)
	var rect := Rect2(-half_w, -3.0, half_w * 2.0, 6.0)
	var col: Color = P8.PINK if _boosting else P8.BLUE
	if _wide_timer > 0.0 and _wide_timer < 2.5 and int(_wide_timer * 10.0) % 2 == 0:
		col = P8.YELLOW

	draw_rect(rect, col, true)
	draw_rect(Rect2(rect.position.x, rect.position.y, rect.size.x, 1), P8.WHITE, true)
	# Center aim pip + angled edge caps
	draw_rect(Rect2(-3, -1, 6, 2), P8.WHITE, true)
	draw_rect(Rect2(rect.position.x, rect.position.y, 4, 6), P8.ORANGE, true)
	draw_rect(Rect2(rect.end.x - 4, rect.position.y, 4, 6), P8.ORANGE, true)
