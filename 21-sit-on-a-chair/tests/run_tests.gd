extends SceneTree
## The project's check: `godot --headless --path . -s tests/run_tests.gd`. Exit code 0 when everything holds.
## The headless engine draws nothing, so how sitting looks is checked only in a window; what is checked here is what the video says about the
## project: E sits down and stands up, only in reach, only from the front or the side, never on a taken seat, both ends of the sofa, no
## walking while seated, and the player never gets up into furniture or through a wall.

const WATCHDOG := 120.0 ## Seconds: a script error stops a check function, not the engine, so the run is ended from outside.

var failures := 0
var checks := 0
var main: Node3D
var player: CharacterBody3D
var animation: AnimationPlayer
var skeleton: Skeleton3D
var chair: Node3D
var sofa: Node3D
var chair_seat: Area3D
var seat1: Area3D
var seat2: Area3D
var seat3: Area3D
var guest: Node3D
var blockers: Array[StaticBody3D] = []


func _init() -> void:
	create_timer(WATCHDOG).timeout.connect(func() -> void:
		printerr("FAIL the watchdog: the checks did not finish")
		quit(3))
	await process_frame
	await _load()
	if main != null:
		_check_start()
		await _check_reach()
		await _check_behind()
		await _check_chair()
		await _check_way_in()
		await _check_taken()
		await _check_sofa()
		await _check_blocked()
		await _check_walls()
		await _check_everywhere()
		await _check_mistakes()
	print("%s, %d checks, %d failures" % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)


func _check(ok: bool, says: String) -> void:
	checks += 1
	if ok:
		print("ok   " + says)
	else:
		failures += 1
		printerr("FAIL " + says)


func _load() -> void:
	main = (load("res://main.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(main)
	await _ticks(5)
	for path: String in ["Room", "Chair/Seat", "Sofa/Seat1", "Sofa/Seat2", "Sofa/Seat3", "Table", "Guest", "Player/CollisionShape3D",
			"Player/Figure/AnimationPlayer", "Player/Reach", "Player/Prompt", "Camera3D"]:
		if not main.has_node(path):
			_check(false, "the scene has the node %s" % path)
			main = null
			return
	player = main.get_node("Player") as CharacterBody3D
	animation = main.get_node("Player/Figure/AnimationPlayer") as AnimationPlayer
	skeleton = main.get_node("Player/Figure/Model").find_child("Skeleton3D", true, false) as Skeleton3D
	chair = main.get_node("Chair") as Node3D
	sofa = main.get_node("Sofa") as Node3D
	chair_seat = main.get_node("Chair/Seat") as Area3D
	seat1 = main.get_node("Sofa/Seat1") as Area3D
	seat2 = main.get_node("Sofa/Seat2") as Area3D
	seat3 = main.get_node("Sofa/Seat3") as Area3D
	guest = main.get_node("Guest") as Node3D


# --- helpers ---

func _ticks(count: int) -> void:
	for i in count:
		await physics_frame


func _key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


## A real press of the E key, as the player makes it.
func _press_e() -> void:
	await physics_frame
	_key(KEY_E, true)
	await physics_frame
	await physics_frame
	_key(KEY_E, false)


func _hold(code: Key, seconds: float) -> void:
	await physics_frame
	_key(code, true)
	await _ticks(int(seconds * Engine.physics_ticks_per_second))
	_key(code, false)
	await _ticks(2)


## Waits until the tween that moves the player has finished.
func _settle() -> int:
	var ticks := 0
	while player.get("moving") and ticks < 300:
		ticks += 1
		await physics_frame
	await _ticks(3)
	return ticks


## Puts the walking player on the floor at `at`.
func _place(at: Vector3) -> void:
	player.global_position = at
	player.velocity = Vector3.ZERO
	await _ticks(3)


## A point in front of (or beside) a seat, in the seat's own directions.
func _by(seat: Area3D, local: Vector3) -> Vector3:
	return seat.global_transform * local


func _spot(seat: Area3D, spot_name: String) -> Vector3:
	return (seat.get_node("StandSpots/" + spot_name) as Marker3D).global_position


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _nearest() -> Area3D:
	return player.call("nearest_free_seat") as Area3D


func _prompt() -> String:
	return (player.get_node("Prompt") as Label3D).text


func _capsule_off() -> bool:
	return (player.get_node("CollisionShape3D") as CollisionShape3D).disabled


## True when the player's capsule, standing at `at`, penetrates any body. Asked through CharacterBody3D.test_move, not through the query
## that seat.gd uses.
func _penetrates(at: Vector3) -> bool:
	var was := _capsule_off()
	(player.get_node("CollisionShape3D") as CollisionShape3D).disabled = false
	var hit := player.test_move(Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.02), Vector3.ZERO, null, 0.001, true)
	(player.get_node("CollisionShape3D") as CollisionShape3D).disabled = was
	return hit


## A temporary body of `size` whose middle stands at `local` of the seat (the floor is y 0).
func _block(seat: Area3D, local: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	main.add_child(body)
	body.global_transform = Transform3D(seat.global_basis, _by(seat, local + Vector3.UP * size.y * 0.5))
	blockers.append(body)
	return body


func _clear_blocks() -> void:
	for body in blockers:
		body.free()
	blockers.clear()
	await _ticks(3)


func _sit_on(seat: Area3D, from_local: Vector3) -> void:
	await _place(_by(seat, from_local))
	await _press_e()
	await _settle()


func _stand() -> void:
	await _press_e()
	await _settle()


## Direction from one bone's joint to another's, in the figure's space (+Z is where it looks).
func _bone_direction(from: String, to: String) -> Vector3:
	var figure := player.get_node("Figure") as Node3D
	var a := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(from)).origin
	var b := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(to)).origin
	return (figure.global_basis.orthonormalized().inverse() * (b - a)).normalized()


