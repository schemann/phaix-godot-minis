extends SceneTree
## The check of the Short's demo: `godot --headless --path . -s tests/run_short_tests.gd`. The same model with one convex shape stops a ball in the open arch, the project's own
## tower lets it through.

func _init() -> void:
	await process_frame
	var failures := 0

	var plain := FileAccess.get_file_as_bytes("res://models/tower-square-arch.glb")
	var copy := FileAccess.get_file_as_bytes("res://short/tower-convex.glb")
	failures += _check(plain.size() > 0 and plain == copy, "the Short's copy is the same file, byte for byte")
	var settings := FileAccess.get_file_as_string("res://short/tower-convex.glb.import")
	failures += _check(settings.contains("nodes/root_scale=3.0") and settings.contains("nodes/root_name=\"Gate\"") and settings.contains("\"physics/shape_type\": 1") and settings.contains("\"generate/physics\": true"),
		"its import has the project's Root Scale and Root Name and Single Convex (1) as its Shape Type")
	var plain_settings := FileAccess.get_file_as_string("res://models/tower-square-arch.glb.import")
	failures += _check(_params(settings).replace(",\n\"physics/shape_type\": 1", "") == _params(plain_settings),
		"its import differs in one setting: Shape Type Single Convex (1) instead of Automatic")

	var convex := (load("res://short/tower-convex.glb") as PackedScene).instantiate()
	var shape := convex.get_node("tower-square-arch/StaticBody3D/CollisionShape3D") as CollisionShape3D
	var hull := shape.shape as ConvexPolygonShape3D
	failures += _check(hull != null and hull.points.size() == 8, "Single Convex made one convex shape of 8 points, a box")
	var low := hull.points[0]
	var high := hull.points[0]
	for p in hull.points:
		low = low.min(p)
		high = high.max(p)
	failures += _check((high - low).is_equal_approx(Vector3(2.79, 3.03, 2.79)), "as big as the whole tower: %s" % str(high - low))
	convex.free()

	var blocked := await _roll(true)
	var through := await _roll(false)
	failures += _check(blocked > 1.3, "with the convex shape the ball stops in front of the open arch (z %.2f)" % blocked)
	failures += _check(through < -1.5, "with the project's own trimesh it rolls through (z %.2f)" % through)

	var scene := (load("res://short/shape.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await physics_frame
	var ball := scene.get_node("Main/Ball2") as RigidBody3D
	failures += _check(ball.freeze and is_equal_approx(ball.global_position.z, 5.0) and not (scene.get_node("Main/Ball") as Node3D).visible, "the ball is held at its start, the other ball is out of the picture")
	var space := (scene as Node3D).get_world_3d().direct_space_state
	scene.set("convex", true)
	await physics_frame
	await physics_frame
	failures += _check(_hit(space, 0.0, 1.0), "with the convex tower a ray through the middle of the arch meets the hull")
	failures += _check(not scene.get_node("Main/Gate").visible and scene.get_node("Main/tower-convex").visible, "the convex copy is the one in view")
	var hull_shape := scene.get_node("Main/tower-convex/tower-square-arch/StaticBody3D/CollisionShape3D") as CollisionShape3D
	var mesh_shape := scene.get_node("Main/Gate/tower-square-arch/StaticBody3D/CollisionShape3D") as CollisionShape3D
	failures += _check(hull_shape.get_node_or_null("ShapeView") == null and mesh_shape.get_node_or_null("ShapeView") == null, "no shape is drawn as the scene opens")
	scene.set("shapes_visible", true)
	await physics_frame
	await physics_frame
	var hull_view := hull_shape.get_node_or_null("ShapeView") as MeshInstance3D
	var mesh_view := mesh_shape.get_node_or_null("ShapeView") as MeshInstance3D
	failures += _check(hull_view != null and mesh_view != null, "shapes_visible draws the shape of each tower as a MeshInstance3D with the shape's own debug mesh")
	var hull_faces := hull_view.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array
	failures += _check(hull_faces.size() == 12 * 3, "the hull is drawn as the 12 triangles of its 8 points (a block of %d vertices)" % hull_faces.size())
	var low_face := hull_faces[0]
	var high_face := hull_faces[0]
	for p in hull_faces:
		low_face = low_face.min(p)
		high_face = high_face.max(p)
	failures += _check((high_face - low_face).is_equal_approx(Vector3(2.79 + 0.008, 3.03 + 0.008, 2.79 + 0.008)), "as big as the whole tower plus 4 mm on each side: %s" % str(high_face - low_face))
	var hull_paint := hull_view.material_override as StandardMaterial3D
	var mesh_paint := mesh_view.material_override as StandardMaterial3D
	failures += _check(hull_paint.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED and hull_paint.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA and hull_paint.cull_mode == BaseMaterial3D.CULL_DISABLED
		and is_equal_approx(hull_paint.albedo_color.a, 0.35), "the material is unshaded, translucent (alpha 0.35) and shows back faces")
	failures += _check(not hull_paint.albedo_color.is_equal_approx(mesh_paint.albedo_color), "each shape has its own colour")
	failures += _check(hull_view.is_visible_in_tree() and not mesh_view.is_visible_in_tree(), "with the convex tower in view only its hull is drawn")
	failures += _check(not debug_collisions_hint, "the engine's own drawing of the collision shapes stays off")
	failures += _check(_hit(space, 0.0, 1.0) and hull_shape.get_parent() is StaticBody3D and not hull_shape.disabled, "and the convex hull still stands in the arch")
	scene.set("shapes_visible", false)
	await physics_frame
	failures += _check(hull_shape.get_node_or_null("ShapeView") == null and mesh_shape.get_node_or_null("ShapeView") == null, "false takes the drawings away again")
	scene.set("convex", false)
	await physics_frame
	await physics_frame
	failures += _check(not _hit(space, 0.0, 1.0), "with the project's tower the same ray goes through")
	scene.queue_free()
	await process_frame

	print("%s, %d failures" % ["PASS" if failures == 0 else "FAIL", failures])
	quit(1 if failures > 0 else 0)

func _roll(convex: bool) -> float:
	var scene := (load("res://short/shape.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	scene.set("convex", convex)
	await physics_frame
	scene.set("held", false)
	for i in 420:
		await physics_frame
	var z := (scene.get_node("Main/Ball2") as RigidBody3D).position.z
	scene.queue_free()
	await process_frame
	return z

## The options of an .import file (everything from [params] on): what the Import dock and the Advanced Import Settings wrote.
func _params(text: String) -> String:
	return text.substr(text.find("[params]"))

func _hit(space: PhysicsDirectSpaceState3D, x: float, y: float) -> bool:
	var query := PhysicsRayQueryParameters3D.create(Vector3(x, y, 8.0), Vector3(x, y, -8.0))
	return not space.intersect_ray(query).is_empty()

func _check(condition: bool, text: String) -> int:
	if not condition:
		printerr("FAIL: " + text)
		return 1
	return 0
