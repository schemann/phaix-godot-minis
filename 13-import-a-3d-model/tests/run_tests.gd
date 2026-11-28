extends SceneTree
## The project's check: `godot --headless --path . -s tests/run_tests.gd`. Exit code 0 when everything holds.
## The headless engine imports the model and runs the physics, so what the lesson says about the file, the import settings and the collision is checked here.
## What it cannot check is how the editor dialogs look (a recording shows them).

const MODEL := "res://models/tower-square-arch.glb"
const SCALE := 3.0

var failures := 0

func _init() -> void:
	await process_frame
	await _scene_and_model()
	await _import_settings()
	await _collision_outcomes()
	await _opening()
	await _tuning()
	print("%s, %d failures" % ["PASS" if failures == 0 else "FAIL", failures])
	quit(1 if failures > 0 else 0)

func _scene_and_model() -> void:
	var main := _main()
	root.add_child(main)
	await physics_frame
	for node_name: String in ["WorldEnvironment", "Sun", "Camera3D", "Ground", "Gate", "Ball", "Ball2"]:
		_check(main.has_node(node_name), "the scene has the node %s" % node_name)

	var packed := load(MODEL) as PackedScene
	_check(packed != null, "the glb file imports as a PackedScene")
	var model := packed.instantiate()
	_check(model is Node3D and model.get_child_count() == 1, "its root is a Node3D with one child")
	_check(model.name == "Gate", "the Import dock's Root Name makes the root of the imported scene Gate (empty it would be tower-square-arch2: the mesh node has the file's own name), so the editor names a dragged-in instance Gate; got %s" % model.name)
	var mesh_node := model.get_child(0) as MeshInstance3D
	_check(mesh_node != null and mesh_node.name == "tower-square-arch", "the child is the MeshInstance3D named like the model in the file")
	_check(mesh_node.mesh.get_faces().size() / 3 == 308, "the mesh has the 308 triangles of the file")
	var material := mesh_node.mesh.surface_get_material(0) as BaseMaterial3D
	_check(material != null and material.albedo_texture != null and material.albedo_texture.resource_path == "res://models/Textures/colormap.png",
		"the material reads the colormap from the Textures folder next to the file, got %s" % str(material.albedo_texture if material else null))
	model.free()

	var tower := main.get_node("Gate") as Node3D
	_check(tower.scale == Vector3.ONE, "the instance of the model stays at scale 1, the size is in the mesh (Apply Root Scale)")
	var box := _mesh_box(tower)
	_check(is_equal_approx(box.size.x, 0.93 * SCALE) and is_equal_approx(box.size.z, 0.93 * SCALE) and absf(box.size.y - 1.01 * SCALE) < 0.001,
		"Root Scale 3.0 makes the tower 2.79 by 3.03 by 2.79 metres (0.93 by 1.01 by 0.93 in the file), got %s" % str(box.size))
	_check(absf(box.position.y) < 0.001 and absf(box.position.x + box.size.x / 2.0) < 0.001, "its origin is at the middle of its foot, so it stands on the ground at y 0")
	var ground := main.get_node("Ground") as StaticBody3D
	_check(absf(ground.position.y + 0.2) < 0.001 and is_equal_approx((ground.get_node("MeshInstance3D") as MeshInstance3D).mesh.get_aabb().size.y, 0.4),
		"the top of the ground is at y 0, where the tower's foot is")
	main.queue_free()
	await process_frame

