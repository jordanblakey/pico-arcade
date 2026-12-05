extends Area2D

const P8 := preload("res://shared/pico8.gd")
const VIEW_SIZE := Vector2(320.0, 240.0)

@export var speed: float = 235.0
@export var lifetime: float = 0.85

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
	if position.x < 0.0:
		position.x += VIEW_SIZE.x
	elif position.x > VIEW_SIZE.x:
		position.x -= VIEW_SIZE.x
	if position.y < 0.0:
		position.y += VIEW_SIZE.y
	elif position.y > VIEW_SIZE.y:
		position.y -= VIEW_SIZE.y


func _on_area_entered(area: Area2D) -> void:
	if _hit:
		return
	if area.has_method("hit"):
		_hit = true
		area.hit()
		queue_free()


func _draw() -> void:
	draw_line(Vector2(-4, 0), Vector2(2, 0), P8.PINK, 1.0, false)
	draw_rect(Rect2(1, -1, 2, 2), P8.WHITE, true)
