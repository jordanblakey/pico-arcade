extends StaticBody2D
## Breakable neon brick with optional multi-hit armor.

signal broken(pos: Vector2, points: int, color: Color)
signal damaged(pos: Vector2, color: Color)

var brick_size := Vector2(78.0, 24.0)
var color := Color(1.0, 0.35, 0.45)
var points := 50
var hp := 1
var max_hp := 1
var _flash := 0.0
var _broken := false


func setup(pos: Vector2, b_size: Vector2, col: Color, pts: int, hit_points: int = 1) -> void:
	position = pos
	brick_size = b_size
	color = col
	points = pts
	hp = hit_points
	max_hp = hit_points


func _ready() -> void:
	var shape := RectangleShape2D.new()
	shape.size = brick_size
	var col_node := CollisionShape2D.new()
	col_node.shape = shape
	add_child(col_node)
	queue_redraw()


func _process(delta: float) -> void:
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta * 6.0)
		queue_redraw()


func hit() -> void:
	if _broken:
		return
	hp -= 1
	if hp <= 0:
		_broken = true
		broken.emit(position, points, color)
		queue_free()
	else:
		_flash = 1.0
		damaged.emit(position, color)
		queue_redraw()


func _draw() -> void:
	var rect := Rect2(-brick_size * 0.5, brick_size)
	var draw_col := color.lerp(Color(1, 1, 1), _flash * 0.75)

	# Translucent neon fill + crisp outline
	draw_rect(rect, Color(draw_col.r * 0.25, draw_col.g * 0.25, draw_col.b * 0.28, 0.92), true)
	draw_rect(Rect2(rect.position.x + 2, rect.position.y + 2, rect.size.x - 4, 5), Color(draw_col.r, draw_col.g, draw_col.b, 0.35), true)
	draw_rect(rect.grow(-1.0), draw_col, false, 2.0)

	# Armored indicator (double inner bar when hp > 1)
	if hp > 1:
		draw_rect(rect.grow(-5.0), Color(0.95, 0.98, 1.0, 0.75), false, 1.4)
	elif max_hp > 1:
		# Cracked line on damaged armored brick
		var p1 := Vector2(-10, -brick_size.y * 0.45)
		var p2 := Vector2(2, 0)
		var p3 := Vector2(-4, brick_size.y * 0.45)
		draw_line(p1, p2, Color(0.05, 0.05, 0.1, 0.9), 2.0, true)
		draw_line(p2, p3, Color(0.05, 0.05, 0.1, 0.9), 2.0, true)
