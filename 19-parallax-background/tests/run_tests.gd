extends SceneTree
## The project's check: `godot --headless --path . -s tests/run_tests.gd`. Exit code 0 when everything holds.
## The headless engine draws nothing, so how the hall looks is checked only in a recording. What is checked here is what the video says
## about the project: the two layers and their settings, how fast each one moves against the floor, that the camera never sees past a
## picture and its copy, that the layers move with no script of their own, the counter of the recording, the start project, and the
## Short's common mistake (a centered Sprite2D) next to its fix.

var failures := 0
var checks := 0

func _init() -> void:
	await process_frame
	await _check_scene()
	_check_art()
	await _check_speeds()
	await _check_coverage()
	await _check_no_script()
	await _check_counter()
	await _check_tuning()
	_check_start_project()
	await _check_short()
	print("%s, %d checks, %d failures" % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)

func _check(ok: bool, says: String) -> void:
	checks += 1
	if ok:
		print("ok   " + says)
	else:
		failures += 1
		printerr("FAIL " + says)

func _start(path: String, parent: Node = null) -> Node:
	var scene := (load(path) as PackedScene).instantiate()
	(parent if parent != null else root).add_child(scene)
	await physics_frame
	await process_frame
	await process_frame
	return scene

func _stop(scene: Node) -> void:
	scene.get_parent().remove_child(scene)
	scene.free()

## The knight goes to x, and the camera, his child, with him; two frames let the camera and the layers catch up.
func _walk_to(scene: Node, x: float) -> void:
	(scene.get_node("Player") as Node2D).position.x = x
	await process_frame
	await process_frame

## The left edge of what the camera sees, in world pixels.
func _view_left(scene: Node) -> float:
	var camera := scene.get_node("Player/Camera2D") as Camera2D
	return camera.get_screen_center_position().x - camera.get_viewport_rect().size.x / camera.zoom.x / 2.0

func _view_width(scene: Node) -> float:
	var camera := scene.get_node("Player/Camera2D") as Camera2D
	return camera.get_viewport_rect().size.x / camera.zoom.x

func _check_scene() -> void:
	var main := await _start("res://main.tscn")
	var background := main.get_node("Background") as Node2D
	var far := main.get_node("Background/Far") as Parallax2D
	var near := main.get_node("Background/Near") as Parallax2D
	var wall := main.get_node("Background/Far/Wall") as Sprite2D
	var columns := main.get_node("Background/Near/Columns") as Sprite2D
	var floor_sprite := main.get_node("Floor") as Sprite2D
	var camera := main.get_node("Player/Camera2D") as Camera2D
	_check(background.z_index == -2 and floor_sprite.z_index == -1, "Background has Z Index -2, the floor -1, the knight 0: the layers draw behind the floor and the knight")
	_check(far.get_index() < near.get_index(), "Near is below Far in the tree, so it draws in front of the wall")
	_check(far.scroll_scale == Vector2(0.2, 1.0), "Far: Scroll Scale (0.2, 1) (%s)" % far.scroll_scale)
	_check(near.scroll_scale == Vector2(0.5, 1.0), "Near: Scroll Scale (0.5, 1) (%s)" % near.scroll_scale)
	_check(far.repeat_size == Vector2(1280, 0) and near.repeat_size == Vector2(1280, 0), "both layers: Repeat Size (1280, 0)")
	_check(far.repeat_times == 1 and near.repeat_times == 1, "both layers keep Repeat Times 1")
	_check(not wall.centered and not columns.centered and wall.position == Vector2.ZERO and columns.position == Vector2.ZERO,
		"Wall and Columns: Centered off at (0, 0), so each picture's top left is at the layer's (0, 0)")
	_check(wall.modulate.r < 1.0 and columns.modulate == Color.WHITE, "the wall is darkened with Modulate, the columns are not")
	_check(wall.texture.get_size() == Vector2(1280, 720) and columns.texture.get_size() == Vector2(1280, 720),
		"both pictures are the size of the viewport, 1280 x 720")
	_check(Vector2(ProjectSettings.get_setting("display/window/size/viewport_width"), ProjectSettings.get_setting("display/window/size/viewport_height")) == Vector2(1280, 720),
		"the project's viewport is 1280 x 720")
	_check(camera.get_parent().name == "Player" and camera.zoom == Vector2(2, 2), "the camera is a child of the knight, zoom 2")
	_check(not ProjectSettings.get_setting("rendering/2d/snap/snap_2d_transforms_to_pixel"),
		"Snap 2D Transforms to Pixel is off: with it on, Parallax2D rounds the camera's screen offset to whole world pixels, and at zoom 2 a camera that moves 5.33 pixels a frame makes the wall step 5, 4, 0 screen pixels")
	_check(main.get_node("Player").get_script().resource_path == "res://player.gd", "the knight walks with player.gd")
	_stop(main)

