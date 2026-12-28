extends SceneTree
## The project's check: `godot --headless --path . -s tests/run_tests.gd` (after one `godot --headless --path . --import`).
## Exit code 0 when everything holds. It runs the checks once on the project as it is, then once per broken variant below, each in
## an engine of its own with `--fixed-fps 60`: a variant changes one thing in memory (a script, a shader, the group file or a
## scene), and the checks must catch it. The headless engine draws nothing, so how a flash looks is checked only in a window.

const WATCHDOG := 200.0 ## Game seconds: a script error stops a check function, not the engine, so the run is ended from outside.
const RED := Color(1, 0.18039216, 0.18039216, 1) ## ff2e2e, the one change in the group
const RED_CODE := "vec4(1.000000, 0.180392, 0.180392, 1.000000)"
const WHITE_CODE := "vec4(1.000000, 1.000000, 1.000000, 1.000000)"
const FLOOR_Y := 512.0 ## top of the ground strip of main.tscn
const FRAG := VisualShader.TYPE_FRAGMENT
const VERT := VisualShader.TYPE_VERTEX

## name: a part of the check that must fail
const BROKEN := {
	# scripts
	"flash_without_set": "a material that never stored the value still flashes",
	"flash_stays": "and is back to 0",
	"no_hit_call": "each sprite is hit again and again",
	"both_at_once": "never both at once",
	"too_fast": "no more than three flashes in any second",
	"short_colour_stays": "the colour changes from volley to volley",
	"short_one_missed": "all six flash at the same time",
	# shaders and the group file
	"own_group_copy": "both shaders use the same group file",
	"group_white": "the colour inside the group is red",
	"wire_backwards": "every wire runs from left to right",
	"input_in_group": "no Input, Parameter or Varying node inside the group",
	"port_renamed": "the group's inputs are color and amount",
	# scenes
	"shared_material": "a hit on one sprite leaves the other as it is",
	"floating_slug": "both stand on the floor",
	"arrow_stops_short": "the arrow tip stops at the side of the sprite it hits",
	"squad_shared_shader": "six sprites, six shaders of their own",
	"short_one_still": "each of the six moves in its own way",
	"demo_start_differs": "is the film's start shader",
}
## script variants: [script, the text in it, what replaces it]
const SCRIPT_BREAKS := {
	"flash_without_set": ["res://hit_flash.gd", "flash.set_shader_parameter(\"flash\", 1.0)", "pass"],
	"flash_stays": ["res://hit_flash.gd", "\"shader_parameter/flash\", 0.0, 0.4)", "\"shader_parameter/flash\", 1.0, 0.4)"],
	"no_hit_call": ["res://arrows.gd", "target.get_node(\"HitFlash\").hit()", "pass"],
	"both_at_once": ["res://arrows.gd", "target.get_node(\"HitFlash\").hit()", "$Knight/HitFlash.hit()\n\t$Slug/HitFlash.hit()"],
	"too_fast": ["res://arrows.gd", "const PAUSE := 0.9 ## Seconds from a hit to the next arrow.\nconst FLIGHT := 0.3", "const PAUSE := 0.2 ## Seconds from a hit to the next arrow.\nconst FLIGHT := 0.05"],
	"short_colour_stays": ["res://short/squad.gd", "_set_color(COLORS[floori(volleys / float(VOLLEYS_PER_COLOR)) % COLORS.size()])", "pass"],
	"short_one_missed": ["res://short/squad.gd", "for sprite in $Squad.get_children():", "for sprite in $Squad.get_children().slice(1):"],
}
const SQUAD: Array[String] = ["Knight", "Slug", "Wizard", "Elf", "Lizard", "Zombie"]
## What the editor film copies into its start project next to the two shaders of docs/film-start: no group file, no Short.
const FILM_START_SHARED: Array[String] = ["project.godot", "art", "main.tscn", "arrows.gd", "hit_flash.gd", "knight_sprite.gd",
	"knight_frames.tres", "slug_frames.tres"]
