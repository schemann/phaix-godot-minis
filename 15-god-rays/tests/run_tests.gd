extends SceneTree
## The project's check: `godot --headless --path . -s tests/run_tests.gd`. Exit code 0 when everything holds.
## The headless engine draws nothing, so how the beam, the stripes and the dust look is checked only in a recording; what is checked here is what the
## video says about the scene: the fog, the light, the window that cuts the beam, the fan and its script, the dust.

var failures := 0

func _init() -> void:
	await process_frame
	var main: Node3D = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await physics_frame

	# Every node the checks read, and the meshes they measure, before the first lookup: a missing or renamed one ends the test with its name
	# and exit code 1, never with a script error halfway (Codex review of 47108a1c, item 2)
	var missing := PackedStringArray()
	for node_name: String in ["WorldEnvironment", "Sun", "Camera3D", "Room", "Fan", "FanStand", "Dust"]:
		if not main.has_node(node_name):
			missing.append(node_name)
	for path: String in ["Fan/Hub", "Fan/BladeVertical", "Fan/BladeHorizontal", "FanStand/Foot", "FanStand/Post", "FanStand/Motor",
			"Room/WallLeftBelow", "Room/WallLeftAbove", "Room/WallLeftBack", "Room/WallLeftFront"]:
		var piece := main.get_node_or_null(path) as MeshInstance3D
		if piece == null or piece.mesh == null:
			missing.append(path + " (a MeshInstance3D with a mesh)")
	if main.has_node("Room"):
		for wall: Node in main.get_node("Room").get_children():
			if not (wall is MeshInstance3D and (wall as MeshInstance3D).mesh is BoxMesh):
				missing.append("Room/%s (a MeshInstance3D with a BoxMesh)" % wall.name)
	if not missing.is_empty():
		printerr("FAIL: the scene lacks what the checks read: " + ", ".join(missing))
		print("FAIL, %d missing" % missing.size())
		quit(1)
		return

	# Step 1: the fog of the Environment and the light that shines into it
	var environment := (main.get_node("WorldEnvironment") as WorldEnvironment).environment
	_check(environment.volumetric_fog_enabled, "Volumetric Fog is enabled in the Environment")
	_check(is_equal_approx(environment.volumetric_fog_density, 0.02), "the fog density is 0.02, lower than the default 0.05, got %s" % environment.volumetric_fog_density)
	_check(is_equal_approx(environment.volumetric_fog_anisotropy, 0.6), "the anisotropy is 0.6, light scatters forward, got %s" % environment.volumetric_fog_anisotropy)
	_check(is_equal_approx(environment.volumetric_fog_length, 16.0), "the fog length is 16 metres, got %s" % environment.volumetric_fog_length)
	_check(ProjectSettings.get_setting("rendering/renderer/rendering_method") == "forward_plus", "the project renders with Forward+, the only renderer with volumetric fog")
	_check(ProjectSettings.get_setting("rendering/environment/volumetric_fog/volume_size") == 128 and ProjectSettings.get_setting("rendering/environment/volumetric_fog/volume_depth") == 128,
		"Volume Size and Volume Depth are 128 in the project settings, the default is 64")
	var sun := main.get_node("Sun") as DirectionalLight3D
	_check(sun != null, "the Sun is a DirectionalLight3D")
	_check(sun.shadow_enabled, "the Sun casts shadows, so the walls stop its light")
	_check(is_equal_approx(sun.light_volumetric_fog_energy, 12.0), "the Sun's Volumetric Fog Energy is 12, got %s" % sun.light_volumetric_fog_energy)

	# The window cuts the beam: the sunlight comes in through the opening of the left wall and lands on the floor inside the room
	var travel := -sun.global_transform.basis.z
	_check(travel.x > 0.5 and travel.y < -0.4, "the sunlight travels into the room from the window side and down, got %s" % str(travel))
	var window_centre := Vector3(-3.0, 1.85, -1.5)
	var landing := window_centre + travel * (window_centre.y / -travel.y)
	_check(landing.x > -2.8 and landing.x < 2.8 and landing.z > -3.8 and landing.z < 2.8, "the beam through the window lands on the floor inside the room, at %s" % str(landing))
	for piece: String in ["WallLeftBelow", "WallLeftAbove", "WallLeftBack", "WallLeftFront"]:
		var wall := main.get_node("Room/" + piece) as MeshInstance3D
		var box := AABB(wall.position - (wall.mesh as BoxMesh).size / 2.0, (wall.mesh as BoxMesh).size)
		_check(not box.has_point(window_centre), "the window opening is free of %s" % piece)
	var opening := AABB(Vector3(-3.6, 1.2, -2.2), Vector3(0.6, 1.3, 1.4))
	var walls_with_opening := 0
	for wall: MeshInstance3D in main.get_node("Room").get_children():
		var box := AABB(wall.position - (wall.mesh as BoxMesh).size / 2.0, (wall.mesh as BoxMesh).size)
		if box.intersects(opening.grow(-0.01)):
			walls_with_opening += 1
	_check(walls_with_opening == 0, "no wall piece reaches into the window opening")
	# The opening as the scene builds it, from the inward faces of the wall pieces around it: the sill (top of WallLeftBelow), the lintel
	# (bottom of WallLeftAbove), the reveals (the inner ends of WallLeftBack and WallLeftFront) and the wall's depth in x; the fan checks
	# below measure against these faces, so a moved sill or reveal counts too (Codex review of 47108a1c, item 1)
	var sill := _world_box(main.get_node("Room/WallLeftBelow"))
	var lintel := _world_box(main.get_node("Room/WallLeftAbove"))
	var back_reveal := _world_box(main.get_node("Room/WallLeftBack"))
	var front_reveal := _world_box(main.get_node("Room/WallLeftFront"))
	var window := AABB(Vector3(sill.position.x, sill.end.y, back_reveal.end.z),
		Vector3(sill.size.x, lintel.position.y - sill.end.y, front_reveal.position.z - back_reveal.end.z))
	_check(window.size.y > 0.0 and window.size.z > 0.0, "the wall pieces leave an opening between them, got %s" % str(window))

	# Step 2: the fan and its script
	var fan := main.get_node("Fan") as Node3D
	_check(fan.get_script() == load("res://fan.gd"), "the Fan runs fan.gd")
	_check(is_equal_approx(fan.get("speed"), 1.5), "the fan's speed is 1.5 radians a second")
	_check(absf(fan.position.x - window_centre.x) < 0.3 and absf(fan.position.y - window_centre.y) < 0.1 and absf(fan.position.z - window_centre.z) < 0.1,
		"the fan sits in the window, in the path of the light, at %s" % str(fan.position))
	# Daniel's review of build 2026-12-02 21:31:55, point 1 at 0:07.1: the fan stood in front of the window; every piece of it and its stand stands
	# inside the opening (the wall's depth, x -3.6 to -3.0), so the room shows the window with the fan in it
	for piece: MeshInstance3D in [fan.get_node("Hub"), fan.get_node("BladeVertical"), fan.get_node("BladeHorizontal"), main.get_node("FanStand/Foot"),
			main.get_node("FanStand/Post"), main.get_node("FanStand/Motor")]:
		var piece_box := piece.global_transform * piece.get_aabb()
		_check(piece_box.position.x >= window.position.x - 0.001 and piece_box.end.x <= window.end.x + 0.001,
			"%s stands inside the window opening (x %.3f to %.3f)" % [piece.name, piece_box.position.x, piece_box.end.x])
	# The turning blades sweep a circle around the hub (the fan turns around X): that circle stays inside the opening on all four sides,
	# sill, lintel and both reveals, so a fan that slips sideways, up or down cuts no wall (Opus review of 7ff27e16, finding 3)
	var sweep := 0.0
	for blade: MeshInstance3D in [fan.get_node("BladeVertical"), fan.get_node("BladeHorizontal")]:
		var blade_box := blade.transform * blade.get_aabb()
		for corner in 8:
			var point := blade_box.get_endpoint(corner)
			sweep = maxf(sweep, Vector2(point.y, point.z).length())
	var hub := fan.global_position
	_check(hub.y - sweep >= window.position.y and hub.y + sweep <= window.end.y and hub.z - sweep >= window.position.z and hub.z + sweep <= window.end.z,
		"the turning blades clear sill, lintel and reveals (radius %.4f around y %.3f z %.3f sweeps y %.4f to %.4f, z %.4f to %.4f; the opening is y %.4f to %.4f, z %.4f to %.4f)"
		% [sweep, hub.y, hub.z, hub.y - sweep, hub.y + sweep, hub.z - sweep, hub.z + sweep, window.position.y, window.end.y, window.position.z, window.end.z])
	var lines := FileAccess.get_file_as_string("res://fan.gd").strip_edges().split("\n")
	_check(lines.size() == 6, "fan.gd is six lines, got %d" % lines.size())
	var before := fan.rotation.x
	for i in 30:
		await process_frame
	_check(absf(fan.rotation.x - before) > 0.01, "the fan turns around its X axis by itself")
	_check(is_zero_approx(fan.rotation.y) and is_zero_approx(fan.rotation.z), "the fan turns only around X, out of the window")

	# Step 3: the dust
	var dust := main.get_node("Dust") as GPUParticles3D
	_check(dust.amount == 2000, "the dust has 2000 particles, got %d" % dust.amount)
	_check(is_equal_approx(dust.lifetime, 10.0) and is_equal_approx(dust.preprocess, 10.0), "lifetime and preprocess are 10 seconds, so the dust is in the air at the start")
	var process := dust.process_material as ParticleProcessMaterial
	_check(process != null, "the dust has a ParticleProcessMaterial")
	_check(process.emission_shape == ParticleProcessMaterial.EMISSION_SHAPE_BOX, "the dust comes from a box")
	_check(process.gravity == Vector3.ZERO, "gravity is zero, so the dust floats")
	_check(process.initial_velocity_max <= 0.1 and process.spread == 180.0, "the dust drifts slowly, in every direction")
	var box_world := AABB(dust.position - process.emission_box_extents, process.emission_box_extents * 2.0)
	_check(box_world.has_point(landing.lerp(window_centre, 0.5)), "the middle of the beam lies in the dust's box")
	_check(box_world.size.x * box_world.size.y * box_world.size.z > 20.0, "the box is much bigger than the beam: the dust fills the air, not only the light")
	var quad := dust.draw_pass_1 as QuadMesh
	_check(quad != null and quad.size == Vector2(0.02, 0.02), "every speck is a quad of 2 centimetres")
	var dust_material := quad.material as StandardMaterial3D
	_check(dust_material != null and dust_material.billboard_mode == BaseMaterial3D.BILLBOARD_PARTICLES, "the specks always face the camera")
	_check(dust_material.shading_mode == BaseMaterial3D.SHADING_MODE_PER_PIXEL, "the specks are lit, not unshaded: only the light shows them")
	_check(dust_material.backlight_enabled, "Back Lighting is on, so a speck between the camera and the sun lights up")
	_check(dust_material.blend_mode == BaseMaterial3D.BLEND_MODE_ADD, "Blend Mode Add: a speck only adds light")
	_check(dust_material.disable_ambient_light, "Disable Ambient Light is on: only the sun shows the dust")

	# The defaults the video names
	var fresh := Environment.new()
	_check(is_equal_approx(fresh.volumetric_fog_density, 0.05), "the default fog density is 0.05")
	_check(is_equal_approx(fresh.volumetric_fog_anisotropy, 0.2), "the default anisotropy is 0.2")
	_check(is_equal_approx(fresh.volumetric_fog_length, 64.0), "the default fog length is 64 metres")
	var probe := DirectionalLight3D.new()
	_check(is_equal_approx(probe.light_volumetric_fog_energy, 1.0), "the default Volumetric Fog Energy of a light is 1")
	_check(not probe.shadow_enabled, "a new DirectionalLight3D casts no shadows")
	probe.free()
	_check(QuadMesh.new().size == Vector2(1, 1), "a new QuadMesh is 1 by 1 metre")

	# The recording helpers of tuning.gd
	main.set("fog_on", false)
	_check(not environment.volumetric_fog_enabled, "tuning: fog_on false switches the fog off")
	main.set("fog_on", true)
	main.set("shadows", false)
	_check(not sun.shadow_enabled, "tuning: shadows false switches the shadows off")
	main.set("shadows", true)
	main.set("light_on", false)
	_check(not sun.visible, "tuning: light_on false switches the sun off")
	main.set("light_on", true)
	main.set("dust_on", false)
	_check(not dust.visible, "tuning: dust_on false hides the dust")
	main.set("dust_on", true)
	main.set("fan_on", false)
	before = fan.rotation.x
	for i in 10:
		await process_frame
	_check(is_equal_approx(fan.rotation.x, before), "tuning: fan_on false stops the fan")
	main.set("fan_on", true)
	main.set("dust_add", false)
	_check(dust_material.blend_mode == BaseMaterial3D.BLEND_MODE_MIX, "tuning: dust_add false is Blend Mode Mix")
	main.set("dust_add", true)
	main.set("dust_backlight", false)
	_check(not dust_material.backlight_enabled, "tuning: dust_backlight false switches Back Lighting off")
	main.set("dust_backlight", true)
	main.set("dust_ambient", true)
	_check(not dust_material.disable_ambient_light, "tuning: dust_ambient true lets the ambient light reach the dust")
	main.set("dust_ambient", false)
	main.set("fog_energy", 1.0)
	_check(is_equal_approx(sun.light_volumetric_fog_energy, 1.0), "tuning: fog_energy sets the Sun's Volumetric Fog Energy")
	main.set("fog_energy", 12.0)
	var camera := main.get_node("Camera3D") as Camera3D
	main.set("front_view", true)
	_check(camera.global_position.is_equal_approx(Vector3(2.5, 1.55, 2.4)), "tuning: front_view puts the camera in front of the room")
	_check(camera.is_position_in_frustum(fan.global_position), "tuning: front_view sees the fan in the window")
	main.set("thumb_view", true)
	_check(camera.global_position.is_equal_approx(Vector3(1.6, 1.8, 1.6)), "tuning: thumb_view puts the camera at the right of the room")
	_check(camera.is_position_in_frustum(fan.global_position), "tuning: thumb_view sees the fan in the window")
	var fan_on_screen := camera.unproject_position(fan.global_position)
	var screen := camera.get_viewport().get_visible_rect().size
	_check(fan_on_screen.x > screen.x * 2.0 / 3.0, "tuning: thumb_view has the window and its fan in the right third")

	print("%s, %d failures" % ["PASS" if failures == 0 else "FAIL", failures])
	quit(1 if failures > 0 else 0)

func _world_box(piece: MeshInstance3D) -> AABB:
	return piece.global_transform * piece.get_aabb()

func _check(condition: bool, text: String) -> void:
	if not condition:
		failures += 1
		printerr("FAIL: " + text)
