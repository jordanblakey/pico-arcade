extends Area2D

enum Size {LARGE, MEDIUM, SMALL}

signal destroyed(pos: Vector2, asteroid_size: Size, points: int, color: Color)

const P8 := preload("res://shared/pico8.gd")
const VIEW_SIZE := Vector2(320.0, 240.0)

const SIZE_CONFIG := {
	Size.LARGE: {
		"radius": 16.0,
		"speed_min": 22.0,
		"speed_max": 42.0,
		"points": 20,
		"color": P8.BLUE,
	},
	Size.MEDIUM: {
		"radius": 10.0,
		"speed_min": 36.0,
		"speed_max": 62.0,
		"points": 50,
		"color": P8.PINK,
	},
	Size.SMALL: {
		"radius": 5.5,
		"speed_min": 52.0,
		"speed_max": 82.0,
		"points": 100,
		"color": P8.YELLOW,
	},
}

var asteroid_size: Size = Size.LARGE
var velocity := Vector2.ZERO
var spin_speed := 0.0
var _points := PackedVector2Array()
var _closed_points := PackedVector2Array()
var _radius := 16.0
var _color: Color = P8.BLUE
var _destroyed := false


func setup(spawn_pos: Vector2, size_tier: Size, speed_scale: float = 1.0) -> void:
	position = spawn_pos
	asteroid_size = size_tier
	var cfg: Dictionary = SIZE_CONFIG[size_tier]
	_radius = cfg["radius"]
	_color = cfg["color"]

	var angle := randf() * TAU
	var spd := randf_range(cfg["speed_min"], cfg["speed_max"]) * speed_scale
	velocity = Vector2.from_angle(angle) * spd
	spin_speed = randf_range(-2.2, 2.2)

	_generate_polygon()


func _ready() -> void:
	if _points.is_empty():
		setup(position, asteroid_size)
	$CollisionPolygon2D.polygon = _points
	queue_redraw()


func _generate_polygon() -> void:
	var vert_count := randi_range(8, 11)
	_points = PackedVector2Array()
	for i in vert_count:
		var base_angle := (float(i) / float(vert_count)) * TAU
		var angle := base_angle + randf_range(-0.18, 0.18)
		var r := _radius * randf_range(0.74, 1.14)
		_points.append(Vector2.from_angle(angle) * r)

	_closed_points = _points.duplicate()
	_closed_points.append(_points[0])


func _physics_process(delta: float) -> void:
	position += velocity * delta
	rotation += spin_speed * delta
	_wrap_screen()


func _wrap_screen() -> void:
	var margin := _radius + 4.0
	if position.x < -margin:
		position.x = VIEW_SIZE.x + margin
	elif position.x > VIEW_SIZE.x + margin:
		position.x = -margin
	if position.y < -margin:
		position.y = VIEW_SIZE.y + margin
	elif position.y > VIEW_SIZE.y + margin:
		position.y = -margin


func hit() -> void:
	if _destroyed:
		return
	_destroyed = true
	var pts: int = SIZE_CONFIG[asteroid_size]["points"]
	destroyed.emit(position, asteroid_size, pts, _color)
	queue_free()


func _draw() -> void:
	if _closed_points.size() < 3:
		return
	draw_colored_polygon(_points, P8.DARK_BLUE)
	draw_polyline(_closed_points, _color, 1.0, false)
