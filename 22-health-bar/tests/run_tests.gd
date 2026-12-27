extends SceneTree
## The project's check: `godot --headless --path . -s tests/run_tests.gd` (after one `godot --headless --path . --import`).
## Exit code 0 when everything holds. It runs the checks once on the project as it is, then once per broken variant below, each in
## an engine of its own with `--fixed-fps 60`: a variant changes one line of a script in memory, and the checks must catch it.
## The headless engine draws nothing, so how the bars look is checked only in a window.

const WATCHDOG := 200.0 ## Game seconds: a script error stops a check function, not the engine, so the run is ended from outside.

## name: [script, the text in it, what replaces it, a part of the check that must fail]
const BROKEN := {
	"signal_every_frame": ["res://health.gd", "func take_damage(", "func _process(_delta: float) -> void:\n\tchanged.emit(health)\n\nfunc take_damage(", "nothing is emitted while nothing changes"],
	"health_below_zero": ["res://health.gd", "value = clampi(value, 0, max_health)", "value = mini(value, max_health)", "1000 damage leaves 0"],
	"health_above_max": ["res://health.gd", "value = clampi(value, 0, max_health)", "value = maxi(value, 0)", "a heal of 1000 stops at max_health"],
	"died_twice": ["res://health.gd", "\thealth -= amount", "\thealth -= amount\n\tif health == 0:\n\t\tdied.emit()", "died is emitted once"],
	"no_onready": ["res://health.gd", "@onready var health", "var health", "starts at the max_health set in the Inspector"],
	"damage_every_frame": ["res://spikes.gd", "if body not in _stung and body.has_node", "if body.has_node", "once each time the spikes come up"],
	"bar_not_initialised": ["res://health_bar.gd", "\tmax_value = source.max_health\n\tvalue = source.health\n", "", "both bars start full: the HUD"],
	"no_wait_for_health": ["res://health_bar.gd", "await source.ready", "pass", "wherever the HUD stands in the tree"],
	"value_before_max": ["res://health_bar.gd", "\tmax_value = source.max_health\n\tvalue = source.health\n", "\tvalue = source.health\n\tmax_value = source.max_health\n", "max_health of 200 starts full"],
	"tween_not_killed": ["res://health_bar.gd", "_tween.kill()", "pass", "the old tween is killed"],
	"flask_at_full_health": ["res://flask.gd", " or health.health == health.max_health", "", "at full health the flask stays"],
	"trail_without_restart": ["res://short/trail_bar.gd", "_tween.kill()", "pass", "a second hit restarts the wait"],
	"goblin_not_freed": ["res://goblin.gd", "$Health.died.connect(queue_free)", "pass", "he is gone"],
	"no_reload": ["res://player.gd", "$Health.died.connect(get_tree().reload_current_scene)", "pass", "the room starts again"],
}

## What the editor film copies into its start project next to docs/film-start (beats-ED02.json, "copy").
const FILM_START_SHARED: Array[String] = ["project.godot", "art", "room.tscn", "player.tscn", "knight_frames.tres", "goblin_frames.tres",
	"knight_sprite.gd", "spikes.gd", "spikes.tscn", "spikes_frames.tres", "flask.gd", "flask.tscn"]
const FILM_START_CHECK := """extends SceneTree

func _init() -> void:
	await process_frame
	var main: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	current_scene = main
	var knight := main.get_node("Player") as Node2D
	knight.position = Vector2.ZERO
	for i in 400:
		await physics_frame
	knight.position = (main.get_node("Flask") as Node2D).position
	for i in 800:
		await physics_frame
	print("RESULT knight=%s goblin=%s flask=%s" % [main.has_node("Player"), main.has_node("Goblin"), main.has_node("Flask")])
	quit(0)
"""

var failures := 0
var checks := 0


func _init() -> void:
	var case := ""
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--case="):
			case = argument.trim_prefix("--case=")
	if case.is_empty():
		_run_all()
		return
	create_timer(WATCHDOG).timeout.connect(func() -> void:
		printerr("FAIL the watchdog: the checks did not finish")
		quit(3))
	await process_frame
	if BROKEN.has(case) and not _break(BROKEN[case]):
		printerr("FAIL the variant %s could not be applied" % case)
		quit(2)
		return
	_check_setup()
	await _check_health()
	await _check_bar_start()
	await _check_two_goblins()
	await _check_tween()
	await _check_spikes()
	await _check_flask()
	await _check_death()
	await _check_layout()
	await _check_short()
	if case == "clean":
		_check_film_start()
	print("%s, %d checks, %d failures" % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)


