extends Camera3D
## Not part of the lesson: a camera that looks at the level from outside. It follows the node named Player from the side and above
## (`offset`), or, when `fixed` is on, stays where it was put.

@export var offset := Vector3(13.0, 9.0, 5.0)
@export var fixed := false
var _look := Vector3.ZERO

func _physics_process(delta: float) -> void:
	if fixed:
		return
	var player := get_node_or_null("../Player") as Node3D
	if player == null:
		return
	var target := player.global_position + Vector3.UP * 1.0
	_look = target if _look == Vector3.ZERO else _look.lerp(target, minf(1.0, 4.0 * delta))
	global_position = _look + offset
	look_at(_look)
