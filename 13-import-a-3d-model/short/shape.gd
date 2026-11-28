extends Node3D
## Not part of the lesson. The Short's demo: the project's scene seen head-on, one ball rolling at the arch. `convex` swaps the tower for a copy of the same file whose import
## made one convex shape (Shape Type Single Convex, `tower-convex.glb`); false keeps the project's own tower with the collision its import made (Automatic, a trimesh).
## `held` keeps the ball at its start until a recording lets it go.

const ShapeView := preload("res://shape_view.gd")
const TRIMESH_COLOR := Color(0.1, 0.85, 0.25)
const HULL_COLOR := Color(1.0, 0.1, 0.55)
const START := Vector3(0.0, 0.25, 5.0)
const SPEED := 2.0
const RADIUS := 0.25

@onready var _main := $Main as Node3D
@onready var _ball := $Main/Ball2 as RigidBody3D
@onready var _tower := $Main/Gate as Node3D
var _convex_tower: Node3D

var convex := false:
	set(value):
		convex = value
		_tower.visible = not value
		_set_shapes(_tower, not value)
		_convex_tower.visible = value
		_set_shapes(_convex_tower, value)

## Draws the collision shape of each tower as a translucent solid of its own colour (shape_view.gd): the trimesh of the project's tower and the one convex hull of the other. They are
## the shape's own faces, so what is drawn is what the ball collides with. A tower that is hidden takes its drawing with it.
var shapes_visible := false:
	set(value):
		shapes_visible = value
		if value:
			ShapeView.draw(_tower, TRIMESH_COLOR)
			ShapeView.draw(_convex_tower, HULL_COLOR)
		else:
			ShapeView.clear(_tower)
			ShapeView.clear(_convex_tower)

var held := true:
	set(value):
		held = value
		_ball.freeze = value
		_ball.global_position = START
		_ball.linear_velocity = Vector3.ZERO if value else Vector3(0.0, 0.0, -SPEED)
		_ball.angular_velocity = Vector3.ZERO if value else Vector3(-SPEED / RADIUS, 0.0, 0.0)

func _ready() -> void:
	var wall_ball := $Main/Ball as RigidBody3D
	wall_ball.visible = false
	wall_ball.process_mode = Node.PROCESS_MODE_DISABLED
	_convex_tower = (load("res://short/tower-convex.glb") as PackedScene).instantiate() as Node3D
	_convex_tower.name = "tower-convex"
	_main.add_child(_convex_tower)
	var camera := $Main/Camera3D as Camera3D
	camera.look_at_from_position(Vector3(0.0, 1.5, 9.6), Vector3(0.0, 1.35, 0.0))
	convex = false
	held = true

func _set_shapes(model: Node, on: bool) -> void:
	for shape: Node in model.find_children("*", "CollisionShape3D", true, false):
		(shape as CollisionShape3D).disabled = not on