## Every case in an engine of its own: a changed script stays changed for as long as its engine runs.
func _run_all() -> void:
	if not FileAccess.file_exists("res://.godot/global_script_class_cache.cfg"):
		printerr("FAIL run `godot --headless --path . --import` once first, so the engine knows the class Health")
		quit(2)
		return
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
		for line: String in text.split("\n"):
			if line.begins_with("FAIL ") and line.contains(String(BROKEN[case][3])):
				caught = line
		var failed := code == 1 and not caught.is_empty()
		var summary := text.strip_edges().get_slice("\n", text.strip_edges().get_slice_count("\n") - 1)
		for line: String in text.split("\n"):
			if line.begins_with("FAIL, "):
				summary = line
		print("%s broken %-22s exit %d, %s | %s" % ["ok  " if failed else "FAIL", case, code, summary, caught])
		if not failed:
			bad += 1
			printerr(text)
	print("%s, the project and %d broken variants, %d wrong" % ["PASS" if bad == 0 else "FAIL", BROKEN.size(), bad])
	quit(0 if bad == 0 else 1)


func _break(variant: Array) -> bool:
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

## The room with the spikes down and held, and the goblin standing: nothing happens unless a check does it.
func _start(still := true) -> Node2D:
	var main := (load("res://main.tscn") as PackedScene).instantiate() as Node2D
	root.add_child(main)
	current_scene = main
	if still:
		_spikes(main, 0)
		main.get_node("Goblin").set("speed", 0.0)
	await _frames(3)
	return main


func _stop(scene: Node) -> void:
	if is_instance_valid(scene):
		scene.get_parent().remove_child(scene)
		scene.free()
	await _frames(1)


func _spikes(scene: Node, frame: int) -> void:
	var picture := scene.get_node("Spikes/AnimatedSprite2D") as AnimatedSprite2D
	picture.pause()
	picture.frame = frame


func _frames(count: int) -> void:
	for i in count:
		await physics_frame
		await process_frame


func _place(scene: Node, node: String, at: Vector2) -> void:
	(scene.get_node(node) as Node2D).position = at
	await _frames(3)


## Every number a Health node emits from now on.
func _listen(health: Node) -> Array:
	var heard: Array = []
	health.connect("changed", func(now: int) -> void: heard.append(now))
	return heard


## The scene's own answer to dying is another check's subject.
func _unhook(health: Node) -> void:
	for connection: Dictionary in health.get_signal_connection_list("died"):
		health.disconnect("died", connection.callable)


func _value(scene: Node, bar: String) -> float:
	return (scene.get_node(bar) as ProgressBar).value


# --- checks ---

func _check_setup() -> void:
	_check(ProjectSettings.get_setting("application/config/features") == PackedStringArray(["4.8"]), "the project is a Godot 4.8 project")
	var main := (load("res://main.tscn") as PackedScene).instantiate()
	var hud := main.get_node("HUD/HealthBar") as ProgressBar
	var small := main.get_node("Goblin/HealthBar") as ProgressBar
	_check(hud.scene_file_path == "res://health_bar.tscn" and small.scene_file_path == "res://health_bar.tscn", "the HUD and the goblin use the same scene, health_bar.tscn")
	_check(main.get_node("HUD") is CanvasLayer and small.get_parent().name == "Goblin", "the large bar is on a CanvasLayer, the small one is the goblin's child")
	_check(not hud.show_percentage and hud.get_theme_stylebox("background") is StyleBoxFlat and hud.get_theme_stylebox("fill") is StyleBoxFlat
		and hud.has_theme_stylebox_override("background") and hud.has_theme_stylebox_override("fill"), "the bar has no percentage text and its own two StyleBoxFlats")
	var script := hud.get_script() as GDScript
	var methods: Array = script.get_script_method_list().map(func(m: Dictionary) -> String: return m.name)
	_check(not methods.has("_process") and not methods.has("_physics_process"), "the bar has no _process: it only listens")
	var exported := false
	for property: Dictionary in script.get_script_property_list():
		if property.name == "source":
			exported = property.class_name == &"Health" and (property.usage & PROPERTY_USAGE_EDITOR) != 0
	_check(exported, "the bar's source is an exported Health")
	_check((main.get_node("Camera2D") as Camera2D).zoom == Vector2(2, 2), "the camera is at zoom 2")
	var goblin := main.get_node("Goblin")
	_check(main.get_node("Player/Health").owner == main and small.owner == goblin and goblin.get_node("Health").owner == goblin,
		"the knight's Health is added in the main scene, the goblin's bar and Health are in goblin.tscn: the node picker lists each next to its bar")
	var signals: Array = (load("res://health.gd") as GDScript).get_script_signal_list()
	var changed: Array = signals.filter(func(one: Dictionary) -> bool: return one.name == "changed")
	_check(changed.size() == 1 and changed[0].args.size() == 1, "changed carries one number, the new health")
	main.free()
	var depends := false
	for file: String in ["main.tscn", "player.tscn", "goblin.tscn", "health_bar.tscn", "spikes.tscn", "flask.tscn", "room.tscn", "health.gd", "health_bar.gd", "spikes.gd", "flask.gd", "player.gd", "goblin.gd"]:
		depends = depends or FileAccess.get_file_as_string("res://" + file).contains("short")
	_check(not depends, "nothing in the main project uses short/")


