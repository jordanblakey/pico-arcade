extends CharacterBody2D


@export var start_speed: float = 400.0
@export var speed_increment: float = 25.0
@export var max_speed: float = 900.0

var current_speed: float = start_speed

func _ready() -> void:
	reset()
	

func reset() -> void:
	position = Vector2(576, 324)	
	current_speed = start_speed
	var dir_x := -1.0 if randf() < 0.5 else 1.0
	var dir_y := randf_range(-0.6, 0.6)
	velocity = Vector2(dir_x, dir_y).normalized() * current_speed
	
func _physics_process(delta: float) -> void:
	var collision := move_and_collide(velocity * delta)
	if collision:
		velocity = velocity.bounce(collision.get_normal())
		if collision.get_collider() is CharacterBody2D:
			current_speed = min(current_speed + speed_increment, max_speed)
			velocity = velocity.normalized() * current_speed
