class_name FxBurst
extends Node2D
## Procedural vector particle burst + expanding neon shockwave ring.

var _sparks: Array[Dictionary] = []
var _age := 0.0
var _duration := 0.55
var _ring_max_radius := 48.0
var _color := Color(0.3, 0.95, 1.0)


func setup(pos: Vector2, color: Color, spark_count: int = 16, max_speed: float = 220.0, ring_radius: float = 48.0, duration: float = 0.55) -> void:
	position = pos
	_color = color
	_ring_max_radius = ring_radius
	_duration = duration
	_sparks.clear()
	for i in spark_count:
		var angle := randf() * TAU
		var spd := randf_range(max_speed * 0.25, max_speed)
		_sparks.append({
			"pos": Vector2.ZERO,
			"vel": Vector2.from_angle(angle) * spd,
			"len": randf_range(4.0, 11.0),
		})


func _process(delta: float) -> void:
	_age += delta
	if _age >= _duration:
		queue_free()
		return
	for spark in _sparks:
		spark["pos"] += spark["vel"] * delta
		spark["vel"] *= pow(0.18, delta)
	queue_redraw()


func _draw() -> void:
	var t := clampf(_age / _duration, 0.0, 1.0)
	var alpha := 1.0 - t * t

	# Expanding neon shockwave ring
	if _ring_max_radius > 0.0:
		var r := lerpf(6.0, _ring_max_radius, 1.0 - pow(1.0 - t, 3.0))
		var ring_col := Color(_color.r, _color.g, _color.b, alpha * 0.65)
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 36, ring_col, 2.2, true)

	# Glowing vector sparks
	var spark_col := Color(_color.r, _color.g, _color.b, alpha)
	var core_col := Color(1.0, 1.0, 1.0, alpha * 0.9)
	for spark in _sparks:
		var p: Vector2 = spark["pos"]
		var v: Vector2 = spark["vel"]
		var dir := v.normalized() if v.length_squared() > 0.01 else Vector2.RIGHT
		var tail := p - dir * float(spark["len"]) * (1.0 - t * 0.5)
		draw_line(tail, p, spark_col, 3.0, true)
		draw_line(tail, p, core_col, 1.2, true)
