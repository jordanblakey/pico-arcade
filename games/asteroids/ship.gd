extends Area2D

signal fired(pos: Vector2, direction: Vector2, ship_velocity: Vector2)
signal hit_by_asteroid
signal hyperspaced(old_pos: Vector2, new_pos: Vector2)
signal player_acted

@export var rotation_speed: float = 4.6
@export var thrust_accel: float = 460.0
@export var max_speed: float = 440.0
@export var drag: float = 0.992
@export var fire_cooldown: float = 0.16
@export var hyperspace_cooldown: float = 2.0

var _ship_points := PackedVector2Array([
	Vector2(18, 0),
	Vector2(-14, -12),
	Vector2(-8, 0),
	Vector2(-14, 12),
	Vector2(18, 0),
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

	# NES-style directional input: Left Stick separates straight-up thrust (~35 deg cone)
	# from left/right turning so diagonal/45-deg stick turns without accidental thrust.
	var turn := 0.0
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT) or Input.is_joy_button_pressed(0, JOY_BUTTON_DPAD_LEFT):
		turn -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT) or Input.is_joy_button_pressed(0, JOY_BUTTON_DPAD_RIGHT):
		turn += 1.0

	var stick := Vector2(
		Input.get_joy_axis(0, JOY_AXIS_LEFT_X),
		Input.get_joy_axis(0, JOY_AXIS_LEFT_Y)
	)
	var stick_thrust := false
	if stick.length() > 0.3:
		if stick.y < -0.55 and absf(stick.y) > absf(stick.x) * 1.4:
			# Straight-up cone: thrust ONLY, no turning
			stick_thrust = true
		elif absf(stick.x) > 0.25:
			# Left/Right (including 45 deg NW/NE): turn ONLY, no thrusting
			turn = clampf(turn + signf(stick.x) * clampf(absf(stick.x), 0.35, 1.0), -1.0, 1.0)

	if turn != 0.0:
		rotation += turn * rotation_speed * delta
		_mark_acted()

	# Thrust (W, Up, D-Pad Up, or straight-up Stick cone)
	_is_thrusting = (
		Input.is_physical_key_pressed(KEY_W)
		or Input.is_physical_key_pressed(KEY_UP)
		or Input.is_joy_button_pressed(0, JOY_BUTTON_DPAD_UP)
		or stick_thrust
	)
	if _is_thrusting:
		velocity += Vector2.from_angle(rotation) * thrust_accel * delta
		if velocity.length() > max_speed:
			velocity = velocity.normalized() * max_speed
		_mark_acted()

	# Gentle inertial space drag so steering feels crisp
	velocity *= pow(drag, delta * 60.0)
	position += velocity * delta
	_wrap_screen()

	# Fire (Space, Left Mouse, Gamepad A)
	var wants_fire := (
		Input.is_physical_key_pressed(KEY_SPACE)
		or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
		or Input.is_joy_button_pressed(0, JOY_BUTTON_A)
	)
	if wants_fire and _fire_timer <= 0.0:
		_fire_timer = fire_cooldown
		var forward := Vector2.from_angle(rotation)
		var muzzle := position + forward * 20.0
		velocity -= forward * 14.0  # Subtle punchy recoil
		fired.emit(muzzle, forward, velocity)
		_mark_acted()

	# Hyperspace warp (Shift, Gamepad B)
	var wants_hyper := (
		Input.is_physical_key_pressed(KEY_SHIFT)
		or Input.is_joy_button_pressed(0, JOY_BUTTON_B)
	)
	if wants_hyper and _hyper_timer <= 0.0:
		_hyper_timer = hyperspace_cooldown
		var old_pos := position
		var vp := get_viewport_rect().size
		position = Vector2(randf_range(80.0, vp.x - 80.0), randf_range(80.0, vp.y - 80.0))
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
	var vp := get_viewport_rect().size
	var margin := 16.0
	if position.x < -margin:
		position.x = vp.x + margin
	elif position.x > vp.x + margin:
		position.x = -margin
	if position.y < -margin:
		position.y = vp.y + margin
	elif position.y > vp.y + margin:
		position.y = -margin


func _on_area_entered(_area: Area2D) -> void:
	if not alive or _invuln_timer > 0.0:
		return
	hit_by_asteroid.emit()


func _draw() -> void:
	if not alive:
		return

	# Blink slightly during invulnerability and show neon shield ring
	var blink_alpha := 1.0
	if _invuln_timer > 0.0:
		blink_alpha = 0.45 if int(_flicker_time * 16.0) % 2 == 0 else 1.0
		var shield_alpha := clampf(_invuln_timer / 2.6, 0.2, 0.75)
		draw_arc(Vector2.ZERO, 24.0, 0.0, TAU, 32, Color(0.22, 0.96, 1.0, shield_alpha * 0.55), 2.0, true)

	# Thruster flame
	if _is_thrusting:
		var flame_len := randf_range(16.0, 28.0)
		var flame_outer := PackedVector2Array([
			Vector2(-10, -6),
			Vector2(-10 - flame_len, 0),
			Vector2(-10, 6),
		])
		var flame_inner := PackedVector2Array([
			Vector2(-10, -3),
			Vector2(-10 - flame_len * 0.55, 0),
			Vector2(-10, 3),
		])
		draw_colored_polygon(flame_outer, Color(1.0, 0.52, 0.14, 0.85 * blink_alpha))
		draw_colored_polygon(flame_inner, Color(1.0, 0.96, 0.55, 0.95 * blink_alpha))

	# Outer neon glow + crisp vector hull
	draw_polyline(_ship_points, Color(0.22, 0.96, 1.0, 0.35 * blink_alpha), 6.0, true)
	draw_polyline(_ship_points, Color(0.22, 0.96, 1.0, 0.95 * blink_alpha), 2.4, true)
	draw_polyline(_ship_points, Color(0.92, 1.0, 1.0, blink_alpha), 1.0, true)
