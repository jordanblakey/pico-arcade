extends Node2D
## Zero-alpha palette-stepped pixel burst for 320x240 PICO-8 games.

var _sparks: Array[Dictionary] = []
var _age := 0.0
var _max_dur := 0.35


func setup(pos: Vector2, ramp: Array[Color], count: int = 10, max_spd: float = 65.0, duration: float = 0.35) -> void:
	position = pos
	_max_dur = duration * 1.2
	_sparks.clear()
	for i in count:
		var angle := (float(i) / float(maxi(count, 1))) * TAU + randf_range(-0.28, 0.28)
		var spd := randf_range(max_spd * 0.3, max_spd)
		_sparks.append({
			"pos": Vector2.ZERO,
			"vel": Vector2.from_angle(angle) * spd,
			"age": 0.0,
			"dur": duration * randf_range(0.7, 1.15),
			"ramp": ramp,
		})


func _process(delta: float) -> void:
	_age += delta
	for i in range(_sparks.size() - 1, -1, -1):
		var s: Dictionary = _sparks[i]
		s["age"] = float(s["age"]) + delta
		if float(s["age"]) >= float(s["dur"]):
			_sparks.remove_at(i)
		else:
			s["pos"] = Vector2(s["pos"]) + Vector2(s["vel"]) * delta
			s["vel"] = Vector2(s["vel"]) * pow(0.20, delta)
	if _sparks.is_empty():
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	for s in _sparks:
		var t := clampf(float(s["age"]) / float(s["dur"]), 0.0, 0.999)
		var ramp: Array[Color] = s["ramp"]
		var col: Color = ramp[int(t * ramp.size())]
		var sz := 2 if t < 0.55 else 1
		var p: Vector2 = s["pos"]
		draw_rect(Rect2(floorf(p.x), floorf(p.y), sz, sz), col, true)