func _check_health() -> void:
	var main := (load("res://main.tscn") as PackedScene).instantiate() as Node2D
	var knight := main.get_node("Player/Health")
	var goblin := main.get_node("Goblin/Health")
	var knight_heard := _listen(knight)
	var goblin_heard := _listen(goblin)
	root.add_child(main)
	current_scene = main
	_spikes(main, 0)
	main.get_node("Goblin").set("speed", 0.0)
	await _frames(30)
	_check(int(knight.get("health")) == 100 and int(goblin.get("health")) == 75, "health starts at the max_health set in the Inspector: knight 100, goblin 75 (%d, %d)" % [knight.get("health"), goblin.get("health")])
	_check(knight_heard.is_empty() and goblin_heard.is_empty(), "nothing is emitted while nothing changes, the start of the scene included (%d, %d)" % [knight_heard.size(), goblin_heard.size()])
	var died: Array = []
	_unhook(knight)
	knight.connect("died", func() -> void: died.append(true))
	knight_heard.clear()
	knight.call("heal", 30)
	knight.call("take_damage", 0)
	_check(knight_heard.is_empty(), "a heal at full health and a damage of 0 emit nothing")
	knight.call("take_damage", 25)
	_check(knight_heard == [75], "25 damage emits changed once, with 75 (%s)" % [knight_heard])
	knight.call("heal", 1000)
	_check(int(knight.get("health")) == 100, "a heal of 1000 stops at max_health (%d)" % knight.get("health"))
	knight_heard.clear()
	knight.call("take_damage", 1000)
	_check(int(knight.get("health")) == 0, "1000 damage leaves 0, never less (%d)" % knight.get("health"))
	knight.call("take_damage", 25)
	_check(died.size() == 1 and knight_heard == [0], "died is emitted once, and damage at 0 emits nothing (died %d times, %s)" % [died.size(), knight_heard])
	await _stop(main)


## A second goblin in the same scene: each bar belongs to its own goblin.
func _check_two_goblins() -> void:
	var main := await _start()
	var second := (load("res://goblin.tscn") as PackedScene).instantiate() as Node2D
	second.position = Vector2(128, -64)
	second.set("speed", 0.0)
	main.add_child(second)
	await _frames(3)
	var first := main.get_node("Goblin")
	var bar_one := first.get_node("HealthBar") as ProgressBar
	var bar_two := second.get_node("HealthBar") as ProgressBar
	first.get_node("Health").call("take_damage", 25)
	await _frames(20)
	_check(bar_one.value == 50.0 and bar_two.value == 75.0, "two goblins: a hit on the first moves only his bar (%s, %s)" % [bar_one.value, bar_two.value])
	second.get_node("Health").call("take_damage", 50)
	await _frames(20)
	_check(bar_one.value == 50.0 and bar_two.value == 25.0, "a hit on the second moves only his bar (%s, %s)" % [bar_one.value, bar_two.value])
	await _stop(main)


## The room as the editor would save it with the HUD dragged above the Player. Moving the node in a loaded scene is not the same:
## the nodes would still get ready in the order the file gave them.
func _with_hud_above_the_player() -> Node:
	var text := FileAccess.get_file_as_string("res://main.tscn")
	var hud_at := text.find("[node name=\"HUD\"")
	var player_at := text.find("[node name=\"Player\"")
	var moved := text.substr(0, player_at) + text.substr(hud_at).strip_edges() + "\n\n" + text.substr(player_at, hud_at - player_at)
	var file := FileAccess.open("user://hud_above.tscn", FileAccess.WRITE)
	file.store_string(moved)
	file.close()
	var room := (load("user://hud_above.tscn") as PackedScene).instantiate()
	DirAccess.remove_absolute("user://hud_above.tscn")
	return room


