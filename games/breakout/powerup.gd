extends Area2D
## 320x240 PICO-8 falling power-up capsule (WIDE, MULTI, LIFE).

enum Kind {WIDE, MULTI, LIFE}

signal collected(kind: Kind, pos: Vector2)

const P8 := preload("res://shared/pico8.gd")
const SILKSCREEN_FONT := preload("res://shared/fonts/Silkscreen-Regular.ttf")

const KIND_CFG := {
	Kind.WIDE: {"label": "W", "color": P8.BLUE},
	Kind.MULTI: {"label": "3", "color": P8.PINK},
	Kind.LIFE: {"label": "+", "color": P8.GREEN},
}

var kind: Kind = Kind.WIDE
var fall_speed := 62.0
var _blink := 0.0
var _taken := false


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
	var cfg: Dictionary = KIND_CFG[kind]
	var c: Color = cfg["color"]
	var border := P8.WHITE if int(_blink) % 2 == 0 else c
	draw_rect(Rect2(-7, -5, 14, 10), P8.DARK_BLUE, true)
	draw_rect(Rect2(-7, -5, 14, 10), border, false, 1.0)
	draw_string(SILKSCREEN_FONT, Vector2(-7, 3), str(cfg["label"]), HORIZONTAL_ALIGNMENT_CENTER, 14.0, 8, c)
