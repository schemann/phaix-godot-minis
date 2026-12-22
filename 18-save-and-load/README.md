# How to Save and Load in Godot 4

The project of the Phaix mini tutorial "How to Save and Load in Godot 4". Open `project.godot` in Godot 4.7 and press F5: the knight picks up coins, the counter at the top left counts them, and the count is still there after you stop the game and start it again. Walk with the arrow keys.

`coin_counter.gd` is the lesson's code, on the `CoinCounter` Label of `main.tscn`. Each coin's `collected` signal calls `add_coin()`, which adds one, shows the count and calls `save_game()`. `save_game()` opens `user://save.json` with `FileAccess.open()` in `FileAccess.WRITE` mode (it creates the file or empties the old one), turns the dictionary `{"coins": coins}` into text with `JSON.stringify()` and writes it with `store_string()`. The file closes when the function ends, because a `FileAccess` closes its file when it is freed. `_ready()` calls `load_game()` before the label shows the count: it returns at once when `FileAccess.file_exists()` finds no file (a first start), else it opens the file in `FileAccess.READ` mode, reads it with `get_as_text()`, turns the text back into a dictionary with `JSON.parse_string()` and takes the count with `int()`, because JSON numbers come back as floats (3 comes back as 3.0).

`user://` is the project's own folder for data the game writes; the project's files (`res://`) are likely read-only while a game runs. This project sets `application/config/use_custom_user_dir` and names the folder `phaix-godot-mini-18`, so on macOS the file is `~/Library/Application Support/phaix-godot-mini-18/save.json`, on Windows `%APPDATA%\phaix-godot-mini-18\save.json` and on Linux `~/.local/share/phaix-godot-mini-18/save.json`. In the editor, Project > Open User Data Folder opens it. Delete `save.json` there to start from 0 again.

Only the count is saved, so the coins are back in the room at every start.

Not part of the lesson: `coin.gd` (a coin that sends `collected` when the knight walks into it), `player.gd` and `knight_sprite.gd` (the knight), `tuning.gd` (lets a recording start without a save file, start from a given file, start the scene again in the middle of a take, run the start project's counter, and show the save file in a panel), and the Short's scenes in `short/` (`no_check.tscn` loads without `file_exists()`, the common mistake: on a first start `open()` returns null and `get_as_text()` on null is an error; `with_check.tscn` uses the lesson's `coin_counter.gd`; both show `load_game()`, the save file and the engine's errors under the picture).

`tests/run_tests.gd` is the project's check (`godot --headless --path . -s tests/run_tests.gd`). It puts back a `save.json` that was there before it ran. The headless engine draws nothing, so how the room looks is checked only in a recording.

Code and scenes are MIT, see `LICENSE` in the root of the repo.

The art is 16x16 DungeonTileset II by 0x72 (https://0x72.itch.io/dungeontileset-ii), CC0, see `art/LICENSE.txt`.
