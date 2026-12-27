extends Node3D
## For the video only: draws the player's Reach and every seat's Area3D. A seat that Reach touches turns green.

@export var player: CharacterBody3D

const REACH := Color(0.35, 0.65, 1.0, 0.16)
const SEAT := Color(1.0, 1.0, 1.0, 0.3)
const FOUND := Color(0.25, 0.85, 0.35, 0.6)

var reach: MeshInstance3D = null
var seats: Array[Seat] = []
var marks: Array[MeshInstance3D] = []


func _ready() -> void:
	var area := player.get_node("Reach") as Area3D
	reach = _sphere((area.get_node("CollisionShape3D") as CollisionShape3D).shape as SphereShape3D, false)
	for node: Node in get_parent().find_children("*", "Area3D", true, false):
		if node is Seat:
			seats.append(node as Seat)
			marks.append(_sphere((node.get_node("CollisionShape3D") as CollisionShape3D).shape as SphereShape3D, true))


func _process(_delta: float) -> void:
	var area := player.get_node("Reach") as Area3D
	reach.global_position = (area.get_node("CollisionShape3D") as Node3D).global_position
	_paint(reach, REACH)
	var found := area.get_overlapping_areas()
	for i: int in seats.size():
		marks[i].global_position = (seats[i].get_node("CollisionShape3D") as Node3D).global_position
		_paint(marks[i], FOUND if seats[i] in found else SEAT)


func _sphere(shape: SphereShape3D, on_top: bool) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = shape.radius
	mesh.height = shape.radius * 2.0
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.no_depth_test = on_top
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


func _paint(node: MeshInstance3D, color: Color) -> void:
	(node.material_override as StandardMaterial3D).albedo_color = color
