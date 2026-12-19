extends SceneTree
## The project's check: `godot --headless --path . -s tests/run_tests.gd`. Exit code 0 when everything holds.
## The headless engine draws nothing, so how the walk looks is checked only in a recording; what is checked here is what the video says about
## the scene: the figure, the AnimationPlayer and the AnimationTree, the blend space with its two points, the code that sets the blend position
## from the speed, and the measured walk (the steps grow with the blend position, the feet of the walk move at about the top speed).

var failures := 0

func _init() -> void:
	await process_frame
	var main: Node3D = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await physics_frame

	var missing := PackedStringArray()
	for path: String in ["WorldEnvironment", "Sun", "Floor", "Floor/Mesh", "Floor/Shape", "Player", "Player/CollisionShape3D", "Player/Model",
			"Player/AnimationPlayer", "Player/AnimationTree", "Camera3D"]:
		if not main.has_node(path):
			missing.append(path)
	if not missing.is_empty():
		printerr("FAIL: the scene lacks what the checks read: " + ", ".join(missing))
		print("FAIL, %d missing" % missing.size())
		quit(1)
		return

	var player := main.get_node("Player") as CharacterBody3D
	var model := main.get_node("Player/Model") as Node3D
	var animation_player := main.get_node("Player/AnimationPlayer") as AnimationPlayer
	var tree := main.get_node("Player/AnimationTree") as AnimationTree
	var skeleton := model.find_child("Skeleton3D", true, false) as Skeleton3D

	# The start project: the figure, its skin, its size, its facing, the two animations
	_check(player.get_script() == load("res://player.gd"), "the Player runs player.gd")
	var mesh := model.find_child("characterMedium", true, false) as MeshInstance3D
	var skin := mesh.mesh.surface_get_material(0) as StandardMaterial3D
	_check(skin != null and skin.albedo_texture != null and skin.albedo_texture.resource_path == "res://character/Skins/adventurer.png",
		"the figure wears the adventurer skin (the import's external material character/skin.tres)")
	var box := mesh.global_transform * mesh.get_aabb()
	_check(absf(box.position.y) < 0.01, "the feet stand on the floor, the lowest point at y %.4f" % box.position.y)
	_check(box.size.y > 1.75 and box.size.y < 1.85, "the figure is about 1.8 m tall at scale 0.48, measured %.3f m" % box.size.y)
	var left_toes := skeleton.get_bone_global_rest(skeleton.find_bone("LeftToes")).origin
	var left_foot := skeleton.get_bone_global_rest(skeleton.find_bone("LeftFoot")).origin
	_check(left_toes.z > left_foot.z, "the toes point along +Z: the figure faces +Z, so the script turns it with atan2(x, z)")
	_check(animation_player.root_node == NodePath("../Model"), "the AnimationPlayer's tracks start at the Model")
	_check(animation_player.has_animation("idle/Idle") and animation_player.has_animation("walk/Walk"), "the AnimationPlayer has idle/Idle and walk/Walk")
	var idle := animation_player.get_animation("idle/Idle")
	var walk := animation_player.get_animation("walk/Walk")
	_check(idle.loop_mode == Animation.LOOP_LINEAR and walk.loop_mode == Animation.LOOP_LINEAR, "idle and walk loop (their import settings)")
	_check(is_equal_approx(idle.length, walk.length), "idle and walk are the same length, %.4f and %.4f s" % [idle.length, walk.length])
	_check(animation_player.autoplay == &"", "Autoplay on Load is off: the AnimationTree plays the animations")

	# Step 1: the AnimationTree and its blend space
	_check(tree.active, "the AnimationTree is active")
	_check(tree.anim_player == NodePath("../AnimationPlayer"), "Anim Player points at the AnimationPlayer")
	_check(tree.get_node(tree.root_node) == model, "the tree's root node is the Model, the one of the AnimationPlayer")
	var space := tree.tree_root as AnimationNodeBlendSpace1D
	_check(space != null, "the Tree Root is an AnimationNodeBlendSpace1D")
	_check(is_zero_approx(space.min_space) and is_equal_approx(space.max_space, 1.0), "Min Space 0, Max Space 1 (the default)")
	_check(space.get_blend_point_count() == 2, "the blend space has two points")
	_check(space.blend_mode == AnimationNodeBlendSpace1D.BLEND_MODE_INTERPOLATED, "the points are mixed, not switched (Blend Mode Interpolated)")
	var point_idle := space.get_blend_point_node(0) as AnimationNodeAnimation
	var point_walk := space.get_blend_point_node(1) as AnimationNodeAnimation
	_check(point_idle != null and point_idle.animation == &"idle/Idle" and is_zero_approx(space.get_blend_point_position(0)), "idle sits at 0")
	_check(point_walk != null and point_walk.animation == &"walk/Walk" and is_equal_approx(space.get_blend_point_position(1), 0.9), "walk sits at 0.9")
	_check(is_equal_approx(space.get_blend_point_position(1), float(player.get("SPEED"))), "walk sits at the top speed of player.gd")
	var params := PackedStringArray()
	for property: Dictionary in tree.get_property_list():
		params.append(str(property.name))
	_check(params.has("parameters/blend_position"), "the tree has the parameter parameters/blend_position")

	# Step 2: the code
	var source := FileAccess.get_file_as_string("res://player.gd")
	_check(source.contains("@onready var animation_tree: AnimationTree = $AnimationTree"), "player.gd keeps the tree in an on ready variable")
	_check(source.contains("\tanimation_tree[\"parameters/blend_position\"] = velocity.length()"), "player.gd sets the blend position with square brackets")
	_check(source.find("move_and_slide()") < source.find("animation_tree[\"parameters/blend_position\"]"), "the blend position is set after move_and_slide")

	# Play: up held, the speed ramps up and the blend position follows it; let go, both go back to zero
	Input.action_press("ui_up")
	var samples := {}
	for tick in 120:
		await physics_frame
		if tick in [29, 53, 71]:
			samples[tick] = [player.velocity.length(), float(tree.get("parameters/blend_position"))]
	Input.action_release("ui_up")
	for tick: int in samples:
		var pair: Array = samples[tick]
		_check(is_equal_approx(pair[0], pair[1]), "the blend position is the speed at tick %d: %.3f and %.3f" % [tick, pair[0], pair[1]])
	_check(samples[29][0] > 0.4 and samples[29][0] < 0.6, "after 0.5 s the speed is in between, %.3f m/s" % samples[29][0])
	_check(is_equal_approx(samples[53][0], 0.9), "after 0.9 s the speed is the top speed 0.9, got %.3f" % samples[53][0])
	_check(is_equal_approx(samples[71][0], 0.9), "after 1.2 s it stays at the top speed, got %.3f" % samples[71][0])
	_check(player.position.z < -0.5, "up walks the Player along -Z, to z %.2f" % player.position.z)
	_check(absf(wrapf(model.rotation.y - PI, -PI, PI)) < 0.05, "the figure turns to the way it walks, %.1f degrees" % rad_to_deg(model.rotation.y))
	for tick in 60:
		await physics_frame
	_check(is_zero_approx(player.velocity.length()) and is_zero_approx(float(tree.get("parameters/blend_position"))),
		"let go, the speed and the blend position are back at 0")

	# The walk as measured: with the tree advanced by hand, the steps grow with the blend position (half the blend, half the step), and in the
	# full walk the toe that stands on the floor moves back at about the top speed, so the feet do not slide
	var mode := tree.callback_mode_process
	tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var step_half := _step_length(tree, skeleton, 0.45, model.scale.y)
	var step_full := _step_length(tree, skeleton, 0.9, model.scale.y)
	_check(step_full > 0.4 and step_full < 0.5, "a full step reaches %.3f m" % step_full)
	_check(absf(step_half / step_full - 0.5) < 0.03, "at half the blend position the step is half as long, %.3f m against %.3f m" % [step_half, step_full])
	var foot := _foot_speed(tree, skeleton, model.scale.y)
	_check(foot > 0.8 and foot < 1.0, "the feet of the walk move back over the floor at about the top speed, %.3f m/s" % foot)
	tree.callback_mode_process = mode

	# The Short: set() takes a wrong path without a word, and the value goes nowhere
	tree.set("parameters/blend_positon", 0.5)
	_check(tree.get("parameters/blend_positon") == null, "set() with a wrong path changes nothing: the tree has no such parameter")

	# The defaults the video names
	var fresh_space := AnimationNodeBlendSpace1D.new()
	_check(is_equal_approx(fresh_space.min_space, -1.0) and is_equal_approx(fresh_space.max_space, 1.0), "a new blend space runs from -1 to 1")
	_check(is_equal_approx(fresh_space.snap, 0.1), "a new blend space snaps to 0.1")
	var fresh_tree := AnimationTree.new()
	_check(fresh_tree.active, "a new AnimationTree is active")
	fresh_tree.free()

	# The recording helper of tuning.gd: the project as it opens
	main.set("tree_on", false)
	await process_frame
	_check(not tree.active and animation_player.current_animation == &"idle/Idle", "tuning: tree_on false plays idle on the AnimationPlayer, as the start project")
	main.set("tree_on", true)
	_check(tree.active and not animation_player.is_playing(), "tuning: tree_on true hands the figure back to the tree")
	main.set("hold_blend", 0.0)
	Input.action_press("ui_up")
	for tick in 60:
		await physics_frame
	Input.action_release("ui_up")
	_check(player.velocity.length() > 0.8 and is_zero_approx(float(tree.get("parameters/blend_position"))), "tuning: hold_blend 0 keeps the tree in idle while the Player moves")
	main.set("sweep_seconds", 1.0)
	for tick in 30:
		await physics_frame
	var mid := float(tree.get("parameters/blend_position"))
	for tick in 40:
		await physics_frame
	_check(mid > 0.3 and mid < 0.6 and is_equal_approx(float(tree.get("parameters/blend_position")), 0.9), "tuning: sweep_seconds 1 sweeps the blend position from 0 to 0.9 (%.2f after half a second)" % mid)
	main.set("sweep_seconds", 0.0)
	main.set("hold_blend", -1.0)
	main.set("other_way", true)
	main.set("slow_up", 0.4)
	for tick in 90:
		await physics_frame
	_check(not tree.active and animation_player.current_animation == &"walk/Walk" and absf(player.velocity.length() - 0.36) < 0.01,
		"tuning: other_way plays walk with play() while slow_up 0.4 walks at %.2f m/s" % player.velocity.length())
	main.set("slow_up", 0.0)
	for tick in 90:
		await physics_frame
	_check(animation_player.current_animation == &"idle/Idle" and player.velocity.length() < 0.01, "tuning: let go, other_way plays idle again")
	main.queue_free()
	await process_frame

	# The Short's two scenes with the typo: the Player moves at full speed and the blend position stays at 0, with set() and with the brackets
	# (the brackets also print an error with the path and the line; the headless check cannot read the output, a recording shows it)
	for scene: String in ["res://short/typo_set.tscn", "res://short/typo_brackets.tscn"]:
		if scene.contains("brackets"):
			# The brackets make the engine print the Short's error on purpose: this line marks it as expected
			print("EXPECTED ERROR: Invalid assignment of property or key 'parameters/blend_positon'")
		var typo: Node3D = (load(scene) as PackedScene).instantiate()
		root.add_child(typo)
		await physics_frame
		Input.action_press("ui_left")
		for tick in 70:
			await physics_frame
		Input.action_release("ui_left")
		var typo_tree := typo.get_node("Player/AnimationTree") as AnimationTree
		var typo_player := typo.get_node("Player") as CharacterBody3D
		_check(is_equal_approx(typo_player.velocity.length(), 0.9) and is_zero_approx(float(typo_tree.get("parameters/blend_position"))),
			"%s: the Player moves at %.2f m/s, the blend position stays at %.2f" % [scene, typo_player.velocity.length(), float(typo_tree.get("parameters/blend_position"))])
		var readout := typo.get_node("Readout")
		if scene.contains("set"):
			_check(int(readout.get("error_count")) == 0, "%s: set() prints no error, the readout says so" % scene)
		else:
			var said: Array = readout.get("errors")
			_check(int(readout.get("error_count")) > 0 and str(said[0]).contains("'parameters/blend_positon'") and str(said[1]).ends_with("player.gd:18)"),
				"%s: the readout holds the engine's error with the path and the line: %s / %s" % [scene, said[0] if said.size() > 0 else "", said[1] if said.size() > 1 else ""])
		typo.queue_free()
		await process_frame

	print("%s, %d failures" % ["PASS" if failures == 0 else "FAIL", failures])
	quit(1 if failures > 0 else 0)

