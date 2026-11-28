extends Node3D
## Not part of the lesson. The gate with Single Convex, for the long video: the same view as shapes/trimesh.tscn (the project's scene with the ball at the wall taken out, the camera a little
## closer), but the gate is the copy of the same file whose import made one convex shape (`short/tower-convex.glb`, Shape Type Single Convex). `shapes_visible` draws that hull as a
## translucent magenta block (shape_view.gd): the shape's own faces, so what is drawn is what the ball collides with. The ball at the arch is held at its start until a recording lets it go;
## it rolls at the arch and stops in front of the block, as if the doorway were closed.

const ShapeView := preload("res://shape_view.gd")
const HULL_COLOR := Color(1.0, 0.1, 0.55)
const START := Vector3(0.0, 0.25, 9.0)
const SPEED := 4.0
const RADIUS := 0.25

@onready var _main := $Main as Node3D
@onready var _ball := $Main/Ball2 as RigidBody3D
var _hull_gate: Node3D

var shapes_visible := false:
	set(value):
		shapes_visible = value
		if value:
			ShapeView.draw(_hull_gate, HULL_COLOR)
		else:
			ShapeView.clear(_hull_gate)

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
	var own_gate := $Main/Gate as Node3D
	own_gate.visible = false
	for shape: Node in own_gate.find_children("*", "CollisionShape3D", true, false):
		(shape as CollisionShape3D).disabled = true
	_hull_gate = (load("res://short/tower-convex.glb") as PackedScene).instantiate() as Node3D
	_hull_gate.name = "tower-convex"
	_main.add_child(_hull_gate)
	($Main/Camera3D as Camera3D).look_at_from_position(Vector3(-3.4, 1.7, 7.0), Vector3(0.2, 1.1, 0.4))
	held = true
