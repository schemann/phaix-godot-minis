# How to Make Water in Godot 4

The project of the Phaix mini tutorial "How to Make Water in Godot 4". Open `project.godot` in Godot 4.7 and press F5: a lake with a dock, an island and the sun low over the hills, and the water moves by itself.

## Controls

- There are no controls: press F5 and watch the water.
- Change Speed and Color on the Water node in the Inspector, under Material Override, Shader Parameters.

`water.gdshader` is the lesson: a `spatial` shader of 15 lines with three uniforms, `color` (the base colour, its alpha is the transparency of the water), `waves` (a normal map) and `speed`. `fragment()` reads the normal map twice, once in big tiles (`UV * 24.0`) drifting one way and once in small tiles (`UV * 40.0`) drifting the other way (`TIME * speed`), and averages the two with `mix()` into `NORMAL_MAP`, the surface normal in tangent space. So the plane stays flat and only its light changes. `ROUGHNESS = 0.05` makes the surface smooth, so it mirrors the sky and the sun; the default roughness of a spatial shader is 1.0, which looks like matte paint with no reflection. `ALBEDO` and `ALPHA` come from `color`.

The `Water` node is a `MeshInstance3D` with a `PlaneMesh` of 40 by 40 metres and a `ShaderMaterial` as its Material Override. Its Waves slot holds a `NoiseTexture2D` (512 by 512, a `FastNoiseLite` as noise) with As Normal Map and Seamless switched on: Godot makes the normal map from noise, so the project needs no texture file. Select the Water node and change `color` and `speed` in the Inspector under Material Override > Shader Parameters. `tuning.gd` is not part of the lesson: it only lets a recording move `speed` and `color` from outside, turn or lower the camera, switch the water off or empty the Waves slot (the project as it is before the steps), and glide the camera slowly forward for a view in which nothing else moves.

Code and scenes are MIT, see `LICENSE` in the root of the repo. The models in `assets/` are not MIT, they are CC0 by Kenney and keep their own licence files.

The trees, rocks and hills: Nature Kit by Kenney (www.kenney.nl, https://kenney.nl/assets/nature-kit), CC0, see assets/nature-kit/License.txt.

The dock, rocks, boat and palms: Pirate Kit by Kenney (www.kenney.nl, https://kenney.nl/assets/pirate-kit), CC0, see assets/pirate-kit/License.txt.

What was changed for this project: in the Nature Kit's glb files the colour values are converted from sRGB to linear (Kenney's preview images show the kit's values as screen colours, Godot reads them as linear and draws them too pale), `metallicFactor` is 0 (the kit ships 1.0, which Godot draws as dark metal), the leaves, the bark, the bushes and the loose stones are recoloured (pine green, oak green, brown bark, grey stone; the kit's own colours are teal leaves and orange bark), trees, bushes and stones carry 40 percent of their colour as emission so the side turned away from the sun does not go blue, and the five hill rocks (`rock_large*_hill.glb`) have the dirt and grass colours set to greens. In the Pirate Kit's three rock files (`rocks-a`, `rocks-b`, `rocks-c`) the palette texture is replaced by the same grey stone colour as the Nature Kit's stones (the palette cell is a blue grey that the side of a rock lit by the blue sky alone turns into indigo), lit, with 40 percent of the colour as emission; the other Pirate Kit files are unchanged. The ground of the banks, the beach and the lake bed and the buoy are Godot's own boxes and a sphere.

`tests/run_tests.gd` is the project's check (`godot --headless --path . -s tests/run_tests.gd`): the scene, the plane over the lake bed, the shader and its three uniforms, the fifteen lines, the noise texture as a seamless normal map, and the parameters and the recording helpers of `tuning.gd` changing without a code change. The headless engine draws nothing and does not compile the shader, so a syntax error shows only in a real window.

`short/` holds the demo of the Short: `water_matte.gdshader` is `water.gdshader` without the `ROUGHNESS` line, `roughness.tscn` shows the project's own scene with that shader, `fix()` puts the real one back, and `code_on()` and `code_off()` fade in and out `code_panel.gd`, a window with `fragment()` of `water.gdshader` and `ROUGHNESS = 0.05;` framed (the Short's line about the last line of `fragment`). `tests/run_short_tests.gd` proves all of it. The folder is not needed for the lesson.

`compare/` holds the cutaway of the other way to make waves: `vertex_waves.tscn` is the same lake with the water on a plane of 20000 triangles that moves its vertices with a sine in `vertex()` and has no normal map (`vertex_waves.gdshader`). `tests/run_compare_tests.gd` proves it, and that the lesson's plane stays at two triangles. The folder is not needed for the lesson.