func _import_settings() -> void:
	var settings := FileAccess.get_file_as_string(MODEL + ".import")
	_check(settings.contains("importer=\"scene\"") and settings.contains("type=\"PackedScene\""), "the glb is imported as a scene")
	_check(settings.contains("nodes/root_scale=3.0") and settings.contains("nodes/apply_root_scale=true"), "the Import dock: Root Scale 3.0, Apply Root Scale on (its default)")
	_check(settings.contains("nodes/root_name=\"Gate\"") and settings.contains("nodes/root_type=\"\""), "the Import dock: Root Name Gate, Root Type empty (its default)")
	_check(settings.contains("\"PATH:tower-square-arch\": {\n\"generate/physics\": true\n}"),
		"the Advanced Import Settings: Generate > Physics on the mesh node, nothing else changed (Body Type and Shape Type stay at StaticBody3D and Automatic)")
	_check(not settings.contains("physics/shape_type") and not settings.contains("physics/body_type"), "no Shape Type and no Body Type is written: both are at their defaults")

	var packed := load(MODEL) as PackedScene
	var model := packed.instantiate()
	var body := model.get_node("tower-square-arch/StaticBody3D") as StaticBody3D
	_check(body != null, "the importer made a StaticBody3D under the mesh node")
	var shape_node := model.get_node("tower-square-arch/StaticBody3D/CollisionShape3D") as CollisionShape3D
	_check(shape_node != null, "and a CollisionShape3D under the body")
	var shape := shape_node.shape as ConcavePolygonShape3D
	_check(shape != null, "Automatic made a trimesh (ConcavePolygonShape3D) for a static body, got %s" % str(shape_node.shape))
	_check(shape.get_faces().size() / 3 == 308, "the trimesh has one face for every one of the 308 triangles of the mesh")
	var faces := shape.get_faces()
	var low := faces[0]
	var high := faces[0]
	for p in faces:
		low = low.min(p)
		high = high.max(p)
	_check((high - low).is_equal_approx(Vector3(0.93, 1.01, 0.93) * SCALE), "the shape was made from the scaled mesh, so it is as big as the picture, got %s" % str(high - low))
	_check(model.find_children("*", "CollisionShape3D", true, false).size() == 1, "one shape in all")
	model.free()
	await process_frame

## What the lesson shows: with the collision the ball aimed at the wall stops, the one aimed at the arch rolls through; without it both pass; without the model both pass.
func _collision_outcomes() -> void:
	var with_collision := await _roll({})
	_check(with_collision.wall > 1.4 and with_collision.wall < 1.9 and with_collision.wall_speed < 0.05,
		"with the collision the ball aimed at the wall stops against it and stays there, it does not bounce back (z %.2f, speed %.3f after 7 s)" % [with_collision.wall, with_collision.wall_speed])
	_check(with_collision.arch < -1.5, "and the ball aimed at the arch rolls through it (z %.2f)" % with_collision.arch)
	var without := await _roll({"collision": false})
	_check(without.wall < -1.5 and without.arch < -1.5, "without the collision both balls roll through the stone (z %.2f and %.2f)" % [without.wall, without.arch])
	var no_model := await _roll({"model_visible": false})
	_check(no_model.wall < -1.5 and no_model.arch < -1.5, "before the model is in the scene both balls roll on")
	var hidden_then_shown := await _roll({"model_visible": false, "collision": true})
	_check(hidden_then_shown.wall < -1.5, "a hidden model does not collide, even with its collision on")

func _roll(settings: Dictionary) -> Dictionary:
	var main := _main()
	root.add_child(main)
	for key: String in settings:
		main.set(key, settings[key])
	await physics_frame
	var wall := main.get_node("Ball") as RigidBody3D
	var arch := main.get_node("Ball2") as RigidBody3D
	var started := wall.linear_velocity
	for i in 30:
		await physics_frame
	var speed := arch.linear_velocity.length()
	for i in 390:
		await physics_frame
	var result := {"wall": wall.position.z, "arch": arch.position.z, "started": started, "speed": speed, "wall_speed": wall.linear_velocity.length()}
	main.queue_free()
	await process_frame
	return result