const FILM_START_CHECK := """extends SceneTree

func _init() -> void:
	await process_frame
	var main: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	var peak := {"Knight": 0.0, "Slug": 0.0}
	for i in 400:
		await process_frame
		for who: String in peak:
			peak[who] = maxf(peak[who], (main.get_node(who) as CanvasItem).material.get_shader_parameter("flash"))
	print("RESULT knight=%s slug=%s group_file=%s" % [peak["Knight"] > 0.9, peak["Slug"] > 0.9, FileAccess.file_exists("res://flash_group.tres")])
	quit(0)
"""

var failures := 0
var checks := 0
var _case := ""
var _held: Array = [] ## resources a variant changed stay loaded, so that the checks get the changed ones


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
	_check_setup()
	_check_graphs()
	_check_code()
	_check_film_start()
	await _check_scene()
	await _check_hits()
	await _check_flash_script()
	await _check_group_behaviour()
	await _check_short()
	if _case == "clean":
		_check_film_start_project()
	print("%s, %d checks, %d failures" % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)


## Every case in an engine of its own: a changed script or resource stays changed for as long as its engine runs.
func _run_all() -> void:
	var bad := 0
	var cases: Array = ["clean"]
	cases.append_array(BROKEN.keys())
	if not DirAccess.dir_exists_absolute("res://docs/film-start"):
		cases.erase("demo_start_differs") ## its check compares demo/ with docs/, which the public project has not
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
		print("%s broken %-20s exit %d, %s | %s" % ["ok  " if failed else "FAIL", case, code, summary, caught])
		if not failed:
			bad += 1
			printerr(text)
	print("%s, the project and %d broken variants, %d wrong" % ["PASS" if bad == 0 else "FAIL", cases.size() - 1, bad])
	quit(0 if bad == 0 else 1)


## Applies the script and resource variants before the checks; scene variants act on each instance (_new_scene).
func _break() -> bool:
	if SCRIPT_BREAKS.has(_case):
		var variant: Array = SCRIPT_BREAKS[_case]
		var script := load(String(variant[0])) as GDScript
		if not script.source_code.contains(String(variant[1])):
			return false
		script.source_code = script.source_code.replace(String(variant[1]), String(variant[2]))
		return script.reload() == OK
	var group: VisualShaderGroup = load("res://flash_group.tres")
	var knight: VisualShader = load("res://knight_shader.tres")
	_held = [group, knight]
	match _case:
		"own_group_copy":
			(knight.get_node(FRAG, _group_node(knight)) as VisualShaderNodeGroup).group = group.duplicate(true)
		"group_white":
			_constant(group).constant = Color.WHITE
		"wire_backwards":
			group.set_node_position(1, Vector2(-500, 20))
		"input_in_group":
			var color := VisualShaderNodeInput.new()
			color.input_name = "color"
			group.add_node(color, Vector2(300, 400), group.get_valid_node_id())
		"port_renamed":
			group.set_input_port_name(0, "a")
		"demo_start_differs":
			var demo: VisualShader = load("res://demo/start_knight_shader.tres")
			for id: int in demo.get_node_list(FRAG):
				if demo.get_node(FRAG, id) is VisualShaderNodeColorConstant:
					(demo.get_node(FRAG, id) as VisualShaderNodeColorConstant).constant = Color.BLUE
			_held.append(demo)
		"short_one_still":
			var short_knight: VisualShader = load("res://short/shaders/knight_shader.tres")
			for id: int in short_knight.get_node_list(VERT):
				if short_knight.get_node(VERT, id) is VisualShaderNodeExpression:
					(short_knight.get_node(VERT, id) as VisualShaderNodeExpression).expression = "moved = v;"
			_held.append(short_knight)
	return true


func _check(ok: bool, says: String) -> void:
	checks += 1
	if ok:
		print("ok   " + says)
	else:
		failures += 1
		printerr("FAIL " + says)


# --- helpers ---

