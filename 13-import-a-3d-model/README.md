# How to Import a 3D Model in Godot 4

How to import a 3D model in Godot 4: a GLB from Kenney's Castle Kit (CC0) at Root Scale 3.0, with a collision shape generated on import. One ball stops at the wall and one rolls through the arch.

## Controls

- There are no controls: press F5 and watch the two balls.
- Select models/tower-square-arch.glb to see Root Scale 3.0 and Root Name in the Import dock. Double click it and select the mesh node tower-square-arch to see Generate Physics with Shape Type Automatic in the Advanced Import Settings.

Open `project.godot` in Godot 4.7. There are no controls: press F5 and watch the two balls.

`models/tower-square-arch.glb` is the lesson: a glTF binary of 308 triangles, 0.93 by 1.01 by 0.93 metres in the file, with its colours in `models/Textures/colormap.png` (the file points at the `Textures` folder next to it, so the folder travels with the model). Godot imports it by itself as a scene. Three settings make it the gate of the project, all stored in `models/tower-square-arch.glb.import`:

- Import dock, Root Scale 3.0 (Apply Root Scale stays on, its default): the size is baked into the mesh, so the gate is 2.79 by 3.03 by 2.79 metres and the arch is 1.54 metres wide and 2.41 metres high, a doorway. The instance in `main.tscn` stays at scale 1.
- Import dock, Root Name Gate: the name the model's node gets when the file is dragged into a scene.
- Advanced Import Settings, the mesh node `tower-square-arch`, Generate > Physics on. Body Type stays StaticBody3D and Shape Type stays Automatic, which for a static body means a trimesh: the importer adds a `StaticBody3D` and a `CollisionShape3D` with a `ConcavePolygonShape3D` of one face for every triangle of the mesh. Nothing in the code changes: the collision comes from the import.

`main.tscn` has the model instanced under `Main` as the node `Gate` at (0, 0, 0) on a ground whose top is at y 0, a sun, a sky and two `RigidBody3D` balls of radius 0.25 metres that start at z 9 with a velocity of 4 metres a second towards the gate (set in the Inspector, `linear_velocity` and `angular_velocity`, so they roll). The gate stands with its arch along the z axis: the ball at x 0 passes under the arch, the ball at x 1.15 meets the wall beside it.

`tuning.gd` is not part of the lesson: it only lets a recording hold the balls at their start and let them go at a chosen second, switch the gate's generated shape off (the project as it is before the collision step), hide the gate (the project as it opens), turn the camera (`view_yaw`), set up the opening frame of the intro (`opening_view`: the two balls held in front of the camera, which then pushes in with `drift` and turns with `turn`), set up the frame of the thumbnail (`thumbnail_view`: the gate three quarters from the front, the ball aimed at the wall against the stone, the ball aimed at the arch at its mouth, both held) and glide the camera slowly forward for a view in which nothing else moves.

`scale1/` is not needed for the lesson: `tower-scale1.glb` is the same file at the Import dock's defaults (Root Scale 1.0, no Root Name, no physics), 1.01 metres tall with an arch of 0.51 metres. `gap.tscn` shows it, or the project's own gate, with the two balls held next to it, so the size of the file can be compared with the balls.

`shapes/` is not needed for the lesson: `trimesh.tscn` is the project's scene with the ball at the wall taken out, and `trimesh.gd` lets the ball at the arch go and draws the trimesh of the finished gate as a translucent solid (`shapes_visible`), so that the shape the ball collides with can be seen on the stone. `shape_view.gd` (in the root of the project, like `tuning.gd`) does the drawing: a `MeshInstance3D` under each `CollisionShape3D` with the shape's own `get_debug_mesh()`, an unshaded translucent material (alpha 0.35, one colour for each shape, back faces on).

`short/` holds the demo of the Short and is not needed for the lesson: `tower-convex.glb` is the same file imported with Shape Type Single Convex (one convex hull of 8 points that fills the open arch), `shape.tscn` sets one ball at the arch and swaps the gate between that import and the project's own, and `shape.gd` holds the ball at its start and lets it go. Its property `shapes_visible` draws the shape of each gate as a translucent solid through `shape_view.gd`: the trimesh of the project's own gate in green, the one convex hull of `tower-convex.glb` in magenta (a block over the arch).

`tests/run_tests.gd` is the project's check (`godot --headless --path . -s tests/run_tests.gd`): the scene, the file as a scene with the root `Gate` and one mesh node of 308 triangles and its texture, the import settings, the generated body and trimesh and their size, the rolling outcomes with the collision, without it and without the model, rays through the shape of the arch, and the recording helpers of `tuning.gd`. `tests/run_short_tests.gd` (the Short's demo), `tests/run_scale_tests.gd` (the Root Scale 1.0 copy) and `tests/run_view_tests.gd` (the project as it opens, and `shapes/`) are run the same way. The headless engine draws nothing, so how the Import dock and the Advanced Import Settings look is checked only in the recording.

Code and scenes are MIT, see `LICENSE` in the root of the repo. The model in `models/` (and its copies in `scale1/` and `short/`) is not MIT, it is CC0 by Kenney and keeps its own licence file.

The model: Castle Kit by Kenney (www.kenney.nl, https://kenney.nl/assets/castle-kit), CC0, see models/License.txt.
