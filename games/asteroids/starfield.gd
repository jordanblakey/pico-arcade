extends Node2D
## Twinkling procedural deep-space starfield.

var _stars: Array[Dictionary] = []
var _time := 0.0
var _last_vp := Vector2.ZERO


func _ready() -> void:
	_generate_stars()


func _generate_stars() -> void:
	_last_vp = get_viewport_rect().size
	_stars.clear()
	for i in 110:
		var tint := randf()
		var col := Color(0.75, 0.88, 1.0) if tint < 0.7 else (Color(1.0, 0.85, 0.72) if tint < 0.9 else Color(0.85, 0.72, 1.0))
		_stars.append({
			"pos": Vector2(randf() * _last_vp.x, randf() * _last_vp.y),
			"radius": randf_range(0.7, 2.0),
			"phase": randf() * TAU,
			"speed": randf_range(1.2, 4.0),
			"base_alpha": randf_range(0.2, 0.75),
			"color": col,
		})


func _process(delta: float) -> void:
	_time += delta
	if get_viewport_rect().size != _last_vp:
		_generate_stars()
	queue_redraw()


func _draw() -> void:
	var vp := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, vp), Color(0.031, 0.031, 0.071), true)
	for s in _stars:
		var twinkle := 0.65 + 0.35 * sin(_time * float(s["speed"]) + float(s["phase"]))
		var col: Color = s["color"]
		col.a = float(s["base_alpha"]) * twinkle
		draw_circle(s["pos"], float(s["radius"]), col)
