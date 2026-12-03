extends Node3D
## Not part of the lesson. A recording switches the parts of the project from outside, the way the Inspector does: the fog, the light, its shadows,
## the fan and the dust, so a take can show the room as it is before a step or with one setting changed; and it glides the camera for a view in
## which nothing else moves.

@onready var _environment := ($WorldEnvironment as WorldEnvironment).environment
@onready var _sun := $Sun as DirectionalLight3D
@onready var _camera := $Camera3D as Camera3D

## Step 1: the volumetric fog of the Environment.
var fog_on := true:
	set(value):
		fog_on = value
		_environment.volumetric_fog_enabled = value

## Step 1: how much the sun lights the fog (Volumetric Fog Energy of the light).
var fog_energy := 12.0:
	set(value):
		fog_energy = value
		_sun.light_volumetric_fog_energy = value

## Step 1: the grid of cells the fog is worked out in (the project settings Volume Size and Volume Depth, both set to this; the project has 128).
var fog_cells := 128.0:
	set(value):
		fog_cells = value
		RenderingServer.environment_set_volumetric_fog_volume_size(int(value), int(value))

## The sun's shadows. Off, the walls do not stop the light and the whole room is lit.
var shadows := true:
	set(value):
		shadows = value
		_sun.shadow_enabled = value

## The sun itself, on or off.
var light_on := true:
	set(value):
		light_on = value
		_sun.visible = value

## Step 2: the fan turns (fan.gd). Off, the fan stands as it does before the script.
var fan_on := true:
	set(value):
		fan_on = value
		$Fan.set_process(value)

## Step 3: the dust.
var dust_on := true:
	set(value):
		dust_on = value
		($Dust as GPUParticles3D).visible = value

## The dust's material: Blend Mode Add (true) or Mix, the default (false).
var dust_add := true:
	set(value):
		dust_add = value
		_dust_material().blend_mode = BaseMaterial3D.BLEND_MODE_ADD if value else BaseMaterial3D.BLEND_MODE_MIX

## The dust's material: Back Lighting on or off.
var dust_backlight := true:
	set(value):
		dust_backlight = value
		_dust_material().backlight_enabled = value

## The dust's material takes the room's ambient light (true) or not (false, Disable Ambient Light on, as in the project).
var dust_ambient := false:
	set(value):
		dust_ambient = value
		_dust_material().disable_ambient_light = not value

## The camera of the Short (1080 by 1920): in front of the room, facing the window, so the window, the beam and the floor stand one above the other.
var front_view := false:
	set(value):
		front_view = value
		if value:
			_camera.global_transform = Transform3D(Basis(), Vector3(2.5, 1.55, 2.4)).looking_at(Vector3(-1.7, 1.25, -1.5))

## The camera of the thumbnail: from the right of the room, looking along the window wall, so the window, the fan and the beam down to its patch
## stand in the right third and the left two thirds are the dark room for the text.
var thumb_view := false:
	set(value):
		thumb_view = value
		if value:
			_camera.global_transform = Transform3D(Basis(), Vector3(1.6, 1.8, 1.6)).looking_at(Vector3(0.5, 1.4, 1.5))

## A slow glide of the camera forward in metres a second, for a view in which nothing else moves.
var drift := 0.0:
	set(value):
		drift = value
		set_process(value != 0.0)

func _dust_material() -> StandardMaterial3D:
	return (($Dust as GPUParticles3D).draw_pass_1 as QuadMesh).material as StandardMaterial3D

func _ready() -> void:
	set_process(false)

func _process(delta: float) -> void:
	_camera.position -= _camera.global_transform.basis.z * drift * delta
