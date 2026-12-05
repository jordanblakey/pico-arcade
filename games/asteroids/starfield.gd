extends Node2D
## 320x240 PICO-8 zero-alpha twinkling pixel starfield.

const P8 := preload("res://shared/pico8.gd")

var _stars: Array[Dictionary] = []
var _time := 0.0


func _ready() -> void:
	for i in 55:
		var tier := randi() % 3
		_stars.append({
			"pos": Vector2(floorf(randf() * 320.0), floorf(randf() * 240.0)),
			"tier": tier,
			"phase": randf() * TAU,
			"speed": randf_range(1.5, 4.5),
		})


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(0, 0, 320, 240), P8.BLACK, true)
	for s in _stars:
		var blink := sin(_time * float(s["speed"]) + float(s["phase"])) > -0.35
		var col: Color
		match int(s["tier"]):
			0: col = P8.DARK_BLUE if blink else P8.BLACK
			1: col = P8.DARK_GRAY if blink else P8.DARK_BLUE
			_: col = P8.WHITE if blink else P8.LIGHT_GRAY
		if col != P8.BLACK:
			draw_rect(Rect2(s["pos"], Vector2(1, 1)), col, true)
