extends SceneTree
## The project's check: `godot --headless --path . -s tests/run_tests.gd` (after one `godot --headless --path . --import`).
## Exit code 0 when everything holds. It runs the checks once on the project as it is, then once per broken variant below, each in
## an engine of its own with `--fixed-fps 60`: a variant changes one thing in memory (a script or a scene), and the checks must
## catch it. The headless engine draws nothing, so how a decal looks is checked only in a window.

const WATCHDOG := 120.0 ## Game seconds: a script error stops a check function, not the engine, so the run is ended from outside.
const DECALS_PER_MESH := 8 ## what the Compatibility and Mobile renderers draw on one MeshInstance3D
const LIFETIME := 3.5 ## seconds a splat lives: 2.5 full, 1 fading
const FOOTPRINT_SIZE := Vector3(0.6, 0.5, 1.15)
const SPLAT_SIZE := Vector3(1.6, 1.0, 1.6)

## name: a part of the check that must fail
const BROKEN := {
	# scripts
	"no_align": "lies flat on the surface it hit",
	"looking_at": "lies flat on the surface it hit",
	"no_color": "has the colour of its ball",
	"no_cull_mask": "paint never reaches the crate",
	"tween_on_ball": "fades out and is freed",
	"never_freed": "fades out and is freed",
	"short_no_wear": "each print is paler than the one before",
	"short_prints_stay": "the prints of the walk before are gone",
	"short_flat_ray": "every print lies on the surface under it",
	# scenes
	"crate_on_layer_1": "paint never reaches the crate",
	"no_normal_fade": "no print smears down the side of the step",
	"print_off_edge": "one print lies across the edge of the step",
	"flat_box": "reaches the surface under it",
	"crowded_floor": "no more than 8 decals on one mesh",
	"fast_thrower": "no more than 8 decals on one mesh",
	"sun_shadows": "the sun casts no shadow",
}
## script variants: [script, the text in it, what replaces it]
const SCRIPT_BREAKS := {
	"no_align": ["res://paint_ball.gd", "decal.global_basis = Basis(Quaternion(Vector3.UP, normal))", "pass"],
	"looking_at": ["res://paint_ball.gd", "decal.global_basis = Basis(Quaternion(Vector3.UP, normal))", "decal.global_basis = Basis.looking_at(normal, Vector3(0.3, 1.0, 0.2))"],
	"no_color": ["res://paint_ball.gd", "decal.modulate = color\n", "pass\n"],
	"no_cull_mask": ["res://paint_ball.gd", "decal.modulate = color\n", "decal.modulate = color\n\tdecal.cull_mask = 1048575\n"],
	"tween_on_ball": ["res://paint_ball.gd", "var fade := decal.create_tween()", "var fade := create_tween()"],
	"never_freed": ["res://paint_ball.gd", "fade.tween_callback(decal.queue_free)", "pass"],
	"short_no_wear": ["res://short/short.gd", "paint = maxf(paint - WEAR, 0.0)", "pass"],
	"short_prints_stay": ["res://short/short.gd", "fade.tween_callback(mark.queue_free)", "pass"],
	"short_flat_ray": ["res://short/short.gd", "mark.position = point", "mark.position = Vector3(point.x, 0.0, point.z)"],
}
const FOOTPRINTS: Array[String] = ["Footprint", "Footprint2", "Footprint3", "Footprint4", "Footprint5"]
const SURFACES: Array[String] = ["Floor", "Step", "Ramp", "Rock1", "Rock2", "Rock3", "Wall"]
## What both film states take from the finished project; the rest comes from their folder under docs/.
const FILM_SHARED: Array[String] = ["project.godot", "textures", "crate.gd", "thrower.gd", "paint_ball.gd", "paint_ball.tscn"]
const FILM_CHECK := """extends SceneTree

func _init() -> void:
	await process_frame
	var main: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	var crate := main.get_node("Crate") as MeshInstance3D
	var splats: Array[Node] = []
	var reaches := false
	main.get_node("Thrower").child_entered_tree.connect(func(node: Node) -> void:
		if node is Decal:
			splats.append(node))
	for i in 420:
		await physics_frame
		for splat in splats:
			if is_instance_valid(splat) and (splat as Decal).cull_mask & crate.layers != 0:
				reaches = true
	print("RESULT footprints=%d splats=%s crate_layers=%d paint_reaches_crate=%s thrown=%d" % [main.find_children("Footprint*", "Decal", false, false).size(),
			splats.size() > 0, crate.layers, reaches, main.get_node("Thrower").get("thrown")])
	quit(0)
"""

