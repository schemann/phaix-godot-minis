extends SceneTree
## The project's check: `godot --headless --path . -s tests/run_tests.gd`. Exit code 0 when everything holds.
## The headless engine draws nothing, so how the room looks is checked only in a recording; what is checked here is what the video says
## about the project: a first start without a save file, the count saved after every coin, the count back after the scene starts again,
## the file's text, the number type JSON gives back, and the Short's common mistake (no file_exists() check) next to its fix.
## A save file that is there before the test is put back at the end.

const SAVE_PATH := "user://save.json"
const NULL_ERROR := "Cannot call method 'get_as_text' on a null value."

class Capture extends Logger:
	var lines: Array[String] = []

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, _error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		lines.append("%s|%s|%s:%d" % [rationale if rationale != "" else code, function, file.get_file(), line])

var failures := 0
var checks := 0
var capture := Capture.new()

func _init() -> void:
	await process_frame
	OS.add_logger(capture)
	var kept := FileAccess.get_file_as_string(SAVE_PATH) if FileAccess.file_exists(SAVE_PATH) else ""
	var had_file := FileAccess.file_exists(SAVE_PATH)
	await _check_first_start()
	await _check_restart()
	await _check_pickup()
	_check_json()
	await _check_start_project()
	await _check_short()
	_check_tuning()
	await _check_start_code()
	await _check_panel()
	_remove_save()
	if had_file:
		var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
		file.store_string(kept)
		file = null
	OS.remove_logger(capture)
	print("%s, %d checks, %d failures" % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)

func _check(ok: bool, says: String) -> void:
	checks += 1
	if ok:
		print("ok   " + says)
	else:
		failures += 1
		printerr("FAIL " + says)

func _remove_save() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))

func _start(path: String) -> Node:
	var scene := (load(path) as PackedScene).instantiate()
	root.add_child(scene)
	await physics_frame
	await process_frame
	return scene

func _stop(scene: Node) -> void:
	root.remove_child(scene)
	scene.free()

## A player's first start: no save file, the counter starts at 0, and nothing is logged (file_exists() comes before open()).
func _check_first_start() -> void:
	_remove_save()
	capture.lines.clear()
	_check(not FileAccess.file_exists(SAVE_PATH), "before the first start there is no save file")
	var main := await _start("res://main.tscn")
	var counter := main.get_node("HUD/CoinCounter") as Label
	_check(counter.text == "Coins: 0", "the first start shows Coins: 0 (%s)" % counter.text)
	_check(capture.lines.is_empty(), "the first start logs no error (%s)" % [capture.lines])
	_check(not FileAccess.file_exists(SAVE_PATH), "loading writes nothing: still no file after the first start")
	for i in 3:
		counter.call("add_coin")
	_check(counter.text == "Coins: 3", "three coins: the counter says Coins: 3 (%s)" % counter.text)
	_check(FileAccess.file_exists(SAVE_PATH), "after a coin the save file is there")
	var text := FileAccess.get_file_as_string(SAVE_PATH)
	_check(text == "{\"coins\":3}", "the file holds one line of text, {\"coins\":3}, right after add_coin() returns (%s)" % text)
	_check(not text.ends_with("\n"), "store_string() adds no newline")
	_check(ProjectSettings.globalize_path(SAVE_PATH) == OS.get_user_data_dir().path_join("save.json"), "user:// is the user data folder (%s)" % OS.get_user_data_dir())
	_check(ProjectSettings.get_setting("application/config/custom_user_dir_name") == "phaix-godot-mini-18" and OS.get_user_data_dir().ends_with("phaix-godot-mini-18"), "the folder is named by custom_user_dir_name")
	_stop(main)

## Stop and press play again: a new scene, a new counter at 0, and only the file brings the 3 back. The coins are back in the room.
func _check_restart() -> void:
	var main := await _start("res://main.tscn")
	var counter := main.get_node("HUD/CoinCounter") as Label
	_check(counter.text == "Coins: 3", "the next start loads the file: Coins: 3 (%s)" % counter.text)
	_check(typeof(counter.get("coins")) == TYPE_INT and int(counter.get("coins")) == 3, "coins is the whole number 3 after loading")
	_check(main.get_node("Coins").get_child_count() == 5, "all five coins are back in the room")
	counter.call("add_coin")
	counter.call("add_coin")
	_check(counter.text == "Coins: 5" and FileAccess.get_file_as_string(SAVE_PATH) == "{\"coins\":5}", "two more coins: Coins: 5 and the file says 5")
	_stop(main)
	main = await _start("res://main.tscn")
	counter = main.get_node("HUD/CoinCounter") as Label
	_check(counter.text == "Coins: 5", "a third start: Coins: 5")
	_stop(main)