func _check_bar_start() -> void:
	# A bar reads its Health once, and a Health node has no value before it is ready. Nodes get ready children first, top to bottom.
	var room := (load("res://main.tscn") as PackedScene).instantiate()
	var order: Array[String] = []
	for path: String in ["Player/Health", "HUD/HealthBar", "Goblin/Health", "Goblin/HealthBar"]:
		room.get_node(path).ready.connect(func() -> void: order.append(path))
	root.add_child(room)
	_check(order == ["Player/Health", "Goblin/HealthBar", "Goblin/Health", "HUD/HealthBar"],
		"the goblin's bar was added before his Health node, so it is ready first and has to wait for it (%s)" % [order])
	await _stop(room)
	room = _with_hud_above_the_player()
	root.add_child(room)
	_spikes(room, 0)
	await _frames(20)
	var early := room.get_node("HUD/HealthBar") as ProgressBar
	_check(early.value == 100.0 and early.max_value == 100.0, "the bar starts full wherever the HUD stands in the tree, above the Player too (%s of %s)" % [early.value, early.max_value])
	await _stop(room)
	var main := await _start()
	var hud := main.get_node("HUD/HealthBar") as ProgressBar
	var small := main.get_node("Goblin/HealthBar") as ProgressBar
	_check(hud.value == 100.0 and hud.max_value == 100.0 and small.value == 75.0 and small.max_value == 75.0,
		"both bars start full: the HUD 100 of 100, the goblin 75 of 75 (%s/%s, %s/%s)" % [hud.value, hud.max_value, small.value, small.max_value])
	await _stop(main)
	# A character with more than the ProgressBar's default maximum of 100.
	var health := Node.new()
	health.set_script(load("res://health.gd"))
	health.set("max_health", 200)
	root.add_child(health)
	var bar := (load("res://health_bar.tscn") as PackedScene).instantiate() as ProgressBar
	bar.set("source", health)
	root.add_child(bar)
	await _frames(2)
	_check(bar.value == 200.0 and bar.max_value == 200.0, "a bar for a max_health of 200 starts full (%s/%s)" % [bar.value, bar.max_value])
	await _stop(bar)
	await _stop(health)
	var plain := ProgressBar.new()
	_check(is_equal_approx(plain.step, 0.01) and plain.max_value == 100.0 and plain.show_percentage, "a new ProgressBar: step 0.01, max_value 100, percentage shown")
	plain.value = 150.0
	var cut := plain.value
	plain.max_value = 200.0
	_check(cut == 100.0 and plain.value == 100.0, "a value above max_value is cut to it, and raising max_value later does not bring it back (%s, then %s)" % [cut, plain.value])
	plain.free()


func _check_tween() -> void:
	var main := await _start()
	var health := main.get_node("Player/Health")
	var hud := main.get_node("HUD/HealthBar") as ProgressBar
	health.call("take_damage", 25)
	_check(hud.value == 100.0, "the bar does not jump: it still shows 100 right after the hit (%s)" % hud.value)
	var samples: Array[float] = []
	for i in 18:
		await process_frame
		samples.append(hud.value)
	var down := true
	var between := 0
	for i in samples.size():
		down = down and (i == 0 or samples[i] <= samples[i - 1])
		between += 1 if samples[i] < 100.0 and samples[i] > 75.0 else 0
	_check(down and between >= 8 and samples.back() == 75.0, "it slides down to 75 (%d frames in between)" % between)
	var arrived := samples.find(75.0) + 1
	_check(arrived >= 11 and arrived <= 14, "the slide takes about 0.2 s (%d frames at 60 a second)" % arrived)
	_check(main.get_node("Goblin/HealthBar").get("value") == 75.0, "the knight's hit leaves the goblin's bar alone")
	# A second hit while the first slide runs.
	health.call("heal", 100)
	await _frames(20)
	health.call("take_damage", 25)
	await _frames(6)
	var on_screen := hud.value
	var first: Tween = hud.get("_tween")
	health.call("take_damage", 25)
	_check(first != null and not first.is_valid(), "the old tween is killed when a second hit comes")
	var largest := 0.0
	var last := on_screen
	var rising := false
	for i in 18:
		await process_frame
		rising = rising or hud.value > last
		largest = maxf(largest, last - hud.value)
		last = hud.value
	_check(on_screen > 75.0 and on_screen < 100.0 and not rising and largest < 8.0 and hud.value == 50.0,
		"the second slide goes on from %.1f on screen to 50 with no jump (largest step %.1f)" % [on_screen, largest])
	await _stop(main)


