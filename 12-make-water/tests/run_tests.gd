extends SceneTree
## The project's check: `godot --headless --path . -s tests/run_tests.gd`. Exit code 0 when everything holds.
## The headless engine draws nothing and does not compile a shader, so a syntax error in water.gdshader shows only in a real window
## (a recording prints it as an ERROR line); what is checked here is what the video says about the shader and the scene.

var failures := 0

func _init() -> void:
	await process_frame
	var main: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await physics_frame

	for node_name: String in ["WorldEnvironment", "Sun", "Camera3D", "Land", "Dock", "Rocks", "Island", "Trees", "Hills", "Water"]:
		_check(main.has_node(node_name), "the scene has the node %s" % node_name)

	var water := main.get_node("Water") as MeshInstance3D
	_check(water != null, "Water is a MeshInstance3D")
	var plane := water.mesh as PlaneMesh
	_check(plane != null and plane.size == Vector2(40, 40), "Water is a PlaneMesh of 40 by 40 metres, got %s" % str(water.mesh))
	_check(water.position == Vector3(0, 0, -14), "Water sits at the middle of the lake, got %s" % str(water.position))
	var bed := main.get_node("Land/LakeBed") as MeshInstance3D
	var bed_size := (bed.mesh as BoxMesh).size
	_check(absf(bed.position.x - water.position.x) < 0.01 and absf(bed.position.z - water.position.z) < 0.01 and bed_size.x == plane.size.x and bed_size.z == plane.size.y,
		"the plane covers the lake bed exactly, so the water has a bed under it")
	_check(bed.position.y + bed_size.y / 2.0 < water.position.y, "the lake bed lies under the water, not through it")

	var material := water.material_override as ShaderMaterial
	_check(material != null, "the Water has a ShaderMaterial as its Material Override")
	var shader := material.shader
	_check(shader.resource_path == "res://water.gdshader", "the material runs water.gdshader, got %s" % shader.resource_path)
	_check(shader.get_mode() == Shader.MODE_SPATIAL, "the shader is a spatial shader")
	_check(shader.code.contains("NORMAL_MAP") and shader.code.contains("TIME"), "the waves are NORMAL_MAP moved by TIME")
	_check(shader.code.contains("ROUGHNESS = 0.05;"), "the shader sets ROUGHNESS = 0.05")
	_check(shader.code.contains("ALPHA = color.a;"), "the alpha of the colour is the alpha of the water")
	_check(not shader.code.contains("render_mode") and not shader.code.contains("vertex()"), "no render_mode and no vertex function: the plane stays flat")
	var uniforms := {}
	for entry: Dictionary in shader.get_shader_uniform_list():
		uniforms[entry.name] = entry
	_check(uniforms.keys() == ["color", "waves", "speed"], "the shader has the uniforms color, waves, speed in that order, got %s" % str(uniforms.keys()))
	_check(uniforms["color"].type == TYPE_COLOR, "color is a colour")
	_check(uniforms["waves"].type == TYPE_OBJECT, "waves is a texture")
	_check(uniforms["speed"].type == TYPE_FLOAT, "speed is a float")
	_check(FileAccess.get_file_as_string("res://water.gdshader").strip_edges().split("\n").size() == 15, "the whole shader is fifteen lines")

	var waves := material.get_shader_parameter("waves") as NoiseTexture2D
	_check(waves != null, "the Waves slot holds a NoiseTexture2D")
	_check(waves.noise is FastNoiseLite, "the noise is a FastNoiseLite")
	_check(waves.as_normal_map and waves.seamless, "the texture is a seamless normal map")
	_check(waves.width == 512 and waves.height == 512, "the texture is 512 by 512 pixels, got %d by %d" % [waves.width, waves.height])
	var tries := 0
	while waves.get_image() == null and tries < 300:
		tries += 1
		await process_frame
	var image := waves.get_image()
	_check(image != null, "the noise texture is generated")
	if image != null:
		var sum := Vector3.ZERO
		var step := 8
		var count := 0
		for y in range(0, image.get_height(), step):
			for x in range(0, image.get_width(), step):
				var pixel := image.get_pixel(x, y)
				sum += Vector3(pixel.r, pixel.g, pixel.b)
				count += 1
		var mean := sum / count
		_check(absf(mean.x - 0.5) < 0.05 and absf(mean.y - 0.5) < 0.05 and mean.z > 0.85,
			"it reads as a normal map: red and green about 0.5, blue near 1, got %s" % str(mean))

	main.set("speed", 0.4)
	main.set("color_html", "#0b7a6b")
	_check(is_equal_approx(float(material.get_shader_parameter("speed")), 0.4), "speed changes without a code change")
	_check((material.get_shader_parameter("color") as Color).is_equal_approx(Color("#0b7a6b", 0.85)), "color changes without a code change and keeps the alpha")

	main.set("view_yaw", 16.0)
	_check(is_equal_approx((main.get_node("Camera3D") as Camera3D).rotation_degrees.y, 16.0), "the camera turns for a thumbnail frame without a code change")

	main.set("water_visible", false)
	_check(not (main.get_node("Water") as MeshInstance3D).visible, "the project as it opens: the water can be switched off for a take")
	_check(is_equal_approx(main.get_node("Rocks/Buoy").position.y, -1.12) and is_equal_approx(main.get_node("Dock/Boat").position.y, -1.4),
		"without water the buoy and the boat lie on the lake bed instead of hanging over it")
	var dry_buoy := main.get_node("Rocks/Buoy") as MeshInstance3D
	var dry_bed := main.get_node("Land/LakeBed") as MeshInstance3D
	var bed_top := dry_bed.position.y + (dry_bed.mesh as BoxMesh).size.y / 2.0
	var buoy_foot := dry_buoy.position.y - (dry_buoy.mesh as SphereMesh).radius
	_check(buoy_foot <= bed_top and buoy_foot > bed_top - 0.3, "the dry buoy touches the lake bed and sits in it by less than 0.3 m, it neither hangs over the bed nor sinks out of sight")
	main.set("water_visible", true)
	_check(is_equal_approx(main.get_node("Rocks/Buoy").position.y, 0.0) and is_equal_approx(main.get_node("Dock/Boat").position.y, -0.12), "and float again with the water")
	main.set("waves_on", false)
	_check(material.get_shader_parameter("waves") == null, "the Waves slot can be emptied for a take")
	main.set("waves_on", true)
	_check(material.get_shader_parameter("waves") is NoiseTexture2D, "and filled again with the same noise texture")
	main.set("flat_blue", true)
	var paint := (main.get_node("Water") as MeshInstance3D).material_override as StandardMaterial3D
	_check(paint != null and paint.albedo_color.b > paint.albedo_color.r, "the plane can be painted with one flat blue, a plain material without the shader")
	main.set("flat_blue", false)
	_check((main.get_node("Water") as MeshInstance3D).material_override == material, "and gets the shader material back")
	main.set("plane_only", true)
	_check((main.get_node("Water") as MeshInstance3D).material_override == null, "the plane can be shown without a material, as it is after step 1")
	main.set("plane_only", false)
	_check((main.get_node("Water") as MeshInstance3D).material_override == material, "and gets the shader material back")
	main.set("view_low", true)
	var camera := main.get_node("Camera3D") as Camera3D
	_check(camera.position.y < 1.0 and camera.position.y > main.get_node("Water").position.y, "the low view is over the water")
	var waterline_rock := main.get_node("Rocks/RockE") as Node3D
	var rock_top := waterline_rock.global_position + Vector3(0.0, 1.9, 0.0) ## the rock's crown: 0.74 m over the water, its foot 1.45 m under it
	var dock_end := main.get_node("Dock/Post10") as Node3D
	_check(camera.is_position_in_frustum(rock_top) and camera.is_position_in_frustum(dock_end.global_position + Vector3(0.0, 0.5, 0.0)),
		"the low view has a rock at the water line in it, beside the dock's posts, for the lines about where a rock or a post meets the water")
	main.set("view_low", false)
	_check(camera.position.is_equal_approx(Vector3(0.0, 2.3, 8.0)), "and the default view comes back")
	main.set("drift", 1.0)
	await process_frame
	await process_frame
	_check(camera.position.z < 8.0, "the camera can glide forward for a take in which nothing else moves")
	main.set("drift", 0.0)
	var stopped := camera.position
	await process_frame
	_check(camera.position.is_equal_approx(stopped), "and stops when the drift is 0")

	print("%s, %d failures" % ["PASS" if failures == 0 else "FAIL", failures])
	quit(1 if failures > 0 else 0)

func _check(condition: bool, text: String) -> void:
	if not condition:
		failures += 1
		printerr("FAIL: " + text)