func _bone_height(bone: String) -> float:
	return (skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin).y


# --- checks ---

func _check_start() -> void:
	_check((ProjectSettings.get_setting("application/config/features") as PackedStringArray).has("4.8"), "the project is made for Godot 4.8")
	var keys := InputMap.action_get_events("interact")
	_check(keys.size() == 1 and (keys[0] as InputEventKey).physical_keycode == KEY_E, "the action interact is the E key")
	var scene := (load("res://seat.tscn") as PackedScene).resource_path
	for seat: Area3D in [chair_seat, seat1, seat2, seat3]:
		_check(seat.scene_file_path == scene and (seat.get_script() as Script).resource_path == "res://seat.gd",
			"%s/%s is an instance of seat.tscn with seat.gd" % [seat.get_parent().name, seat.name])
	_check(guest.get_node("AnimationPlayer").get("current_animation") == "sit/Sit" and seat2.get("sitter") == guest
		and guest.global_position.distance_to(seat2.global_position) < 0.001, "the guest sits on the middle of the sofa when the game starts")
	_check(chair_seat.get("sitter") == null and seat1.get("sitter") == null and seat3.get("sitter") == null and seat2.get("sitter") != null,
		"the chair and both ends of the sofa are free, the middle is taken")


func _check_reach() -> void:
	var start := player.global_position
	print("     start: %.2f m from the chair seat, %.2f m from the nearest sofa seat" % [_flat(start, chair_seat.global_position), _flat(start, seat1.global_position)])
	_check(_nearest() == null and _prompt() == "", "at the start no seat is in reach and no prompt shows")
	await _press_e()
	await _ticks(30)
	_check(player.get("seat") == null and not player.get("moving") and player.global_position.distance_to(start) < 0.01
		and animation.current_animation == "idle/Idle", "E out of reach does nothing")
	# the edge of reach, straight in front of the chair, in 1 cm steps from far to near
	var reach := 0.0
	var step := 140
	while step >= 70 and reach == 0.0:
		await _place(_by(chair_seat, Vector3(0, 0, step * 0.01)))
		if _nearest() == chair_seat:
			reach = step * 0.01
		step -= 1
	print("     reach: the prompt appears %.2f m in front of the chair's seat point (the capsule touches the chair at %.2f m)" % [reach, 0.2 + 0.3])
	_check(reach > 0.9 and reach < 1.2, "the chair is in reach from about a metre, measured %.2f m" % reach)
	await _place(_by(chair_seat, Vector3(0, 0, reach + 0.05)))
	await _press_e()
	await _ticks(10)
	_check(player.get("seat") == null, "E one step outside the reach does nothing")


