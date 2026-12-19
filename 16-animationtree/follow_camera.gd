extends Camera3D
## Not part of the lesson: the camera keeps its offset to the node named Player and looks at the middle of the figure.

@export var offset := Vector3(2.4, 1.3, 2.4)

func _physics_process(_delta: float) -> void:
	var player := get_node_or_null("../Player") as Node3D
	if player == null:
		return
	global_position = player.global_position + offset
	look_at(player.global_position + Vector3.UP * 0.85)
