extends SceneTree
## The project's check: `godot --headless --path . -s tests/run_tests.gd` (after one `godot --headless --path . --import`).
## Exit code 0 when everything holds. It runs the checks on the project as it is at 60 and at 30 frames a second, then once per broken
## variant below, each in an engine of its own: a variant changes one line of a script or the shader, or one property of a scene, and the
## checks must catch it.
## The headless engine draws nothing and never emits the signal in which a Trail3D collects its points, so a helper node emits it once per
## frame. How the trail looks is checked only in a window.

const WATCHDOG := 120.0 ## Game seconds: a script error stops a check function, not the engine, so the run is ended from outside.
const BALL_TRAIL := "Path3D/PathFollow3D/Ball/Trail3D"
const SWORD_TRAIL := "Sword/Trail3D"

## name: [kind, what is changed, what replaces it, a part of the check that must fail]
const BROKEN := {
	"ball_stands": ["script", "progress += speed * delta", "pass", "about speed times lifetime"],
	"shader_times_1": ["shader", "COLOR.rgb * 4.0", "COLOR.rgb", "above 1.0 in the shader"],
	"shader_no_billboard": ["shader", "VERTEX += CUSTOM0.w * binormal;", "", "keeps the billboard code"],
	"shader_skip_transform": ["shader", "unshaded, cull_disabled", "unshaded, skip_vertex_transform, cull_disabled", "skip_vertex_transform"],
	"shader_no_alpha": ["shader", "ALPHA = COLOR.a;", "ALPHA = 1.0;", "alpha of the trail colour"],
	"no_width_curve": ["scene", "no_width_curve", "", "narrows from the head"],
	"empty_new_curve": ["scene", "empty_new_curve", "", "narrows from the head"],
	"solid_tail": ["scene", "solid_tail", "", "fades out toward the tail"],
	"overbright_gradient": ["scene", "overbright_gradient", "", "inside 0 to 1"],
	"trail_at_the_hand": ["scene", "trail_at_the_hand", "", "sits at the tip"],
	"emitting_never_off": ["scene", "emitting_never_off", "", "no trail before the swing"],
	"long_lifetime": ["scene", "long_lifetime", "", "gone before the next swing"],
	"no_pause": ["scene", "no_pause", "", "gone before the next swing"],
	"trail_turned_on_its_side": ["scene", "trail_turned_on_its_side", "", "stays across its direction of travel"],
	"open_path": ["scene", "open_path", "", "closed loop"],
	"short_billboard": ["scene", "short_billboard", "", "lies in the plane of the swing"],
	"short_not_rotated": ["scene", "short_not_rotated", "", "along the blade"],
	"before_shows_a_trail": ["scene", "before_shows_a_trail", "", "shows no trail"],
	"no_floor": ["scene", "no_floor", "", "floor lies under"],
	"camera_level": ["scene", "camera_level", "", "camera looks down"],
	"flat_path": ["scene", "flat_path", "", "into the depth"],
	"ball_min_section_default": ["scene", "ball_min_section_default", "", "Min Section Length 0.05"],
}

var failures := 0
var checks := 0
var fps := 60
var case := ""
var _held: Array[Resource] = [] ## a changed resource has to stay loaded, or the next load reads the file again


## Emits, once per frame and after every other node, the signal in which Trail3D collects its points.
class Drawer:
	extends Node

	func _process(_delta: float) -> void:
		RenderingServer.frame_pre_draw.emit()