## The arch is open where the ball rolls and closed where the wall is: rays through the shape of the project's own tower.
func _opening() -> void:
	var main := _main()
	root.add_child(main)
	await physics_frame
	await physics_frame
	var space := (main as Node3D).get_world_3d().direct_space_state
	_check(not _hit(space, 0.0, 1.0), "the arch is open at x 0, 1 m up")
	_check(not _hit(space, 0.0, 2.3), "and 2.3 m up, under its top")
	_check(_hit(space, 0.0, 2.7), "and closed above its top (2.7 m)")
	_check(not _hit(space, 0.6, 1.0) and not _hit(space, -0.6, 1.0), "it is open 0.6 m to each side of the middle")
	_check(_hit(space, 1.0, 1.0) and _hit(space, -1.0, 1.0), "and closed at 1.0 m, where the walls are")
	_check(_hit(space, 1.15, 1.0), "the ball that is aimed at the wall (x 1.15) meets stone")
	var ball := main.get_node("Ball") as RigidBody3D
	var arch_ball := main.get_node("Ball2") as RigidBody3D
	_check(is_equal_approx(ball.position.x, 1.15) and is_equal_approx(arch_ball.position.x, 0.0), "the balls start at x 1.15 and x 0")
	var sphere := (ball.get_node("CollisionShape3D") as CollisionShape3D).shape as SphereShape3D
	_check(sphere.radius == 0.25 and absf(ball.position.y - 0.25) < 0.001, "a ball has a radius of 0.25 m and starts on the ground")
	_check(sphere.radius * 2.0 < 1.54 * 0.4, "a ball (0.5 m across) is much smaller than the 1.54 m wide opening, so only a shape that fills the opening can stop it")
	main.queue_free()
	await process_frame

func _tuning() -> void:
	var launch := await _roll({})
	_check(launch.speed > 3.7, "the balls roll at about 4 m/s (%.2f after half a second, rolling and not sliding)" % launch.speed)
	var main := _main()
	root.add_child(main)
	await physics_frame
	main.set("launched", false)
	var ball := main.get_node("Ball2") as RigidBody3D
	_check(ball.freeze and ball.linear_velocity == Vector3.ZERO and is_equal_approx(ball.global_position.z, 9.0), "launched false holds the balls at their start")
	main.set("launched", true)
	_check(not ball.freeze and is_equal_approx(ball.linear_velocity.z, -4.0), "and launched true lets them go with the speed the Inspector gave them")
	main.set("side", 1.0)
	var camera_side := main.get_node("Camera3D") as Camera3D
	_check(is_equal_approx(camera_side.position.x, 4.6), "the camera can stand on the other side of the gate for a take of its own")
	main.set("side", 0.0)
	_check(is_equal_approx(camera_side.position.x, 0.0), "or head-on")
	main.set("side", -1.0)
	_check(is_equal_approx(camera_side.position.x, -4.6) and is_equal_approx(camera_side.position.y, 2.4), "and goes back to the project's own view")
	var gate_mesh := main.get_node("Gate/tower-square-arch") as MeshInstance3D
	main.set("textured", false)
	_check((gate_mesh.get_surface_override_material(0) as BaseMaterial3D).albedo_texture == null, "the gate shows without its texture, as it comes in without the Textures folder")
	main.set("textured", true)
	_check(gate_mesh.get_surface_override_material(0) == null, "and with it again")
	main.set("view_yaw", 16.0)
	_check(is_equal_approx((main.get_node("Camera3D") as Camera3D).rotation_degrees.y, 16.0), "the camera turns for a thumbnail frame without a code change")
	main.set("drift", 1.0)
	var camera := main.get_node("Camera3D") as Camera3D
	var z := camera.position.z
	await process_frame
	await process_frame
	_check(camera.position.z != z, "the camera can glide for a take in which nothing else moves")
	main.set("drift", 0.0)
	main.queue_free()
	await process_frame

func _main() -> Node:
	return (load("res://main.tscn") as PackedScene).instantiate()

func _hit(space: PhysicsDirectSpaceState3D, x: float, y: float) -> bool:
	var query := PhysicsRayQueryParameters3D.create(Vector3(x, y, 8.0), Vector3(x, y, -8.0))
	return not space.intersect_ray(query).is_empty()

func _mesh_box(node: Node) -> AABB:
	var box := AABB()
	var first := true
	for mi: Node in node.find_children("*", "MeshInstance3D", true, false):
		var world := (mi as Node3D).global_transform * (mi as MeshInstance3D).get_aabb()
		box = world if first else box.merge(world)
		first = false
	return box

func _check(condition: bool, text: String) -> void:
	if not condition:
		failures += 1
		printerr("FAIL: " + text)