## A seat is taken from the front or the side, never through the backrest.
func _check_behind() -> void:
	var places := {chair_seat: [Vector3(0, 0, -0.75), Vector3(0.7, 0, -0.35), Vector3(-0.7, 0, -0.35)], seat3: [Vector3(0, 0, -0.75)]}
	for seat: Area3D in places:
		for behind: Vector3 in places[seat]:
			await _place(_by(seat, behind))
			var close := (player.get_node("Reach") as Area3D).overlaps_area(seat)
			_check(close and _nearest() == null and _prompt() == "",
				"behind %s at %s the seat is close and there is no prompt, it says '%s'" % [seat.get_parent().name, behind, _prompt()])
			await _press_e()
			await _ticks(30)
			_check(player.get("seat") == null and seat.get("sitter") == null, "and E does nothing")
	await _place(_by(chair_seat, Vector3(0.7, 0, -0.1)))
	_check(_nearest() == chair_seat and _prompt() == "E  sit down", "beside the chair, in front of the backrest, the seat is offered")


func _check_chair() -> void:
	await _place(_by(chair_seat, Vector3(0, 0, 0.8)))
	_check(_nearest() == chair_seat and _prompt() == "E  sit down", "in front of the chair the prompt says E  sit down, it says '%s'" % _prompt())
	_check(absf(_bone_direction("LeftUpLeg", "LeftLeg").y + 1.0) < 0.05, "standing, the thigh points down")
	var hips_standing := _bone_height("Hips")
	await physics_frame
	_key(KEY_E, true)
	await _ticks(2)
	_key(KEY_E, false)
	var ticks := await _settle()
	print("     sitting down from 0.8 m in front takes %d physics ticks, %.2f s" % [ticks, ticks / 60.0])
	_check(player.get("seat") == chair_seat and chair_seat.get("sitter") == player, "E sits down on the chair")
	_check(player.global_position.distance_to(chair_seat.global_position) < 0.005, "the player stands on the seat point, %.3f m off" % player.global_position.distance_to(chair_seat.global_position))
	var figure := player.get_node("Figure") as Node3D
	_check(absf(angle_difference(figure.global_rotation.y, chair_seat.global_rotation.y)) < 0.01,
		"the figure looks the seat's way: %.1f against %.1f degrees" % [rad_to_deg(figure.global_rotation.y), rad_to_deg(chair_seat.global_rotation.y)])
	_check(animation.current_animation == "sit/Sit", "the sit animation plays")
	await create_timer(0.3).timeout
	var thigh := _bone_direction("LeftUpLeg", "LeftLeg")
	var shin := _bone_direction("LeftLeg", "LeftFoot")
	var thigh_right := _bone_direction("RightUpLeg", "RightLeg")
	_check(absf(thigh.y) < 0.1 and thigh.z > 0.9 and absf(thigh_right.y) < 0.1, "seated, the thighs are level and point forward, %s" % thigh.snappedf(0.01))
	_check(shin.y < -0.9, "seated, the shins hang down, %s" % shin.snappedf(0.01))
	print("     hips %.3f m standing, %.3f m seated; knee %.3f, ankle %.3f" % [hips_standing, _bone_height("Hips"), _bone_height("LeftLeg"), _bone_height("LeftFoot")])
	_check(absf(_bone_height("LeftFoot") - 0.093) < 0.03, "seated, the feet stay on the floor, ankle at %.3f m" % _bone_height("LeftFoot"))
	_check(_capsule_off(), "seated, the capsule is switched off")
	await _ticks(2)
	_check(_prompt() == "E  stand up", "seated, the prompt says E  stand up")

	var at := player.global_position
	await _hold(KEY_W, 0.5)
	await _hold(KEY_D, 0.5)
	_check(player.global_position.distance_to(at) < 0.001 and player.velocity == Vector3.ZERO and animation.current_animation == "sit/Sit",
		"seated, WASD moves nothing, moved %.3f m" % player.global_position.distance_to(at))
	_check(player.get("seat") == chair_seat, "and the player is still on the chair")

	var from_seat := Engine.get_physics_frames()
	await _stand()
	print("     standing up in front takes %.2f s" % [(Engine.get_physics_frames() - from_seat) / 60.0])
	var front := _spot(chair_seat, "Front")
	_check(player.get("seat") == null and chair_seat.get("sitter") == null, "E again stands up and frees the chair")
	_check(player.global_position.distance_to(front) < 0.02, "the player gets up in front of the chair, %.3f m from the spot" % player.global_position.distance_to(front))
	_check(not _capsule_off(), "standing, the capsule is on again")
	_check(not _penetrates(player.global_position), "the player does not stick into anything")
	_check(animation.current_animation == "idle/Idle", "idle plays again")
	await create_timer(0.3).timeout
	_check(absf(_bone_direction("LeftUpLeg", "LeftLeg").y + 1.0) < 0.05, "and the legs are straight again")

	await _place(_by(chair_seat, Vector3(0, 0, 1.0)))
	var from := player.global_position
	await _hold(KEY_A, 0.5)
	print("     0.5 s of walking: %.2f m" % _flat(player.global_position, from))
	_check(_flat(player.global_position, from) > 0.6, "standing, WASD walks again")

	# a second E while the player is still sliding changes nothing
	await _place(_by(chair_seat, Vector3(0, 0, 0.8)))
	await _press_e()
	await _ticks(4)
	_check(player.get("moving"), "the player is on the way onto the seat")
	await _press_e()
	await _settle()
	_check(player.get("seat") == chair_seat and player.global_position.distance_to(chair_seat.global_position) < 0.005,
		"E on the way is ignored: the player ends up seated")
	await _stand()


