extends CharacterBody3D
## Not part of the lesson: a first-person walker for the level. The up and down arrows walk, left and right turn.

const SPEED := 3.0 ## metres a second
const TURN := 1.6 ## radians a second
const GRAVITY := 9.8


func _physics_process(delta: float) -> void:
	rotation.y += Input.get_axis("ui_right", "ui_left") * TURN * delta
	var forward := -transform.basis.z
	var wanted := forward * Input.get_axis("ui_down", "ui_up") * SPEED
	velocity.x = move_toward(velocity.x, wanted.x, 12.0 * delta)
	velocity.z = move_toward(velocity.z, wanted.z, 12.0 * delta)
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	move_and_slide()
