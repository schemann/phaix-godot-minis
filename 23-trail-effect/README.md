# How to Make a Trail Effect in Godot 4

The project of the Phaix mini tutorial "How to Make a Trail Effect in Godot 4". Open `project.godot` in Godot 4.8 and press F5: a glowing ball flies a loop over a dark floor and a sword swings an arc. Each draws a `Trail3D`. Nothing to control.

The lesson is one node, used twice. On the ball: `Lifetime` and `Width`, a `Width Curve` that runs from 1 to 0, a `Color Gradient` that fades out, `Min Section Length` 0.05, and `Material Mode` Custom with one changed line in the shader (`ALBEDO = COLOR.rgb * 4.0;`, in `trail.gdshader`), because colours above 1.0 do not work in the node's own colour fields. On the sword: the same node at the tip, and its `Emitting` keyed in the `AnimationPlayer` so that only the slash leaves a trail.

`Trail3D` is new in Godot 4.8 and marked experimental. It takes at most one new point per rendered frame, so a very fast swing shows corners at low frame rates.

Code and scenes are MIT, see `LICENSE` in the root of the repo. There are no art files: everything is built from Godot's own meshes.

`tests/run_tests.gd` is the project's check. Run `godot --headless --path . --import` once, then `godot --headless --path . -s tests/run_tests.gd`: the suite runs the scenes at 60 and at 30 frames a second and then again on 22 copies with one mistake each, which it has to catch.

`short/swoosh.tscn` is the demo of the Short, made for a portrait window of 1080x1920: with `Mesh Alignment` Local and the width of the blade the trail becomes a wide swoosh. `short/tip.tscn` (a thin trail at the tip) and `short/bare.tscn` (no trail) are its other two pictures, `demo/` holds closer views of the ball and the sword and the main scene without trails. The lesson does not need these folders.
