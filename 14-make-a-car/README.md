# How to Make a Car in Godot 4

How to make a car in Godot 4: a `VehicleBody3D` with the race car of Kenney's Car Kit (CC0), a box collision shape and four `VehicleWheel3D` nodes, driven by a short script. The car drives around a row of cones on a flat track.

## Controls

- Up accelerates, down brakes and then reverses, left and right steer (the arrow keys, the built-in ui actions).
- Change Suspension Stiffness and Friction Slip on the four wheels in the Inspector, or engine_power and max_steer on the Car, and press F5 again.

Open `project.godot` in Godot 4.7 and press F5. The arrow keys drive: up accelerates, down brakes and then reverses, left and right steer.

`car.gd` is the lesson: it extends `VehicleBody3D`, reads `Input.get_axis("ui_down", "ui_up")` into `engine_force` (times `engine_power`, 100) and `Input.get_axis("ui_right", "ui_left")` into a target steering angle (times `max_steer`, 0.4 radians), and turns `steering` toward that target with `move_toward` at 2 radians a second, all in `_physics_process`. The `ui_` actions are the built-in ones, so the arrow keys work without an Input Map entry.

`main.tscn` holds the car as the node `Car` (mass 40, the default):

- `race`: `models/race.glb`, imported with Skip Import on its four wheel nodes (Advanced Import Settings, stored in `models/race.glb.import`), so only the body is left; each wheel is a node of its own.
- `CollisionShape3D`: a box 1.2 by 0.4 by 2.5 metres, 0.35 m up, so its bottom is 0.15 m above the car's origin and about 0.14 m above the ground when the car rests on its springs. The car stands on its wheels.
- `FrontLeft` at (0.5, 0.41, 0.64), `FrontRight` at x -0.5 (both Use As Steering), `BackLeft` and `BackRight` at z -0.88 (Use As Traction): `VehicleWheel3D` with Wheel Radius 0.3, Suspension Stiffness 100 (the default 5.88 lets the body rest on the ground) and Friction Slip 1.0 (at the default 10.5 the tyres hardly slide and the car tips over in a turn). Each has the Car Kit's `wheel-racing.glb` as its child (the node `wheel-racing2`, the name the editor gives it); on the right wheels it is turned around so the rim faces out. Roll Influence stays at its default 0.1.

The track is a mesh on one flat ground collider. The cones (`cone.tscn`, `RigidBody3D` of 1.5 kg) are on collision layer 2: the wheel rays only see layer 1, so a wheel does not climb a cone, while the car's box still knocks it over.

`chase_camera.gd` is not part of the lesson: the camera follows the car from behind.

`tuning.gd` is not part of the lesson: it only lets a recording place the camera at fixed views (`view`, `watch`, `drift`), hide the car (`car_present`, the project as it opens), set the four wheels to the engine's defaults (`engine_defaults`) or to one Friction Slip (`grip`) or one Roll Influence (`roll`), place the car (`start_heading`, `start_pose`) and drive laps around the cone row by pressing the arrow keys like a player (`autopilot`, `cruise`, `corner`).

`tests/run_tests.gd` is the project's check (`godot --headless --path . -s tests/run_tests.gd`): the scene and the car's nodes and values, the engine's defaults, the rest height on the springs and with the body on the ground, the script's engine force and steering, driving forward, turning left, braking and reversing, the same turn at Friction Slip 10.5, 1.5 and 1, and the recording helpers. The headless engine draws nothing, so how the editor looks is checked only in the recording.

Code and scenes are MIT, see `LICENSE` in the root of the repo. The models in `models/` are not MIT, they are CC0 by Kenney and keep their own licence file.

The car, its wheels and the cones: Car Kit by Kenney (www.kenney.nl, https://kenney.nl/assets/car-kit), CC0, see models/License-car-kit.txt.