func _check_spikes() -> void:
	var main := await _start(false)
	main.get_node("Goblin").free()
	var picture := main.get_node("Spikes/AnimatedSprite2D") as AnimatedSprite2D
	var out_frames := 0
	var rises: Array[int] = []
	var before := picture.frame
	for i in 600:
		await process_frame
		if picture.frame == 3:
			out_frames += 1
			if before != 3:
				rises.append(i)
		before = picture.frame
	_check(rises.size() >= 4 and rises[1] - rises[0] == 144 and rises[2] - rises[1] == 144, "the spikes come all the way out every 2.4 s (%s)" % [rises])
	_check(out_frames >= rises.size() * 35 and out_frames <= rises.size() * 37, "and stay out 0.6 s (%d frames in %d times)" % [out_frames, rises.size()])
	await _stop(main)

	# Three times up under a knight who does not move.
	main = await _start(false)
	main.get_node("Goblin").free()
	_unhook(main.get_node("Player/Health"))
	var heard := _listen(main.get_node("Player/Health"))
	await _place(main, "Player", Vector2(0, 0))
	await _frames(int(2.4 * 60.0) * 3)
	_check(heard == [75, 50, 25], "standing on them, 25 damage once each time the spikes come up, never every frame (%d changes: %s)" % [heard.size(), heard.slice(0, 4)])
	await _stop(main)

	main = await _start()
	heard = _listen(main.get_node("Player/Health"))
	_spikes(main, 0)
	await _place(main, "Player", Vector2(0, 0))
	await _frames(20)
	_check(heard.is_empty(), "no damage while the spikes are down")
	await _place(main, "Player", Vector2(-192, 96))
	_spikes(main, 3)
	await _frames(3)
	await _place(main, "Player", Vector2(0, 0))
	_check(heard == [75], "walking onto spikes that are out hurts at once (%s)" % [heard])
	await _place(main, "Player", Vector2(-192, 96))
	await _place(main, "Player", Vector2(0, 0))
	_check(heard == [75], "off and on again during the same time up: no second hit (%s)" % [heard])
	_spikes(main, 0)
	await _frames(3)
	_spikes(main, 3)
	await _frames(3)
	_check(heard == [75, 50], "the next time they come up they hurt again (%s)" % [heard])
	# The feet have to be on the trap (x -64 to 64, y -64 to 64 in the picture).
	var where := {Vector2(0, 72): false, Vector2(0, 56): true, Vector2(0, -68): false, Vector2(0, -48): true, Vector2(-96, 0): false, Vector2(-72, 0): true, Vector2(96, 0): false}
	var wrong: Array[String] = []
	for at: Vector2 in where:
		_spikes(main, 0)
		await _place(main, "Player", at)
		main.get_node("Player/Health").call("heal", 100)
		heard.clear()
		_spikes(main, 3)
		await _frames(3)
		if heard.is_empty() == bool(where[at]):
			wrong.append(str(at))
	_check(wrong.is_empty(), "the knight is hurt when his feet are on the trap and not when they are off it %s" % [wrong])
	await _stop(main)

	# The goblin walks, the spikes run: the same spikes hurt him, and no script attacks him.
	main = await _start(false)
	var goblin := main.get_node("Goblin") as Node2D
	heard = _listen(goblin.get_node("Health"))
	var frames := 0
	while heard.is_empty() and frames < 900:
		await _frames(1)
		frames += 1
	_check(heard == [50] and absf(goblin.position.x) <= 72.0, "the walking goblin is hurt by the same spikes (after %.1f s at x %.0f)" % [frames / 60.0, goblin.position.x])
	await _frames(12)
	_check(_value(main, "Goblin/HealthBar") == 50.0 and _value(main, "HUD/HealthBar") == 100.0, "his bar shows it, the knight's bar does not move")
	while is_instance_valid(goblin) and frames < 1800:
		await _frames(1)
		frames += 1
	_check(heard == [50, 25, 0] and not is_instance_valid(goblin), "three hits, and he is gone (after %.1f s, %s)" % [frames / 60.0, heard])
	await _stop(main)


