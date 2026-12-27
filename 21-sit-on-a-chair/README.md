# How to Sit on a Chair in Godot 4

The project of the Phaix mini tutorial "How to Sit on a Chair in Godot 4". Open `project.godot` in Godot 4.8 and press F5: a room with a chair and a sofa, somebody already sitting in the middle of the sofa. Walk with WASD or the arrow keys, press E in front of or beside a free seat to sit down and E again to stand up.

The lesson is one seat scene with one script, used by the chair and by all three seats of the sofa, and the player's script.

- `seat.tscn` is an `Area3D` with a small sphere and three `Marker3D` nodes under `StandSpots` (front, left, right). The seat stands on the floor, right under where the sitter sits, and its blue arrow (+Z) points where the sitter looks. `chair.tscn` instances it once, `sofa.tscn` three times.
- `seat.gd` knows who sits on the seat (`sitter`), from where somebody may sit down and where somebody can get up: `can_sit_from()` says yes on a free seat, from the front or the side (never from behind the backrest) and with no wall between (`intersect_ray`); `free_spot()` takes the first marker where the player's capsule overlaps nothing (`intersect_shape`) and no wall stands between.
- `player.gd` finds the closest of these seats inside its `Reach` area. E switches the capsule off, walks the player to the front of the seat, turns his back to it, then plays `sit/Sit` while a `Tween` of 0.4 seconds carries him onto the seat; while seated the walking code does not run. E again stands him up and walks him to the free spot, or does nothing when every spot is blocked.

`figure.tscn` (the figure with its animations), `guest.gd` (the person on the sofa) and the walking part of `player.gd` are not part of the lesson. `sit.tres` is the seated pose for the figure, made for this project: one frame that the `AnimationPlayer` blends into. A character of your own needs its own sit animation; only the name passed to `play()` changes.

`tests/run_tests.gd` is the project's check (`godot --headless --path . -s tests/run_tests.gd`). The headless engine draws nothing, so how sitting looks is checked only in a window.

Code and scenes are MIT, see `LICENSE` in the root of the repo; `sit.tres` is made for this project and MIT too. The files in `character/` are not MIT, they are CC0 by Kenney and keep their own licence file.

The figure and its animations: Animated Characters Protagonists by Kenney (www.kenney.nl), CC0, see character/License.txt.
