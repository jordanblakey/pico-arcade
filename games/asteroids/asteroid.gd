extends Area2D

enum Size {LARGE, MEDIUM, SMALL}

signal destroyed(pos: Vector2, asteroid_size: Size, points: int, color: Color)

const SIZE_CONFIG := {
	Size.LARGE: {
		"radius": 44.0,
		"speed_min": 65.0,
		"speed_max": 125.0,
		"points": 20,
		"color": Color(0.62, 0.92, 1.0),
	},
	Size.MEDIUM: {
		"radius": 26.0,
		"speed_min": 115.0,
		"speed_max": 190.0,
		"points": 50,
		"color": Color(0.76, 0.62, 1.0),
	},
	Size.SMALL: {
		"radius": 14.0,
		"speed_min": 165.0,
		"speed_max": 255.0,
		"points": 100,
		"color": Color(1.0, 0.78, 0.35),
	},
}

var asteroid_size: Size = Size.LARGE
var velocity := Vector2.ZERO
var spin_speed := 0.0
var _points := PackedVector2Array()
var _closed_points := PackedVector2Array()
var _radius := 44.0
var _color := Color(0.62, 0.92, 1.0)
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
	var vert_count := randi_range(9, 13)
	_points = PackedVector2Array()
	for i in vert_count:
		var base_angle := (float(i) / float(vert_count)) * TAU
		var angle := base_angle + randf_range(-0.18, 0.18)
		var r := _radius * randf_range(0.72, 1.15)
		_points.append(Vector2.from_angle(angle) * r)

	_closed_points = _points.duplicate()
	_closed_points.append(_points[0])


func _physics_process(delta: float) -> void:
	position += velocity * delta
	rotation += spin_speed * delta
	_wrap_screen()


func _wrap_screen() -> void:
	var vp := get_viewport_rect().size
	var margin := _radius + 10.0
	if position.x < -margin:
		position.x = vp.x + margin
	elif position.x > vp.x + margin:
		position.x = - margin
	if position.y < -margin:
		position.y = vp.y + margin
	elif position.y > vp.y + margin:
		position.y = - margin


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
	var fill_col := Color(_color.r * 0.14, _color.g * 0.14, _color.b * 0.22, 0.65)
	draw_colored_polygon(_points, fill_col)
	draw_polyline(_closed_points, Color(_color.r, _color.g, _color.b, 0.30), 6.0, true)
	draw_polyline(_closed_points, _color, 2.2, true)
	draw_polyline(_closed_points, Color(1.0, 1.0, 1.0, 0.65), 1.0, true)
