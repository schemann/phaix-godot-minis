# How to Make a Health Bar in Godot 4

The project of the Phaix mini tutorial "How to Make a Health Bar in Godot 4". Open `project.godot` in Godot 4.8 and press F5: a knight, a goblin, floor spikes and a red flask in one room. Walk with the arrow keys. The spikes come up every 2.4 seconds and take 25 health from whoever stands on them, the knight or the goblin. The flask gives the knight 50 health and stays where it is while he is at full health. The goblin has 75 health and disappears at 0; when the knight reaches 0 the scene starts again. Both are one line: `died` is connected to `queue_free` and to `reload_current_scene`.

The lesson is two scripts and one scene. `health.gd` is a child node called `Health`: it holds the number, keeps it between 0 and `max_health` and emits `changed` when it really changes. `health_bar.tscn` is a `ProgressBar` with its own two style boxes; `health_bar.gd` reads the `Health` node in its `Source` slot once and then only listens, and a tween of 0.2 seconds moves the bar to the new value. The same scene is used twice: large on a `CanvasLayer` for the knight, small as a child of the goblin.

Code and scenes are MIT, see `LICENSE` in the root of the repo.

The art is 16x16 DungeonTileset II by 0x72 (https://0x72.itch.io/dungeontileset-ii), CC0, see `art/LICENSE.txt`.

`tests/run_tests.gd` is the project's check. Run `godot --headless --path . --import` once, then `godot --headless --fixed-fps 60 --path . -s tests/run_tests.gd`: the suite plays the scenes and then runs again on 14 copies of the scripts with one mistake each, which it has to catch.

`short/trail.tscn` is the demo of the Short, made for a portrait window of 1080x1920: a second, lighter bar behind the health bar waits after a hit and then follows, so the lost part stays in view for a moment (`trail_bar.gd`). `short/one_bar.tscn` and `short/both.tscn` are its other two pictures, `demo/two_goblins.tscn` is the main scene with a second goblin. The lesson does not need these folders.
