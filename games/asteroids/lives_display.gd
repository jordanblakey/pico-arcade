extends Control
## Draws remaining lives as crisp mini neon vector ships.

var _mini_ship := PackedVector2Array([
	Vector2(0, -10),
	Vector2(7, 8),
	Vector2(0, 4),
	Vector2(-7, 8),
	Vector2(0, -10),
])

var lives: int = 3:
	set(value):
		lives = maxi(value, 0)
		queue_redraw()


func _draw() -> void:
	for i in lives:
		var offset := Vector2(12.0 + i * 24.0, 14.0)
		var pts := PackedVector2Array()
		for p in _mini_ship:
			pts.append(p + offset)
		draw_polyline(pts, Color(0.22, 0.96, 1.0, 0.35), 4.0, true)
		draw_polyline(pts, Color(0.22, 0.96, 1.0, 0.95), 1.8, true)
