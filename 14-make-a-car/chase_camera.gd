extends Camera3D
## Not part of the lesson: the camera follows the node named Car from behind and above, and holds still while there is none.

@export var distance := 5.0
@export var height := 1.9
@export var smooth := 3.0

func _physics_process(delta: float) -> void:
	var car := get_node_or_null("../Car") as Node3D
	if car == null:
		return
	var back := -car.global_transform.basis.z
	back.y = 0.0
	var goal := car.global_position + back.normalized() * distance + Vector3.UP * height
	global_position = global_position.lerp(goal, 1.0 - exp(-smooth * delta))
	look_at(car.global_position + Vector3.UP * 0.6)
