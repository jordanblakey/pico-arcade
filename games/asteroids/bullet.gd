extends Area2D

@export var speed: float = 760.0
@export var lifetime: float = 0.88

var velocity := Vector2.ZERO
var _age := 0.0
var _hit := false


func setup(spawn_pos: Vector2, direction: Vector2, inherited_velocity: Vector2) -> void:
	position = spawn_pos
	rotation = direction.angle()
	velocity = direction * speed + inherited_velocity * 0.35


func _ready() -> void:
	area_entered.connect(_on_area_entered)


func _physics_process(delta: float) -> void:
	_age += delta
	if _age >= lifetime:
		queue_free()
		return
	position += velocity * delta
	_wrap_screen()
	queue_redraw()


func _wrap_screen() -> void:
	var vp := get_viewport_rect().size
	if position.x < 0.0:
		position.x += vp.x
	elif position.x > vp.x:
		position.x -= vp.x
	if position.y < 0.0:
		position.y += vp.y
	elif position.y > vp.y:
		position.y -= vp.y


func _on_area_entered(area: Area2D) -> void:
	if _hit:
		return
	if area.has_method("hit"):
		_hit = true
		area.hit()
		queue_free()


func _draw() -> void:
	var fade := clampf(1.0 - (_age / lifetime) * 0.35, 0.4, 1.0)
	draw_line(Vector2(-12, 0), Vector2(6, 0), Color(1.0, 0.25, 0.82, 0.45 * fade), 6.0, true)
	draw_line(Vector2(-10, 0), Vector2(6, 0), Color(1.0, 0.42, 0.88, fade), 2.6, true)
	draw_circle(Vector2(4, 0), 2.4, Color(1.0, 1.0, 1.0, fade))