func _check_flask() -> void:
	var main := await _start()
	var heard := _listen(main.get_node("Player/Health"))
	# Real keys: from the start the knight walks right, through the flask, and stays clear of the spikes.
	Input.action_press("ui_right")
	await _frames(200)
	Input.action_release("ui_right")
	var player := main.get_node("Player") as Node2D
	_check(main.has_node("Flask") and heard.is_empty() and player.position.x > 190.0, "at full health the flask stays where it is (knight walked to x %.0f)" % player.position.x)
	await _place(main, "Player", Vector2(-192, 96))
	main.get_node("Player/Health").call("take_damage", 75)
	heard.clear()
	await _place(main, "Player", Vector2(192, 96))
	_check(not main.has_node("Flask") and heard == [75], "a hurt knight drinks it: 25 and 50 make 75, and the flask is gone (%s)" % [heard])
	await _frames(20)
	_check(_value(main, "HUD/HealthBar") == 75.0, "the bar slides up to it")
	await _stop(main)

	main = await _start()
	main.get_node("Player/Health").call("take_damage", 25)
	heard = _listen(main.get_node("Player/Health"))
	await _place(main, "Player", Vector2(192, 96))
	await _frames(20)
	_check(not main.has_node("Flask") and heard == [100] and _value(main, "HUD/HealthBar") == 100.0,
		"after one hit the flask gives 50 and the bar stops at full: 75 and 50 are 100 (%s, %s)" % [heard, _value(main, "HUD/HealthBar")])
	await _stop(main)

	main = await _start(false)
	_spikes(main, 0)
	await _frames(int(384.0 / 50.0 * 60.0) * 2 + 60)
	_check(main.has_node("Flask"), "the goblin's way never reaches the flask")
	await _stop(main)


func _check_death() -> void:
	var main := await _start()
	var goblin := main.get_node("Goblin")
	goblin.get_node("Health").call("take_damage", 100)
	await _frames(2)
	_check(not is_instance_valid(goblin) and main.has_node("Player"), "at 0 the goblin's queue_free runs: he is gone, bar and all, within 2 frames")
	await _stop(main)

	# The last hit comes from the spikes, inside the physics step: the room reloads from there.
	main = await _start()
	main.get_node("Player/Health").call("take_damage", 75)
	main.get_node("Flask").free()
	var old := main.get_instance_id()
	await _place(main, "Player", Vector2(0, 0))
	_spikes(main, 3)
	await _frames(6)
	var new_scene := current_scene
	_check(new_scene != null and new_scene.get_instance_id() != old, "at 0 the knight's died reloads the scene: the room starts again")
	_check(new_scene != null and int(new_scene.get_node("Player/Health").get("health")) == 100
		and new_scene.get_node("HUD/HealthBar").get("value") == 100.0 and new_scene.has_node("Flask") and new_scene.has_node("Goblin"),
		"with full health, a full bar, the flask and the goblin back")
	await _stop(new_scene)


func _head_top(sprite: AnimatedSprite2D) -> float:
	var top := INF
	for animation: StringName in sprite.sprite_frames.get_animation_names():
		for i in sprite.sprite_frames.get_frame_count(animation):
			var image := sprite.sprite_frames.get_frame_texture(animation, i).get_image()
			top = minf(top, sprite.position.y - image.get_height() / 2.0 + image.get_used_rect().position.y)
	return top


