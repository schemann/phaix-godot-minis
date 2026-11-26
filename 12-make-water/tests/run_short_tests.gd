extends SceneTree
## The check of the Short's demo: `godot --headless --path . -s tests/run_short_tests.gd`. Exit code 0 when everything holds.

var failures := 0

func _init() -> void:
	await process_frame
	var lesson := FileAccess.get_file_as_string("res://water.gdshader")
	var matte := FileAccess.get_file_as_string("res://short/water_matte.gdshader")
	_check(matte == lesson.replace("\tROUGHNESS = 0.05;\n", ""), "water_matte.gdshader is water.gdshader without the ROUGHNESS line and nothing else")
	_check(not matte.contains("ROUGHNESS") and lesson.contains("ROUGHNESS = 0.05;"), "only the lesson's shader sets the roughness")

	var demo: Node = (load("res://short/roughness.tscn") as PackedScene).instantiate()
	root.add_child(demo)
	await physics_frame
	var water := demo.get_node("Main/Water") as MeshInstance3D
	var material := water.material_override as ShaderMaterial
	_check(material.shader.resource_path == "res://short/water_matte.gdshader", "the demo starts with the water without the ROUGHNESS line")
	_check(material.get_shader_parameter("waves") is NoiseTexture2D, "the demo keeps the lesson's waves, so only the roughness differs")
	demo.call("fix")
	_check(material.shader.resource_path == "res://water.gdshader", "fix() puts the project's own shader back")

	# The code window of the Short (the line "It is the last line of fragment, under ALBEDO and ALPHA."): fragment() of the lesson's own shader, read from the file.
	var panel := demo.get_node("CodeLayer/CodePanel") as Control
	var shown: Array = panel.get("lines")
	var marked: int = panel.get("marked")
	_check(not panel.visible, "the code window is hidden until the take calls code_on()")
	_check(shown.size() == 5 and (shown[0] as String).strip_edges().begins_with("NORMAL_MAP") and shown[shown.size() - 1] == "}", "the code window shows the end of fragment(), from NORMAL_MAP to the closing brace")
	_check(marked == shown.size() - 2 and (shown[marked] as String).strip_edges() == "ROUGHNESS = 0.05;", "ROUGHNESS = 0.05; is the framed line, the last one before the brace")
	_check((shown[marked - 1] as String).contains("ALPHA") and (shown[marked - 2] as String).contains("ALBEDO"), "it stands under ALBEDO and ALPHA, as the voice says")
	var file_lines := lesson.split("\n")
	_check(int(panel.get("first_line")) == 1 + file_lines.find("\tNORMAL_MAP = mix(wide, fine, 0.5);"), "the line numbers are the lesson file's own")
	_check(file_lines[int(panel.get("first_line")) - 1 + marked] == "\tROUGHNESS = 0.05;", "the framed line has the number of the ROUGHNESS line of the file")
	demo.call("code_on")
	await create_timer(0.4).timeout
	_check(panel.visible and panel.modulate.a > 0.99, "code_on() fades the code window in")
	demo.call("code_off")
	await create_timer(0.5).timeout
	_check(not panel.visible, "code_off() takes it away again")

	var main: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await physics_frame
	var lesson_material := (main.get_node("Water") as MeshInstance3D).material_override as ShaderMaterial
	_check(lesson_material != material, "the demo works on a copy and leaves the material of main.tscn alone")

	print("%s, %d failures" % ["PASS" if failures == 0 else "FAIL", failures])
	quit(1 if failures > 0 else 0)

func _check(condition: bool, text: String) -> void:
	if not condition:
		failures += 1
		printerr("FAIL: " + text)
