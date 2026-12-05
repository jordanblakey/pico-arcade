extends CharacterBody2D
## Player paddle with NES-style dash boost (X/B) and timed WIDE power-up.

signal moved

@export var base_speed: float = 540.0
@export var boost_mult: float = 1.55
@export var base_width: float = 116.0
@export var wide_width: float = 176.0
@export var paddle_height: float = 16.0

var current_width: float = 116.0
var _target_width: float = 116.0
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
	var stick_x := Input.get_joy_axis(0, JOY_AXIS_LEFT_X)
	if absf(stick_x) > 0.2:
		dir = clampf(dir + stick_x, -1.0, 1.0)

	_boosting = Input.is_action_pressed("arcade_b") and absf(dir) > 0.05
	var spd := base_speed * (boost_mult if _boosting else 1.0)

	if absf(dir) > 0.01:
		position.x += dir * spd * delta
		moved.emit()

	var vp_w := get_viewport_rect().size.x
	var half_w := current_width * 0.5
	position.x = clampf(position.x, 14.0 + half_w, vp_w - 14.0 - half_w)
	queue_redraw()


func _draw() -> void:
	var half_w := current_width * 0.5
	var rect := Rect2(-half_w, -paddle_height * 0.5, current_width, paddle_height)
	var col := Color(1.0, 0.42, 0.88) if _boosting else Color(0.22, 0.96, 1.0)
	if _wide_timer > 0.0 and _wide_timer < 2.5 and int(_wide_timer * 10.0) % 2 == 0:
		col = Color(1.0, 0.85, 0.30)

	draw_rect(rect.grow(3.0), Color(col.r, col.g, col.b, 0.26), true)
	draw_rect(rect, Color(col.r * 0.22, col.g * 0.28, col.b * 0.35, 0.96), true)
	draw_rect(rect, col, false, 2.2)
	# Bright center aim pip
	draw_rect(Rect2(-10, -2.5, 20, 5), Color(1.0, 1.0, 1.0, 0.85), true)