var failures := 0
var checks := 0
var _case := ""


func _init() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--case="):
			_case = argument.trim_prefix("--case=")
	if _case.is_empty():
		_run_all()
		return
	create_timer(WATCHDOG).timeout.connect(func() -> void:
		printerr("FAIL the watchdog: the checks did not finish")
		quit(3))
	await process_frame
	if BROKEN.has(_case) and not _break():
		printerr("FAIL the variant %s could not be applied" % _case)
		quit(2)
		return
	_check_project()
	_check_textures()
	await _check_scene()
	await _check_throws()
	await _check_ceiling()
	await _check_short()
	if _case == "clean":
		_check_film_states()
	print("%s, %d checks, %d failures" % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)


## Every case in an engine of its own: a changed script stays changed for as long as its engine runs.
func _run_all() -> void:
	var bad := 0
	var cases: Array = ["clean"]
	cases.append_array(BROKEN.keys())
	for case: String in cases:
		var output: Array = []
		var code := OS.execute(OS.get_executable_path(), ["--headless", "--fixed-fps", "60", "--path", ProjectSettings.globalize_path("res://"),
			"-s", "res://tests/run_tests.gd", "--", "--case=" + case], output, true)
		var text := String(output[0])
		if case == "clean":
			print(text.strip_edges())
			var errors := text.contains("ERROR:") or text.contains("WARNING:")
			if code != 0 or errors:
				bad += 1
				printerr("FAIL the project as it is: exit %d%s" % [code, ", and the engine reports an error or a warning" if errors else ""])
			continue
		var caught := ""
		var summary := ""
		for line: String in text.split("\n"):
			if line.begins_with("FAIL ") and line.contains(String(BROKEN[case])) and caught.is_empty():
				caught = line
			if line.begins_with("FAIL, ") or line.begins_with("PASS, "):
				summary = line
		var failed := code == 1 and not caught.is_empty()
		print("%s broken %-18s exit %d, %s | %s" % ["ok  " if failed else "FAIL", case, code, summary, caught])
		if not failed:
			bad += 1
			printerr(text)
	print("%s, the project and %d broken variants, %d wrong" % ["PASS" if bad == 0 else "FAIL", cases.size() - 1, bad])
	quit(0 if bad == 0 else 1)


## Applies the script variants before the checks; scene variants act on each instance (_new_scene).
func _break() -> bool:
	if not SCRIPT_BREAKS.has(_case):
		return true
	var variant: Array = SCRIPT_BREAKS[_case]
	var script := load(String(variant[0])) as GDScript
	if not script.source_code.contains(String(variant[1])):
		return false
	script.source_code = script.source_code.replace(String(variant[1]), String(variant[2]))
	return script.reload() == OK


func _check(ok: bool, says: String) -> void:
	checks += 1
	if ok:
		print("ok   " + says)
	else:
		failures += 1
		printerr("FAIL " + says)


# --- helpers ---

