# How to Use the AnimationTree in Godot 4

The project of the Phaix mini tutorial "How to Use the AnimationTree in Godot 4". Open `project.godot` in Godot 4.7 and press F5, then walk with the arrow keys: the figure starts with short steps that grow as it speeds up, and shrink back into idle when you let go.

## Controls

- The arrow keys walk the figure: hold one and its steps grow as it speeds up, let go and they shrink back into idle.

The `Player` is a `CharacterBody3D` with the figure (`Model`, scaled to 0.48, about 1.8 metres), an `AnimationPlayer` that holds the two animations `idle/Idle` and `walk/Walk`, and an `AnimationTree` that plays them. The tree's Anim Player points at the `AnimationPlayer`, and its Tree Root is an `AnimationNodeBlendSpace1D` from 0 (Min Space) to 1: `idle/Idle` at 0, `walk/Walk` at 0.9. Between two points, the tree mixes both by how close the value is. The AnimationPlayer does not autoplay: the tree plays the animations.

`player.gd` is the lesson's code. It moves the `Player` with the arrow keys at up to `SPEED` (0.9 metres a second) and ramps the speed with `move_toward` at `ACCELERATION` (1.0 metre a second per second). After `move_and_slide()`, one line sets the blend position to the speed:

```gdscript
animation_tree["parameters/blend_position"] = velocity.length()
```

0.9 is the speed at which the feet of the full walk move over the floor at this scale, so at full speed they don't slide. At half the speed, the steps are half as long in the same rhythm.

`short/` holds the two scenes of the Short: `typo_set.tscn` runs `short/set/player.gd`, whose line 18 sets a path with one letter missing through `set()` (no error, the figure moves and stays in idle), and `typo_brackets.tscn` runs `short/brackets/player.gd` with the same typo in square brackets (an error that names the path and the line). `short/readout.gd` draws a readout over both: the line of the script, the speed, the blend position and the errors the engine prints, taken from a `Logger`.

`follow_camera.gd` and `tuning.gd` are not part of the lesson: the camera follows the Player, and `tuning.gd` only lets a recording switch the tree, the view and the figure's heading from outside, hold or sweep the blend position, play the other common way (`play()` with a cross-fade, no tree) and walk slowly.

`tests/run_tests.gd` is the project's check (`godot --headless --path . -s tests/run_tests.gd`). The headless engine draws nothing, so how the walk looks is checked only in a recording.

Code and scenes are MIT, see `LICENSE` in the root of the repo; `floor.png` is made for this project and MIT too. The files in `character/` are not MIT, they are CC0 by Kenney and keep their own licence file.

The figure and its animations: Animated Characters Protagonists by Kenney (www.kenney.nl), CC0, see character/License.txt.
