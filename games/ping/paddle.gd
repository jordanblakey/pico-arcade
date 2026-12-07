extends CharacterBody2D

@export var speed: float = 500.0
@export var up_action: String = "p1_up"
@export var down_action: String = "p1_down"

func _physics_process(_delta: float) -> void:
	var direction := Input.get_axis(up_action, down_action)
	velocity.y = direction * speed
	move_and_slide()
