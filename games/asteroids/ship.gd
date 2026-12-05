extends Area2D

signal fired(pos: Vector2, direction: Vector2, ship_velocity: Vector2)
signal hit_by_asteroid
signal hyperspaced(old_pos: Vector2, new_pos: Vector2)
signal player_acted

const P8 := preload("res://shared/pico8.gd")
const VIEW_SIZE := Vector2(320.0, 240.0)

@export var rotation_speed: float = 4.6
@export var thrust_accel: float = 165.0
@export var max_speed: float = 135.0
@export var drag: float = 0.990
@export var fire_cooldown: float = 0.16
@export var hyperspace_cooldown: float = 2.0

var _ship_points := PackedVector2Array([
	Vector2(6, 0),
	Vector2(-5, -4),
	Vector2(-3, 0),
	Vector2(-5, 4),
	Vector2(6, 0),
])

var velocity := Vector2.ZERO
var alive := true
var _invuln_timer := 0.0
var _fire_timer := 0.0
var _hyper_timer := 0.0
var _is_thrusting := false
var _flicker_time := 0.0
var _acted := false


func _ready() -> void:
	area_entered.connect(_on_area_entered)
	rotation = -PI / 2.0


func respawn(spawn_pos: Vector2, invuln_duration: float = 2.6) -> void:
	position = spawn_pos
	velocity = Vector2.ZERO
	rotation = -PI / 2.0
	alive = true
	visible = true
	_invuln_timer = invuln_duration
	_fire_timer = 0.0
	_is_thrusting = false
	set_deferred("monitoring", true)
	queue_redraw()


func destroy() -> void:
	alive = false
	visible = false
	velocity = Vector2.ZERO
	_is_thrusting = false
	set_deferred("monitoring", false)


func _physics_process(delta: float) -> void:
	if not alive:
		return

	_flicker_time += delta
	_fire_timer = maxf(0.0, _fire_timer - delta)
	_hyper_timer = maxf(0.0, _hyper_timer - delta)

	if _invuln_timer > 0.0:
		_invuln_timer = maxf(0.0, _invuln_timer - delta)
		if _invuln_timer == 0.0 and get_overlapping_areas().size() > 0:
			hit_by_asteroid.emit()
			return

	# NES-style directional input using universal arcade_* actions + angle-gated Left Stick:
	#   0..22 deg  -> thrust only
	#  22..50 deg  -> thrust + rotate
	#   > 50 deg   -> rotate only
	var turn := Input.get_axis("arcade_left", "arcade_right")

	var stick := Vector2(
		Input.get_joy_axis(0, JOY_AXIS_LEFT_X),
		Input.get_joy_axis(0, JOY_AXIS_LEFT_Y)
	)
	var stick_thrust := false
	if stick.length() > 0.3:
		var angle_from_up := rad_to_deg(absf(Vector2.UP.angle_to(stick)))
		if angle_from_up <= 50.0:
			stick_thrust = true
		if angle_from_up >= 22.0 and absf(stick.x) > 0.2:
			turn = clampf(turn + signf(stick.x), -1.0, 1.0)

	if turn != 0.0:
		rotation += turn * rotation_speed * delta
		_mark_acted()

	_is_thrusting = Input.is_action_pressed("arcade_up") or stick_thrust
	if _is_thrusting:
		velocity += Vector2.from_angle(rotation) * thrust_accel * delta
		if velocity.length() > max_speed:
			velocity = velocity.normalized() * max_speed
		_mark_acted()

	velocity *= pow(drag, delta * 60.0)
	position += velocity * delta
	_wrap_screen()

	var wants_fire := Input.is_action_pressed("arcade_a") or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	if wants_fire and _fire_timer <= 0.0:
		_fire_timer = fire_cooldown
		var forward := Vector2.from_angle(rotation)
		var muzzle := position + forward * 7.0
		velocity -= forward * 5.0
		fired.emit(muzzle, forward, velocity)
		_mark_acted()

	var wants_hyper := Input.is_action_pressed("arcade_b")
	if wants_hyper and _hyper_timer <= 0.0:
		_hyper_timer = hyperspace_cooldown
		var old_pos := position
		position = Vector2(randf_range(24.0, VIEW_SIZE.x - 24.0), randf_range(30.0, VIEW_SIZE.y - 24.0))
		velocity *= 0.25
		_invuln_timer = maxf(_invuln_timer, 0.35)
		hyperspaced.emit(old_pos, position)
		_mark_acted()

	queue_redraw()


func _mark_acted() -> void:
	if not _acted:
		_acted = true
		player_acted.emit()


func _wrap_screen() -> void:
	var margin := 6.0
	if position.x < -margin:
		position.x = VIEW_SIZE.x + margin
	elif position.x > VIEW_SIZE.x + margin:
		position.x = -margin
	if position.y < -margin:
		position.y = VIEW_SIZE.y + margin
	elif position.y > VIEW_SIZE.y + margin:
		position.y = -margin


func _on_area_entered(_area: Area2D) -> void:
	if not alive or _invuln_timer > 0.0:
		return
	hit_by_asteroid.emit()


func _draw() -> void:
	if not alive:
		return

	# Classic alternating-frame flicker during invulnerability (zero alpha!)
	if _invuln_timer > 0.0:
		if int(_flicker_time * 16.0) % 2 == 0:
			draw_arc(Vector2.ZERO, 9.0, 0.0, TAU, 16, P8.BLUE, 1.0, false)
			return
		draw_arc(Vector2.ZERO, 9.0, 0.0, TAU, 16, P8.WHITE, 1.0, false)

	# Thruster flame (strict PICO-8 Orange / Yellow)
	if _is_thrusting:
		var flame_len := 5.0 if int(_flicker_time * 24.0) % 2 == 0 else 8.0
		var flame_col := P8.YELLOW if int(_flicker_time * 24.0) % 2 == 0 else P8.ORANGE
		var flame := PackedVector2Array([
			Vector2(-4, -2),
			Vector2(-4 - flame_len, 0),
			Vector2(-4, 2),
		])
		draw_colored_polygon(flame, flame_col)

	# Crisp 1px PICO-8 Blue hull
	draw_colored_polygon(_ship_points, P8.DARK_BLUE)
	draw_polyline(_ship_points, P8.BLUE, 1.0, false)
	draw_rect(Rect2(4, -1, 2, 2), P8.WHITE, true)
