extends Node

## Video only: turns the camera slowly round the point it looks at, so that a seated picture never stands.

@export var speed := 0.0 # degrees a second, set by the take
@export var start := 0.0 # degrees turned when the take begins, set before speed

var angle := 0.0
var base := Transform3D()
var pivot := Vector3.ZERO
var turning := false


func _process(delta: float) -> void:
	if speed == 0.0:
		return
	var camera := get_viewport().get_camera_3d()
	if not turning:
		base = camera.global_transform
		var ahead := -base.basis.z
		pivot = base.origin + ahead * ((base.origin.y - 0.6) / -ahead.y)
		angle = deg_to_rad(start)
		turning = true
	angle += deg_to_rad(speed) * delta
	var turn := Basis(Vector3.UP, angle)
	camera.global_transform = Transform3D(turn * base.basis, pivot + turn * (base.origin - pivot))
