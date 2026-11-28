extends Node3D
## Not part of the lesson. The finished gate with its collision shape drawn on the stone, for one ball: the project's scene with the ball at the wall taken out, the camera a little closer, and the
## ball at the arch held at its start until a recording lets it go. `shapes_visible` draws the shape of the gate (the trimesh of 308 triangles) as a translucent solid (shape_view.gd): the
## shape's own faces, so what is drawn is what the ball collides with.

const ShapeView := preload("res://shape_view.gd")
const SHAPE_COLOR := Color(0.1, 0.85, 0.25)
const START := Vector3(0.0, 0.25, 9.0)
const SPEED := 4.0
const RADIUS := 0.25

@onready var _main := $Main as Node3D
@onready var _ball := $Main/Ball2 as RigidBody3D

var shapes_visible := false:
	set(value):
		shapes_visible = value
		if value:
			ShapeView.draw($Main/Gate, SHAPE_COLOR)
		else:
			ShapeView.clear($Main/Gate)

var held := true:
	set(value):
		held = value
		_ball.freeze = value
		_ball.global_position = START
		_ball.linear_velocity = Vector3.ZERO if value else Vector3(0.0, 0.0, -SPEED)
		_ball.angular_velocity = Vector3.ZERO if value else Vector3(-SPEED / RADIUS, 0.0, 0.0)

func _ready() -> void:
	var wall_ball := $Main/Ball as Node
	wall_ball.get_parent().remove_child(wall_ball)
	wall_ball.queue_free()
	($Main/Camera3D as Camera3D).look_at_from_position(Vector3(-3.4, 1.7, 7.0), Vector3(0.2, 1.1, 0.4))
	held = true