func _check_art() -> void:
	var wall := (load("res://art/far_wall.png") as Texture2D).get_image()
	var first := wall.get_region(Rect2i(0, 0, 64, 720))
	var last := wall.get_region(Rect2i(1216, 0, 64, 720))
	_check(first.get_data() == last.get_data(), "the wall's first and last tile columns are the same plain brick, so the repeat seam does not show")
	var columns := (load("res://art/columns.png") as Texture2D).get_image()
	var starts: Array[int] = []
	var inside := false
	for x in columns.get_width():
		var opaque := false
		for y in columns.get_height():
			if columns.get_pixel(x, y).a > 0.5:
				opaque = true
				break
		if opaque and not inside:
			starts.append(x)
		inside = opaque
	var gaps: Array[int] = []
	for i in starts.size():
		gaps.append((starts[(i + 1) % starts.size()] - starts[i] + 1280) % 1280)
	_check(starts.size() == 4 and gaps == [320, 320, 320, 320], "four columns, 320 pixels apart, across the repeat seam too (starts %s)" % [starts])
	var used := columns.get_used_rect()
	_check(used.end.y == 276, "the columns' feet end at y 276, 20 pixels below the floor line at 256, behind the floor (%d)" % used.end.y)

## On screen, a layer moves by its Scroll Scale times the camera's move; the floor moves by the whole move.
func _check_speeds() -> void:
	var main := await _start("res://main.tscn")
	var far := main.get_node("Background/Far") as Parallax2D
	var near := main.get_node("Background/Near") as Parallax2D
	var floor_sprite := main.get_node("Floor") as Sprite2D
	# 1000 to 1400: neither layer reaches its repeat size on the way (the wall scrolls from 72 to 152, the columns from 180 to 380).
	await _walk_to(main, 1000.0)
	var a := [far.global_position.x - _view_left(main), near.global_position.x - _view_left(main), floor_sprite.global_position.x - _view_left(main)]
	await _walk_to(main, 1400.0)
	var b := [far.global_position.x - _view_left(main), near.global_position.x - _view_left(main), floor_sprite.global_position.x - _view_left(main)]
	var moved := [b[0] - a[0], b[1] - a[1], b[2] - a[2]]
	_check(absf(moved[2] + 400.0) <= 1.0, "a walk of 400 pixels moves the floor 400 pixels on screen (%s)" % moved[2])
	_check(absf(moved[1] + 200.0) <= 1.0, "it moves the columns half as far, 200 (%s)" % moved[1])
	_check(absf(moved[0] + 80.0) <= 1.0, "it moves the wall a fifth as far, 80 (%s)" % moved[0])
	_check(absf(far.global_position.y) < 0.01 and absf(near.global_position.y) < 0.01, "Scroll Scale Y 1: both layers stay level with the floor")
	_stop(main)