func _new_scene(path: String) -> Node3D:
	var scene: Node3D = (load(path) as PackedScene).instantiate()
	if path != "res://main.tscn":
		return scene
	match _case:
		"crate_on_layer_1":
			(scene.get_node("Crate") as MeshInstance3D).layers = 1
		"no_normal_fade":
			(scene.get_node("Footprint3") as Decal).normal_fade = 0.0
		"print_off_edge":
			(scene.get_node("Footprint3") as Decal).position = Vector3(-1.3, 0.3, -1.2)
		"flat_box":
			(scene.get_node("Footprint3") as Decal).size.y = 0.1
		"crowded_floor":
			for i in 6:
				var extra := scene.get_node("Footprint").duplicate() as Decal
				extra.name = "Extra%d" % i
				extra.position += Vector3(0.1 * i, 0.0, 0.0)
				scene.add_child(extra)
		"fast_thrower":
			scene.get_node("Thrower").set("interval", 0.4)
		"sun_shadows":
			(scene.get_node("Sun") as DirectionalLight3D).shadow_enabled = true
	return scene


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


func _box(decal: Decal) -> AABB:
	return decal.global_transform * AABB(-decal.size / 2.0, decal.size)


func _mesh_of(scene: Node, surface: String) -> MeshInstance3D:
	return scene.get_node(surface + "/Mesh") as MeshInstance3D


## The first surface a ray straight down from y 3 meets.
func _below(scene: Node3D, x: float, z: float) -> float:
	var query := PhysicsRayQueryParameters3D.create(Vector3(x, 3.0, z), Vector3(x, -1.0, z))
	var hit := scene.get_world_3d().direct_space_state.intersect_ray(query)
	return (hit["position"] as Vector3).y if not hit.is_empty() else -1.0


# --- checks ---

func _check_project() -> void:
	_check(ProjectSettings.get_setting("physics/3d/physics_engine") == "Jolt Physics", "the project uses Jolt Physics")
	_check((ProjectSettings.get_setting("application/config/features") as PackedStringArray).has("4.8"), "the project is a 4.8 project")
	_check(int(ProjectSettings.get_setting("debug/gdscript/warnings/untyped_declaration")) == 1, "untyped declarations warn")
	var splat: Decal = (load("res://paint_splat.tscn") as PackedScene).instantiate()
	_check(splat.size.is_equal_approx(SPLAT_SIZE), "the splat's box is %s (%s)" % [SPLAT_SIZE, splat.size])
	_check(splat.texture_albedo != null and splat.texture_albedo.resource_path == "res://textures/splat.png", "the splat shows splat.png as its Albedo")
	_check(is_equal_approx(splat.normal_fade, 0.5), "the splat's Normal Fade is 0.5 (%s)" % splat.normal_fade)
	_check(splat.cull_mask == 1048573, "the splat's Cull Mask is every layer but 2 (%d)" % splat.cull_mask)
	_check(is_equal_approx(splat.upper_fade, 0.3) and is_equal_approx(splat.lower_fade, 0.3), "the splat keeps the default Upper and Lower Fade")
	splat.free()
	var ball: MeshInstance3D = (load("res://paint_ball.tscn") as PackedScene).instantiate()
	_check(ball.layers == 2, "the ball is on layer 2, which the paint leaves out (%d)" % ball.layers)
	ball.free()
	var plain := Decal.new()
	_check(plain.size == Vector3(2, 2, 2) and plain.cull_mask == 1048575 and plain.normal_fade == 0.0,
		"a new Decal is 2 x 2 x 2, paints every layer and has no Normal Fade")
	_check(is_equal_approx(plain.upper_fade, 0.3) and is_equal_approx(plain.lower_fade, 0.3) and plain.albedo_mix == 1.0 and plain.modulate == Color.WHITE
			and plain.sorting_offset == 0.0 and not plain.distance_fade_enabled, "a new Decal: Upper and Lower Fade 0.3, Albedo Mix 1, Modulate white, Offset 0, Distance Fade off")
	plain.free()
	var mesh := MeshInstance3D.new()
	_check(mesh.layers == 1, "a new MeshInstance3D is on layer 1 only")
	mesh.free()