func _init() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--case="):
			case = argument.trim_prefix("--case=")
		elif argument.begins_with("--fps="):
			fps = int(argument.trim_prefix("--fps="))
	if case.is_empty():
		_run_all()
		return
	create_timer(WATCHDOG).timeout.connect(func() -> void:
		printerr("FAIL the watchdog: the checks did not finish")
		quit(3))
	await process_frame
	var drawer := Drawer.new()
	drawer.process_priority = 10000
	root.add_child(drawer)
	if BROKEN.has(case) and not _break_code(BROKEN[case]):
		printerr("FAIL the variant %s could not be applied" % case)
		quit(2)
		return
	_check_setup()
	await _check_ball()
	await _check_swing()
	await _check_emitting()
	await _check_nodes_and_restart()
	_check_short()
	await _check_short_swing()
	await _check_demos()
	_check_engine_facts()
	print("%s, %d checks, %d failures" % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)


## Every case in an engine of its own: a changed script or shader stays changed for as long as its engine runs.
func _run_all() -> void:
	var bad := 0
	var runs: Array = [["clean", 60], ["clean", 30]]
	for name: String in BROKEN.keys():
		runs.append([name, 60])
	for run: Array in runs:
		var name: String = run[0]
		var rate: int = run[1]
		var output: Array = []
		var code := OS.execute(OS.get_executable_path(), ["--headless", "--fixed-fps", str(rate), "--path", ProjectSettings.globalize_path("res://"),
			"-s", "res://tests/run_tests.gd", "--", "--case=" + name, "--fps=%d" % rate], output, true)
		var text := String(output[0])
		var summary := ""
		for line: String in text.split("\n"):
			if line.begins_with("PASS, ") or line.begins_with("FAIL, "):
				summary = line
		if name == "clean":
			print("--- the project as it is, %d frames a second" % rate)
			print(text.strip_edges())
			var errors := text.contains("ERROR:") or text.contains("WARNING:")
			if code != 0 or errors:
				bad += 1
				printerr("FAIL the project as it is: exit %d%s" % [code, ", and the engine reports an error or a warning" if errors else ""])
			continue
		var caught := ""
		for line: String in text.split("\n"):
			if line.begins_with("FAIL ") and line.contains(String(BROKEN[name][3])):
				caught = line
		var failed := code == 1 and not caught.is_empty()
		print("%s broken %-24s exit %d, %s | %s" % ["ok  " if failed else "FAIL", name, code, summary, caught])
		if not failed:
			bad += 1
			printerr(text)
	print("%s, the project at 60 and 30 fps and %d broken variants, %d wrong" % ["PASS" if bad == 0 else "FAIL", BROKEN.size(), bad])
	quit(0 if bad == 0 else 1)


func _check(ok: bool, says: String) -> void:
	checks += 1
	if ok:
		print("ok   " + says)
	else:
		failures += 1
		printerr("FAIL " + says)


# --- broken variants ---

func _break_code(variant: Array) -> bool:
	if variant[0] == "script":
		var script := load("res://ball.gd") as GDScript
		_held.append(script)
		if not script.source_code.contains(String(variant[1])):
			return false
		script.source_code = script.source_code.replace(String(variant[1]), String(variant[2]))
		return script.reload() == OK
	if variant[0] == "shader":
		var shader := load("res://trail.gdshader") as Shader
		_held.append(shader)
		if not shader.code.contains(String(variant[1])):
			return false
		shader.code = shader.code.replace(String(variant[1]), String(variant[2]))
	return true


## The scene as saved, with the one property changed that the running variant breaks.
func _instance(path: String) -> Node3D:
	var scene := (load(path) as PackedScene).instantiate() as Node3D
	if BROKEN.has(case) and BROKEN[case][0] == "scene":
		_break_scene(scene, path)
	return scene


