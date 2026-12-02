extends SceneTree
## The project's check: `godot --headless --path . -s tests/run_tests.gd`. Exit code 0 when everything holds.
## The headless engine runs the physics, so what the lesson says about the car, its wheels, the defaults and the script is checked here by driving it.
## What it cannot check is how the editor looks (a recording shows it).

const WHEELS := ["FrontLeft", "FrontRight", "BackLeft", "BackRight"]

var failures := 0

func _init() -> void:
	await process_frame
	await _scene()
	await _defaults()
	await _rest()
	await _script()
	await _drive()
	await _grip()
	await _tuning()
	print("%s, %d failures" % ["PASS" if failures == 0 else "FAIL", failures])
	quit(1 if failures > 0 else 0)

func _scene() -> void:
	var main := _main()
	for node_name: String in ["WorldEnvironment", "Sun", "Camera3D", "Grass", "Track", "Lines", "Cones", "Car"]:
		_check(main.has_node(node_name), "the scene has the node %s" % node_name)
	var car := main.get_node("Car") as VehicleBody3D
	_check(car != null, "Car is a VehicleBody3D")
	_check(car is RigidBody3D, "a VehicleBody3D is a RigidBody3D")
	_check(car.get_script() == load("res://car.gd"), "Car has car.gd")
	_check(is_equal_approx(car.mass, 40.0), "Car keeps the default mass of a VehicleBody3D, 40 kg; got %s" % car.mass)
	_check(car.center_of_mass_mode == RigidBody3D.CENTER_OF_MASS_MODE_AUTO, "Center of Mass Mode stays Auto")
	var body := car.get_node("race") as Node3D
	_check(body != null and body.scene_file_path == "res://models/race.glb", "the race car of the Car Kit is an instance under Car")
	_check(body.get_child_count() == 1 and body.get_child(0).name == "body", "the import skipped its four wheels: only the body is left, got %s" % str(body.get_children()))
	var shape := car.get_node("CollisionShape3D") as CollisionShape3D
	var box := shape.shape as BoxShape3D
	_check(box != null and box.size.is_equal_approx(Vector3(1.2, 0.4, 2.5)), "the body is a box 1.2 by 0.4 by 2.5 metres")
	_check(shape.position.is_equal_approx(Vector3(0, 0.35, 0)), "the box sits 0.35 m up, so its bottom is 0.15 m above the car's origin")
	var mesh_box := _mesh_box(body)
	_check(mesh_box.position.z + mesh_box.size.z > 1.0 and mesh_box.position.z < -1.0, "the model is about 2.5 m long, got %s" % str(mesh_box))
	var front := mesh_box.position.z + mesh_box.size.z
	_check(front > -mesh_box.position.z - 0.3, "the model's nose points at +Z (the front wheels sit at +Z), box %s" % str(mesh_box))
	for wheel_name: String in WHEELS:
		var wheel := car.get_node(wheel_name) as VehicleWheel3D
		_check(wheel != null, "%s is a VehicleWheel3D" % wheel_name)
		var front_wheel := wheel_name.begins_with("Front")
		_check(wheel.use_as_steering == front_wheel, "%s: Use As Steering %s" % [wheel_name, front_wheel])
		_check(wheel.use_as_traction == not front_wheel, "%s: Use As Traction %s" % [wheel_name, not front_wheel])
		_check(is_equal_approx(wheel.wheel_radius, 0.3), "%s: Wheel Radius 0.3" % wheel_name)
		_check(is_equal_approx(wheel.suspension_stiffness, 100.0), "%s: Suspension Stiffness 100" % wheel_name)
		_check(is_equal_approx(wheel.wheel_friction_slip, 1.0), "%s: Friction Slip 1" % wheel_name)
		_check((wheel.position.z > 0.0) == front_wheel, "%s sits at the %s" % [wheel_name, "front (+Z)" if front_wheel else "back"])
		_check((wheel.position.x > 0.0) == wheel_name.ends_with("Left"), "%s sits on the car's %s side, %s (the car faces +Z, its left is +X)" % [wheel_name, "left" if wheel_name.ends_with("Left") else "right", "+X" if wheel_name.ends_with("Left") else "-X"])
		var model := wheel.get_node("wheel-racing2") as Node3D
		_check(model != null and model.scene_file_path == "res://models/wheel-racing.glb", "%s has the wheel model as its child" % wheel_name)
		var turned := model.basis.z.z < 0.0
		_check(turned == wheel_name.ends_with("Right"), "%s: the wheel model is %s, so its rim faces out" % [wheel_name, "turned around" if turned else "as it is"])
		var w := _mesh_box(model)
		_check(absf(w.size.y / 2.0 - 0.3) < 0.02, "%s: the wheel model's radius is the Wheel Radius, 0.3, got %.3f" % [wheel_name, w.size.y / 2.0])
	var cone := main.get_node("Cones/Cone1") as RigidBody3D
	_check(cone != null and cone.collision_layer == 2 and cone.collision_mask == 3, "the cones are on layer 2 (the wheel rays look at layer 1 only) and collide with layers 1 and 2")
	main.free()

