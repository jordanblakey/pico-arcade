extends Area2D
## Falling neon power-up capsule (WIDE, MULTI, LIFE).

enum Kind { WIDE, MULTI, LIFE }

signal collected(kind: Kind, pos: Vector2)

const KIND_CFG := {
	Kind.WIDE: {"label": "W", "color": Color(0.22, 0.96, 1.0)},
	Kind.MULTI: {"label": "3X", "color": Color(1.0, 0.42, 0.88)},
	Kind.LIFE: {"label": "+1", "color": Color(0.45, 1.0, 0.55)},
}

var kind: Kind = Kind.WIDE
var fall_speed := 185.0
var _pulse := 0.0
var _taken := false


func setup(spawn_pos: Vector2, p_kind: Kind) -> void:
	position = spawn_pos
	kind = p_kind


func _ready() -> void:
	collision_layer = 8
	collision_mask = 1
	var shape := RectangleShape2D.new()
	shape.size = Vector2(36, 18)
	var col := CollisionShape2D.new()
	col.shape = shape
	add_child(col)
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	_pulse += delta * 6.0
	position.y += fall_speed * delta
	if position.y > get_viewport_rect().size.y + 30.0:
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
	var rect := Rect2(-18, -9, 36, 18)
	var glow_a := 0.25 + 0.12 * sin(_pulse)
	draw_rect(rect.grow(3.0), Color(c.r, c.g, c.b, glow_a), true)
	draw_rect(rect, Color(c.r * 0.2, c.g * 0.2, c.b * 0.25, 0.95), true)
	draw_rect(rect, c, false, 2.0)
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(-18, 5), str(cfg["label"]), HORIZONTAL_ALIGNMENT_CENTER, 36.0, 12, Color(1, 1, 1, 0.98))