func _break_scene(scene: Node3D, path: String) -> void:
	var is_short := path.begins_with("res://short/")
	var ball := scene.get_node_or_null(BALL_TRAIL) as Trail3D
	var sword := scene.get_node_or_null(SWORD_TRAIL) as Trail3D
	match String(BROKEN[case][1]):
		"no_width_curve":
			if ball:
				ball.width_curve = null
		"empty_new_curve":
			if ball:
				ball.width_curve = Curve.new()
		"solid_tail":
			if ball:
				var solid := ball.color_gradient.duplicate() as Gradient
				solid.set_color(1, Color(solid.get_color(1), 1.0))
				ball.color_gradient = solid
		"overbright_gradient":
			if ball:
				var bright := ball.color_gradient.duplicate() as Gradient
				bright.set_color(0, Color(4, 2, 0.4, 1))
				ball.color_gradient = bright
		"trail_at_the_hand":
			if sword and not is_short:
				sword.position = Vector3.ZERO
		"emitting_never_off":
			if not is_short:
				_change_swing(scene, func(swing: Animation) -> void: swing.remove_track(swing.find_track(^"Sword/Trail3D:emitting", Animation.TYPE_VALUE)))
		"long_lifetime":
			if sword and not is_short:
				sword.lifetime = 1.6
		"no_pause":
			if not is_short:
				_change_swing(scene, func(swing: Animation) -> void: swing.length = 1.3)
		"trail_turned_on_its_side":
			if ball:
				ball.rotation_degrees.x = 90.0
		"open_path":
			if scene.has_node("Path3D"):
				var path_node := scene.get_node("Path3D") as Path3D
				path_node.curve = path_node.curve.duplicate() as Curve3D
				path_node.curve.remove_point(path_node.curve.point_count - 1)
		"short_billboard":
			if sword and path == "res://short/swoosh.tscn":
				sword.mesh_alignment = LineBase3D.MESH_ALIGNMENT_BILLBOARD
		"short_not_rotated":
			if sword and path == "res://short/swoosh.tscn":
				sword.rotation = Vector3.ZERO
		"before_shows_a_trail":
			if path == "res://demo/before.tscn":
				sword.visible = true
		"no_floor":
			if scene.has_node("Floor"):
				scene.get_node("Floor").free()
		"camera_level":
			if scene.has_node("Camera3D"):
				(scene.get_node("Camera3D") as Camera3D).rotation = Vector3.ZERO
		"flat_path":
			if scene.has_node("Path3D"):
				var flat_node := scene.get_node("Path3D") as Path3D
				flat_node.curve = flat_node.curve.duplicate() as Curve3D
				for i in flat_node.curve.point_count:
					var point := flat_node.curve.get_point_position(i)
					flat_node.curve.set_point_position(i, Vector3(point.x, point.y, 0.0))
					flat_node.curve.set_point_in(i, flat_node.curve.get_point_in(i) * Vector3(1, 1, 0))
					flat_node.curve.set_point_out(i, flat_node.curve.get_point_out(i) * Vector3(1, 1, 0))
		"ball_min_section_default":
			if ball:
				ball.min_section_length = 0.2


func _change_swing(scene: Node, change: Callable) -> void:
	var player := scene.get_node("AnimationPlayer") as AnimationPlayer
	var library := player.get_animation_library(&"").duplicate() as AnimationLibrary
	var swing := library.get_animation(&"swing").duplicate(true) as Animation
	change.call(swing)
	library.remove_animation(&"swing")
	library.add_animation(&"swing", swing)
	player.remove_animation_library(&"")
	player.add_animation_library(&"", library)


# --- helpers ---

func _start(path := "res://main.tscn") -> Node3D:
	var scene := _instance(path)
	root.add_child(scene)
	current_scene = scene
	return scene


func _stop(scene: Node) -> void:
	scene.queue_free()
	await _frames(2)


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _seconds(time: float) -> void:
	await _frames(roundi(time * fps))


# --- the checks ---

