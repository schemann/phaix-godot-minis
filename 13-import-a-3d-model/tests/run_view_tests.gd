extends SceneTree
## The check of the recording views: `godot --headless --path . -s tests/run_view_tests.gd`. `shapes/trimesh.tscn` is the finished gate with one ball and its collision shape drawn as a
## translucent solid (`shape_view.gd`) switched on from outside, `shapes/hull.tscn` the same view with the gate of Single Convex and its hull drawn; `tuning.gd` shows the project as it opens,
## with the gate hidden, and the frame of the thumbnail (`thumbnail_view`).

var failures := 0

func _init() -> void:
	await process_frame
	await _opening_project()
	await _opening_view()
	await _thumbnail_view()
	await _trimesh_view()
	await _hull_view()
	print("%s, %d failures" % ["PASS" if failures == 0 else "FAIL", failures])
	quit(1 if failures > 0 else 0)

## The project as it opens: no gate in the picture and nothing of it collides, the balls held on the ground.
func _opening_project() -> void:
	var main := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await physics_frame
	main.set("model_visible", false)
	main.set("launched", false)
	await physics_frame
	_check(not (main.get_node("Gate") as Node3D).visible, "model_visible false takes the gate out of the picture")
	var shapes_on := false
	for shape: Node in main.get_node("Gate").find_children("*", "CollisionShape3D", true, false):
		shapes_on = shapes_on or not (shape as CollisionShape3D).disabled
	_check(not shapes_on, "and nothing of it collides")
	var held := true
	for ball: String in ["Ball", "Ball2"]:
		held = held and (main.get_node(ball) as RigidBody3D).freeze and is_equal_approx((main.get_node(ball) as Node3D).global_position.z, 9.0)
	_check(held, "the two balls stand on the ground at z 9")
	main.queue_free()
	await process_frame

## The opening frame with a seen push-in: the balls held in front of the camera, the camera moves forward with `drift` and turns left with `turn`.
func _opening_view() -> void:
	var main := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await physics_frame
	main.set("model_visible", false)
	main.set("opening_view", true)
	await process_frame
	var camera := main.get_node("Camera3D") as Camera3D
	_check(camera.global_position.is_equal_approx(Vector3(-3.0, 1.7, 14.2)), "opening_view puts the camera low in front of the balls (%s)" % str(camera.global_position))
	var held := true
	for ball: String in ["Ball", "Ball2"]:
		held = held and (main.get_node(ball) as RigidBody3D).freeze and is_equal_approx((main.get_node(ball) as Node3D).global_position.z, 9.0)
	_check(held, "and the two balls are held at z 9")
	var forward := -camera.global_transform.basis.z
	var yaw_before := rad_to_deg(atan2(-forward.x, -forward.z))
	var start := camera.global_position
	main.set("drift", 0.4)
	main.set("turn", 0.5)
	for i in 60:
		await process_frame
	forward = -camera.global_transform.basis.z
	var yaw_after := rad_to_deg(atan2(-forward.x, -forward.z))
	var moved := camera.global_position.distance_to(start)
	_check(moved > 0.05 and absf(yaw_after - yaw_before - 0.5 * moved / 0.4) < 0.05, "drift pushes the camera in and turn turns it left, half a degree for every second of the push (%.3f m, %.3f degrees)" % [moved, yaw_after - yaw_before])
	var space := (main as Node3D).get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(Vector3(0.0, 3.0, 9.0), Vector3(0.0, -1.0, 9.0))
	_check(not space.intersect_ray(ray).is_empty(), "the balls and the ground stay where they were: a ray down at the balls' place meets something")
	main.queue_free()
	await process_frame

