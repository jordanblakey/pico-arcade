extends Area2D
## Classic 1979 Asteroids UFO saucer (Large = 200 pts random fire, Small = 1000 pts aimed fire).

enum Size {LARGE, SMALL}

signal destroyed(pos: Vector2, points: int, is_small: bool)
signal fired(pos: Vector2, velocity: Vector2)
signal escaped

const P8 := preload("res://shared/pico8.gd")
const VIEW_SIZE := Vector2(320.0, 240.0)

var ufo_size: Size = Size.LARGE
var dir_x := 1
var vel := Vector2.ZERO
var target_ship: Node2D
var _course_timer := 1.4
var _fire_timer := 1.2
var _destroyed := false


func setup(size_tier: Size, ship_ref: Node2D) -> void:
	ufo_size = size_tier
	target_ship = ship_ref
	dir_x = 1 if randi() % 2 == 0 else -1
	var start_x := -10.0 if dir_x == 1 else VIEW_SIZE.x + 10.0
	var start_y := randf_range(38.0, VIEW_SIZE.y - 38.0)
	position = Vector2(start_x, start_y)
	var spd := 46.0 if ufo_size == Size.LARGE else 66.0
	vel = Vector2(float(dir_x) * spd, 0.0)
	_course_timer = randf_range(1.0, 2.0)
	_fire_timer = 1.1 if ufo_size == Size.LARGE else 0.85


func _ready() -> void:
	collision_layer = 4
	collision_mask = 0
	var shape := RectangleShape2D.new()
	shape.size = Vector2(14, 7) if ufo_size == Size.LARGE else Vector2(10, 5)
	var col := CollisionShape2D.new()
	col.shape = shape
	add_child(col)
	queue_redraw()


func _physics_process(delta: float) -> void:
	if _destroyed:
		return

	_course_timer -= delta
	if _course_timer <= 0.0:
		_course_timer = randf_range(1.1, 2.2)
		var vert_choices := [-28.0, 0.0, 28.0]
		vel.y = vert_choices[randi() % vert_choices.size()]

	position += vel * delta
	if position.y < 16.0:
		position.y = VIEW_SIZE.y - 16.0
	elif position.y > VIEW_SIZE.y - 16.0:
		position.y = 16.0

	if (dir_x == 1 and position.x > VIEW_SIZE.x + 14.0) or (dir_x == -1 and position.x < -14.0):
		escaped.emit()
		queue_free()
		return

	_fire_timer -= delta
	if _fire_timer <= 0.0:
		_fire_timer = 1.55 if ufo_size == Size.LARGE else 1.15
		_shoot()


func _shoot() -> void:
	var shot_dir := Vector2.from_angle(randf() * TAU)
	if ufo_size == Size.SMALL and target_ship != null and target_ship.alive:
		var aim := (target_ship.position - position).angle()
		shot_dir = Vector2.from_angle(aim + randf_range(-0.16, 0.16))
	fired.emit(position + shot_dir * 6.0, shot_dir * 135.0)


func hit() -> void:
	if _destroyed:
		return
	_destroyed = true
	var pts := 1000 if ufo_size == Size.SMALL else 200
	destroyed.emit(position, pts, ufo_size == Size.SMALL)
	queue_free()


func _draw() -> void:
	var col: Color = P8.PINK if ufo_size == Size.SMALL else P8.RED
	var dome_col: Color = P8.WHITE if ufo_size == Size.SMALL else P8.YELLOW
	var s := 0.72 if ufo_size == Size.SMALL else 1.0
	var body := PackedVector2Array([
		Vector2(-7 * s, 0),
		Vector2(-4 * s, -2.5 * s),
		Vector2(4 * s, -2.5 * s),
		Vector2(7 * s, 0),
		Vector2(4 * s, 2.5 * s),
		Vector2(-4 * s, 2.5 * s),
		Vector2(-7 * s, 0),
	])
	var dome := PackedVector2Array([
		Vector2(-3 * s, -2.5 * s),
		Vector2(-1.5 * s, -5 * s),
		Vector2(1.5 * s, -5 * s),
		Vector2(3 * s, -2.5 * s),
	])
	draw_colored_polygon(body, P8.DARK_PURPLE)
	draw_polyline(body, col, 1.0, false)
	draw_line(Vector2(-6 * s, 0), Vector2(6 * s, 0), col, 1.0, false)
	draw_polyline(dome, dome_col, 1.0, false)