func _new_scene(path: String) -> Node:
	var scene: Node = (load(path) as PackedScene).instantiate()
	match _case:
		"shared_material":
			if path == "res://main.tscn":
				(scene.get_node("Slug") as AnimatedSprite2D).material = (scene.get_node("Knight") as AnimatedSprite2D).material
		"floating_slug":
			if path == "res://main.tscn":
				(scene.get_node("Slug") as Node2D).position.y -= 40.0
		"arrow_stops_short":
			if path == "res://main.tscn":
				(scene.get_node("ArrowRight") as Node2D).position.x += 80.0
		"squad_shared_shader":
			if path == "res://short/squad.tscn":
				var wizard := scene.get_node("Squad/Wizard") as AnimatedSprite2D
				(wizard.material as ShaderMaterial).shader = load("res://short/shaders/knight_shader.tres")
	return scene


func _group_node(shader: VisualShader) -> int:
	for id: int in shader.get_node_list(FRAG):
		if shader.get_node(FRAG, id) is VisualShaderNodeGroup:
			return id
	return -1


func _group_of(shader: VisualShader) -> VisualShaderGroup:
	var id := _group_node(shader)
	return (shader.get_node(FRAG, id) as VisualShaderNodeGroup).group if id >= 0 else null


func _constant(group: VisualShaderGroup) -> VisualShaderNodeColorConstant:
	for id: int in group.get_node_list():
		if group.get_node(id) is VisualShaderNodeColorConstant:
			return group.get_node(id)
	return null


## The lines of the generated code that hold a text.
func _lines(code: String, must: String) -> Array[String]:
	var out: Array[String] = []
	for line in code.split("\n"):
		if line.contains(must):
			out.append(line.strip_edges())
	return out


## The part of the generated code from `void <function>(` to its closing brace.
func _function(code: String, function: String) -> String:
	var start := code.find("void %s(" % function)
	if start < 0:
		return ""
	return code.substr(start, code.find("\n}", start) - start)


## Every wire of a graph runs from left to right.
func _left_to_right(positions: Dictionary, connections: Array[Dictionary]) -> bool:
	for c: Dictionary in connections:
		if (positions[int(c.from_node)] as Vector2).x >= (positions[int(c.to_node)] as Vector2).x:
			return false
	return true


func _positions(shader: VisualShader, type: int) -> Dictionary:
	var out := {}
	for id: int in shader.get_node_list(type):
		out[id] = shader.get_node_position(type, id)
	return out


## The pixels a sprite shows, all idle frames together, in the scene's coordinates.
func _shown(sprite: AnimatedSprite2D) -> Rect2:
	var rect := Rect2()
	var first := true
	for i in sprite.sprite_frames.get_frame_count("idle"):
		var frame := sprite.sprite_frames.get_frame_texture("idle", i) as AtlasTexture
		var sheet := Image.load_from_file(ProjectSettings.globalize_path(frame.atlas.resource_path))
		var used := Rect2(sheet.get_region(Rect2i(frame.region)).get_used_rect())
		rect = used if first else rect.merge(used)
		first = false
	var size := (sprite.sprite_frames.get_frame_texture("idle", 0) as AtlasTexture).region.size
	return Rect2(sprite.global_position + (rect.position - size * 0.5) * sprite.scale, rect.size * sprite.scale)


func _flash(sprite: Node) -> float:
	return (sprite as CanvasItem).material.get_shader_parameter("flash")


func _frames(count: int) -> void:
	for i in count:
		await process_frame


# --- checks ---