func _check_textures() -> void:
	for entry: Array in [["footprint", Vector2i(512, 1024)], ["footprint_white", Vector2i(512, 1024)], ["splat", Vector2i(768, 768)], ["contact", Vector2i(256, 256)]]:
		var image := Image.new()
		var error := image.load_png_from_buffer(FileAccess.get_file_as_bytes("res://textures/%s.png" % entry[0]))
		_check(error == OK and image.get_size() == entry[1], "%s.png is %s" % [entry[0], entry[1]])
		_check(image.get_pixel(1, 1).a == 0.0 and image.detect_alpha() != Image.ALPHA_NONE, "%s.png has an alpha channel and an empty corner" % entry[0])


func _check_scene() -> void:
	var main := _new_scene("res://main.tscn")
	root.add_child(main)
	await _frames(2)
	var step := _mesh_of(main, "Step")
	var step_box: AABB = step.global_transform * step.get_aabb()
	var across := 0
	for title in FOOTPRINTS:
		var print_decal := main.get_node(title) as Decal
		var box := _box(print_decal)
		_check(print_decal.texture_albedo != null and print_decal.texture_albedo.resource_path == "res://textures/footprint.png"
				and print_decal.upper_fade == 0.0 and print_decal.lower_fade == 0.0, "%s shows footprint.png at full strength over its whole depth" % title)
		var ground := _below(main, print_decal.position.x, print_decal.position.z)
		_check(box.position.y <= ground and box.end.y >= ground, "%s's box reaches the surface under it (y %.2f in %.2f .. %.2f)" % [title, ground, box.position.y, box.end.y])
		_check(print_decal.normal_fade >= 0.5, "%s: no print smears down the side of the step (Normal Fade %s)" % [title, print_decal.normal_fade])
		var front := step_box.end.z
		if box.position.z < front and box.end.z > front and box.position.x < step_box.end.x:
			var on_top := box.end.y >= step_box.end.y
			var on_floor := box.position.y <= 0.0
			if on_top and on_floor:
				across += 1
	_check(across == 1, "one print lies across the edge of the step, on the step and on the floor (%d)" % across)
	for title in FOOTPRINTS:
		_check((main.get_node(title) as Decal).size.is_equal_approx(FOOTPRINT_SIZE), "%s's box is %s" % [title, FOOTPRINT_SIZE])
	_check(not (main.get_node("Sun") as DirectionalLight3D).shadow_enabled, "the sun casts no shadow (both renderers then light the scene the same)")
	var crate := main.get_node("Crate") as MeshInstance3D
	_check(crate.layers == 2, "the crate is on layer 2 only (%d)" % crate.layers)
	_check((main.get_node("Crate/Contact") as MeshInstance3D).layers == 2, "the crate's contact patch is on layer 2 too")
	var all_one := true
	for surface in SURFACES:
		all_one = all_one and _mesh_of(main, surface).layers == 1
	_check(all_one, "floor, step, ramp, rocks and wall are on layer 1")
	main.free()