## The frame of the thumbnail: the gate three quarters from the front, both balls held, the one aimed at the wall against the stone, the one aimed at the arch at its mouth.
func _thumbnail_view() -> void:
	var main := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await physics_frame
	main.set("thumbnail_view", true)
	for i in 30:
		await physics_frame
	var wall := main.get_node("Ball") as RigidBody3D
	var arch := main.get_node("Ball2") as RigidBody3D
	_check(wall.freeze and arch.freeze, "both balls are held")
	_check(wall.global_position.is_equal_approx(Vector3(1.15, 0.25, 1.645)), "the ball aimed at the wall stands against the stone: front face at z 1.395 plus the radius 0.25 (%s)" % str(wall.global_position))
	_check(arch.global_position.is_equal_approx(Vector3(0.0, 0.25, 1.75)), "the ball aimed at the arch stands at its mouth, 0.35 m in front of the face (%s)" % str(arch.global_position))
	var camera := main.get_node("Camera3D") as Camera3D
	var forward := -camera.global_transform.basis.z
	var yaw := rad_to_deg(atan2(-forward.x, -forward.z))
	_check(is_equal_approx(snappedf(yaw, 0.1), -38.0) and camera.global_position.x < -4.0 and camera.global_position.z > 7.0, "the camera looks at the gate from the front left, 38 degrees off its axis (yaw %.1f)" % yaw)
	var space := (main as Node3D).get_world_3d().direct_space_state
	var to_wall := PhysicsRayQueryParameters3D.create(Vector3(1.15, 0.25, 4.0), Vector3(1.15, 0.25, 1.0))
	to_wall.exclude = [wall.get_rid()]
	_check(not space.intersect_ray(to_wall).is_empty() and (space.intersect_ray(to_wall).position as Vector3).z > 1.38, "the stone is right behind the ball (a ray from the front meets it at z %.3f)" % (space.intersect_ray(to_wall).position as Vector3).z)
	main.queue_free()
	await process_frame

func _trimesh_view() -> void:
	var view := (load("res://shapes/trimesh.tscn") as PackedScene).instantiate()
	root.add_child(view)
	await physics_frame
	await physics_frame
	_check(view.get_node_or_null("Main/Ball") == null and view.get_node("Main/Ball2") != null, "the ball at the wall is out of the scene, the ball at the arch stays")
	var ball := view.get_node("Main/Ball2") as RigidBody3D
	_check(ball.freeze and is_equal_approx(ball.global_position.z, 9.0) and is_equal_approx(ball.global_position.x, 0.0), "the ball at the arch is held at its start")
	var shape := view.get_node("Main/Gate/tower-square-arch/StaticBody3D/CollisionShape3D") as CollisionShape3D
	_check(shape.shape is ConcavePolygonShape3D and not shape.disabled, "the gate has the trimesh its import made")
	_check(shape.get_node_or_null("ShapeView") == null, "the shape is not drawn as the scene opens")
	view.set("shapes_visible", true)
	await physics_frame
	await physics_frame
	var drawn := shape.get_node_or_null("ShapeView") as MeshInstance3D
	_check(drawn != null and drawn.mesh.get_surface_count() == 1, "shapes_visible draws the shape: a child MeshInstance3D with the faces of its debug mesh")
	var faces := drawn.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array
	_check(faces.size() == 308 * 3, "the faces drawn are the 308 triangles of the trimesh (%d vertices)" % faces.size())
	var source := (shape.shape as ConcavePolygonShape3D).get_faces()
	var biggest := 0.0
	for i in source.size():
		biggest = maxf(biggest, (faces[i] - source[i]).length())
	_check(source.size() == faces.size() and biggest < 0.0041 and biggest > 0.0039, "each face lies on the shape's own face, moved 4 mm along its normal (largest move %.4f m)" % biggest)
	var front := 0
	for t in faces.size() / 3:
		if absf(source[t * 3].z - 1.395) < 0.002 and absf(source[t * 3 + 1].z - 1.395) < 0.002 and absf(source[t * 3 + 2].z - 1.395) < 0.002 and faces[t * 3].z > 1.395:
			front += 1
	_check(front > 0, "the faces of the front wall are moved outwards (%d of them in front of z 1.395)" % front)
	var paint := drawn.material_override as StandardMaterial3D
	_check(paint != null and paint.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED and paint.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA and paint.cull_mode == BaseMaterial3D.CULL_DISABLED,
		"its material is unshaded, translucent and shows back faces")
	_check(is_equal_approx(paint.albedo_color.a, 0.35) and is_equal_approx(paint.albedo_color.r, 0.1) and is_equal_approx(paint.albedo_color.g, 0.85) and is_equal_approx(paint.albedo_color.b, 0.25),
		"one colour (green) at alpha 0.35")
	_check(not debug_collisions_hint, "the engine's own drawing of the collision shapes stays off")
	_check(view.get_node("Main/Gate/tower-square-arch/StaticBody3D") is StaticBody3D and shape.is_inside_tree() and not shape.disabled, "the body stands in the tree, the shape enabled")
	view.set("held", false)
	for i in 420:
		await physics_frame
	_check(ball.global_position.z < -1.5, "released, the ball rolls through the open arch (z %.2f)" % ball.global_position.z)
	view.set("shapes_visible", false)
	await physics_frame
	await physics_frame
	_check(shape.get_node_or_null("ShapeView") == null, "false takes the drawing away again")
	view.queue_free()
	await process_frame