func _check_setup() -> void:
	_check(ProjectSettings.get_setting("application/config/features") == PackedStringArray(["4.8"]), "the project is a Godot 4.8 project")
	var group: VisualShaderGroup = load("res://flash_group.tres")
	_check(group != null and group.group_name == "Flash", "flash_group.tres is a VisualShaderGroup named Flash")
	var inputs: Array = []
	for i in group.input_port_count:
		inputs.append([group.get_input_port_name(i), group.get_input_port_type(i)])
	_check(inputs == [["color", VisualShaderNode.PORT_TYPE_VECTOR_4D], ["amount", VisualShaderNode.PORT_TYPE_SCALAR]],
		"the group's inputs are color and amount (%s)" % [inputs])
	_check(group.output_port_count == 1 and group.get_output_port_name(0) == "mix", "the group has one output, mix")
	var own: Array = []
	for id: int in group.get_node_list():
		var node := group.get_node(id)
		if node is VisualShaderNodeInput or node is VisualShaderNodeParameter or node is VisualShaderNodeVaryingGetter:
			own.append(node.get_class())
	_check(own.is_empty(), "no Input, Parameter or Varying node inside the group (%s)" % [own])
	_check(_constant(group) != null and _constant(group).constant.is_equal_approx(RED), "the colour inside the group is red")
	var knight: VisualShader = load("res://knight_shader.tres")
	var slug: VisualShader = load("res://slug_shader.tres")
	_check(_group_of(knight) == group and _group_of(slug) == group, "both shaders use the same group file")
	for shader: VisualShader in [knight, slug]:
		var classes: Array = []
		for id: int in shader.get_node_list(FRAG):
			classes.append(shader.get_node(FRAG, id).get_class().trim_prefix("VisualShaderNode"))
		classes.sort()
		_check(classes == ["FloatParameter", "Group", "Input", "Output"], "%s holds no copy of the flash: %s" % [shader.resource_path.get_file(), classes])


func _check_graphs() -> void:
	var group: VisualShaderGroup = load("res://flash_group.tres")
	var positions := {}
	for id: int in group.get_node_list():
		positions[id] = group.get_node_position(id)
	_check(_left_to_right(positions, group.get_node_connections()), "every wire runs from left to right in the group")
	for path: String in ["res://knight_shader.tres", "res://slug_shader.tres", "res://docs/film-start/knight_shader.tres", "res://docs/film-start/slug_shader.tres"]:
		if not FileAccess.file_exists(path):
			continue ## docs/film-start: the production tree only, the public project has no docs/
		var shader: VisualShader = load(path)
		var ok := true
		for type: VisualShader.Type in [VERT, FRAG]:
			ok = ok and _left_to_right(_positions(shader, type), shader.get_node_connections(type))
		_check(ok, "every wire runs from left to right in " + path.trim_prefix("res://"))


func _check_code() -> void:
	var codes: Array = []
	for path: String in ["res://knight_shader.tres", "res://slug_shader.tres"]:
		var code := (load(path) as VisualShader).code
		var file := path.get_file()
		var functions := _lines(code, "void group_Flash_")
		_check(functions.size() == 1, "%s: the group is one function, group_Flash_..." % file)
		_check(_lines(code, "group_Flash_").size() == 2, "%s: and it is called once" % file)
		_check(code.contains(RED_CODE) and not code.contains(WHITE_CODE), "%s: the generated code mixes in red" % file)
		_check(code.contains("uniform float flash : hint_range(0.0, 1.0);"), "%s: flash is a uniform from 0 to 1" % file)
		codes.append(_function(code, "fragment"))
	var numbers := RegEx.create_from_string("(n_out|Flash:)\\d+") # the group node has another id in each shader
	var first := numbers.sub(codes[0], "n_out", true)
	_check(not first.is_empty() and first == numbers.sub(codes[1], "n_out", true), "both fragment functions are the same: colour and flash into the group")
	var slug: VisualShader = load("res://slug_shader.tres")
	_check(_function(slug.code, "vertex").contains("sin(") and _function(slug.code, "vertex").contains("TIME"),
		"the slug's shader also moves it (vertex function), the knight's does not")
	_check((load("res://knight_shader.tres") as VisualShader).code.find("void vertex(") < 0, "the knight's shader has no vertex function")