## For any place of the camera, what it sees of each layer lies inside the picture and its copy (repeat_times 1 draws the children at
## the layer's position and one repeat size to the right).
func _check_coverage() -> void:
	var main := await _start("res://main.tscn")
	var worst := 0.0
	var steps := 0
	for layer_name: String in ["Far", "Near"]:
		var layer := main.get_node("Background/" + layer_name) as Parallax2D
		var sprite := layer.get_child(0) as Sprite2D
		var x := -7000.0
		while x <= 7000.0:
			await _walk_to(main, x)
			var left := _view_left(main) - layer.global_position.x
			var right := left + _view_width(main)
			var from := sprite.position.x + sprite.get_rect().position.x
			var to := from + sprite.get_rect().size.x + layer.repeat_size.x
			worst = maxf(worst, maxf(from - left, right - to))
			steps += 1
			x += 97.0
	_check(worst <= 0.0, "in %d places of the camera, both layers cover what it sees (closest edge %.1f px)" % [steps, worst])
	var view_top := (main.get_node("Player/Camera2D") as Camera2D).get_screen_center_position().y - 180.0
	_check(absf(view_top) < 1.0, "the camera sees y 0 to 360: the pictures (y 0 to 720) and the floor (from 256) fill it")
	_stop(main)

## No script on the layers: the camera calls every Parallax2D of its viewport, and each one sets its own position. A third layer added
## with no script moves at its own Scroll Scale.
func _check_no_script() -> void:
	var main := await _start("res://main.tscn")
	var far := main.get_node("Background/Far") as Parallax2D
	var near := main.get_node("Background/Near") as Parallax2D
	_check(far.get_script() == null and near.get_script() == null and (far.get_child(0) as Node).get_script() == null and (near.get_child(0) as Node).get_script() == null,
		"Far, Near and their sprites have no script")
	var third := Parallax2D.new()
	third.scroll_scale = Vector2(0.7, 1.0)
	var sprite := Sprite2D.new()
	sprite.texture = load("res://art/columns.png") as Texture2D
	sprite.centered = false
	third.add_child(sprite)
	main.get_node("Background").add_child(third)
	await _walk_to(main, 400.0)
	var a := third.global_position.x - _view_left(main)
	await _walk_to(main, 600.0)
	var b := third.global_position.x - _view_left(main)
	_check(absf((b - a) + 140.0) <= 1.0, "a third Parallax2D with Scroll Scale 0.7 and no script moves 140 on screen for a walk of 200 (%s)" % (b - a))
	_stop(main)

## The counter is how far the wall has scrolled through its picture: it runs up to 1280 and starts again at 0. When it does, Far jumps
## back one picture, and what is on screen stays where it was, because the copy stood there.
func _check_counter() -> void:
	var main := await _start("res://main.tscn")
	var far := main.get_node("Background/Far") as Parallax2D
	var before := 0
	var jump_seen := false
	var smooth := true
	var x := 320.0
	var last_screen := far.global_position.x - _view_left(main)
	while x < 7400.0:
		await _walk_to(main, x)
		var now: int = main.call("scrolled")
		var screen := far.global_position.x - _view_left(main)
		if now < before - 600:
			jump_seen = true
			# The picture jumped one repeat size to the right: its copy is where the picture was.
			smooth = smooth and absf((screen - 1280.0) - (last_screen - 0.2 * 8.0)) <= 2.0
		before = now
		last_screen = screen
		x += 8.0
	_check(jump_seen, "walking right, the counter reaches the repeat size and starts again at 0")
	_check(smooth, "at that moment the picture jumps one repeat size, and the copy takes its place on screen")
	_check(int(main.call("scrolled")) >= 0 and int(main.call("scrolled")) < 1280, "the counter stays between 0 and 1280")
	_stop(main)

