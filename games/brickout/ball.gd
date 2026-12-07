extends CharacterBody2D
## 320x240 PICO-8 Breakout ball with discrete palette-stepped trail (zero alpha!).

signal hit_paddle
signal hit_wall(is_top: bool)
signal lost(ball: CharacterBody2D)

const P8 := preload("res://shared/pico8.gd")
const VIEW_H := 240.0
const RADIUS := 2.5
const TRAIL_MAX := 4

@export var base_speed: float = 148.0
@export var max_speed: float = 240.0

var current_speed: float = 148.0
var stuck_to_paddle := true
var _trail: Array[Vector2] = []
var _paddle_cd := 0.0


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

	if _paddle_cd > 0.0:
		_paddle_cd -= delta

	_trail.push_front(position)
	if _trail.size() > TRAIL_MAX:
		_trail.pop_back()

	var collision := move_and_collide(velocity * delta)
	if collision:
		var collider := collision.get_collider()
		if collider.has_method("get_paddle_half_width"):
			var half_w: float = collider.get_paddle_half_width()
			if position.y <= collider.position.y + 1.5:
				# Pop ball cleanly above the paddle top so fast lateral sweeps never trap it
				position.y = collider.position.y - 6.0
				var rel := clampf((position.x - collider.position.x) / maxf(half_w, 1.0), -1.0, 1.0)
				var bounce_angle := rel * deg_to_rad(64.0)
				current_speed = minf(current_speed + 2.5, max_speed)
				velocity = Vector2(sin(bounce_angle), -cos(bounce_angle)).normalized() * current_speed
				if _paddle_cd <= 0.0:
					_paddle_cd = 0.08
					hit_paddle.emit()
			else:
				# Ball already below paddle center — push cleanly outside the side cap so it can't buzz/stick
				var side := -1.0 if position.x < collider.position.x else 1.0
				position.x = collider.position.x + side * (half_w + 3.5)
				velocity.x = absf(velocity.x) * side
				if _paddle_cd <= 0.0:
					_paddle_cd = 0.08
					hit_paddle.emit()
		elif collider.has_method("hit"):
			velocity = velocity.bounce(collision.get_normal())
			_enforce_min_vertical()
			current_speed = minf(current_speed + 1.5, max_speed)
			velocity = velocity.normalized() * current_speed
			collider.hit()
		else:
			var n := collision.get_normal()
			velocity = velocity.bounce(n)
			_enforce_min_vertical()
			hit_wall.emit(n.y > 0.5)

	if position.y > VIEW_H + 10.0:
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
	# Discrete PICO-8 palette-stepped trail (zero alpha!)
	var trail_cols := [P8.BLUE, P8.INDIGO, P8.DARK_BLUE, P8.DARK_BLUE]
	for i in range(_trail.size() - 1, -1, -1):
		var local_p := _trail[i] - position
		var sz := 3.0 if i == 0 else 2.0
		draw_rect(Rect2(floorf(local_p.x - sz * 0.5), floorf(local_p.y - sz * 0.5), sz, sz), trail_cols[i], true)

	draw_rect(Rect2(-2, -2, 4, 4), P8.WHITE, true)
