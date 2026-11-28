extends SceneTree
## The check of the size views (step 1): `godot --headless --path . -s tests/run_scale_tests.gd`. The copy of the file at Root Scale 1.0 is the same file with one import setting different,
## it is 1.01 m tall with an arch of 0.51 m, and the scene `scale1/gap.tscn` shows it, or the project's own gate at Root Scale 3.0, with the balls held next to it.

var failures := 0

func _init() -> void:
	await process_frame
	var plain := FileAccess.get_file_as_bytes("res://models/tower-square-arch.glb")
	var copy := FileAccess.get_file_as_bytes("res://scale1/tower-scale1.glb")
	_check(plain.size() > 0 and plain == copy, "the Root Scale 1.0 copy is the same file, byte for byte")
	_check(FileAccess.get_file_as_bytes("res://models/Textures/colormap.png") == FileAccess.get_file_as_bytes("res://scale1/Textures/colormap.png"), "its Textures folder holds the same picture, byte for byte")

	var small_settings := FileAccess.get_file_as_string("res://scale1/tower-scale1.glb.import")
	var project_settings := FileAccess.get_file_as_string("res://models/tower-square-arch.glb.import")
	_check(small_settings.contains("nodes/root_scale=1.0") and small_settings.contains("nodes/apply_root_scale=true") and small_settings.contains("nodes/root_name=\"\"")
		and small_settings.contains("_subresources={}"), "its import is the Import dock's default: Root Scale 1.0, Apply Root Scale on, no Root Name, no physics")
	var expected := _params(project_settings).replace("nodes/root_scale=3.0", "nodes/root_scale=1.0").replace("nodes/root_name=\"Gate\"", "nodes/root_name=\"\"")
	expected = expected.substr(0, expected.find("_subresources=")) + "_subresources={}\n" + expected.substr(expected.find("}\n}\n}\n") + 6)
	_check(_params(small_settings) == expected, "it differs from the project's import in Root Scale, Root Name and the generated physics, and in nothing else")

	var small := (load("res://scale1/tower-scale1.glb") as PackedScene).instantiate() as Node3D
	var mesh_node := small.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var size := mesh_node.mesh.get_aabb().size
	_check(size.is_equal_approx(Vector3(0.93, 1.01, 0.93)) or (absf(size.x - 0.93) < 0.005 and absf(size.y - 1.01) < 0.005 and absf(size.z - 0.93) < 0.005),
		"at Root Scale 1.0 the gate is 0.93 by 1.01 by 0.93 m: %s" % str(size))
	_check(small.get_child_count() == 1 and small.name.begins_with("tower-square-arch"), "the root of the file as it comes in is %s" % small.name)
	var width := await _opening_width(small, mesh_node)
	_check(width > 0.50 and width < 0.53, "the arch is 0.51 m wide at Root Scale 1.0 (measured %.3f m), and a ball is 0.5 m across" % width)
	small.free()

	var gap := (load("res://scale1/gap.tscn") as PackedScene).instantiate()
	root.add_child(gap)
	await physics_frame
	var balls: Array[RigidBody3D] = [gap.get_node("Main/Ball") as RigidBody3D, gap.get_node("Main/Ball2") as RigidBody3D]
	_check(gap.get("small") == true and gap.get_node("Main/tower-scale1").visible and not gap.get_node("Main/Gate").visible, "the scene opens on the Root Scale 1.0 copy, the project's own gate is out of the picture")
	_check(balls[0].freeze and balls[1].freeze and is_equal_approx(balls[0].global_position.z, 0.9) and is_equal_approx(balls[1].global_position.z, 0.9) and is_equal_approx(balls[0].global_position.x, 1.15)
		and is_equal_approx(balls[1].global_position.x, 0.0), "both balls are held next to the small gate, at the arch (x 0) and at the wall (x 1.15)")
	for i in 60:
		await physics_frame
	_check(is_equal_approx(balls[1].global_position.z, 0.9) and is_equal_approx(balls[1].global_position.y, 0.25), "they stay where they are held")
	var big_mesh := (gap.get_node("Main/Gate") as Node3D).find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	gap.set("small", false)
	await physics_frame
	_check(gap.get_node("Main/Gate").visible and not gap.get_node("Main/tower-scale1").visible and is_equal_approx(balls[1].global_position.z, 1.9), "false shows the project's own gate, and the balls stand in front of it")
	_check(absf(big_mesh.mesh.get_aabb().size.y - 3.03) < 0.01, "which is 3.03 m tall: %.3f" % big_mesh.mesh.get_aabb().size.y)
	var shapes_on := true
	for shape: Node in gap.get_node("Main/Gate").find_children("*", "CollisionShape3D", true, false):
		shapes_on = shapes_on and not (shape as CollisionShape3D).disabled
	_check(shapes_on, "with the collision its import made switched on")
	gap.queue_free()
	await process_frame

	print("%s, %d failures" % ["PASS" if failures == 0 else "FAIL", failures])
	quit(1 if failures > 0 else 0)

## The width of the open arch at 0.3 m up: rays along z through a trimesh of the mesh, the free stretch of x around the middle.
func _opening_width(model: Node3D, mesh_node: MeshInstance3D) -> float:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = mesh_node.mesh.create_trimesh_shape()
	body.add_child(shape)
	root.add_child(body)
	root.add_child(model)
	body.transform = mesh_node.transform
	await physics_frame
	await physics_frame
	var space := (body as Node3D).get_world_3d().direct_space_state
	var left := 0.0
	while left > -1.0 and not _hit(space, left - 0.002, 0.3):
		left -= 0.002
	var right := 0.0
	while right < 1.0 and not _hit(space, right + 0.002, 0.3):
		right += 0.002
	root.remove_child(model)
	body.queue_free()
	await process_frame
	return right - left

## The options of an .import file (everything from [params] on).
func _params(text: String) -> String:
	return text.substr(text.find("[params]"))

func _hit(space: PhysicsDirectSpaceState3D, x: float, y: float) -> bool:
	var query := PhysicsRayQueryParameters3D.create(Vector3(x, y, 4.0), Vector3(x, y, -4.0))
	return not space.intersect_ray(query).is_empty()

func _check(condition: bool, text: String) -> void:
	if not condition:
		printerr("FAIL: " + text)
		failures += 1
	else:
		print("ok: " + text)
