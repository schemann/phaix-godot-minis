extends Node3D
## Not part of the lesson. A recording moves things from outside, the way the Inspector does: it holds the balls at their start and lets them go at a chosen second,
## switches the tower's generated collision off (the project as it is before the collision step), shows it without its texture (as it comes in when the Textures
## folder is left out), turns the camera for a thumbnail frame or to another side of the gate and glides it slowly forward for a view in which nothing else moves.

@onready var _balls: Array[RigidBody3D] = [$Ball as RigidBody3D, $Ball2 as RigidBody3D]
@onready var _start: Array[Transform3D] = [_balls[0].global_transform, _balls[1].global_transform]
@onready var _velocity: Array[Vector3] = [_balls[0].linear_velocity, _balls[1].linear_velocity]
@onready var _spin: Array[Vector3] = [_balls[0].angular_velocity, _balls[1].angular_velocity]

## The balls roll as soon as the scene runs. False holds them frozen at their start, true lets them go with the speed the Inspector gives them.
var launched := true:
	set(value):
		launched = value
		for i in _balls.size():
			if value:
				_balls[i].freeze = false
				_balls[i].linear_velocity = _velocity[i]
				_balls[i].angular_velocity = _spin[i]
			else:
				_balls[i].freeze = true
				_balls[i].global_transform = _start[i]
				_balls[i].linear_velocity = Vector3.ZERO
				_balls[i].angular_velocity = Vector3.ZERO

## The project as it opens, before the model is in it: the tower is hidden and nothing of it collides.
var model_visible := true:
	set(value):
		model_visible = value
		($Gate as Node3D).visible = value
		_apply_shapes()

## The model without the collision the import made: its shapes are switched off, so everything passes through, as before the collision step.
var collision := true:
	set(value):
		collision = value
		_apply_shapes()

func _apply_shapes() -> void:
	for shape: Node in $Gate.find_children("*", "CollisionShape3D", true, false):
		(shape as CollisionShape3D).disabled = not (collision and model_visible)

## The frame of the thumbnail: the gate seen three quarters from the front (the camera 38 degrees to the left of the gate's axis and slightly above), both balls held in view, the one aimed
## at the wall standing against the stone and the one aimed at the arch at its mouth.
var thumbnail_view := false:
	set(value):
		thumbnail_view = value
		if not value:
			return
		launched = false
		_balls[0].global_position = Vector3(1.15, 0.25, 1.645)
		_balls[1].global_position = Vector3(0.0, 0.25, 1.75)
		($Camera3D as Camera3D).look_at_from_position(Vector3(-5.44, 3.14, 7.95), Vector3(-0.4, 1.25, 1.5))

## The side of the gate the camera stands on: -1 is the project's own view from the left, 1 the same view mirrored at the gate's axis, 0 head-on. A take of the same run from
## another side does not replay the footage of another take.
var side := -1.0:
	set(value):
		side = value
		($Camera3D as Camera3D).look_at_from_position(Vector3(4.6 * value, 2.4, 11.5), Vector3(-0.2 * value, 1.2, 0.8))

## The gate as it comes in when its Textures folder is left out: the same material without its texture file, which Godot imports as plain white.
var textured := true:
	set(value):
		textured = value
		for mesh: Node in $Gate.find_children("*", "MeshInstance3D", true, false):
			var instance := mesh as MeshInstance3D
			var material := instance.mesh.surface_get_material(0).duplicate() as BaseMaterial3D
			material.albedo_texture = null
			instance.set_surface_override_material(0, null if value else material)

var view_yaw := 0.0:
	set(value):
		view_yaw = value
		($Camera3D as Camera3D).rotation_degrees.y = value

## A slow glide of the camera forward in metres a second, for a view in which nothing else moves.
var drift := 0.0:
	set(value):
		drift = value
		set_process(drift != 0.0 or turn != 0.0)

## A slow turn of the camera round the vertical axis in degrees a second (positive turns left), together with `drift` for a push-in that is seen on a plain picture.
var turn := 0.0:
	set(value):
		turn = value
		set_process(drift != 0.0 or turn != 0.0)

## The frame of the project as it opens (01-intro): the camera low in front of the two balls on the ground, seen from the front left, the balls held. A recording lets it push in with `drift` and turn with `turn`.
var opening_view := false:
	set(value):
		opening_view = value
		if not value:
			return
		launched = false
		($Camera3D as Camera3D).look_at_from_position(Vector3(-3.0, 1.7, 14.2), Vector3(1.3, 0.6, 8.6))

func _ready() -> void:
	set_process(false)

func _process(delta: float) -> void:
	var camera := $Camera3D as Camera3D
	camera.position -= camera.global_transform.basis.z * drift * delta
	camera.rotate_y(deg_to_rad(turn) * delta)
