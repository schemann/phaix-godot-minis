extends Node2D
## Not part of the lesson. A recording sets these from outside: a first start without a save file, a start from a save file with a given
## text, a restart in the middle of a take, a readout of the save file as it stands on disk, and the Short's readout.

const COIN := preload("res://coin.tscn")
const FADE_SECONDS := 0.25
## The counter of the start project, before the lesson (docs/film-start/coin_counter.gd, the same text; the test compares them): no save,
## no load.
const START_CODE := "extends Label\n\nvar coins := 0\n\nfunc _ready() -> void:\n\tshow_coins()\n\nfunc add_coin() -> void:\n\tcoins += 1\n\tshow_coins()\n\nfunc show_coins() -> void:\n\ttext = \"Coins: %d\" % coins\n"

## Set in a take's head: the save file goes, and the scene starts again, so the take shows a player's first start.
var first_start := false:
	set(value):
		first_start = value
		if value and is_node_ready():
			DirAccess.remove_absolute(ProjectSettings.globalize_path(_save_path()))
			_start_again()

## Set in a take's head: the save file gets this text, and the scene starts again, as the next start after a game that saved it.
var save_text := "":
	set(value):
		save_text = value
		if is_node_ready():
			var file := FileAccess.open(_save_path(), FileAccess.WRITE)
			file.store_string(value)
			file = null
			_start_again()

## Set during a take: the picture fades to black, the scene starts again as a new start finds it, and fades back in. A new start of this
## scene is: the knight back at his spot, every coin back in the room, and the counter at 0 running its own _ready(), which loads the file.
var restart := false:
	set(value):
		restart = value
		if value and is_node_ready():
			_fade_restart()

## Set in a take's head: the counter runs the start project's code (START_CODE) from here on, and the scene starts again. Nothing is saved,
## so a restart is back at 0.
var start_project := false:
	set(value):
		start_project = value
		if value and is_node_ready():
			var script := GDScript.new()
			script.source_code = START_CODE
			script.reload()
			_counter.set_script(script)
			_start_again()

## The save file as it stands on disk, in a panel at the top right.
var file_readout := false:
	set(value):
		file_readout = value
		if _panel != null:
			_panel.visible = value

## A second row in that panel: the bytes FileAccess.store_var() writes for the same dictionary, in hex (written to a temporary file and read back).
var show_binary := false:
	set(value):
		show_binary = value
		if _binary != null:
			_binary.visible = value

## A row in that panel: what JSON.parse_string() gives back for the file's text, as str() prints it (the number comes back a float).
var show_parsed := false:
	set(value):
		show_parsed = value
		if _parsed != null:
			_parsed.visible = value

## The Short's readout (the scene's `Readout`, if it has one).
var readout := false:
	set(value):
		readout = value
		var layer := get_node_or_null("Readout") as CanvasLayer
		if layer != null:
			layer.visible = value

var _coin_spots: Array[Vector2] = []
var _coin_names: Array[StringName] = []
var _player_start := Vector2.ZERO
var _panel: PanelContainer = null
var _file_text: Label = null
var _binary: Label = null
var _parsed: Label = null
var _binary_coins := -1
var _black: ColorRect = null

@onready var _coins := $Coins as Node2D
@onready var _player := $Player as CharacterBody2D
@onready var _counter := $HUD/CoinCounter as Label

func _ready() -> void:
	for coin: Node2D in _coins.get_children():
		_coin_spots.append(coin.position)
		_coin_names.append(coin.name)
	_player_start = _player.position
	_build_panel()
	_build_fade()

func _save_path() -> String:
	return String((_counter.get_script() as Script).get_script_constant_map().get("SAVE_PATH", "user://save.json"))

func _start_again() -> void:
	_player.position = _player_start
	_player.velocity = Vector2.ZERO
	for old: Node in _coins.get_children():
		_coins.remove_child(old)
		old.queue_free()
	for i in _coin_spots.size():
		var coin := COIN.instantiate() as Area2D
		coin.name = _coin_names[i]
		coin.position = _coin_spots[i]
		coin.monitoring = false
		_coins.add_child(coin)
		coin.connect("collected", Callable(_counter, "add_coin"))
	_counter.set("coins", 0)
	_counter.call("_ready")
	_arm_coins()

## The coins that came back pick up only after two physics frames: the physics server still has the knight where he stood for one step, and a
## coin back on that spot would be taken at once (measured in the first C1, P1 and S3: one coin gone right after the restart).
func _arm_coins() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	for coin: Node in _coins.get_children():
		if coin is Area2D:
			(coin as Area2D).monitoring = true

