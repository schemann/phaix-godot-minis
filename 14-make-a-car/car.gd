extends VehicleBody3D

@export var engine_power := 100.0
@export var max_steer := 0.4

func _physics_process(delta: float) -> void:
	engine_force = Input.get_axis("ui_down", "ui_up") * engine_power
	var target := Input.get_axis("ui_right", "ui_left") * max_steer
	steering = move_toward(steering, target, 2.0 * delta)
