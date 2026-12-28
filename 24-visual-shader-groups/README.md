# How to Use Visual Shader Node Groups in Godot 4

The project of the Phaix mini tutorial "How to Use Visual Shader Node Groups in Godot 4". Open `project.godot` in Godot 4.8 and press F5: a knight and a slug stand on a floor, and arrows hit them in turn. Whoever is hit flashes red once. Node groups are new in 4.8, so the project does not open in 4.7.

The lesson is one group and two shaders. `knight_shader.tres` and `slug_shader.tres` are `canvas_item` visual shaders with a `flash` parameter each. The flash itself, a colour mixed over the sprite, is `flash_group.tres`: a `VisualShaderGroup` with the inputs `color` and `amount` and the output `mix`. Both shaders use that one file, so changing the colour inside it changes both. A group like this can be loaded into visual shaders, not into a text shader. The slug's shader also has a vertex function that makes it squash, which is why the two sprites have their own shaders.

The video starts from the same two shaders before the group, each with its own copy of the flash nodes, in white. `demo/` holds the scenes of the video's earlier states, so that they can be run: `demo/start.tscn` (two copies, both white), `demo/step1.tscn` (the knight uses the group, still white, the slug its own copy) and `demo/step2.tscn` (both use the group, white). They are no part of the finished project.

There are two knight shaders. The one of the video is `knight_shader.tres` in the root folder, next to `slug_shader.tres`: open that one. `short/shaders/knight_shader.tres` belongs to the Short's scene only; it also moves the knight, and `main.tscn` does not use it.

`hit_flash.gd` sits under each sprite: `hit()` sets `flash` to 1 and tweens it back to 0. `arrows.gd` only gives the hits a reason in the picture.

Code and scenes are MIT, see `LICENSE` in the root of the repo.

The art is 16x16 DungeonTileset II by 0x72 (https://0x72.itch.io/dungeontileset-ii), CC0, see `art/LICENSE.txt`.

`tests/run_tests.gd` is the project's check. Run `godot --headless --path . --import` once, then `godot --headless --path . -s tests/run_tests.gd`: it checks the graphs, the generated shader code and the flashes, then runs again on copies of the project with one mistake each, which it has to catch.

`short/squad.tscn` is the demo of the Short, made for a portrait window of 1080x1920: six sprites with a shader of their own each and the same group in all six. Their shaders are in `short/shaders/` (the knight's, the wizard's, the elf's, the lizard's and the zombie's); only the slug uses the video's `slug_shader.tres`. The lesson does not need the `short/` folder.
