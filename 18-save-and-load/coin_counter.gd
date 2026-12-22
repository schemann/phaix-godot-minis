extends Label

const SAVE_PATH := "user://save.json"

var coins := 0

func _ready() -> void:
	load_game()
	show_coins()

func add_coin() -> void:
	coins += 1
	show_coins()
	save_game()

func show_coins() -> void:
	text = "Coins: %d" % coins

func save_game() -> void:
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify({"coins": coins}))

func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	var data: Dictionary = JSON.parse_string(file.get_as_text())
	coins = int(data["coins"])