## The view of Single Convex for the long video: the project's own gate is out of the picture and its shape is off, the copy with one convex shape stands in its place, the hull is drawn as
## one block when asked, and the released ball stops in front of the closed arch.
func _hull_view() -> void:
	var view := (load("res://shapes/hull.tscn") as PackedScene).instantiate()
	root.add_child(view)
	await physics_frame
	await physics_frame
	_check(view.get_node_or_null("Main/Ball") == null and view.get_node("Main/Ball2") != null, "the ball at the wall is out of the scene, the ball at the arch stays")
	var ball := view.get_node("Main/Ball2") as RigidBody3D
	_check(ball.freeze and is_equal_approx(ball.global_position.z, 9.0), "the ball at the arch is held at its start")
	var own := view.get_node("Main/Gate/tower-square-arch/StaticBody3D/CollisionShape3D") as CollisionShape3D
	_check(not (view.get_node("Main/Gate") as Node3D).visible and own.disabled, "the project's own gate is out of the picture and its trimesh is off")
	var shape := view.get_node("Main/tower-convex/tower-square-arch/StaticBody3D/CollisionShape3D") as CollisionShape3D
	_check(shape.shape is ConvexPolygonShape3D and not shape.disabled and (shape.shape as ConvexPolygonShape3D).points.size() == 8, "the gate in its place has one convex shape of 8 points")
	_check(shape.get_node_or_null("ShapeView") == null, "the hull is not drawn as the scene opens")
	view.set("shapes_visible", true)
	await physics_frame
	var drawn := shape.get_node_or_null("ShapeView") as MeshInstance3D
	_check(drawn != null and drawn.mesh.get_surface_count() == 1, "shapes_visible draws the hull: a child MeshInstance3D with the faces of its debug mesh")
	var paint := drawn.material_override as StandardMaterial3D
	_check(paint != null and is_equal_approx(paint.albedo_color.a, 0.35) and is_equal_approx(paint.albedo_color.r, 1.0) and is_equal_approx(paint.albedo_color.g, 0.1), "one colour (magenta) at alpha 0.35")
	view.set("held", false)
	for i in 420:
		await physics_frame
	_check(ball.global_position.z > 1.3 and ball.linear_velocity.length() < 0.05, "released, the ball stops in front of the closed arch (z %.2f)" % ball.global_position.z)
	view.set("shapes_visible", false)
	await physics_frame
	_check(shape.get_node_or_null("ShapeView") == null, "false takes the drawing away again")
	view.queue_free()
	await process_frame

func _check(condition: bool, text: String) -> void:
	if not condition:
		printerr("FAIL: " + text)
		failures += 1
	else:
		print("ok: " + text)