func _check_setup() -> void:
	_check(ProjectSettings.get_setting("rendering/renderer/rendering_method") == "forward_plus", "the project uses the Forward+ renderer")
	var main := _instance("res://main.tscn")
	var short := _instance("res://short/swoosh.tscn")
	for scene: Node3D in [main, short]:
		var environment := (scene.get_node("WorldEnvironment") as WorldEnvironment).environment
		_check(environment.glow_enabled, "%s: glow is on in the WorldEnvironment" % scene.name)
	_check(main.find_children("*", "Trail3D", true, false).size() == 2 and main.has_node(BALL_TRAIL) and main.has_node(SWORD_TRAIL),
		"main.tscn has two Trail3D nodes, one on the ball and one on the sword")
	var ball := main.get_node(BALL_TRAIL) as Trail3D
	var sword := main.get_node(SWORD_TRAIL) as Trail3D
	_check(is_equal_approx(ball.lifetime, 0.6) and is_equal_approx(ball.width, 0.75) and ball.mesh_alignment == LineBase3D.MESH_ALIGNMENT_BILLBOARD
		and is_equal_approx(ball.min_section_length, 0.05), "the ball's trail: Lifetime 0.6, Width 0.75, Billboard, Min Section Length 0.05")
	_check(is_equal_approx(sword.lifetime, 0.5) and is_equal_approx(sword.width, 0.5) and sword.mesh_alignment == LineBase3D.MESH_ALIGNMENT_BILLBOARD
		and is_equal_approx(sword.min_section_length, 0.2), "the sword's trail: Lifetime 0.5, Width 0.5, Billboard, Min Section Length left at 0.2")
	for trail: Trail3D in [ball, sword]:
		var at := "ball" if trail == ball else "sword"
		var curve := trail.width_curve
		_check(curve != null and curve.point_count == 2 and is_equal_approx(curve.sample(0.0), 1.0) and is_zero_approx(curve.sample(1.0)),
			"the %s's Width Curve narrows from the head (1) to the tail (0)" % at)
		var gradient := trail.color_gradient
		_check(gradient != null and is_equal_approx(gradient.sample(0.0).a, 1.0) and is_zero_approx(gradient.sample(1.0).a),
			"the %s's Color Gradient fades out toward the tail" % at)
		var inside := gradient != null
		if inside:
			for color: Color in gradient.colors:
				inside = inside and maxf(color.r, maxf(color.g, color.b)) <= 1.0
		_check(inside, "the %s's gradient colours are inside 0 to 1 (Trail3D does not keep more)" % at)
		_check(trail.material_mode == LineBase3D.MATERIAL_MODE_CUSTOM and trail.material is ShaderMaterial
			and (trail.material as ShaderMaterial).shader.resource_path == "res://trail.gdshader", "the %s's Material Mode is Custom with trail.gdshader" % at)
	_check(ball.material == sword.material, "both trails share one material")
	var code := (load("res://trail.gdshader") as Shader).code
	var multiply := RegEx.create_from_string("ALBEDO = COLOR\\.rgb \\* ([0-9.]+);").search(code)
	_check(multiply != null and multiply.get_string(1).to_float() > 1.0, "the colour goes above 1.0 in the shader (ALBEDO = COLOR.rgb times a number)")
	_check(code.contains("CUSTOM0.w * binormal"), "the shader keeps the billboard code (without it a billboard trail has no width)")
	_check(code.contains("ALPHA = COLOR.a;"), "the shader keeps the alpha of the trail colour")
	_check(not code.contains("skip_vertex_transform"), "the shader has no skip_vertex_transform (with it the trail is not drawn)")
	var point := main.get_node("Sword/Point") as MeshInstance3D
	var tip := point.position.y + (point.mesh as PrismMesh).size.y / 2.0
	_check(absf(sword.position.y - tip) < 0.15 and is_zero_approx(sword.position.x), "the sword's trail sits at the tip (%.2f, tip %.2f)" % [sword.position.y, tip])
	var path := (main.get_node("Path3D") as Path3D).curve
	var baked := path.get_baked_points()
	var lowest := INF
	var near := -INF
	var far := INF
	for place: Vector3 in baked:
		lowest = minf(lowest, place.y)
		near = maxf(near, place.z)
		far = minf(far, place.z)
	var radius := ((main.get_node("Path3D/PathFollow3D/Ball") as MeshInstance3D).mesh as SphereMesh).radius
	var pivot := (main.get_node("Sword") as Node3D).position
	var reach := sword.position.y * cos(deg_to_rad(60.0)) + sword.width / 2.0 # the tip hangs lowest at the end of the swing, 120 degrees from up
	var floor_node := main.get_node_or_null("Floor") as MeshInstance3D
	_check(floor_node != null and floor_node.mesh is PlaneMesh and lowest - radius > floor_node.position.y and pivot.y - reach > floor_node.position.y,
		"a floor lies under the ball's path and under the sword's swing")
	_check((-(main.get_node("Camera3D") as Camera3D).transform.basis.z).y < -0.1, "the camera looks down")
	_check(near - far > 2.5, "the ball's path goes into the depth: %.1f m toward the camera and away" % (near - far))
	_check(path.get_point_position(0).distance_to(path.get_point_position(path.point_count - 1)) < 0.001, "the ball's path is a closed loop (no jump, so no streak)")
	if FileAccess.file_exists("res://docs/film-start/main.tscn"): # the public project has no docs/
		var start_project := (load("res://docs/film-start/main.tscn") as PackedScene).instantiate()
		var player := start_project.get_node("AnimationPlayer") as AnimationPlayer
		_check(start_project.has_node("Floor") and start_project.find_children("*", "Trail3D", true, false).is_empty() and player.get_animation(&"swing").get_track_count() == 1
			and start_project.has_node("Sword") and start_project.has_node("Path3D/PathFollow3D/Ball"),
			"the start project has the floor, the ball, the sword and the swing, no Trail3D and no emitting keys")
		start_project.free()
	main.free()
	short.free()


