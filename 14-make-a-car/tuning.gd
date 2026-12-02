extends Node3D
## Not part of the lesson. A recording sets these from outside, the way a player or the Inspector would: where the camera looks from, whether the car
## is in the scene yet (the project as it opens), the wheels at the engine's defaults (the problem of the opening), the grip of the four wheels (the Short),
## where the car starts, and a slow glide of a fixed camera for a view in which nothing else moves.

const WHEELS := ["FrontLeft", "FrontRight", "BackLeft", "BackRight"]

## Where the camera looks from. "chase": the camera script follows the car (the game as it is). Every other name is a place of VIEWS: the camera stands
## there, and with `watch` on it turns to follow the car, else it looks at the place's own point.
const VIEWS := {
	"side": {"from": Vector3(-4.4, 0.75, -0.4), "look": Vector3(0.0, 0.35, 0.0), "fov": 34.0},
	"front": {"from": Vector3(2.6, 1.25, 3.7), "look": Vector3(0.0, 0.4, 0.0), "fov": 40.0},
	"wheels": {"from": Vector3(0.9, 0.55, 3.1), "look": Vector3(0.0, 0.3, 0.5), "fov": 32.0},
	"high": {"from": Vector3(-15.0, 15.0, -36.0), "look": Vector3(9.0, 0.0, -2.0), "fov": 50.0},
	"turn": {"from": Vector3(-5.0, 1.6, 17.0), "look": Vector3(3.0, 0.4, 12.0), "fov": 45.0},
	"thumb": {"from": Vector3(3.2, 1.1, 4.2), "look": Vector3(-0.6, 0.45, 0.2), "fov": 38.0},
}

var view := "chase":
	set(value):
		view = value
		_apply_view()

## The camera of a place turns to follow the car.
var watch := false

## The project as it opens, before step 1: no car in the scene.
var car_present := true:
	set(value):
		car_present = value
		var car := get_node_or_null("Car") as VehicleBody3D
		if car == null:
			return
		car.visible = value
		car.freeze = not value
		car.process_mode = Node.PROCESS_MODE_INHERIT if value else Node.PROCESS_MODE_DISABLED

## The four wheels as a new VehicleWheel3D has them: Suspension Stiffness 5.88 and Friction Slip 10.5 (the radius stays 0.3).
var engine_defaults := false:
	set(value):
		engine_defaults = value
		for wheel: VehicleWheel3D in _wheels():
			wheel.suspension_stiffness = 5.88 if value else 100.0
			wheel.wheel_friction_slip = 10.5 if value else 1.0

## The Friction Slip of all four wheels.
var grip := 1.0:
	set(value):
		grip = value
		for wheel: VehicleWheel3D in _wheels():
			wheel.wheel_friction_slip = value

## The Roll Influence of all four wheels (the Short's last picture: 1.0 keeps the car upright even at Friction Slip 10.5).
var roll := 0.1:
	set(value):
		roll = value
		for wheel: VehicleWheel3D in _wheels():
			wheel.wheel_roll_influence = value

## Where the car stands at the start of a take, x and z, with its heading in degrees (0 faces +Z): set `start_heading` first.
var start_heading := 0.0
var start_pose := Vector2.ZERO:
	set(value):
		start_pose = value
		var car := get_node_or_null("Car") as VehicleBody3D
		if car == null:
			return
		car.global_transform = Transform3D(Basis(Vector3.UP, deg_to_rad(start_heading)), Vector3(value.x, 0.05, value.y))
		car.linear_velocity = Vector3.ZERO
		car.angular_velocity = Vector3.ZERO
		var camera := get_node_or_null("Camera3D") as Camera3D
		if camera != null and view == "chase":
			var back := -car.global_transform.basis.z
			camera.global_position = car.global_position + back * 5.0 + Vector3.UP * 1.9
			camera.look_at(car.global_position + Vector3.UP * 0.6)

## A slow glide of a fixed camera forward, in metres a second.
var drift := 0.0

## A driver for the takes that drive laps: it holds and taps the arrow keys, the way a player does, to keep the car on the loop around the cone row
## (up the left straight at x 0, the turn at the far end, down the right straight at x 18, the turn at the near end). `cruise` is the speed it
## keeps on the straights and `corner` the speed it brakes to in the turns, in metres a second.
var autopilot := false:
	set(value):
		autopilot = value
		if not value:
			for action: String in ["ui_up", "ui_down", "ui_left", "ui_right"]:
				Input.action_release(action)
var cruise := 11.0
var corner := 8.0

