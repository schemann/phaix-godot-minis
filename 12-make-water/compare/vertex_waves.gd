extends Node3D
## Not part of the lesson. The other way to make waves, for one cutaway: the same lake, but the water moves its vertices with a sine in vertex()
## and has no normal map. A plane of 2 triangles has nothing to move, so the plane gets 99 subdivisions each way (20000 triangles).

@onready var _water := $Main/Water as MeshInstance3D

func _ready() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(40.0, 40.0)
	plane.subdivide_width = 99
	plane.subdivide_depth = 99
	_water.mesh = plane
	var material := ShaderMaterial.new()
	material.shader = load("res://compare/vertex_waves.gdshader") as Shader
	_water.material_override = material
