extends RefCounted
## Not part of the lesson. Draws the collision shapes of a model as translucent solids, for a recording: every CollisionShape3D under the model gets a child MeshInstance3D named
## ShapeView that holds the faces of the shape's own debug mesh (Shape3D.get_debug_mesh(): for the trimesh one triangle for every face of the shape, for a convex shape its hull) with an
## unshaded, translucent material of one colour, back faces on. Nothing is invented: the faces drawn are the faces the physics engine collides with, in the shape's own space. Each face
## is drawn BIAS metres in front of itself, along its normal, because the faces of a trimesh lie exactly on the faces of the stone and would flicker against them.

const ALPHA := 0.35
const BIAS := 0.004
const NAME := "ShapeView"

static func draw(model: Node, color: Color) -> void:
	clear(model)
	for node: Node in model.find_children("*", "CollisionShape3D", true, false):
		var holder := node as CollisionShape3D
		if holder.shape == null:
			continue
		var paint := StandardMaterial3D.new()
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		paint.cull_mode = BaseMaterial3D.CULL_DISABLED
		paint.albedo_color = Color(color, ALPHA)
		var view := MeshInstance3D.new()
		view.name = NAME
		view.mesh = faces(holder.shape)
		view.material_override = paint
		view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(view)

static func clear(model: Node) -> void:
	for node: Node in model.find_children(NAME, "MeshInstance3D", true, false):
		node.get_parent().remove_child(node)
		node.queue_free()

## The faces (the triangle surface) of the shape's debug mesh as one triangle list, every triangle moved BIAS along its outward normal (the winding of the debug faces is clockwise seen
## from outside, so the normal is (c - a) x (b - a)).
static func faces(shape: Shape3D) -> ArrayMesh:
	var debug := shape.get_debug_mesh()
	var surface := 0
	for i in debug.get_surface_count():
		if debug.surface_get_primitive_type(i) == Mesh.PRIMITIVE_TRIANGLES:
			surface = i
	var source := debug.surface_get_arrays(surface)
	var points: PackedVector3Array = source[Mesh.ARRAY_VERTEX]
	var index: Variant = source[Mesh.ARRAY_INDEX]
	var order := PackedInt32Array()
	if index is PackedInt32Array and (index as PackedInt32Array).size() > 0:
		order = index
	else:
		order.resize(points.size())
		for i in points.size():
			order[i] = i
	var out := PackedVector3Array()
	for t in order.size() / 3:
		var a := points[order[t * 3]]
		var b := points[order[t * 3 + 1]]
		var c := points[order[t * 3 + 2]]
		var push := (c - a).cross(b - a).normalized() * BIAS
		out.append(a + push)
		out.append(b + push)
		out.append(c + push)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = out
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