func _check_ball() -> void:
	var scene := _start()
	var trail := scene.get_node(BALL_TRAIL) as Trail3D
	var ball := trail.get_parent() as Node3D
	await _seconds(1.0)
	var shortest := INF
	var longest := 0.0
	var across := 1.0
	var last := ball.global_position
	for i in roundi(2.5 * fps):
		await process_frame
		shortest = minf(shortest, trail.get_current_length())
		longest = maxf(longest, trail.get_current_length())
		var step := ball.global_position - last
		last = ball.global_position
		if step.length() > 0.001:
			across = minf(across, step.normalized().cross(trail.global_basis.y.normalized()).length())
	_check(shortest > 3.2 and longest < 3.8, "the ball's trail is about speed times lifetime long (%.2f to %.2f m)" % [shortest, longest])
	_check(across > 0.85, "the up axis of the ball's trail stays across its direction of travel, so it keeps %d %% of its width or more" % int(across * 100.0))
	await _stop(scene)


func _check_swing() -> void:
	var scene := _start()
	var trail := scene.get_node(SWORD_TRAIL) as Trail3D
	var player := scene.get_node("AnimationPlayer") as AnimationPlayer
	var before := 0.0
	var peak := [0.0, 0.0]
	var tips: Array[Vector3] = []
	var gone := 0
	var cycle := 0
	var last := 0.0
	for i in roundi(4.4 * fps) - 1:
		await process_frame
		var at := player.current_animation_position
		if at < last:
			cycle += 1
		last = at
		var length := trail.get_current_length()
		if at < 0.34:
			before = maxf(before, length)
		if cycle < 2:
			peak[cycle] = maxf(peak[cycle], length)
		if cycle == 0 and at >= 0.35 and at <= 0.9:
			tips.append(trail.global_position)
		if cycle == 0 and at > 0.9 and length == 0.0:
			gone += 1
	_check(before == 0.0, "no trail before the swing, during the wind-up (%.2f m)" % before)
	_check(peak[0] > 5.0, "the swing draws a long arc (%.2f m)" % peak[0])
	var bulge := 0.0
	for tip: Vector3 in tips:
		var chord := tips[-1] - tips[0]
		bulge = maxf(bulge, (tip - tips[0]).cross(chord.normalized()).length())
	_check(bulge > 1.0, "the swing is a real arc: the tip leaves the straight line from start to end by %.2f m" % bulge)
	_check(absf(peak[1] - peak[0]) < 0.3, "the swing repeats (%.2f m, then %.2f m)" % [peak[0], peak[1]])
	_check(gone >= roundi(0.6 * fps), "the trail is gone before the next swing and stays gone for %.2f s of the cycle" % (float(gone) / fps))
	await _stop(scene)


