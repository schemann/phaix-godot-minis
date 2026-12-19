extends CharacterBody3D

## Metres a second at full speed, and how fast the speed changes.
const SPEED := 0.9
const ACCELERATION := 1.0

@onready var model: Node3D = $Model
@onready var animation_tree: AnimationTree = $AnimationTree


func _physics_process(delta: float) -> void:
	var input := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	var direction := Vector3(input.x, 0.0, input.y)
	velocity = velocity.move_toward(direction * SPEED, ACCELERATION * delta)
	if direction:
		model.rotation.y = lerp_angle(model.rotation.y, atan2(direction.x, direction.z), 10.0 * delta)
	move_and_slide()
	animation_tree.set("parameters/blend_positon", velocity.length())
