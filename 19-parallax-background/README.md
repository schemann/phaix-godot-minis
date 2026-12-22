# How to Make a Parallax Background in Godot 4

The project of the Phaix mini tutorial "How to Make a Parallax Background in Godot 4". Open `project.godot` in Godot 4.7 and press F5: the knight walks along a hall, and behind him the columns pass at half the speed of the floor and the wall at a fifth. Walk with the left and right arrow keys.

The lesson is in `main.tscn`, and it has no script. `Background` is a `Node2D` with Z Index -2, so everything in it draws behind the floor (Z Index -1) and the knight. It holds two `Parallax2D` nodes:

- `Far` with the `Sprite2D` `Wall` (`art/far_wall.png`, 1280 x 720, darkened with Modulate): Scroll Scale (0.2, 1), Repeat Size (1280, 0).
- `Near`, below `Far` in the tree so it draws in front, with the `Sprite2D` `Columns` (`art/columns.png`, 1280 x 720, transparent between the columns): Scroll Scale (0.5, 1), Repeat Size (1280, 0).

Both sprites have Centered off and sit at (0, 0), so each picture's top left is at its layer's (0, 0), where the repeat starts. Each picture is as wide as the viewport (1280) and is made to repeat without a visible seam, and Repeat Size is its width: each layer draws one copy of its picture 1280 pixels to the right and snaps back by 1280 each time it has scrolled 1280 pixels (the wall at 0.2 after 6400 pixels of the camera, the columns at 0.5 after 2560), so the wall never runs out. Repeat Times stays at 1, because the camera (a child of the knight) zooms in (zoom 2) and never sees more than one picture width. The camera moves every `Parallax2D` of its viewport, so a third layer is one more `Parallax2D` with its own Scroll Scale and no code.

`ParallaxBackground` and `ParallaxLayer` are not used: the Godot docs mark both as deprecated ("Use the Parallax2D node instead.").

Not part of the lesson: `player.gd` and `knight_sprite.gd` (the knight), `tuning.gd` (lets a recording show the project before each step, make both layers move with the floor, put the knight at a given x, and show how far the wall has scrolled through its picture), and the Short's scenes in `short/` (`centered.tscn` keeps the wall's Sprite2D centered, its default and the common mistake: half the picture hangs left of (0, 0), so the copy ends half a picture early and a gap slides in at the right edge before the layer snaps back; `fixed.tscn` has Centered off; both can show a map of the picture, its copy and what the camera sees, `short/map.gd`). The Short's scenes are made for a portrait window of 1080 x 1920.

`tests/run_tests.gd` is the project's check (`godot --headless --path . -s tests/run_tests.gd`). The headless engine draws nothing, so how the hall looks is checked only in a recording.

Code and scenes are MIT, see `LICENSE` in the root of the repo.

The art is 16x16 DungeonTileset II by 0x72 (https://0x72.itch.io/dungeontileset-ii), CC0, see `art/LICENSE.txt`.