func _check_film_start() -> void:
	if not DirAccess.dir_exists_absolute("res://docs/film-start"):
		return ## the production tree only, the public project has no docs/
	var fragments: Array = []
	for path: String in ["res://docs/film-start/knight_shader.tres", "res://docs/film-start/slug_shader.tres"]:
		var shader: VisualShader = load(path)
		var what := "film start " + path.get_file()
		_check(_group_node(shader) < 0, what + ": no group yet")
		var classes: Array = []
		for id: int in shader.get_node_list(FRAG):
			classes.append(shader.get_node(FRAG, id).get_class().trim_prefix("VisualShaderNode"))
		classes.sort()
		_check(classes == ["ColorConstant", "FloatParameter", "Input", "Mix", "Output"], "%s: its own copy of the flash %s" % [what, classes])
		_check(shader.code.contains(WHITE_CODE), what + ": the flash is white")
		fragments.append(_function(shader.code, "fragment"))
	_check(not (fragments[0] as String).is_empty() and fragments[0] == fragments[1], "film start: the two copies are the same, node for node")
	# the takes of the video's start and first step run demo/ copies of those shaders: docs/ is no part of a take
	for file: String in ["knight_shader.tres", "slug_shader.tres"]:
		var demo: VisualShader = load("res://demo/start_" + file)
		var film: VisualShader = load("res://docs/film-start/" + file)
		_check(demo.code == film.code, "demo/start_%s is the film's start shader" % file)


## The start project of the editor film, built the way the film builds it, imported and run in an engine of its own.
func _check_film_start_project() -> void:
	if not DirAccess.dir_exists_absolute("res://docs/film-start"):
		return ## else its check.gd never quits and the run hangs
	var copy := ProjectSettings.globalize_path("user://film_start")
	_remove(copy)
	DirAccess.make_dir_recursive_absolute(copy)
	for item: String in FILM_START_SHARED:
		_copy(ProjectSettings.globalize_path("res://" + item), copy.path_join(item))
	_copy(ProjectSettings.globalize_path("res://docs/film-start"), copy)
	var script := FileAccess.open(copy.path_join("check.gd"), FileAccess.WRITE)
	script.store_string(FILM_START_CHECK)
	script.close()
	var output: Array = []
	OS.execute(OS.get_executable_path(), ["--headless", "--path", copy, "--import"], output, true)
	output = []
	var code := OS.execute(OS.get_executable_path(), ["--headless", "--fixed-fps", "60", "--path", copy, "-s", "res://check.gd"], output, true)
	var text := String(output[0])
	_check(code == 0 and text.contains("RESULT knight=true slug=true group_file=false") and not text.contains("ERROR:"),
		"the film's start project runs without the group file and both sprites flash (%s)" % text.strip_edges().get_slice("\n", 2))
	_remove(copy)


func _copy(from: String, to: String) -> void:
	if not DirAccess.dir_exists_absolute(from):
		DirAccess.make_dir_recursive_absolute(to.get_base_dir())
		DirAccess.copy_absolute(from, to)
		return
	DirAccess.make_dir_recursive_absolute(to)
	for file: String in DirAccess.get_files_at(from):
		_copy(from.path_join(file), to.path_join(file))
	for folder: String in DirAccess.get_directories_at(from):
		_copy(from.path_join(folder), to.path_join(folder))


func _remove(folder: String) -> void:
	if not DirAccess.dir_exists_absolute(folder):
		return
	for file: String in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))
	for child: String in DirAccess.get_directories_at(folder):
		_remove(folder.path_join(child))
	var directory := DirAccess.open(folder)
	directory.include_hidden = true
	for file: String in directory.get_files():
		DirAccess.remove_absolute(folder.path_join(file))
	for child: String in directory.get_directories():
		_remove(folder.path_join(child))
	DirAccess.remove_absolute(folder)


func _check_scene() -> void:
	var main := _new_scene("res://main.tscn")
	root.add_child(main)
	await _frames(2)
	var knight := main.get_node("Knight") as AnimatedSprite2D
	var slug := main.get_node("Slug") as AnimatedSprite2D
	_check(knight.is_playing() and slug.is_playing() and knight.animation == &"idle" and slug.animation == &"idle", "knight and slug play idle")
	_check(absf(_shown(knight).end.y - FLOOR_Y) <= 4.0 and absf(_shown(slug).end.y - FLOOR_Y) <= 4.0,
		"both stand on the floor (%s, %s)" % [_shown(knight).end.y, _shown(slug).end.y])
	for pair: Array in [["ArrowLeft", knight], ["ArrowRight", slug]]:
		var arrow := main.get_node(pair[0]) as Sprite2D
		var reach := arrow.texture.get_height() * arrow.scale.y * 0.5
		var placed: Vector2 = main.get_node(pair[0]).get("position")
		# arrows.gd shoots every arrow to the place it has in the scene
		var tip := placed + Vector2.UP.rotated(arrow.rotation) * reach
		var side := _shown(pair[1])
		var edge := side.position.x if tip.x < side.get_center().x else side.end.x
		_check(absf(tip.x - edge) <= 20.0 and tip.y > side.position.y and tip.y < side.end.y,
			"the arrow tip stops at the side of the sprite it hits (%s: tip %s, side %s)" % [pair[0], tip.x, edge])
	_check(main.get_node("Ground").global_position.y - 64.0 * main.get_node("Ground").scale.y * 0.5 == FLOOR_Y, "the floor's top is at %s" % FLOOR_Y)
	main.free()