func _check_emitting() -> void:
	var scene := _start()
	var trail := scene.get_node(BALL_TRAIL) as Trail3D
	await _seconds(1.0)
	var full := trail.get_current_length()
	trail.emitting = false
	await _seconds(0.3)
	var half := trail.get_current_length()
	await _seconds(0.4)
	var after := trail.get_current_length()
	_check(half > full * 0.35 and half < full * 0.65, "Emitting off: the trail does not vanish at once, its tail catches up (%.2f m of %.2f after half the lifetime)" % [half, full])
	_check(after == 0.0, "Emitting off: after the lifetime the trail is gone (%.2f m)" % after)
	trail.emitting = true
	await _seconds(0.3)
	var again := trail.get_current_length()
	trail.emitting = false
	await _seconds(0.1)
	trail.emitting = true
	_check(again > 1.0 and trail.get_current_length() == 0.0, "Emitting on again clears the old trail at once (%.2f m before)" % again)
	await _stop(scene)


func _check_nodes_and_restart() -> void:
	var scene := _start()
	var sword := scene.get_node(SWORD_TRAIL) as Trail3D
	(scene.get_node("AnimationPlayer") as AnimationPlayer).stop()
	sword.emitting = true
	await _seconds(1.0)
	var ball := scene.get_node(BALL_TRAIL) as Trail3D
	_check(sword.get_current_length() < 0.01 and ball.get_current_length() > 1.0,
		"a trail follows only its own node: the still sword has none while the ball flies (%.2f and %.2f m)" % [sword.get_current_length(), ball.get_current_length()])
	var follow := scene.get_node("Path3D/PathFollow3D") as PathFollow3D
	follow.set_process(false)
	await _seconds(1.0)
	var resting := ball.get_current_length()
	follow.progress_ratio = fmod(follow.progress_ratio + 0.5, 1.0)
	await _frames(2)
	var streak := ball.get_current_length()
	ball.clear()
	_check(resting == 0.0 and streak > 1.0 and ball.get_current_length() == 0.0,
		"a jump of the ball draws a straight streak (%.2f m), and clear() removes it" % streak)
	follow.set_process(true)
	await _seconds(1.0)
	paused = true
	var frozen := ball.get_current_length()
	await _seconds(0.5)
	_check(frozen > 1.0 and is_equal_approx(ball.get_current_length(), frozen), "a paused game keeps the trail as it is (%.2f m)" % frozen)
	paused = false
	reload_current_scene()
	await _frames(2)
	var fresh := current_scene.get_node(BALL_TRAIL) as Trail3D
	_check(fresh != ball and fresh.get_current_length() < 0.5, "a restarted scene starts with no old trail (%.2f m after one frame)" % fresh.get_current_length())
	await _stop(current_scene)