func _check_layout() -> void:
	var main := await _start()
	var goblin := main.get_node("Goblin") as Node2D
	var small := main.get_node("Goblin/HealthBar") as ProgressBar
	var hud := main.get_node("HUD/HealthBar") as ProgressBar
	var head := _head_top(main.get_node("Goblin/AnimatedSprite2D") as AnimatedSprite2D)
	_check(small.position.y + small.size.y < head, "the goblin's bar ends above the highest pixel of his head (%.0f against %.0f)" % [small.position.y + small.size.y, head])
	_check(small.get_global_transform_with_canvas().get_scale() == Vector2(2, 2), "under the goblin the bar is in the world: the camera's zoom 2 scales it")
	_check(hud.get_global_transform_with_canvas().get_scale() == Vector2(1, 1), "on the CanvasLayer the bar ignores the camera")
	# The movie is 1920 wide, 1.5 times the project; the Short can show its middle 608.
	var outside := 0
	for x: float in [-72.0, 0.0, 72.0]:
		goblin.position = Vector2(x, 0)
		await _frames(2)
		var rect := small.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, small.size)
		var left := 960.0 + (rect.position.x - root.get_visible_rect().size.x / 2.0) * 1.5
		var right := 960.0 + (rect.end.x - root.get_visible_rect().size.x / 2.0) * 1.5
		outside += 1 if left < 656.0 or right > 1264.0 else 0
	_check(outside == 0, "on the spikes the goblin's bar is in the middle 608 pixels of the 1080p picture")
	var bottom := main.get_node("Room/Walls/Bottom") as CollisionShape2D
	var lowest := bottom.global_position.y - (bottom.shape as RectangleShape2D).size.y / 2.0
	var feet := (root.get_canvas_transform() * Vector2(0, lowest)).y
	var covered := hud.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, hud.size)
	_check(covered.position.y > feet and covered.end.y < root.get_visible_rect().size.y,
		"the large bar lies on the front wall, below the lowest point the knight's feet reach: he never walks under it (%.0f against %.0f)" % [covered.position.y, feet])
	var under := root.get_visible_rect().size.y - covered.end.y
	_check(is_equal_approx(covered.position.x, under), "the large bar stands at the bottom left with the same margin to both edges (%.0f, %.0f)" % [covered.position.x, under])
	var view := root.get_canvas_transform().affine_inverse() * root.get_visible_rect()
	var left_wall := (main.get_node("Room/Walls/Left") as CollisionShape2D)
	var right_wall := (main.get_node("Room/Walls/Right") as CollisionShape2D)
	var picture := main.get_node("Room/Picture") as Sprite2D
	var drawn := Rect2(picture.global_position - picture.texture.get_size() / 2.0, picture.texture.get_size())
	_check(left_wall.global_position.x + 22.0 <= view.position.x and right_wall.global_position.x - 22.0 >= view.end.x and drawn.encloses(view),
		"the side walls lie outside the view and the floor picture fills it: no dark strip beside the room (view %s, picture %s)" % [view, drawn])
	await _stop(main)


func _check_short() -> void:
	var scene := (load("res://short/trail.tscn") as PackedScene).instantiate() as Node2D
	root.add_child(scene)
	current_scene = scene
	_spikes(scene, 0)
	await _frames(3)
	var health := scene.get_node("Player/Health")
	var trail := scene.get_node("HUD/TrailBar") as ProgressBar
	var front := scene.get_node("HUD/TrailBar/HealthBar") as ProgressBar
	_check(trail.value == 100.0 and front.value == 100.0 and front.get_theme_stylebox("background") is StyleBoxEmpty and front.get_global_rect().is_equal_approx(trail.get_global_rect()),
		"both bars start full, one on the other, the front one with no background")
	health.call("take_damage", 25)
	await _frames(22)
	_check(front.value == 75.0 and trail.value == 100.0, "0.37 s after a hit the front bar is at 75 and the lighter one still at 100 (%s, %s)" % [front.value, trail.value])
	await _frames(18)
	_check(trail.value == 75.0, "0.67 s after it the lighter one has followed (%s)" % trail.value)
	# A second hit 0.2 s after the first one.
	health.call("heal", 100)
	await _frames(30)
	health.call("take_damage", 25)
	await _frames(12)
	health.call("take_damage", 25)
	await _frames(22)
	_check(trail.value == 100.0, "a second hit restarts the wait: 0.37 s after it the lighter bar has not moved (%s)" % trail.value)
	await _frames(20)
	_check(trail.value == 50.0 and front.value == 50.0, "then it follows to 50 (%s)" % trail.value)
	health.call("heal", 25)
	await _frames(4)
	_check(front.value > 50.0 and is_equal_approx(front.value, trail.value), "healing moves both at once (%s, %s)" % [front.value, trail.value])
	await _frames(20)
	_check(front.value == 75.0 and trail.value == 75.0, "both end at 75")
	health.call("take_damage", 25)
	await _frames(50)
	(scene.get_node("Player") as Node2D).position = (scene.get_node("Flask") as Node2D).position
	await _frames(20)
	_check(not scene.has_node("Flask") and front.value == 100.0 and trail.value == 100.0,
		"the Short's flask heals: both bars move up together to 100 (%s, %s)" % [front.value, trail.value])
	await _stop(scene)

	scene = (load("res://short/one_bar.tscn") as PackedScene).instantiate() as Node2D
	root.add_child(scene)
	current_scene = scene
	_spikes(scene, 0)
	await _frames(3)
	var bars := scene.get_node("HUD").get_children()
	health = scene.get_node("Player/Health")
	health.call("take_damage", 25)
	await _frames(22)
	_check(bars.size() == 1 and (bars[0] as ProgressBar).value == 75.0 and bars[0].get_child_count() == 0 and scene.has_node("Flask"),
		"one_bar.tscn has one plain bar: 0.37 s after a hit the lost part is gone")
	await _stop(scene)

	# The Short's second trap comes out 0.3 s before the first: a knight on both is hit twice, 0.3 s apart, inside the lighter bar's wait.
	scene = (load("res://short/trail.tscn") as PackedScene).instantiate() as Node2D
	root.add_child(scene)
	current_scene = scene
	(scene.get_node("Player") as Node2D).position = Vector2(48, 50)
	health = scene.get_node("Player/Health")
	var trail_bar := scene.get_node("HUD/TrailBar") as ProgressBar
	var hits: Array = []
	var ticks := [0]
	physics_frame.connect(func() -> void: ticks[0] += 1)
	health.connect("changed", func(now: int) -> void: hits.append([ticks[0], now, trail_bar.value]))
	await _frames(125)
	_check(hits.size() == 2 and hits[0][1] == 75 and hits[1][1] == 50 and absi(hits[1][0] - hits[0][0] - 18) <= 3 and hits[1][2] == 100.0,
		"the Short's two traps hit 0.3 s apart and the lighter bar has not moved at the second hit (%s)" % str(hits))
	await _stop(scene)

	for path: String in ["res://short/both.tscn", "res://demo/two_goblins.tscn"]:
		scene = (load(path) as PackedScene).instantiate() as Node2D
		root.add_child(scene)
		current_scene = scene
		_spikes(scene, 0)
		await _frames(3)
		var goblins: Array = ["Goblin"] if path.contains("both") else ["Goblin", "Goblin2"]
		var owner_bar := scene.get_node("HUD/HealthBar") as ProgressBar
		for goblin: String in goblins:
			scene.get_node(goblin + "/Health").call("take_damage", 25)
		await _frames(30)
		_check(owner_bar.value == 100.0 and goblins.all(func(g: String) -> bool: return (scene.get_node(g + "/HealthBar") as ProgressBar).value == 50.0),
			"%s loads and each bar follows only its own Health" % path)
		await _stop(scene)


