extends PathFollow3D
## Carries the ball round its path at a steady speed.

@export var speed := 6.0

func _process(delta: float) -> void:
	progress += speed * delta
