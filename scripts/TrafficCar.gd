extends Node3D

@export var speed: float = 11.0
@export var direction: float = 1.0
@export var min_x: float = -76.0
@export var max_x: float = 76.0


func _process(delta: float) -> void:
	if GameManager.is_paused:
		return
	position.x += speed * direction * delta
	if direction > 0.0 and position.x > max_x:
		position.x = min_x
	elif direction < 0.0 and position.x < min_x:
		position.x = max_x
