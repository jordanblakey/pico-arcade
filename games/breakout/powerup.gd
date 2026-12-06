extends Area2D
## 320x240 PICO-8 falling power-up capsule (WIDE, MULTI, LIFE).

enum Kind {WIDE, MULTI, LIFE}

signal collected(kind: Kind, pos: Vector2)

const P8 := preload("res://shared/pico8.gd")

const KIND_CFG := {
	Kind.WIDE: {"color": P8.BLUE},
	Kind.MULTI: {"color": P8.PINK},
	Kind.LIFE: {"color": P8.GREEN},
}

const GLYPHS := {
	Kind.WIDE: [
		"#...#",
		"#...#",
		"#.#.#",
		"#.#.#",
		".#.#.",
	],
	Kind.MULTI: [
		"####.",
		"....#",
		".###.",
		"....#",
		"####.",
	],
	Kind.LIFE: [
		"..#..",
		"..#..",
		"#####",
		"..#..",
		"..#..",
	],
}

var kind: Kind = Kind.WIDE
var fall_speed := 62.0
var _blink := 0.0
var _taken := false


static func draw_capsule(canvas: CanvasItem, top_left: Vector2, p_kind: Kind, border_col: Color) -> void:
	var x := floorf(top_left.x)
	var y := floorf(top_left.y)
	var c: Color = KIND_CFG[p_kind]["color"]
	# 13x9 capsule: 1px border + exact 1px top/bottom padding around 5x5 pixel glyph
	canvas.draw_rect(Rect2(x, y, 13, 9), P8.DARK_BLUE, true)
	canvas.draw_rect(Rect2(x, y, 13, 1), border_col, true)
	canvas.draw_rect(Rect2(x, y + 8, 13, 1), border_col, true)
	canvas.draw_rect(Rect2(x, y, 1, 9), border_col, true)
	canvas.draw_rect(Rect2(x + 12, y, 1, 9), border_col, true)
	var rows: Array = GLYPHS[p_kind]
	var gx := x + 4.0
	var gy := y + 2.0
	for r in rows.size():
		var row_str: String = rows[r]
		for col in row_str.length():
			if row_str[col] == "#":
				canvas.draw_rect(Rect2(gx + col, gy + r, 1, 1), c, true)


func setup(spawn_pos: Vector2, p_kind: Kind) -> void:
	position = spawn_pos
	kind = p_kind


func _ready() -> void:
	collision_layer = 8
	collision_mask = 1
	var shape := RectangleShape2D.new()
	shape.size = Vector2(14, 9)
	var col := CollisionShape2D.new()
	col.shape = shape
	add_child(col)
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	_blink += delta * 10.0
	position.y += fall_speed * delta
	if position.y > 250.0:
		queue_free()
		return
	queue_redraw()


func _on_body_entered(body: Node2D) -> void:
	if _taken:
		return
	if body.has_method("get_paddle_half_width"):
		_taken = true
		collected.emit(kind, position)
		queue_free()


func _draw() -> void:
	var c: Color = KIND_CFG[kind]["color"]
	var border := P8.WHITE if int(_blink) % 2 == 0 else c
	# Snap to integer viewport pixels so falling capsules never shimmer
	var snap_off := Vector2(floorf(position.x) - position.x, floorf(position.y) - position.y)
	draw_set_transform(snap_off)
	draw_capsule(self, Vector2(-6.0, -4.0), kind, border)
	draw_set_transform(Vector2.ZERO)
