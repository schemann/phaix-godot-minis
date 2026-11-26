extends Node3D
## Not part of the lesson. A recording moves the shader parameters from outside, the way the Inspector does, turns the camera for a thumbnail frame and
## shows the lake as it is before the lesson's steps (no water, no waves texture, the camera low over the water).

@onready var _material := ($Water as MeshInstance3D).material_override as ShaderMaterial
@onready var _waves := _material.get_shader_parameter("waves") as Texture2D

var speed := 0.1:
	set(value):
		speed = value
		_material.set_shader_parameter("speed", value)

var color_html := "#084566":
	set(value):
		color_html = value
		_material.set_shader_parameter("color", Color(value, 0.85))

var view_yaw := 0.0:
	set(value):
		view_yaw = value
		($Camera3D as Camera3D).rotation_degrees.y = value

## Things that float lie on the lake bed when there is no water: how far each one sinks, in metres. The buoy (radius 0.4 m, bed top at -1.40 m) goes
## 0.12 m into the bed, so a dry lake shows it seated in the ground and not hovering over its shadow.
const FLOATERS := {"Dock/Boat": 1.28, "Rocks/Buoy": 1.12}

## The project as it opens, before step 1: the same lake without the Water node's mesh in it.
var water_visible := true:
	set(value):
		water_visible = value
		($Water as MeshInstance3D).visible = value
		for path: String in FLOATERS:
			var floater := get_node(path) as Node3D
			if not floater.has_meta("afloat"):
				floater.set_meta("afloat", floater.position.y)
			floater.position.y = float(floater.get_meta("afloat")) - (0.0 if value else float(FLOATERS[path]))

## The plane painted with one flat blue and nothing else: no shader, no normal map, no texture, no reflection (the "flat sheet of blue paint" of the opening).
var flat_blue := false:
	set(value):
		flat_blue = value
		var paint := StandardMaterial3D.new()
		paint.albedo_color = Color("#1c5db3")
		paint.roughness = 1.0
		paint.metallic_specular = 0.0
		($Water as MeshInstance3D).material_override = paint if value else _material

## Step 1 done and step 2 not yet: the plane has no material, the engine's plain white sheet over the lake.
var plane_only := false:
	set(value):
		plane_only = value
		($Water as MeshInstance3D).material_override = null if value else _material

## Step 2 done and step 3 not yet: the Waves slot is empty.
var waves_on := true:
	set(value):
		waves_on = value
		_material.set_shader_parameter("waves", _waves if value else null)

## The camera 0.55 m over the water beside the dock, so the posts and the buoy meet the water on a line seen from the side.
var view_low := false:
	set(value):
		view_low = value
		var camera := $Camera3D as Camera3D
		camera.position = Vector3(-1.0, 0.55, 5.2) if value else Vector3(0.0, 2.3, 8.0)
		camera.rotation_degrees = Vector3(-2.0, 18.0, 0.0) if value else Vector3(-7.0, 0.0, 0.0)

## A slow glide of the camera forward in metres a second, for a view in which nothing else moves (the dry lake, the water without a normal map).
var drift := 0.0:
	set(value):
		drift = value
		set_process(value != 0.0)

func _ready() -> void:
	set_process(false)

func _process(delta: float) -> void:
	var camera := $Camera3D as Camera3D
	camera.position -= camera.global_transform.basis.z * drift * delta