## A new VehicleWheel3D, as the lesson finds it.
func _defaults() -> void:
	var wheel := VehicleWheel3D.new()
	_check(is_equal_approx(wheel.suspension_stiffness, 5.88), "the default Suspension Stiffness is 5.88")
	_check(is_equal_approx(wheel.wheel_friction_slip, 10.5), "the default Friction Slip is 10.5")
	_check(is_equal_approx(wheel.wheel_radius, 0.5), "the default Wheel Radius is 0.5")
	_check(not wheel.use_as_steering and not wheel.use_as_traction, "a new wheel neither steers nor drives")
	wheel.free()
	var body := VehicleBody3D.new()
	_check(is_equal_approx(body.mass, 40.0), "the default mass of a VehicleBody3D is 40 kg")
	body.free()

## At rest: on its springs with the lesson's values, on its box with the defaults.
func _rest() -> void:
	var main := _main()
	root.add_child(main)
	var car := main.get_node("Car") as VehicleBody3D
	await _ticks(180)
	_check(absf(car.global_position.y) < 0.02, "on its springs, the car rests with its origin on the ground, got y %.3f" % car.global_position.y)
	for wheel_name: String in WHEELS:
		_check((car.get_node(wheel_name) as VehicleWheel3D).is_in_contact(), "%s touches the ground" % wheel_name)
	var lowest := _box_bottom(car)
	_check(lowest > 0.1, "the box ends above the ground, %.2f m" % lowest)
	main.set("engine_defaults", true)
	await _ticks(180)
	_check(car.global_position.y < -0.12, "at the default Suspension Stiffness the springs give way: the car is 0.15 m lower, y %.3f" % car.global_position.y)
	_check(_box_bottom(car) < 0.01, "and its box is on the ground, bottom at %.3f" % _box_bottom(car))
	Input.action_press("ui_up")
	await _ticks(180)
	Input.action_release("ui_up")
	_check(Vector2(car.global_position.x, car.global_position.z).length() < 0.2, "on its box, the car does not move with up held, moved to %s" % str(car.global_position))
	main.set("engine_defaults", false)
	await _ticks(180)
	_check(absf(car.global_position.y) < 0.02, "back at stiffness 100, it rises onto its springs, y %.3f" % car.global_position.y)
	main.queue_free()
	await process_frame

func _script() -> void:
	var main := _main()
	root.add_child(main)
	var car := main.get_node("Car") as VehicleBody3D
	_check(is_equal_approx(car.get("engine_power"), 100.0) and is_equal_approx(car.get("max_steer"), 0.4), "the exports: engine_power 100, max_steer 0.4")
	_check(absf(rad_to_deg(0.4) - 23.0) < 0.5, "0.4 radians is about 23 degrees")
	await _ticks(60)
	Input.action_press("ui_up")
	await _ticks(2)
	_check(is_equal_approx(car.engine_force, 100.0), "up: engine force +100, got %s" % car.engine_force)
	Input.action_release("ui_up")
	Input.action_press("ui_down")
	await _ticks(2)
	_check(is_equal_approx(car.engine_force, -100.0), "down: engine force -100")
	Input.action_release("ui_down")
	await _ticks(2)
	_check(car.engine_force == 0.0, "no key: no engine force")
	Input.action_press("ui_left")
	await _ticks(6)
	_check(car.steering > 0.15 and car.steering < 0.25, "left: the steering eases up at 2 radians a second (0.2 after 0.1 s), got %.3f" % car.steering)
	await _ticks(30)
	_check(is_equal_approx(car.steering, 0.4), "and stops at max_steer 0.4")
	Input.action_release("ui_left")
	Input.action_press("ui_right")
	await _ticks(60)
	_check(is_equal_approx(car.steering, -0.4), "right: -0.4")
	Input.action_release("ui_right")
	await _ticks(30)
	_check(is_zero_approx(car.steering), "no key: back to 0")
	main.queue_free()
	await process_frame