## From beside the seat the walk to it goes forward past its corner first, never through the seat.
func _check_way_in() -> void:
	await _place(_by(chair_seat, Vector3(0.7, 0, -0.1)))
	var from := Engine.get_physics_frames()
	await _press_e()
	var through := 0
	while player.get("moving"):
		var local := chair_seat.to_local(player.global_position)
		if animation.current_animation == "walk/Walk" and absf(local.x) < 0.5 and local.z < 0.45:
			through += 1
		await physics_frame
	await _ticks(3)
	print("     sitting down from beside the chair takes %.2f s" % [(Engine.get_physics_frames() - from) / 60.0])
	_check(player.get("seat") == chair_seat and player.global_position.distance_to(chair_seat.global_position) < 0.005, "E sits down from beside the chair")
	_check(through == 0, "the walk there goes round the corner of the chair, %d ticks inside it" % through)
	await _stand()


func _check_taken() -> void:
	var clear := _by(seat2, Vector3(0, 0, 1.2))
	_check(player.test_move(Transform3D(Basis.IDENTITY, clear + Vector3.UP * 0.02), _by(seat2, Vector3(0, 0, 0.7)) - clear),
		"nobody walks through the seated guest's legs")
	await _place(_by(seat2, Vector3(0.1, 0, 0.9)))
	var found := _nearest()
	_check(found == seat1 or found == seat3, "in front of the taken middle seat the nearest free one is an end of the sofa")
	seat1.set("sitter", guest)
	seat3.set("sitter", guest)
	await _ticks(2)
	_check(_nearest() == null and _prompt() == "", "with all three taken there is no seat to take")
	await _press_e()
	await _ticks(30)
	_check(player.get("seat") == null and seat2.get("sitter") == guest and not _capsule_off(), "E at a taken seat does nothing")
	seat1.set("sitter", null)
	seat3.set("sitter", null)


