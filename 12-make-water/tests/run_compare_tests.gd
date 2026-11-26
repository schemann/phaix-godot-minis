extends SceneTree
## The check of the cutaway scene: `godot --headless --path . -s tests/run_compare_tests.gd`. Exit code 0 when everything holds.

var failures := 0

func _init() -> void:
	await process_frame
	var scene: Node = (load("res://compare/vertex_waves.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await physics_frame
	var water := scene.get_node("Main/Water") as MeshInstance3D
	var plane := water.mesh as PlaneMesh
	_check(plane.size == Vector2(40.0, 40.0), "the vertex water is the same 40 by 40 m plane as the lesson's")
	_check(plane.get_faces().size() / 3 == 100 * 100 * 2, "it has 99 subdivisions each way, 20000 triangles")
	var shader := (water.material_override as ShaderMaterial).shader
	_check(shader.resource_path == "res://compare/vertex_waves.gdshader", "it uses the vertex shader")
	_check(shader.code.contains("VERTEX.y +="), "the waves come from the vertices")
	_check(not shader.code.contains("NORMAL_MAP"), "and there is no normal map in it")

	var lesson := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(lesson)
	await physics_frame
	var lesson_plane := (lesson.get_node("Water") as MeshInstance3D).mesh as PlaneMesh
	_check(lesson_plane.get_faces().size() / 3 == 2, "the lesson's plane stays at 2 triangles")

	print("%s, %d failures" % ["PASS" if failures == 0 else "FAIL", failures])
	quit(1 if failures > 0 else 0)

func _check(condition: bool, text: String) -> void:
	if not condition:
		failures += 1
		printerr("FAIL: " + text)