## For the takes' checks (an Expression cannot reach the FileAccess class): true when the counter shows `coins`, the save file holds
## {"coins":file_coins} (-1: there is no file; -2: not checked), the room has `coin_nodes` coins (-1: not checked) and, with `no_errors`, the
## Short's readout caught no error. It prints what it saw, so a failed check says why.
func state_is(coins: int, file_coins: int = -2, coin_nodes: int = -1, no_errors: bool = false) -> bool:
	var path := _save_path()
	var on_disk := FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else "<no file>"
	var layer := get_node_or_null("Readout")
	var caught: Array = layer.get("errors") if layer != null else []
	print("TAKE STATE counter=%s file=%s coins_in_room=%d errors=%s" % [_counter.text, on_disk, _coins.get_child_count(), caught])
	var ok := _counter.text == "Coins: %d" % coins
	if file_coins == -1:
		ok = ok and on_disk == "<no file>"
	elif file_coins >= 0:
		ok = ok and on_disk == JSON.stringify({"coins": file_coins})
	if coin_nodes >= 0:
		ok = ok and _coins.get_child_count() == coin_nodes
	if no_errors:
		ok = ok and caught.is_empty()
	return ok

func _fade_restart() -> void:
	var tween := create_tween()
	tween.tween_property(_black, "color:a", 1.0, FADE_SECONDS)
	tween.tween_callback(_start_again)
	tween.tween_property(_black, "color:a", 0.0, FADE_SECONDS)

func _build_fade() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	_black = ColorRect.new()
	_black.color = Color(0.0, 0.0, 0.0, 0.0)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_black.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_black)

func _build_panel() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Menlo", "Monaco", "Consolas", "DejaVu Sans Mono", "Courier New"])
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#1b1f26")
	style.border_color = Color("#4a5364")
	style.set_border_width_all(2)
	style.set_content_margin_all(10)
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", style)
	_panel.position = Vector2(820.0, 10.0)
	_panel.custom_minimum_size = Vector2(440.0, 0.0)
	_panel.visible = file_readout
	layer.add_child(_panel)
	var rows := VBoxContainer.new()
	_panel.add_child(rows)
	var title := Label.new()
	title.text = "user://save.json"
	title.add_theme_font_override("font", font)
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color("#9aa4b5"))
	rows.add_child(title)
	_file_text = Label.new()
	_file_text.add_theme_font_override("font", font)
	_file_text.add_theme_font_size_override("font_size", 24)
	rows.add_child(_file_text)
	_parsed = Label.new()
	_parsed.add_theme_font_override("font", font)
	_parsed.add_theme_font_size_override("font_size", 20)
	_parsed.add_theme_color_override("font_color", Color("#d9dde3"))
	_parsed.visible = show_parsed
	rows.add_child(_parsed)
	_binary = Label.new()
	_binary.add_theme_font_override("font", font)
	_binary.add_theme_font_size_override("font_size", 16)
	_binary.add_theme_color_override("font_color", Color("#d9dde3"))
	_binary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_binary.custom_minimum_size = Vector2(420.0, 0.0)
	_binary.visible = show_binary
	rows.add_child(_binary)

func _process(_delta: float) -> void:
	if _panel == null or not _panel.visible:
		return
	var path := _save_path()
	if FileAccess.file_exists(path):
		_file_text.text = FileAccess.get_file_as_string(path)
		_file_text.add_theme_color_override("font_color", Color("#9fe0a0"))
		if _parsed.visible:
			_parsed.text = "JSON.parse_string():\n" + str(JSON.parse_string(_file_text.text))
	else:
		_file_text.text = "no file"
		_file_text.add_theme_color_override("font_color", Color("#ff7085"))
	if _binary.visible:
		var coins := int(_counter.get("coins"))
		if coins != _binary_coins:
			_binary_coins = coins
			_binary.text = "store_var():\n" + _stored_var({"coins": coins})

## What FileAccess.store_var() writes for `value`, read back from a temporary file (deleted when it closes), as hex pairs.
func _stored_var(value: Variant) -> String:
	var file := FileAccess.create_temp(FileAccess.WRITE_READ, "store_var", "bin")
	file.store_var(value)
	file.seek(0)
	var pairs: Array[String] = []
	for byte: int in file.get_buffer(file.get_length()):
		pairs.append("%02X" % byte)
	return " ".join(pairs)