## docs/film-start is the project the editor film starts from: the viewer's project before the lesson (docs/ is not in the public repo).
func _check_film_start() -> void:
	if not FileAccess.file_exists("res://docs/film-start/main.tscn"):
		return
	var target := OS.get_user_data_dir().path_join("film-start-check")
	_wipe(target)
	for name: String in DirAccess.get_files_at("res://docs/film-start"):
		_copy("res://docs/film-start/" + name, target.path_join(name))
	for name: String in FILM_START_SHARED:
		_copy("res://" + name, target.path_join(name))
	_check(not FileAccess.file_exists(target.path_join("health.gd")), "the start project has no health.gd")
	var check := FileAccess.open(target.path_join("check.gd"), FileAccess.WRITE)
	check.store_string(FILM_START_CHECK)
	check.close()
	var text := ""
	for run: Array in [["--import"], ["--fixed-fps", "60", "-s", "res://check.gd"]]:
		var output: Array = []
		OS.execute(OS.get_executable_path(), ["--headless", "--path", target] + run, output, true)
		text += String(output[0])
	_check(not text.contains("ERROR") and not text.contains("WARNING"), "the start project imports and runs without errors or warnings")
	_check(text.contains("RESULT knight=true goblin=true flask=true"), "on the spikes and at the flask nobody is hurt in it, and the flask stays")
	if failures > 0:
		print(text)
	_wipe(target)


func _copy(from: String, to: String) -> void:
	if DirAccess.dir_exists_absolute(from):
		for name: String in DirAccess.get_files_at(from):
			_copy(from.path_join(name), to.path_join(name))
		return
	DirAccess.make_dir_recursive_absolute(to.get_base_dir())
	DirAccess.copy_absolute(from, to)


## Removes what _check_film_start made, the .godot folder of its import included.
func _wipe(folder: String) -> void:
	if not DirAccess.dir_exists_absolute(folder):
		return
	var access := DirAccess.open(folder)
	access.include_hidden = true
	for name: String in access.get_directories():
		_wipe(folder.path_join(name))
	for name: String in access.get_files():
		DirAccess.remove_absolute(folder.path_join(name))
	DirAccess.remove_absolute(folder)