## Runs the main scene for 24 game seconds and follows every splat from the throw to the end of its life.
func _check_throws() -> void:
	var main := _new_scene("res://main.tscn")
	root.add_child(main)
	var thrower := main.get_node("Thrower") as Node3D
	var targets := thrower.get_node("Targets")
	var crate := main.get_node("Crate") as MeshInstance3D
	var born := {} ## splat -> frame it appeared in
	var seen: Array[Decal] = []
	var colors: Array[Color] = []
	var balls: Array[Color] = []
	thrower.child_entered_tree.connect(func(node: Node) -> void:
		if node is Decal:
			seen.append(node as Decal)
		elif node is MeshInstance3D:
			balls.append(node.get("color")))
	var most_alive := 0
	var most_on_a_mesh := 0
	var crowded := ""
	var paint_on_crate := false
	var through_paint := false
	var alphas := {}
	var late_alive := 0
	var checked := 0
	for frame in 1440:
		await physics_frame
		for splat in seen:
			if not is_instance_valid(splat):
				continue
			if not born.has(splat):
				born[splat] = frame
				colors.append(splat.modulate)
				_check_one_splat(main, splat, targets, checked)
				checked += 1
			var age := (frame - int(born[splat])) / 60.0
			if age > 2.4 and age < 2.45:
				alphas["held"] = minf(float(alphas.get("held", 1.0)), splat.modulate.a)
			if age > 3.0 and age < 3.05:
				alphas["half"] = maxf(float(alphas.get("half", 0.0)), splat.modulate.a)
			if age > LIFETIME + 0.2:
				late_alive += 1
		var alive: Array[Decal] = []
		for node in main.find_children("*", "Decal", true, false):
			alive.append(node as Decal)
		var splats_alive := 0
		for decal in alive:
			if decal.get_parent() == thrower:
				splats_alive += 1
				if _box(decal).intersects(crate.global_transform * crate.get_aabb()):
					through_paint = true
					if decal.cull_mask & crate.layers != 0:
						paint_on_crate = true
		most_alive = maxi(most_alive, splats_alive)
		for surface in SURFACES:
			var mesh := _mesh_of(main, surface)
			var space: AABB = (mesh.global_transform * mesh.get_aabb()).grow(0.001)
			var count := 0
			for decal in alive:
				if decal.cull_mask & mesh.layers != 0 and _box(decal).intersects(space):
					count += 1
			if count > most_on_a_mesh:
				most_on_a_mesh = count
				crowded = surface
	_check(checked >= 14, "a ball is thrown every 1.5 s and each one leaves a splat (%d splats in 24 s)" % checked)
	var same_colors := colors.size() > 0 and colors.size() >= balls.size() - 1
	for i in colors.size():
		same_colors = same_colors and i < balls.size() and colors[i].is_equal_approx(balls[i])
	_check(same_colors and colors.size() >= 3 and colors[0] != colors[1] and colors[1] != colors[2], "each splat has the colour of its ball, three colours in turn")
	_check(float(alphas.get("held", 0.0)) > 0.99 and float(alphas.get("half", 1.0)) < 0.7 and late_alive == 0,
		"a splat stays 2.5 s, fades out and is freed (alpha %.2f at 2.4 s, %.2f at 3 s, %d frames too long)" % [alphas.get("held", -1.0), alphas.get("half", -1.0), late_alive])
	_check(most_alive <= 3, "no more than three splats at a time (%d)" % most_alive)
	_check(most_on_a_mesh <= DECALS_PER_MESH, "no more than 8 decals on one mesh, so Compatibility draws them all (%d on %s)" % [most_on_a_mesh, crowded])
	_check(through_paint, "the crate slides through the boxes of the splats")
	_check(not paint_on_crate, "the paint never reaches the crate (no splat paints the crate's layer)")
	main.free()


func _check_one_splat(main: Node3D, splat: Decal, targets: Node, index: int) -> void:
	var normals: Array[Vector3] = [Vector3.UP, Vector3.BACK, Vector3.ZERO, Vector3.UP, Vector3.ZERO]
	var target := index % targets.get_child_count()
	var spot := (targets.get_child(target) as Marker3D).global_position
	var axis := splat.global_basis.y.normalized()
	var expected: Vector3 = normals[target]
	if expected == Vector3.ZERO:
		var query := PhysicsRayQueryParameters3D.create(splat.global_position + axis * 0.2, splat.global_position - axis * 0.2)
		var hit := main.get_world_3d().direct_space_state.intersect_ray(query)
		expected = hit["normal"] if not hit.is_empty() else Vector3.ZERO
	if index < 10:
		_check(spot.distance_to(splat.global_position) < 0.6, "splat %d hits near its target (%.2f m off)" % [index + 1, spot.distance_to(splat.global_position)])
		_check(expected != Vector3.ZERO and axis.angle_to(expected) < deg_to_rad(1.0) and is_equal_approx(splat.global_basis.determinant(), 1.0),
			"splat %d lies flat on the surface it hit (axis %s)" % [index + 1, axis.snappedf(0.01)])


