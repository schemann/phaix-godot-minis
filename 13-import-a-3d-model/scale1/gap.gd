extends Node3D
## Not part of the lesson. The size of step 1: the project's scene with both balls held next to the gate. `small` true shows the gate as the file comes in at the Import dock's defaults
## (Root Scale 1.0, `tower-scale1.glb`: the same file, one import setting different); false shows the project's own gate at Root Scale 3.0. The camera is the project's, so the two
## views have the same framing, and each puts the balls where the gate's front face is a little way off.

const BALL_Z_SMALL := 0.9
const BALL_Z_BIG := 1.9

@onready var _main := $Main as Node3D
@onready var _gate := $Main/Gate as Node3D
@onready var _balls: Array[RigidBody3D] = [$Main/Ball as RigidBody3D, $Main/Ball2 as RigidBody3D]
var _small_gate: Node3D

var small := true:
	set(value):
		small = value
		_gate.visible = not value
		_set_shapes(_gate, not value)
		_small_gate.visible = value
		for ball in _balls:
			ball.global_position.z = BALL_Z_SMALL if value else BALL_Z_BIG

func _ready() -> void:
	_small_gate = (load("res://scale1/tower-scale1.glb") as PackedScene).instantiate() as Node3D
	_small_gate.name = "tower-scale1"
	_main.add_child(_small_gate)
	for ball in _balls:
		ball.freeze = true
		ball.linear_velocity = Vector3.ZERO
		ball.angular_velocity = Vector3.ZERO
	small = true

func _set_shapes(model: Node, on: bool) -> void:
	for shape: Node in model.find_children("*", "CollisionShape3D", true, false):
		(shape as CollisionShape3D).disabled = not on