## How far a toe travels along the figure's forward axis in one cycle of the blend at `blend`, in metres.
func _step_length(tree: AnimationTree, skeleton: Skeleton3D, blend: float, scale: float) -> float:
	tree.set("parameters/blend_position", blend)
	for i in 60:
		tree.advance(1.0 / 120.0)
	var low := INF
	var high := -INF
	for i in 140:
		tree.advance(1.0 / 120.0)
		var toe := skeleton.get_bone_global_pose(skeleton.find_bone("LeftToes")).origin * scale
		low = minf(low, toe.z)
		high = maxf(high, toe.z)
	return high - low

## In the full walk: the median backward speed of each toe while it stands on the floor (within 4 mm of its lowest point), the mean of both.
func _foot_speed(tree: AnimationTree, skeleton: Skeleton3D, scale: float) -> float:
	tree.set("parameters/blend_position", 0.9)
	for i in 60:
		tree.advance(1.0 / 120.0)
	var tracks := {"LeftToes": [], "RightToes": []}
	for i in 256:
		tree.advance(1.0 / 120.0)
		for bone: String in tracks:
			(tracks[bone] as Array).append(skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin * scale)
	var total := 0.0
	for bone: String in tracks:
		var points: Array = tracks[bone]
		var low := INF
		for p: Vector3 in points:
			low = minf(low, p.y)
		var speeds: Array = []
		for k in range(1, points.size()):
			var a: Vector3 = points[k - 1]
			var b: Vector3 = points[k]
			if a.y < low + 0.004 and b.y < low + 0.004:
				speeds.append((a.z - b.z) * 120.0)
		speeds.sort()
		total += float(speeds[speeds.size() / 2]) if speeds.size() > 0 else 0.0
	return total / 2.0

func _check(condition: bool, text: String) -> void:
	if not condition:
		failures += 1
		printerr("FAIL: " + text)
	else:
		print("ok: " + text)