## Up drives it forward, left turns it to the left, down brakes and then reverses.
func _drive() -> void:
	var main := _main()
	root.add_child(main)
	var car := main.get_node("Car") as VehicleBody3D
	await _ticks(60)
	Input.action_press("ui_up")
	await _ticks(60)
	_check(car.linear_velocity.z > 3.5, "up: after one second the car drives forward along +Z, %.2f m/s" % car.linear_velocity.z)
	var accel := car.linear_velocity.z
	_check(accel > 4.0 and accel < 5.5, "about 4.7 metres a second faster every second at 40 kg and 100, got %.2f" % accel)
	Input.action_press("ui_left")
	await _ticks(90)
	Input.action_release("ui_left")
	_check(car.global_position.x > 1.0, "left (steering positive) turns the car toward +X, its left, x %.2f" % car.global_position.x)
	Input.action_release("ui_up")
	await _ticks(30)
	var speed := car.linear_velocity.length()
	Input.action_press("ui_down")
	await _ticks(30)
	_check(car.linear_velocity.length() < speed - 1.0, "down brakes")
	await _ticks(240)
	var back := car.linear_velocity.dot(car.global_transform.basis.z)
	Input.action_release("ui_down")
	_check(back < -1.0, "and then reverses, %.2f m/s" % back)
	_check(car.global_transform.basis.y.y > 0.9, "the car stays upright")
	main.queue_free()
	await process_frame

## The Short: the same turn at Friction Slip 10.5, 1.5 and 1, and at 10.5 with Roll Influence 1 (the takes S2, S4, S3, S5).
func _grip() -> void:
	for case: Array in [[10.5, 0.1], [1.5, 0.1], [1.0, 0.1], [10.5, 1.0]]:
		var grip: float = case[0]
		var roll: float = case[1]
		var main := _main()
		root.add_child(main)
		main.set("grip", grip)
		main.set("roll", roll)
		main.set("start_heading", 0.0)
		main.set("start_pose", Vector2(0.0, -10.0))
		var car := main.get_node("Car") as VehicleBody3D
		await _ticks(6)
		Input.action_press("ui_up")
		await _ticks(132)
		Input.action_release("ui_up")
		await _ticks(15)
		Input.action_press("ui_up")
		Input.action_press("ui_left")
		await _ticks(132)
		Input.action_release("ui_up")
		Input.action_release("ui_left")
		await _ticks(120)
		var upright := car.global_transform.basis.y.y > 0.9
		var stays := grip == 1.0 or roll == 1.0
		_check(upright == stays, "Friction Slip %.1f, Roll Influence %.1f: the car %s in the turn" % [grip, roll, "stays on its wheels" if stays else "tips over"])
		main.queue_free()
		await process_frame

func _tuning() -> void:
	var main := _main()
	root.add_child(main)
	main.set("car_present", false)
	_check(not (main.get_node("Car") as Node3D).visible, "car_present false hides the car (the project as it opens)")
	main.set("car_present", true)
	main.set("grip", 1.5)
	_check(is_equal_approx((main.get_node("Car/BackRight") as VehicleWheel3D).wheel_friction_slip, 1.5), "grip sets the Friction Slip of the four wheels")
	_check(main.call("cones_standing"), "the cones stand")
	main.queue_free()
	await process_frame
	if ResourceLoader.exists("res://docs/film-start/main.tscn"): ## the production tree only; the public project has no docs/
		var start := load("res://docs/film-start/main.tscn") as PackedScene
		var opened := start.instantiate()
		_check(not opened.has_node("Car") and opened.has_node("Cones"), "the film's start scene is the project as it opens: the track and the cones, no car")
		opened.free()

func _main() -> Node:
	return (load("res://main.tscn") as PackedScene).instantiate()

func _ticks(n: int) -> void:
	for i in n:
		await physics_frame

func _box_bottom(car: VehicleBody3D) -> float:
	var shape := car.get_node("CollisionShape3D") as CollisionShape3D
	var lowest := INF
	for corner in 8:
		var local := Vector3((corner & 1) * 2 - 1, (corner >> 1 & 1) * 2 - 1, (corner >> 2 & 1) * 2 - 1) * (shape.shape as BoxShape3D).size / 2.0
		lowest = minf(lowest, (shape.global_transform * local).y)
	return lowest

func _mesh_box(node: Node) -> AABB:
	var box := AABB()
	var first := true
	for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		var local := _relative(mesh, node) * mesh.get_aabb()
		box = local if first else box.merge(local)
		first = false
	return box

func _relative(child: Node3D, ancestor: Node) -> Transform3D:
	var t := Transform3D.IDENTITY
	var n: Node = child
	while n != ancestor and n is Node3D:
		t = (n as Node3D).transform * t
		n = n.get_parent()
	return t

func _check(condition: bool, text: String) -> void:
	if not condition:
		failures += 1
		printerr("FAIL: " + text)
	else:
		print("ok: " + text)