## Ten seconds of the scene: who is hit, when, and whether the flash goes out again.
func _check_hits() -> void:
	var main := _new_scene("res://main.tscn")
	root.add_child(main)
	await _frames(1)
	var names := ["Knight", "Slug"]
	var starts := {"Knight": [], "Slug": []}
	var last := {"Knight": 0.0, "Slug": 0.0}
	var peak := {"Knight": 0.0, "Slug": 0.0}
	var back := {"Knight": 0, "Slug": 0}
	var together := 0
	var seen := {"Knight": -100, "Slug": -100}
	var cause := {"Knight": true, "Slug": true}
	var arrows := {"Knight": "ArrowLeft", "Slug": "ArrowRight"}
	for frame in 600:
		await process_frame
		var lit := 0
		for who: String in names:
			var value := _flash(main.get_node(who))
			if (main.get_node(String(arrows[who])) as Sprite2D).visible:
				seen[who] = frame
			if value > float(last[who]) + 0.3: # a jump up is a hit, also while the last flash still fades
				(starts[who] as Array).append(frame)
				cause[who] = bool(cause[who]) and frame - int(seen[who]) <= 4
			if value == 0.0 and float(last[who]) > 0.0:
				back[who] = int(back[who]) + 1
			last[who] = value
			peak[who] = maxf(float(peak[who]), value)
			lit += 1 if value > 0.0 else 0
		together += 1 if lit > 1 else 0
	var all: Array = []
	all.append_array(starts["Knight"])
	all.append_array(starts["Slug"])
	all.sort()
	var worst := 0
	var gap := 1000
	for i in all.size():
		var inside := 0
		for j in range(i, all.size()):
			if int(all[j]) - int(all[i]) < 60:
				inside += 1
		worst = maxi(worst, inside)
		if i > 0:
			gap = mini(gap, int(all[i]) - int(all[i - 1]))
	_check((starts["Knight"] as Array).size() >= 3 and (starts["Slug"] as Array).size() >= 3, "each sprite is hit again and again %s" % [starts])
	_check(float(peak["Knight"]) > 0.9 and float(peak["Slug"]) > 0.9, "a hit takes flash to 1 (%s)" % [peak])
	_check(int(back["Knight"]) >= 3 and int(back["Slug"]) >= 3, "and is back to 0 after each hit %s" % [back])
	_check(together == 0, "a hit on one sprite leaves the other as it is: never both at once (%d frames)" % together)
	_check(worst <= 3, "no more than three flashes in any second (%d)" % worst)
	_check(gap >= 60, "at least a second between two hits (%d frames)" % gap)
	_check(bool(cause["Knight"]) and bool(cause["Slug"]), "an arrow was flying just before every flash")
	main.free()
	await _frames(1)


## hit() on a material that never stored a flash value (a material just created in the Inspector).
func _check_flash_script() -> void:
	var main := _new_scene("res://main.tscn")
	var knight := main.get_node("Knight") as AnimatedSprite2D
	var fresh := ShaderMaterial.new()
	fresh.shader = load("res://knight_shader.tres")
	knight.material = fresh
	main.set_script(null) # no arrows: this hit is the only one
	root.add_child(main)
	await _frames(1)
	knight.get_node("HitFlash").hit()
	await _frames(2)
	var now: Variant = fresh.get_shader_parameter("flash")
	_check(now != null and float(now) > 0.5, "a material that never stored the value still flashes (%s)" % [now])
	await _frames(40)
	now = fresh.get_shader_parameter("flash")
	_check(now != null and float(now) == 0.0, "and is back to 0 after 0.4 seconds (%s)" % [now])
	main.free()
	await _frames(1)