## The one line that turns the splat, on a ceiling and on normals next to straight down.
func _check_ceiling() -> void:
	var holder := Node3D.new()
	root.add_child(holder)
	var ball: PaintBall = (load("res://paint_ball.tscn") as PackedScene).instantiate()
	holder.add_child(ball)
	ball.set_physics_process(false)
	var worst := 0.0
	var sound := true
	for degrees: float in [0.0, 0.01, 0.03, 0.05, 0.1, 1.0]:
		var normal := Vector3(sin(deg_to_rad(degrees)), -cos(deg_to_rad(degrees)), 0.0)
		ball.splat(Vector3(0.0, 2.0, 0.0), normal)
		var decal := holder.get_child(ball.get_index() + 1) as Decal # add_sibling puts it right after the ball
		worst = maxf(worst, rad_to_deg(decal.global_basis.y.angle_to(normal)))
		sound = sound and is_equal_approx(decal.global_basis.determinant(), 1.0)
	_check(sound and worst < 0.05, "on a ceiling the splat faces down, no guard needed (worst %.3f degrees off)" % worst)
	holder.free()
	await _frames(1)


func _check_short() -> void:
	var short := _new_scene("res://short/short.tscn")
	var fresh: Array[Decal] = []
	short.child_entered_tree.connect(func(node: Node) -> void:
		if node is Decal and node.name != &"Puddle":
			fresh.append(node as Decal))
	root.add_child(short)
	var puddle := short.get_node("Puddle") as Decal
	var parts := short.find_children("*", "MeshInstance3D", true, false).filter(func(n: Node) -> bool:
		return not n.get_parent() is StaticBody3D)
	_check(parts.size() == 6 and parts.all(func(n: Node) -> bool: return (n as MeshInstance3D).layers == 2),
		"the walker's body, head, boots and their contact patches are on layer 2 (%d parts)" % parts.size())
	_check(puddle.cull_mask == 1048573, "the puddle leaves layer 2 out")
	var on_surface := true
	var high_enough := true
	var masks := true
	var colors := {}
	var walk_one: Array[Decal] = []
	var gone := false
	var most_on_a_mesh := 0
	var heights := {}
	var first_alphas: Array[float] = []
	for frame in 1000:
		await physics_frame
		for mark in fresh:
			if int(short.get("walks")) == 0:
				walk_one.append(mark)
				first_alphas.append(mark.modulate.a)
			var ground := _below(short, mark.position.x, mark.position.z)
			on_surface = on_surface and absf(ground - mark.position.y) < 0.02
			heights[snappedf(mark.position.y, 0.01)] = true
			masks = masks and mark.cull_mask == 1048573
		fresh.clear()
		colors[puddle.modulate.to_html(false)] = true
		for title: String in ["LeftBoot", "RightBoot"]:
			var boot := short.get_node(title) as Node3D
			high_enough = high_enough and boot.position.y >= _below(short, boot.position.x, boot.position.z) - 0.01
		if int(short.get("walks")) == 1 and int(short.get("steps")) == 3 and not gone:
			gone = walk_one.all(func(m: Variant) -> bool: return not is_instance_valid(m))
		var live := short.find_children("*", "Decal", false, false)
		for body in short.find_children("*", "StaticBody3D", false, false):
			var mesh := body.get_node("Mesh") as MeshInstance3D
			var space: AABB = (mesh.global_transform * mesh.get_aabb()).grow(0.001)
			var count := 0
			for node in live:
				if _box(node as Decal).intersects(space):
					count += 1
			most_on_a_mesh = maxi(most_on_a_mesh, count)
	_check(first_alphas.size() >= 6, "the walker leaves a print with every step after the puddle (%d prints in the first walk)" % first_alphas.size())
	var paler := first_alphas.size() > 1
	for i in range(1, first_alphas.size()):
		paler = paler and first_alphas[i] < first_alphas[i - 1] - 0.01
	_check(paler, "each print is paler than the one before (%s)" % [first_alphas.map(func(a: float) -> float: return snappedf(a, 0.01))])
	_check(on_surface, "every print lies on the surface under it")
	_check(heights.size() >= 3, "the prints go up the stairs (%d heights)" % heights.size())
	_check(masks, "no print paints the walker")
	_check(high_enough, "the boots never sink into a step")
	_check(gone, "the prints of the walk before are gone when the next walk has begun")
	_check(colors.size() == 3, "the paint changes its colour from walk to walk (%d colours)" % colors.size())
	_check(most_on_a_mesh <= DECALS_PER_MESH, "in the Short, no more than 8 decals on one mesh (%d)" % most_on_a_mesh)
	short.free()
	await _frames(1)


