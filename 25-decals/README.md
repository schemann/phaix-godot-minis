# How to Use Decals in Godot 4

The project of the Phaix mini tutorial "How to Use Decals in Godot 4". Open `project.godot` in Godot 4.8 and press F5: boot prints run over a step, balls of paint leave splats on the floor, the wall, the ramp and the rocks, and a crate slides through the paint without getting painted.

A `Decal` node projects a picture onto whatever surface is inside its box. Unlike a flat quad it follows the surface: the print at the edge of the step lies half on the step and half on the floor.

## What is where

- `main.tscn`: the scene. The five `Footprint` nodes are decals placed by hand.
- `paint_splat.tscn`: one `Decal` with the splat picture, used for every hit.
- `paint_ball.gd`: flies, finds what it hits with a ray, and `splat()` puts a decal there, turned to the surface, fading out after a few seconds.
- `thrower.gd`: throws a ball every 1.5 seconds. `crate.gd`: slides the crate back and forth. Both only give the decals something to do.
- `textures/`: the pictures, drawn for this mini.
- `short/short.tscn`: the demo of the Short, made for a portrait window of 1080x1920: a walker steps into a puddle and leaves prints up the stairs. The lesson does not need the `short/` folder.
- `demo/`: variants of the scene that the video shows for comparison (before the decals, a flat mesh in place of a decal, the Short's ray and box drawn). The lesson does not need the `demo/` folder.

## The three settings that matter

- **Normal Fade** `0.5` on a print: without it, the picture smears down the side of the step.
- **Cull Mask** without layer 2, and the crate on layer 2 only: otherwise the paint also lands on the crate that slides through it. A mesh that is on layer 1 and 2 is still painted, because one shared layer is enough.
- **Size** `y`: how far the box reaches, half above and half below the node. A surface outside the box gets nothing.

## Compatibility renderer

The same project runs with `godot --path . --rendering-method gl_compatibility`, and the decals look the same. This needs Godot 4.8: in 4.7 the Compatibility renderer draws no decals at all.

## Licence

Code and scenes are MIT, see `LICENSE` in the root of the repo. The pictures in `textures/` are drawn for this mini by its own script and are MIT like the code.

## Check

`tests/run_tests.gd` is the project's check. Run `godot --headless --path . --import` once, then `godot --headless --path . -s tests/run_tests.gd`: it checks the decals, lets the balls fly and the walker walk, then runs again on copies of the project with one mistake each, which it has to catch.