func _check_sofa() -> void:
	await _sit_on(seat1, Vector3(0, 0, 0.8))
	_check(player.get("seat") == seat1 and player.global_position.distance_to(seat1.global_position) < 0.005, "E sits down on the first seat of the sofa")
	_check(seat3.get("sitter") == null and seat2.get("sitter") == guest, "the other seats stay as they were")
	await _stand()
	_check(player.get("seat") == null and player.global_position.distance_to(_spot(seat1, "Front")) < 0.02, "and gets up in front of it")

	# the third seat: the player comes from the end of the sofa
	await _sit_on(seat3, Vector3(0.75, 0, 0.1))
	_check(player.get("seat") == seat3 and player.global_position.distance_to(seat3.global_position) < 0.005, "E sits down on the third seat, from the end of the sofa")
	await _stand()
	var side := _spot(seat3, "Left")
	print("     from the third seat the player gets up at Left")
	_check(player.global_position.distance_to(side) < 0.02, "the table stands in front of it, so the player gets up beside the sofa, %.3f m from the Left spot" % player.global_position.distance_to(side))
	_check(not _penetrates(player.global_position), "and sticks into nothing")
	_check(_penetrates(_spot(seat3, "Front")), "the spot in front of the third seat is inside the table")


func _check_blocked() -> void:
	await _sit_on(chair_seat, Vector3(0, 0, 0.8))
	var all := {"Front": Vector3(0, 0, 0.75), "Left": Vector3(0.85, 0, 0.5), "Right": Vector3(-0.85, 0, 0.5)}
	_block(chair_seat, all["Front"], Vector3(0.3, 0.6, 0.3))
	await _ticks(3)
	_check(chair_seat.call("free_spot", player, player.get_node("CollisionShape3D")) == chair_seat.get_node("StandSpots/Left"),
		"furniture in front: the next spot is Left")
	_block(chair_seat, all["Left"], Vector3(0.3, 0.6, 0.3))
	await _ticks(3)
	_check(chair_seat.call("free_spot", player, player.get_node("CollisionShape3D")) == chair_seat.get_node("StandSpots/Right"),
		"furniture in front and left: Right")
	_block(chair_seat, all["Right"], Vector3(0.3, 0.6, 0.3))
	await _ticks(3)
	_check(chair_seat.call("free_spot", player, player.get_node("CollisionShape3D")) == null, "furniture on all three spots: no spot")
	await _ticks(2)
	_check(_prompt() == "No room to stand up", "the prompt says so, it says '%s'" % _prompt())
	await _stand()
	_check(player.get("seat") == chair_seat and chair_seat.get("sitter") == player and _capsule_off()
		and player.global_position.distance_to(chair_seat.global_position) < 0.005 and animation.current_animation == "sit/Sit",
		"with every place blocked E does nothing: the player stays seated")
	blockers[1].free()
	blockers.remove_at(1)
	await _ticks(3)
	await _stand()
	_check(player.get("seat") == null and player.global_position.distance_to(_spot(chair_seat, "Left")) < 0.02, "one side free again: E gets up there")
	await _clear_blocks()