## The two states the editor film starts from, each as a project of its own built under user://.
func _check_film_states() -> void:
	if not DirAccess.dir_exists_absolute("res://docs/film-start"):
		print("skip the film states: this copy has no docs/")
		return
	var code := FileAccess.get_file_as_string("res://paint_ball.gd")
	var expected := code.substr(0, code.find("\n\nfunc splat(")) + "\n"
	expected = expected.replace("\tsplat(hit[\"position\"], hit[\"normal\"])\n", "")
	_check(FileAccess.get_file_as_string("res://docs/film-start/paint_ball.gd") == expected, "docs/film-start/paint_ball.gd is the script before splat() is typed")
	for state: Array in [["film-start", "RESULT footprints=0 splats=false crate_layers=1 paint_reaches_crate=false"],
			["film-step2", "RESULT footprints=5 splats=true crate_layers=1 paint_reaches_crate=true"]]:
		var folder := "user://" + String(state[0])
		_remove(folder)
		DirAccess.make_dir_recursive_absolute(folder)
		for entry in FILM_SHARED:
			_copy("res://" + entry, folder.path_join(entry))
		for entry in DirAccess.get_files_at("res://docs/" + String(state[0])):
			_copy("res://docs/%s/%s" % [state[0], entry], folder.path_join(entry))
		var file := FileAccess.open(folder.path_join("check.gd"), FileAccess.WRITE)
		file.store_string(FILM_CHECK)
		file.close()
		var path := ProjectSettings.globalize_path(folder)
		var output: Array = []
		OS.execute(OS.get_executable_path(), ["--headless", "--path", path, "--import"], output, true)
		output.clear()
		OS.execute(OS.get_executable_path(), ["--headless", "--fixed-fps", "60", "--path", path, "-s", "res://check.gd"], output, true)
		var text := String(output[0])
		_check(text.contains(String(state[1])) and not text.contains("ERROR:") and not text.contains("WARNING:"),
			"docs/%s runs: %s" % [state[0], text.get_slice("RESULT ", 1).get_slice("\n", 0)])
		_remove(folder)


func _copy(from: String, to: String) -> void:
	if DirAccess.dir_exists_absolute(from):
		DirAccess.make_dir_recursive_absolute(to)
		for entry in DirAccess.get_files_at(from):
			_copy(from.path_join(entry), to.path_join(entry))
	else:
		DirAccess.copy_absolute(ProjectSettings.globalize_path(from), ProjectSettings.globalize_path(to))


func _remove(folder: String) -> void:
	if not DirAccess.dir_exists_absolute(folder):
		return
	var here := DirAccess.open(folder)
	here.include_hidden = true
	for entry in here.get_directories():
		_remove(folder.path_join(entry))
	for entry in here.get_files():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(folder.path_join(entry)))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(folder))