## The knight walks into a coin: the coin's collected signal reaches the counter, the coin goes, the count goes up and is saved.
func _check_pickup() -> void:
	_remove_save()
	var main := await _start("res://main.tscn")
	var counter := main.get_node("HUD/CoinCounter") as Label
	var player := main.get_node("Player") as CharacterBody2D
	var coin := main.get_node("Coins/Coin") as Area2D
	player.global_position = coin.global_position
	for i in 6:
		await physics_frame
	await process_frame
	_check(counter.text == "Coins: 1", "the knight on a coin: Coins: 1 (%s)" % counter.text)
	_check(main.get_node("Coins").get_child_count() == 4, "the coin he took is gone")
	_check(FileAccess.get_file_as_string(SAVE_PATH) == "{\"coins\":1}", "the file says 1 after the first coin")
	## The recording's start again (tuning.gd) while the knight stands where that coin was: the coin comes back under him and stays.
	main.set("first_start", true)
	for i in 6:
		await physics_frame
	await process_frame
	_check(counter.text == "Coins: 0" and main.get_node("Coins").get_child_count() == 5, "start again on a coin's spot: Coins: 0, five coins (%s)" % counter.text)
	_stop(main)

## JSON knows one kind of number: 3 comes back as the float 3.0; int() makes it the whole number 3. Write mode empties a file.
func _check_json() -> void:
	_check(JSON.stringify({"coins": 3}) == "{\"coins\":3}", "JSON.stringify({\"coins\": 3}) is {\"coins\":3}")
	var data: Dictionary = JSON.parse_string("{\"coins\":3}")
	_check(typeof(data["coins"]) == TYPE_FLOAT and str(data["coins"]) == "3.0", "JSON.parse_string() gives the float 3.0 (%s)" % str(data["coins"]))
	_check(typeof(int(data["coins"])) == TYPE_INT and int(data["coins"]) == 3, "int() makes it the whole number 3")
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	_check(file.get_length() == 0, "FileAccess.WRITE empties a file that is there")
	file = null
	_remove_save()
	_check(FileAccess.open(SAVE_PATH, FileAccess.READ) == null and FileAccess.get_open_error() == ERR_FILE_NOT_FOUND, "open() of a missing file in READ mode returns null (ERR_FILE_NOT_FOUND)")

## The start project (the counter without save and load): stop and press play again, and the count is back at 0.
func _check_start_project() -> void:
	const START := "res://docs/film-start/coin_counter.gd"
	if not FileAccess.file_exists(START):
		print("skip the start project: docs/ is not part of this copy")
		return
	_remove_save()
	var main := await _start("res://main.tscn")
	var counter := main.get_node("HUD/CoinCounter") as Label
	counter.set_script(load(START))
	counter.call("_ready")
	for i in 3:
		counter.call("add_coin")
	_check(counter.text == "Coins: 3", "start project: three coins, Coins: 3")
	_stop(main)
	main = await _start("res://main.tscn")
	counter = main.get_node("HUD/CoinCounter") as Label
	counter.set_script(load(START))
	counter.call("_ready")
	_check(counter.text == "Coins: 0" and not FileAccess.file_exists(SAVE_PATH), "start project: the next start is back at Coins: 0, no file")
	_stop(main)

