# How to Make God Rays in Godot 4

The project of the Phaix mini tutorial "How to Make God Rays in Godot 4". Open `project.godot` in Godot 4.7 and press F5: sunlight falls through the window of a dark room, the beam stands in the air, dust floats in it, and a fan in the window turns its shadow through the light.

## Controls

- There are no controls: press F5 and watch the sunlight, the fan's shadow and the dust.
- Change the Environment's Volumetric Fog, the Sun's Volumetric Fog Energy or the Dust's material in the Inspector, or speed on the Fan, and press F5 again.

The beam is volumetric fog, which only the Forward+ renderer has. The `WorldEnvironment`'s Environment has Volumetric Fog on with Density 0.02, Anisotropy 0.6 and Length 16 metres, and the project settings set Volume Size and Volume Depth (Rendering > Environment > Volumetric Fog) to 128. The `Sun` is a `DirectionalLight3D` with its shadows on, so the walls stop the light and only the window lets it in, and its Volumetric Fog Energy is 12.

`fan.gd` is the lesson's code: it turns the `Fan` node around its X axis at `speed` radians a second. On the floor the cross of the blades turns in the patch of sun; in the fog its shadow is a soft darker band.

`Dust` is a `GPUParticles3D` of 2000 specks (Lifetime and Preprocess 10 seconds) from a box much bigger than the beam, with no gravity and a slow drift. Each speck is a `QuadMesh` of 2 centimetres with a `StandardMaterial3D`: Billboard Mode Particle Billboard, Blend Mode Add, Back Lighting on and Disable Ambient Light on, so only the sun shows a speck.

`tuning.gd` is not part of the lesson: it only lets a recording switch the fog, the light, its shadows, the fan and the dust from outside, change one setting for a comparison, and glide the camera.

`tests/run_tests.gd` is the project's check (`godot --headless --path . -s tests/run_tests.gd`). The headless engine draws nothing, so how the beam and the dust look is checked only in a recording.

Code and scenes are MIT, see `LICENSE` in the root of the repo.