## What the voice may say about groups, as far as the running engine can show it.
func _check_group_behaviour() -> void:
	var group: VisualShaderGroup = load("res://flash_group.tres")
	var knight: VisualShader = load("res://knight_shader.tres")
	var slug: VisualShader = load("res://slug_shader.tres")
	var constant := _constant(group)
	var kept := constant.constant
	constant.constant = Color(0, 0, 1, 1)
	await _frames(2) # the group tells its shaders at the end of the frame
	var blue := "vec4(0.000000, 0.000000, 1.000000, 1.000000)"
	_check(knight.code.contains(blue) and slug.code.contains(blue), "one change in the group reaches both shaders at once, unsaved")
	constant.constant = kept
	await _frames(2)

	var twice := knight.duplicate() as VisualShader
	var again := VisualShaderNodeGroup.new()
	again.group = group
	var id := twice.get_valid_node_id(FRAG)
	twice.add_node(FRAG, again, Vector2(240, 300), id)
	twice.connect_nodes(FRAG, 2, 0, id, 0)
	twice.connect_nodes(FRAG, id, 0, 0, 1)
	var calls := _lines(twice.code, "group_Flash_").size() - _lines(twice.code, "void group_Flash_").size()
	_check(_lines(twice.code, "void group_Flash_").size() == 1 and calls == 2, "two group nodes in one shader: one function, two calls")

	var outer := _new_group("Outer", VisualShaderNode.PORT_TYPE_VECTOR_4D)
	var inner := VisualShaderNodeGroup.new()
	inner.group = group
	var inner_id := outer.get_valid_node_id()
	outer.add_node(inner, Vector2(200, 0), inner_id)
	outer.connect_nodes(inner_id, 0, 1, 0)
	var nested := _shader_with(outer)
	await _frames(2)
	_check(_lines(nested.code, "void group_Outer_").size() == 1 and _lines(nested.code, "void group_Flash_").size() == 1,
		"a group can hold another group: two functions")

	for input: String in ["time", "color"]:
		var clock := _new_group("Own", VisualShaderNode.PORT_TYPE_SCALAR if input == "time" else VisualShaderNode.PORT_TYPE_VECTOR_4D)
		var node := VisualShaderNodeInput.new()
		node.input_name = input
		var node_id := clock.get_valid_node_id()
		clock.add_node(node, Vector2(200, 0), node_id)
		clock.connect_nodes(node_id, 0, 1, 0)
		var path := "user://own_%s.tres" % input
		ResourceSaver.save(clock, path)
		var loaded: VisualShaderGroup = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE_DEEP)
		var made := _shader_with(loaded)
		await _frames(2)
		var head := _lines(made.code, "void group_Own_")
		var body := "" if head.is_empty() else _function(made.code, head[0].get_slice(" ", 1).get_slice("(", 0))
		var builtin := input.to_upper()
		_check(not body.is_empty() and not body.contains(builtin) and body.contains("0.0"),
			"an Input %s inside a group from a file gives 0.0, not %s" % [input, builtin])
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


## A group with its Group Input (node 0) and Group Output (node 1), as Make Group makes it, and one output port.
func _new_group(group_name: String, port_type: VisualShaderNode.PortType) -> VisualShaderGroup:
	var group := VisualShaderGroup.new()
	group.group_name = group_name
	group.insert_output_port(0, port_type, "out")
	# set() and not add_node(): only this way the two port nodes learn which group they belong to
	group.set("nodes/0/node", VisualShaderNodeGroupInput.new())
	group.set("nodes/1/node", VisualShaderNodeGroupOutput.new())
	group.set_node_position(1, Vector2(600, 0))
	return group