## The Short: load_game() without file_exists(). On a first start open() returns null without a word, and get_as_text() on null is the
## error, one line later; the function stops there, _ready() goes on, so the counter still shows 0 and still saves. The fix logs nothing.
func _check_short() -> void:
	_remove_save()
	capture.lines.clear()
	print("EXPECTED ERROR: " + NULL_ERROR)
	var bug := await _start("res://short/no_check.tscn")
	var counter := bug.get_node("HUD/CoinCounter") as Label
	var lines := capture.lines.duplicate()
	_check(lines.size() == 1, "the mistake: one error on the first start (%s)" % [lines])
	_check(lines.size() == 1 and lines[0].begins_with(NULL_ERROR + "|load_game|coin_counter.gd:25"), "the error is '%s' at load_game, coin_counter.gd line 25 (%s)" % [NULL_ERROR, lines])
	_check(counter.text == "Coins: 0", "after the error the counter shows Coins: 0")
	var readout := bug.get_node("Readout")
	await process_frame
	await process_frame
	_check(readout.get("errors").size() == 2 and String(readout.get("errors")[0]) == NULL_ERROR, "the readout shows that error word for word")
	counter.call("add_coin")
	_check(FileAccess.get_file_as_string(SAVE_PATH) == "{\"coins\":1}", "the mistake still saves: the file says 1")
	_stop(bug)
	capture.lines.clear()
	bug = await _start("res://short/no_check.tscn")
	_check(capture.lines.is_empty() and (bug.get_node("HUD/CoinCounter") as Label).text == "Coins: 1", "with a file there, the mistake shows no error: Coins: 1")
	_stop(bug)
	_remove_save()
	capture.lines.clear()
	var fix := await _start("res://short/with_check.tscn")
	_check(capture.lines.is_empty() and (fix.get_node("HUD/CoinCounter") as Label).text == "Coins: 0", "the fix: a first start with no error and Coins: 0")
	_check((fix.get_node("HUD/CoinCounter") as Label).get_script() == load("res://coin_counter.gd"), "the fix scene uses the lesson's own coin_counter.gd")
	_stop(fix)

## The recording's switches: first_start removes the file and starts again, save_text writes it and starts again.
func _check_tuning() -> void:
	var main := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	var counter := main.get_node("HUD/CoinCounter") as Label
	main.set("save_text", "{\"coins\":7}")
	_check(counter.text == "Coins: 7", "save_text starts the scene again from that file: Coins: 7")
	main.set("first_start", true)
	_check(counter.text == "Coins: 0" and not FileAccess.file_exists(SAVE_PATH) and main.get_node("Coins").get_child_count() == 5, "first_start: no file, Coins: 0, five coins")
	_stop(main)

## The start project the recording runs (tuning.gd START_CODE) is the start project's file, and it saves nothing: a restart is back at 0.
func _check_start_code() -> void:
	const START := "res://docs/film-start/coin_counter.gd"
	if FileAccess.file_exists(START):
		_check(String((load("res://tuning.gd") as GDScript).get_script_constant_map()["START_CODE"]) == FileAccess.get_file_as_string(START), "tuning.gd START_CODE is docs/film-start/coin_counter.gd, word for word")
	_remove_save()
	var main := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	var counter := main.get_node("HUD/CoinCounter") as Label
	main.set("start_project", true)
	for i in 3:
		counter.call("add_coin")
	_check(counter.text == "Coins: 3" and not FileAccess.file_exists(SAVE_PATH), "start_project: Coins: 3 and no file")
	main.set("restart", true)
	await create_timer(0.8).timeout
	_check(counter.text == "Coins: 0", "start_project: after the restart, Coins: 0 (%s)" % counter.text)
	_stop(main)
	main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	counter = main.get_node("HUD/CoinCounter") as Label
	main.set("first_start", true)
	counter.call("add_coin")
	counter.call("add_coin")
	main.set("restart", true)
	await create_timer(0.8).timeout
	_check(counter.text == "Coins: 2" and main.get_node("Coins").get_child_count() == 5, "restart (fade, start again): the lesson's counter loads 2, five coins")
	_stop(main)

## The panel's rows: the file's text, what parse_string() gives back (3.0), and the store_var() bytes, which are more than the 11 of the JSON text.
func _check_panel() -> void:
	var main := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	main.set("file_readout", true)
	main.set("show_parsed", true)
	main.set("show_binary", true)
	main.set("save_text", "{\"coins\":3}")
	await process_frame
	await process_frame
	var labels: Array[String] = []
	for node: Node in main.find_children("*", "Label", true, false):
		labels.append((node as Label).text)
	_check(labels.has("{\"coins\":3}"), "the panel shows the file's text {\"coins\":3}")
	_check(labels.has("JSON.parse_string():\n{ \"coins\": 3.0 }"), "the panel shows parse_string() giving back { \"coins\": 3.0 } (%s)" % [labels])
	var stored := String(main.call("_stored_var", {"coins": 3}))
	var count := stored.split(" ").size()
	_check(labels.has("store_var():\n" + stored) and stored.contains("63 6F 69 6E 73") and count > 11, "the panel shows the %d bytes store_var() writes, the key coins among them, more than the 11 of the JSON text" % count)
	_stop(main)
