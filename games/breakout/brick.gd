extends StaticBody2D
## 320x240 PICO-8 breakable brick (zero alpha, crisp 1px pixel art).

signal broken(pos: Vector2, points: int, color: Color)
signal damaged(pos: Vector2, color: Color)

const P8 := preload("res://shared/pico8.gd")

var brick_size := Vector2(22.0, 8.0)
var color: Color = P8.RED
var points := 50
var hp := 1
var max_hp := 1
var _flash_timer := 0.0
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
	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - delta)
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
		_flash_timer = 0.09
		damaged.emit(position, color)
		queue_redraw()


func _draw() -> void:
	var rect := Rect2(-brick_size * 0.5, brick_size)
	var fill := P8.WHITE if _flash_timer > 0.0 else color
	draw_rect(rect, fill, true)
	# 1px top highlight + bottom shadow for chunky 8-bit bevel
	draw_rect(Rect2(rect.position.x, rect.position.y, brick_size.x, 1), P8.WHITE, true)
	draw_rect(Rect2(rect.position.x, rect.end.y - 1, brick_size.x, 1), P8.DARK_BLUE, true)

	if hp > 1:
		# Armored brick white inner pip
		draw_rect(Rect2(-4, -1, 8, 2), P8.WHITE, true)
	elif max_hp > 1:
		# Cracked pixel seam
		draw_rect(Rect2(-2, -3, 1, 3), P8.BLACK, true)
		draw_rect(Rect2(-1, 0, 2, 1), P8.BLACK, true)
		draw_rect(Rect2(1, 1, 1, 3), P8.BLACK, true)