## A canvas_item shader whose Output takes the group's first output.
func _shader_with(group: VisualShaderGroup) -> VisualShader:
	var shader := VisualShader.new()
	shader.set_mode(Shader.MODE_CANVAS_ITEM)
	var node := VisualShaderNodeGroup.new()
	node.group = group
	shader.add_node(FRAG, node, Vector2(), 2)
	var scalar := group.get_output_port_type(0) == VisualShaderNode.PORT_TYPE_SCALAR
	shader.connect_nodes(FRAG, 2, 0, 0, 1 if scalar else 0)
	return shader


func _check_short() -> void:
	var short := _new_scene("res://short/squad.tscn")
	root.add_child(short)
	await _frames(1)
	var group: VisualShaderGroup = load("res://flash_group.tres")
	var sprites: Array = SQUAD.map(func(n: String) -> AnimatedSprite2D: return short.get_node("Squad/" + n) as AnimatedSprite2D)
	var shaders := {}
	var same_group := true
	for sprite: AnimatedSprite2D in sprites:
		var shader := (sprite.material as ShaderMaterial).shader as VisualShader
		shaders[shader.resource_path] = true
		same_group = same_group and _group_of(shader) == group
	_check(shaders.size() == 6, "six sprites, six shaders of their own (%d)" % shaders.size())
	_check(same_group, "all six shaders use the one group file")
	var movements := {}
	for sprite: AnimatedSprite2D in sprites:
		var body := _function(((sprite.material as ShaderMaterial).shader as VisualShader).code, "vertex")
		if body.contains("TIME") and body.contains("sin("): # the time wired in and a wave that uses it
			movements[body] = true
	_check(movements.size() == 6, "each of the six moves in its own way (%d movements)" % movements.size())
	var safe := Rect2(60, 200, 1080 - 120, 1920 - 200 - 380)
	var outside: Array = []
	for sprite: AnimatedSprite2D in sprites:
		if not safe.encloses(_shown(sprite)):
			outside.append(String(sprite.name))
	_check(outside.is_empty(), "every sprite is inside the Short's safe area %s" % [outside])
	_check((short.get_node("Swatch") as ColorRect).position.y >= 500.0, "the swatch stands below the captions")
	var arrows := short.get_node("Arrows")
	for sprite: AnimatedSprite2D in sprites:
		var arrow := arrows.get_node(String(sprite.name) + "Arrow") as Sprite2D
		var tip := (arrow.get_meta("end") as Vector2) + Vector2.UP.rotated(arrow.rotation) * arrow.texture.get_height() * arrow.scale.y * 0.5
		var side := _shown(sprite)
		var edge := side.position.x if tip.x < side.get_center().x else side.end.x
		if absf(tip.x - edge) > 30.0 or tip.y <= side.position.y or tip.y >= side.end.y:
			_check(false, "the arrow tip stops at the side of %s (tip %s, side %s)" % [sprite.name, tip, side])

	var starts: Array = []
	var uneven := 0
	var last := 0.0
	var colours: Array = []
	for frame in 600:
		await process_frame
		var values: Array = sprites.map(func(s: AnimatedSprite2D) -> float: return _flash(s))
		if values.min() != values.max():
			uneven += 1
		var value: float = values[0]
		if value > last + 0.3:
			starts.append(frame)
			colours.append(_constant(group).constant.to_html(false))
		last = value
	_check(uneven == 0 and starts.size() >= 6, "all six flash at the same time, again and again (%d volleys, %d uneven frames)" % [starts.size(), uneven])
	var gap := 1000
	for i in range(1, starts.size()):
		gap = mini(gap, int(starts[i]) - int(starts[i - 1]))
	_check(gap >= 60, "at least a second between two volleys (%d frames)" % gap)
	_check(colours.slice(0, 6) == ["ffffff", "ffffff", "ff2e2e", "ff2e2e", "ffcc33", "ffcc33"],
		"the colour changes from volley to volley: white, red, gold, two volleys each (%s)" % [colours.slice(0, 6)])
	_check((short.get_node("Swatch") as ColorRect).color == _constant(group).constant, "the swatch shows the colour inside the group")
	short.free()
	await _frames(1)
