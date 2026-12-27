extends Node3D
## For the video only: draws the player's collision shape, yellow while it is off, green while it is on.

@export var player: CharacterBody3D
@export var only_when_on := false ## draw nothing while the shape is off

const ON := Color(0.25, 0.85, 0.35, 0.4)
const OFF := Color(1.0, 0.85, 0.3, 0.4)

var capsule := MeshInstance3D.new()
var material := StandardMaterial3D.new()


func _ready() -> void:
	var shape := player.get_node("CollisionShape3D") as CollisionShape3D
	var mesh := CapsuleMesh.new()
	mesh.radius = (shape.shape as CapsuleShape3D).radius
	mesh.height = (shape.shape as CapsuleShape3D).height
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	capsule.mesh = mesh
	capsule.material_override = material
	capsule.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(capsule)


func _process(_delta: float) -> void:
	var shape := player.get_node("CollisionShape3D") as CollisionShape3D
	capsule.global_position = shape.global_position
	capsule.visible = not (only_when_on and shape.disabled)
	material.albedo_color = OFF if shape.disabled else ON