func _check_short() -> void:
	var short := _instance("res://short/swoosh.tscn")
	var trail := short.get_node(SWORD_TRAIL) as Trail3D
	var point := short.get_node("Sword/Point") as MeshInstance3D
	var guard := short.get_node("Sword/Guard") as MeshInstance3D
	var tip := point.position.y + (point.mesh as PrismMesh).size.y / 2.0
	var blade := tip - guard.position.y
	_check(trail.mesh_alignment == LineBase3D.MESH_ALIGNMENT_LOCAL, "Short: Mesh Alignment is Local, so the trail lies in the plane of the swing")
	_check(trail.transform.basis.x.normalized().is_equal_approx(Vector3.UP), "Short: the trail's X axis, which its width follows, runs along the blade")
	_check(absf(trail.width - blade) < 0.2 and absf(trail.position.y - (guard.position.y + tip) / 2.0) < 0.1,
		"Short: the width is the blade's length (%.2f, blade %.2f) and the node sits at its middle" % [trail.width, blade])
	var short_floor := short.get_node_or_null("Floor") as MeshInstance3D
	_check(short_floor != null and -(trail.position.y + trail.width / 2.0) > short_floor.position.y, "Short: a floor under the sword's swing")
	short.free()
	var one_tip := _instance("res://short/tip.tscn")
	var at_tip := one_tip.get_node(SWORD_TRAIL) as Trail3D
	_check(at_tip.mesh_alignment == LineBase3D.MESH_ALIGNMENT_BILLBOARD and at_tip.position.y > 2.2 and at_tip.visible,
		"Short, the comparison: a Billboard trail at the tip")
	one_tip.free()


func _check_short_swing() -> void:
	var scene := _start("res://short/swoosh.tscn")
	var trail := scene.get_node(SWORD_TRAIL) as Trail3D
	var player := scene.get_node("AnimationPlayer") as AnimationPlayer
	var peak := 0.0
	var gone := 0
	for i in roundi(2.2 * fps) - 1:
		await process_frame
		peak = maxf(peak, trail.get_current_length())
		if player.current_animation_position > 0.9 and trail.get_current_length() == 0.0:
			gone += 1
	_check(peak > 3.5 and gone >= roundi(0.6 * fps), "Short: the swing draws its trail (%.2f m at the blade's middle) and it is gone for %.2f s" % [peak, float(gone) / fps])
	await _stop(scene)


func _check_demos() -> void:
	for path: String in ["res://demo/before.tscn", "res://short/bare.tscn"]:
		var scene := _start(path)
		await _frames(2)
		var shown := 0
		for trail: Trail3D in scene.find_children("*", "Trail3D", true, false):
			if trail.is_visible_in_tree():
				shown += 1
		_check(shown == 0, "%s shows no trail" % path.get_file())
		await _stop(scene)
	var ball := _start("res://demo/ball.tscn")
	await _frames(2)
	_check((ball.get_node(BALL_TRAIL) as Trail3D).is_visible_in_tree() and not (ball.get_node("Sword") as Node3D).visible, "demo/ball.tscn shows the ball's trail alone")
	await _stop(ball)
	var sword := _start("res://demo/sword.tscn")
	await _frames(2)
	_check((sword.get_node(SWORD_TRAIL) as Trail3D).is_visible_in_tree() and not (sword.get_node("Path3D") as Path3D).visible, "demo/sword.tscn shows the sword's trail alone")
	await _stop(sword)


## What the script says about the engine itself.
func _check_engine_facts() -> void:
	var fresh := Trail3D.new()
	_check(fresh.width_curve == null and fresh.color_gradient == null and fresh.material_mode == LineBase3D.MATERIAL_MODE_MIX,
		"a new Trail3D has no Width Curve, no Color Gradient and the Default material")
	fresh.free()
	var curve := Curve.new()
	_check(curve.point_count == 0 and is_zero_approx(curve.sample(0.0)) and is_zero_approx(curve.sample(0.5)), "a new Curve has no points and is 0 everywhere")
	var gradient := Gradient.new()
	_check(gradient.sample(0.0) == Color.BLACK and gradient.sample(1.0) == Color.WHITE, "a new Gradient runs from black at the head to white at the tail")
	var follow := PathFollow3D.new()
	_check(follow.rotation_mode == PathFollow3D.ROTATION_XYZ and follow.loop, "a new PathFollow3D turns with its path and loops")
	follow.free()