func _check_walls() -> void:
	# a thin wall beside the chair, between the seat and the spot: the spot itself is empty, but it is on the other side of the wall
	await _sit_on(chair_seat, Vector3(0, 0, 0.8))
	_block(chair_seat, Vector3(0, 0, 0.75), Vector3(0.3, 0.6, 0.3))
	_block(chair_seat, Vector3(0.45, 0, 0), Vector3(0.05, 2.4, 1.0))
	await _ticks(3)
	_check(not _penetrates(_spot(chair_seat, "Left")), "the Left spot behind a thin wall is empty")
	await _stand()
	_check(player.global_position.distance_to(_spot(chair_seat, "Right")) < 0.02, "a wall between: the player does not get up behind it, but on the right")
	await _clear_blocks()
	# and nobody sits down through a wall
	_block(chair_seat, Vector3(0, 0, 0.55), Vector3(1.6, 2.4, 0.05))
	await _place(_by(chair_seat, Vector3(0, 0, 0.9)))
	_check(_nearest() == null, "behind a wall the chair is out of reach")
	await _press_e()
	await _ticks(30)
	_check(player.get("seat") == null and chair_seat.get("sitter") == null, "E through a wall does nothing")
	await _clear_blocks()


## The chair in many places and turns, also against the walls, in the corner and by the table: whatever spot seat.gd picks is inside the room
## and the player standing there penetrates nothing.
func _check_everywhere() -> void:
	var home := chair.global_transform
	var shape := player.get_node("CollisionShape3D") as CollisionShape3D
	var tried := 0
	var found := 0
	var none := 0
	var bad: Array[String] = []
	var used := {}
	await _place(Vector3(-0.2, 0, 2.4))
	for at: Vector3 in [Vector3(-1.6, 0, -1.2), Vector3(-3.65, 0, -2.65), Vector3(-3.65, 0, 0), Vector3(0, 0, -2.65), Vector3(3.6, 0, -2.6),
			Vector3(3.6, 0, 2.6), Vector3(1.8, 0, -1.1), Vector3(-3.3, 0, 2.65)]:
		for turn in range(0, 360, 45):
			chair.global_transform = Transform3D(Basis(Vector3.UP, deg_to_rad(turn)), at)
			await _ticks(2)
			tried += 1
			var spot := chair_seat.call("free_spot", player, shape) as Marker3D
			if spot == null:
				none += 1
				continue
			found += 1
			used[spot.name] = used.get(spot.name, 0) + 1
			var p := spot.global_position
			if _penetrates(p) or absf(p.x) > 3.75 or absf(p.z) > 2.75:
				bad.append("chair at %s turned %d: %s at %s" % [at, turn, spot.name, p.snappedf(0.01)])
	chair.global_transform = home
	await _ticks(3)
	print("     %d places and turns: %d with a free spot (%s), %d with none" % [tried, found, used, none])
	_check(bad.is_empty() and found > 40, "every chosen spot is free and inside the room%s" % ("" if bad.is_empty() else ": " + ", ".join(bad.slice(0, 4))))
	_check(used.size() == 3, "all three spots are used somewhere")


## What the video says goes wrong without a part, measured.
func _check_mistakes() -> void:
	await _sit_on(chair_seat, Vector3(0, 0, 0.8))
	var shape := player.get_node("CollisionShape3D") as CollisionShape3D
	var seat_point := chair_seat.global_position
	# the capsule left on: the next move_and_slide pushes the player out of the chair
	shape.disabled = false
	await _ticks(2)
	player.velocity = Vector3.ZERO
	player.move_and_slide()
	var pushed := player.global_position.distance_to(seat_point)
	print("     capsule left on while seated: one move_and_slide moves the player %.2f m out of the seat" % pushed)
	_check(pushed > 0.05, "with the capsule left on, the physics pushes the player out of the chair")
	# the capsule off but walking not switched off: gravity pulls the player through the floor
	player.global_position = seat_point
	shape.disabled = true
	await _ticks(2)
	for i in 60:
		player.call("walk", 1.0 / 60.0)
		await physics_frame
	print("     capsule off, walk() still running while seated: after 1 s the player is at y %.2f" % player.global_position.y)
	_check(player.global_position.y < -2.0, "with walking left on, the seated player falls through the floor")
	player.global_position = seat_point
	player.velocity = Vector3.ZERO
	await _stand()
	_check(player.get("seat") == null and not _capsule_off(), "the run ends standing")
