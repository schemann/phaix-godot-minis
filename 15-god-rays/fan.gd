extends Node3D

@export var speed := 1.5

func _process(delta: float) -> void:
	rotate_x(speed * delta)
