extends CharacterBody2D
## Breakout energy ball with neon trail, paddle spin angles, and anti-trap guard.

signal hit_paddle
signal hit_wall
signal lost(ball: CharacterBody2D)

@export var base_speed: float = 470.0
@export var max_speed: float = 780.0

const RADIUS := 7.0
const TRAIL_MAX := 8

var current_speed: float = 470.0
var stuck_to_paddle := true
var _trail: Array[Vector2] = []


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1 | 4
	var shape := CircleShape2D.new()
	shape.radius = RADIUS
	var col := CollisionShape2D.new()
	col.shape = shape
	add_child(col)


func launch(angle_offset: float = 0.0, speed_override: float = -1.0) -> void:
	stuck_to_paddle = false
	if speed_override > 0.0:
		current_speed = speed_override
	var dir := Vector2(sin(angle_offset), -cos(angle_offset)).normalized()
	velocity = dir * current_speed
	_trail.clear()


func _physics_process(delta: float) -> void:
	if stuck_to_paddle:
		queue_redraw()
		return

	_trail.push_front(position)
	if _trail.size() > TRAIL_MAX:
		_trail.pop_back()

	var collision := move_and_collide(velocity * delta)
	if collision:
		var collider := collision.get_collider()
		if collider.has_method("get_paddle_half_width"):
			# Angle reflection based on where the ball struck the paddle
			var half_w: float = collider.get_paddle_half_width()
			var rel := clampf((position.x - collider.position.x) / maxf(half_w, 1.0), -1.0, 1.0)
			var bounce_angle := rel * deg_to_rad(62.0)
			current_speed = minf(current_speed + 8.0, max_speed)
			velocity = Vector2(sin(bounce_angle), -cos(bounce_angle)).normalized() * current_speed
			hit_paddle.emit()
		elif collider.has_method("hit"):
			velocity = velocity.bounce(collision.get_normal())
			_enforce_min_vertical()
			current_speed = minf(current_speed + 4.0, max_speed)
			velocity = velocity.normalized() * current_speed
			collider.hit()
		else:
			velocity = velocity.bounce(collision.get_normal())
			_enforce_min_vertical()
			hit_wall.emit()

	if position.y > get_viewport_rect().size.y + 24.0:
		lost.emit(self)
		queue_free()
		return

	queue_redraw()


func _enforce_min_vertical() -> void:
	var dir := velocity.normalized()
	if absf(dir.y) < 0.22:
		dir.y = 0.22 * (1.0 if dir.y >= 0.0 else -1.0)
		velocity = dir.normalized() * current_speed


func _draw() -> void:
	# Fading neon motion trail
	for i in _trail.size():
		var t := 1.0 - float(i + 1) / float(TRAIL_MAX + 1)
		var local_p := _trail[i] - position
		draw_circle(local_p, RADIUS * t * 0.85, Color(0.22, 0.96, 1.0, t * 0.35))

	# Glowing ball core
	draw_circle(Vector2.ZERO, RADIUS + 3.5, Color(0.22, 0.96, 1.0, 0.30))
	draw_circle(Vector2.ZERO, RADIUS, Color(0.35, 0.96, 1.0, 0.95))
	draw_circle(Vector2.ZERO, RADIUS * 0.55, Color(1.0, 1.0, 1.0, 1.0))