const LOOP_X := 9.0 ## the cone row; the loop's centre line
const LOOP_R := 9.0 ## the radius of its two turns
const LOOP_HALF := 14.0 ## where its turns start, in z
var _steer_until := 0.0
var _gas_until := 0.0
var _clock := 0.0

func _wheels() -> Array:
	var out := []
	for wheel_name: String in WHEELS:
		var wheel := get_node_or_null("Car/" + wheel_name) as VehicleWheel3D
		if wheel != null:
			out.append(wheel)
	return out

func _apply_view() -> void:
	var camera := get_node_or_null("Camera3D") as Camera3D
	if camera == null:
		return
	camera.set_physics_process(view == "chase")
	if view != "chase":
		var place: Dictionary = VIEWS[view]
		camera.global_position = place.from
		camera.fov = place.fov
		camera.look_at(place.look)

func _ready() -> void:
	_apply_view.call_deferred()

func _physics_process(delta: float) -> void:
	_clock += delta
	if autopilot:
		_drive()
	var camera := get_node_or_null("Camera3D") as Camera3D
	if camera == null or view == "chase":
		return
	if drift != 0.0:
		camera.global_position -= camera.global_transform.basis.z * drift * delta
	var car := get_node_or_null("Car") as Node3D
	if watch and car != null and car.visible:
		camera.look_at(car.global_position + Vector3.UP * 0.4)

## For the takes' checks: every cone still stands where it was put.
func cones_standing() -> bool:
	for cone: Node3D in get_node("Cones").get_children():
		if cone.global_transform.basis.y.y < 0.95:
			return false
	return true


func _drive() -> void:
	var car := get_node_or_null("Car") as VehicleBody3D
	if car == null:
		return
	var p := Vector2(car.global_position.x, car.global_position.z)
	var forward := car.global_transform.basis.z
	var heading := atan2(forward.x, forward.z)
	var speed := car.linear_velocity.length()
	var aim := _loop_point(fposmod(_loop_arc(p) + (8.0 if speed < 10.0 else 10.0), _loop_length()))
	var off := wrapf(atan2(aim.x - p.x, aim.y - p.y) - heading, -PI, PI)
	if _clock >= _steer_until:
		var key := ""
		if off > 0.09:
			key = "ui_left"
		elif off < -0.09 and absf(p.y) <= LOOP_HALF:
			key = "ui_right" ## every turn of the loop goes left: in a turn it lets go of left instead of steering back
		_press("ui_left", key == "ui_left")
		_press("ui_right", key == "ui_right")
		_steer_until = _clock + (0.1 if key == "" else 0.14)
	if _clock >= _gas_until:
		var want := corner if absf(p.y) > LOOP_HALF else cruise
		_press("ui_up", speed < want - 0.3)
		_press("ui_down", speed > want + 2.5)
		_gas_until = _clock + 0.2

func _press(action: String, down: bool) -> void:
	if down and not Input.is_action_pressed(action):
		Input.action_press(action)
	elif not down and Input.is_action_pressed(action):
		Input.action_release(action)

func _loop_length() -> float:
	return 4.0 * LOOP_HALF + TAU * LOOP_R

## How far along the loop the point of the loop nearest to p is, from the start of the left straight.
func _loop_arc(p: Vector2) -> float:
	var straight := 2.0 * LOOP_HALF
	if p.y > LOOP_HALF:
		return straight + (PI - clampf(atan2(p.y - LOOP_HALF, p.x - LOOP_X), 0.0, PI)) * LOOP_R
	if p.y < -LOOP_HALF:
		return 2.0 * straight + PI * LOOP_R - clampf(atan2(p.y + LOOP_HALF, p.x - LOOP_X), -PI, 0.0) * LOOP_R
	if p.x < LOOP_X:
		return p.y + LOOP_HALF
	return straight + PI * LOOP_R + LOOP_HALF - p.y

func _loop_point(s: float) -> Vector2:
	var straight := 2.0 * LOOP_HALF
	if s < straight:
		return Vector2(LOOP_X - LOOP_R, -LOOP_HALF + s)
	s -= straight
	if s < PI * LOOP_R:
		var a := PI - s / LOOP_R
		return Vector2(LOOP_X + LOOP_R * cos(a), LOOP_HALF + LOOP_R * sin(a))
	s -= PI * LOOP_R
	if s < straight:
		return Vector2(LOOP_X + LOOP_R, LOOP_HALF - s)
	s -= straight
	var b := -s / LOOP_R
	return Vector2(LOOP_X + LOOP_R * cos(b), -LOOP_HALF + LOOP_R * sin(b))