func _check_tuning() -> void:
	var main := await _start("res://main.tscn")
	var far := main.get_node("Background/Far") as Parallax2D
	var near := main.get_node("Background/Near") as Parallax2D
	main.set("flat", true)
	await _walk_to(main, 400.0)
	var a := [far.global_position.x - _view_left(main), near.global_position.x - _view_left(main)]
	await _walk_to(main, 600.0)
	var b := [far.global_position.x - _view_left(main), near.global_position.x - _view_left(main)]
	_check(absf(b[0] - a[0] + 200.0) <= 1.0 and absf(b[1] - a[1] + 200.0) <= 1.0, "flat: both layers move with the floor (%s, %s)" % [b[0] - a[0], b[1] - a[1]])
	main.set("flat", false)
	_check(is_equal_approx(far.scroll_scale.x, 0.2) and is_equal_approx(near.scroll_scale.x, 0.5), "flat off gives the scroll scales back")
	main.set("step", 0)
	_check(not far.visible and not near.visible, "step 0: no layer, the start project's picture")
	main.set("step", 1)
	_check(far.visible and not near.visible, "step 1: the wall only, after the first step")
	main.set("step", 2)
	main.set("start_x", 2000.0)
	_check((main.get_node("Player") as Node2D).position.x == 2000.0, "start_x puts the knight at x 2000")
	_stop(main)

## docs/film-start/main.tscn is the start project: the scene before the two layers. Read as text (docs/ is not imported).
func _check_start_project() -> void:
	const START := "res://docs/film-start/main.tscn"
	if not FileAccess.file_exists(START):
		print("skip the start project: docs/ is not part of this copy")
		return
	var start := FileAccess.get_file_as_string(START)
	var final := FileAccess.get_file_as_string("res://main.tscn")
	_check(not start.contains("Parallax2D") and start.contains("[node name=\"Background\" type=\"Node2D\" parent=\".\"]\nz_index = -2\n"),
		"the start project has the empty Background (Z Index -2) and no Parallax2D")
	var floor_block := final.substr(final.find("[node name=\"Floor\""), final.find("[node name=\"Player\"") - final.find("[node name=\"Floor\""))
	_check(start.contains(floor_block) and start.contains("[node name=\"Player\" parent=\".\" instance=ExtResource(\"5_player\")]\nposition = Vector2(320, 256)"),
		"its floor and knight are the finished hall's")

## The Short: the same wall, once with the Sprite2D centered (its default) and once with Centered off, in the Short's portrait viewport
## (1080 x 1920, zoom 3). Walking right, the centered wall leaves a gap at the right edge of the view that grows and goes again; the fixed
## one never does.
func _check_short() -> void:
	for variant: String in ["centered", "fixed"]:
		var viewport := SubViewport.new()
		viewport.size = Vector2i(1080, 1920)
		root.add_child(viewport)
		var scene := await _start("res://short/%s.tscn" % variant, viewport)
		var map := scene.get_node("Readout/Map")
		var wall := scene.get_node("Background/Far/Wall") as Sprite2D
		_check(wall.centered == (variant == "centered"), "%s: the wall's Centered is %s" % [variant, wall.centered])
		var widest := 0.0
		var right_side := true
		var phases := 0
		var was_gap := false
		var x := 180.0
		while x < 7000.0:
			await _walk_to(scene, x)
			var s: Dictionary = map.call("spans")
			var gap := 0.0
			for g: Vector2 in s.gaps:
				gap += g.y - g.x
				right_side = right_side and is_equal_approx(g.y, (s.view as Vector2).y)
			widest = maxf(widest, gap)
			if gap > 0.0 and not was_gap:
				phases += 1
			was_gap = gap > 0.0
			x += 16.0
		if variant == "centered":
			_check(widest > 150.0 and right_side, "centered: walking right, a gap opens at the right edge of the view, up to %.0f of its 360 pixels" % widest)
			_check(phases >= 1, "centered: it comes and goes (%d times in 6800 pixels)" % phases)
		else:
			_check(widest == 0.0, "fixed: the view never leaves the picture and its copy")
		var spans: Dictionary = map.call("spans")
		_check(is_equal_approx((spans.copy as Vector2).x - (spans.picture as Vector2).x, 1088.0), "%s: the copy stands one repeat size, 1088, to the right" % variant)
		_stop(scene)
		viewport.queue_free()
