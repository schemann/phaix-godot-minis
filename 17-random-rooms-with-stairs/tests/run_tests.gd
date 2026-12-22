extends SceneTree
## The project's check: `godot --headless --path . -s tests/run_tests.gd`. Exit code 0 when everything holds.
## The headless engine draws nothing, so how the rooms look is checked only in a recording; what is checked here is what the video says about
## the project: the six rooms and their exits, how Transform3D and AABB behave as the script uses them, the generator's seed, weights and
## overlap check, the level it builds, walks through it (up and down a stairwell) and the Short's two scenes.

const ROOMS := {
	"hall": {"root": "Hall", "exit": Vector3(0, 0, -8), "turn": 0.0, "box": AABB(Vector3(-2.2, -0.2, -8.0), Vector3(4.4, 3.0, 8.0))},
	"big_room": {"root": "BigRoom", "exit": Vector3(0, 0, -10), "turn": 0.0, "box": AABB(Vector3(-4.2, -0.2, -10.0), Vector3(8.4, 3.0, 10.0))},
	"corner_left": {"root": "CornerLeft", "exit": Vector3(-2.7, 0, -2.7), "turn": 90.0, "box": AABB(Vector3(-2.7, -0.2, -5.4), Vector3(5.4, 3.0, 5.4))},
	"corner_right": {"root": "CornerRight", "exit": Vector3(2.7, 0, -2.7), "turn": -90.0, "box": AABB(Vector3(-2.7, -0.2, -5.4), Vector3(5.4, 3.0, 5.4))},
	"stairwell_up": {"root": "StairwellUp", "exit": Vector3(0, 3, 0), "turn": 180.0, "box": AABB(Vector3(-1.2, -0.2, -6.4), Vector3(4.4, 6.0, 6.4))},
	"stairwell_down": {"root": "StairwellDown", "exit": Vector3(0, -3, 0), "turn": 180.0, "box": AABB(Vector3(-1.2, -3.2, -6.4), Vector3(4.4, 6.0, 6.4))},
}
const ORDER := ["hall", "big_room", "corner_left", "corner_right", "stairwell_up", "stairwell_down"]
const WEIGHTS := [3.0, 2.0, 2.0, 2.0, 1.0, 1.0]
## The level of seed 3 as the video shows it (built before the step back existed; seed 3 never needs one).
const SEED_3 := ["corner_left", "corner_right", "big_room", "hall", "stairwell_up", "big_room", "corner_left", "corner_right", "hall", "big_room",
	"stairwell_down", "corner_left"]
## Where the next room runs (the Exit's minus Z in the room's space).
const HEADING := {"hall": Vector3.FORWARD, "big_room": Vector3.FORWARD, "corner_left": Vector3.LEFT, "corner_right": Vector3.RIGHT,
	"stairwell_up": Vector3.BACK, "stairwell_down": Vector3.BACK}
const PILOT := "res://tools/pilot.gd" ## Walks the level for the checks. Not part of every copy of the project.

var failures := 0
var checks := 0

func _init() -> void:
	await process_frame
	_check_rooms()
	_check_math()
	_check_weights()
	await _check_level()
	await _check_seeds()
	await _check_walks()
	await _check_steps()
	await _check_takes()
	await _check_short()
	print("%s, %d checks, %d failures" % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)

func _check(ok: bool, says: String) -> void:
	checks += 1
	if ok:
		print("ok   " + says)
	else:
		failures += 1
		printerr("FAIL " + says)

func _near(a: AABB, b: AABB) -> bool:
	return a.position.distance_to(b.position) < 0.001 and a.size.distance_to(b.size) < 0.001

## The six room scenes: the origin at the entrance door on the floor, an Exit marker at the exit door, turned the way the next room runs.
func _check_rooms() -> void:
	for name: String in ROOMS:
		var spec: Dictionary = ROOMS[name]
		var room := (load("res://rooms/%s.tscn" % name) as PackedScene).instantiate() as Node3D
		_check(room.name == spec["root"], "%s.tscn: the root is %s" % [name, spec["root"]])
		var exit := room.get_node_or_null("Exit") as Marker3D
		_check(exit != null, "%s.tscn has a Marker3D named Exit" % name)
		if exit != null:
			_check(exit.position.is_equal_approx(spec["exit"]) and absf(wrapf(exit.rotation_degrees.y - spec["turn"], -180.0, 180.0)) < 0.01,
				"%s: Exit at %s turned %.0f degrees on Y, measured %s and %.1f" % [name, spec["exit"], spec["turn"], exit.position, exit.rotation_degrees.y])
			var heading := -exit.transform.basis.z
			_check(heading.distance_to(HEADING[name]) < 0.001, "%s: the Exit's minus Z, where the next room runs, is %s (measured %s)" % [name, HEADING[name], heading])
		var mesh := (room.get_node("Mesh") as MeshInstance3D).mesh as ArrayMesh
		_check(mesh != null and _near(mesh.get_aabb(), spec["box"]), "%s: the baked ArrayMesh's get_aabb() is %s (measured %s)" % [name, spec["box"], mesh.get_aabb()])
		var shape := (room.get_node("Body/Shape") as CollisionShape3D).shape as ConcavePolygonShape3D
		_check(shape != null and shape.get_faces().size() > 0, "%s: a baked collision shape" % name)
		var start_path := "res://docs/film-start/rooms/%s.tscn" % name
		if ResourceLoader.exists(start_path):
			var start := (load(start_path) as PackedScene).instantiate() as Node3D
			_check(not start.has_node("Exit"), "%s: the start project's room has no Exit yet" % name)
			start.free()
		else:
			print("skip the start room %s: docs/ is not part of this copy" % name)
		room.free()

## What the script relies on: Transform3D * Transform3D is the parent-child operation, Transform3D * AABB places a box (exactly, for quarter
## turns), AABB * Transform3D is the inverse, intersects() leaves out touching edges, and the turns leave rounding that the margin takes away.
func _check_math() -> void:
	var turn := Transform3D(Basis(Vector3.UP, deg_to_rad(90.0)), Vector3(-2.7, 0.0, -2.7))
	var hall: AABB = ROOMS["hall"]["box"]
	var placed := turn * hall
	var corners := PackedVector3Array()
	for i in 8:
		corners.append(turn * hall.get_endpoint(i))
	var fit := AABB(corners[0], Vector3.ZERO)
	for c in corners:
		fit = fit.expand(c)
	print("     a quarter turn: Transform3D * AABB %s, the box of the turned corners %s, AABB * Transform3D %s" % [placed, fit, hall * turn])
	_check(_near(placed, fit), "Transform3D * AABB after a quarter turn is the box of the turned room's corners, no bigger")
	_check(not _near(hall * turn, placed), "AABB * Transform3D is another box (the inverse transform), so the order matters")
	var a := AABB(Vector3.ZERO, Vector3.ONE)
	_check(not a.intersects(AABB(Vector3(1, 0, 0), Vector3.ONE)) and a.intersects(AABB(Vector3(0.99, 0, 0), Vector3.ONE)),
		"intersects(): two boxes that only touch do not intersect, 1 cm of overlap does")
	_check(_near(a.grow(-0.05), AABB(Vector3.ONE * 0.05, Vector3.ONE * 0.9)), "grow(-0.05) shrinks a box by 5 cm on every side")

## rand_weighted picks an index by the weights; randi_range(0, 5) would pick every room type as often.
func _check_weights() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12345
	var weights := PackedFloat32Array(WEIGHTS)
	var counts := [0, 0, 0, 0, 0, 0]
	var picks := 110000
	for i in picks:
		counts[rng.rand_weighted(weights)] += 1
	var ok := true
	var shares := []
	for k in 6:
		shares.append(snappedf(float(counts[k]) / picks, 0.001))
		ok = ok and absf(float(counts[k]) / picks - WEIGHTS[k] / 11.0) < 0.01
	print("     rand_weighted shares over %d picks: %s" % [picks, shares])
	_check(ok, "weights 3, 2, 2, 2, 1, 1: a hall in 3 of 11 picks, a big room and each corner in 2, each stairwell in 1")
	var stairs := 0
	for i in picks:
		if rng.randi_range(0, 5) >= 4:
			stairs += 1
	_check(absf(float(stairs) / picks - 1.0 / 3.0) < 0.01, "randi_range(0, 5): a third of the rooms would be stairwells, measured %.3f" % (float(stairs) / picks))
	var zero := RandomNumberGenerator.new()
	zero.seed = 7
	var never := true
	for i in 10000:
		if zero.rand_weighted(PackedFloat32Array([1.0, 0.0])) == 1:
			never = false
	_check(never, "a weight of 0 is never picked")

func _level(scene: String, seed_value: int, weights: PackedFloat32Array, count := 12) -> Node3D:
	var main := (load(scene) as PackedScene).instantiate() as Node3D
	var generator := main.get_node("Generator")
	generator.set("level_seed", seed_value)
	generator.set("weights", weights)
	generator.set("room_count", count)
	## Every step back frees a placed room while the generator builds: counted on the Generator's child_exiting_tree, kept as meta "step_backs".
	var backs := [0]
	var count_back := func(_room: Node) -> void: backs[0] += 1
	generator.child_exiting_tree.connect(count_back)
	root.add_child(main)
	generator.child_exiting_tree.disconnect(count_back)
	main.set_meta("step_backs", backs[0])
	return main

## Every room stands at the exit of the room before it, one box per room, and no two boxes overlap: what a step back has to leave behind.
func _sound(main: Node3D) -> bool:
	var generator := main.get_node("Generator")
	var rooms := generator.get_children()
	var boxes: Array = generator.get("boxes")
	var exit := Transform3D.IDENTITY
	for i in rooms.size():
		var room := rooms[i] as Node3D
		if not room.transform.is_equal_approx(exit):
			return false
		var own: AABB = room.transform * ((room.get_node("Mesh") as MeshInstance3D).mesh as Mesh).get_aabb().grow(-0.05)
		if i >= boxes.size() or not _near(own, boxes[i]):
			return false
		for j in i:
			if (boxes[i] as AABB).intersects(boxes[j]):
				return false
		exit = exit * (room.get_node("Exit") as Node3D).transform
	return boxes.size() == rooms.size()

## The rooms a replay leaves in the level, in order (a step back takes the last one out again).
func _plain(steps: Array) -> PackedStringArray:
	var list := PackedStringArray()
	for step: Array in steps:
		if step[3]:
			list.remove_at(list.size() - 1)
		elif not step[2]:
			list.append(ORDER[step[0]])
	return list

func _names(main: Node3D) -> PackedStringArray:
	var list := PackedStringArray()
	for room: Node3D in main.get_node("Generator").get_children():
		list.append(room.scene_file_path.get_file().get_basename())
	return list

func _floors(main: Node3D) -> Array:
	var floors := {}
	for room: Node3D in main.get_node("Generator").get_children():
		floors[snappedf(room.position.y, 0.1)] = true
	var list := floors.keys()
	list.sort()
	return list

## Pairs of rooms where one sits right on top of the other: they overlap more than 1 m each way seen from above and touch in height.
func _stacked(main: Node3D) -> Array:
	var rooms := main.get_node("Generator").get_children()
	var pairs := []
	for i in rooms.size():
		for j in rooms.size():
			if i == j:
				continue
			var low: AABB = main.call("room_box", rooms[i])
			var high: AABB = main.call("room_box", rooms[j])
			var ox := minf(low.end.x, high.end.x) - maxf(low.position.x, high.position.x)
			var oz := minf(low.end.z, high.end.z) - maxf(low.position.z, high.position.z)
			if ox > 1.0 and oz > 1.0 and absf(high.position.y - low.end.y) < 0.01:
				pairs.append([i, j])
	return pairs

func _replay(main: Node3D, seed_value: int, weights: PackedFloat32Array, count := 12, checked := true, step_back := true) -> Array:
	return main.call("replay", seed_value, weights, count, 10, checked, step_back)

func _turned_away(steps: Array) -> PackedStringArray:
	var list := PackedStringArray()
	var room := 0
	for step: Array in steps:
		if step[2]:
			list.append("room %d: %s" % [room, ORDER[step[0]]])
		elif step[3]:
			room -= 1
		else:
			room += 1
	return list

func _check_level() -> void:
	var weights := PackedFloat32Array(WEIGHTS)
	var main := _level("res://main.tscn", 3, weights)
	await physics_frame
	var generator := main.get_node("Generator")
	_check(generator.get_script() == load("res://generator.gd"), "the Generator runs generator.gd")
	var fresh := (load("res://generator.gd") as GDScript).new() as Node3D
	_check(fresh.get("level_seed") == 3 and fresh.get("room_count") == 12 and fresh.get("tries") == 10 and fresh.get("max_picks") == 100,
		"(e) Level Seed 3, Room Count 12, Tries 10 and Max Picks 100 by default")
	fresh.free()
	var names := _names(main)
	print("     seed 3: " + ", ".join(names))
	_check(names.size() == 12, "seed 3 builds 12 rooms")
	var rooms := generator.get_children()
	var joined := true
	var exit := Transform3D.IDENTITY
	for room: Node3D in rooms:
		if not room.transform.is_equal_approx(exit):
			joined = false
		## The Exit's place in the level, from the tree, against the script's product of the two transforms.
		var from_tree := (room.get_node("Exit") as Node3D).global_transform
		exit = exit * (room.get_node("Exit") as Node3D).transform
		if not from_tree.is_equal_approx((generator as Node3D).global_transform * exit):
			joined = false
	_check(joined, "every room stands at the exit before it, and exit * Exit.transform is where the tree puts the Exit")
	var clear := true
	var boxes: Array = generator.get("boxes")
	for i in boxes.size():
		for j in range(i + 1, boxes.size()):
			if (boxes[i] as AABB).intersects(boxes[j]):
				clear = false
	_check(clear and boxes.size() == 12, "no two of the 12 boxes overlap")
	var stacked := _stacked(main)
	var pairs := PackedStringArray()
	for p: Array in stacked:
		pairs.append("%d %s on %d %s" % [p[1], names[p[1]], p[0], names[p[0]]])
	print("     seed 3, rooms on top of rooms: " + ", ".join(pairs))
	_check([3, 5] in stacked and [2, 5] in stacked, "seed 3: the big room after Stairwell Up sits right on the hall and the big room before it")
	_check(_floors(main) == [0.0, 3.0], "seed 3 uses the floors 0 and 3 (%s)" % [_floors(main)])
	var steps := _replay(main, 3, weights)
	_check(_plain(steps) == names, "tuning.gd's replay of the generator places the same rooms")
	var same: bool = main.get_meta("step_backs") == 0 and names == PackedStringArray(SEED_3)
	var placed := 0
	for step: Array in _replay(main, 3, weights, 12, true, false):
		if not step[2]:
			same = same and _near(step[1], main.call("room_box", rooms[placed]))
			placed += 1
	_check(same and placed == 12, "seed 3 never steps back: the same 12 rooms in the same places as the generator without the step back (tuning.gd's replay)")
	var away := _turned_away(steps)
	print("     seed 3, turned away by the check: " + ", ".join(away))
	_check(away == PackedStringArray(["room 6: stairwell_down", "room 8: stairwell_down"]), "seed 3: the check turns away Stairwell Down at room 6 and at room 8")
	## Room 6 without the check: Stairwell Down after the upper big room reaches down into the big room on the floor below.
	var would: AABB = steps[6][1]
	var below: AABB = main.call("room_box", rooms[2])
	_check(steps[6][2] and would.grow(-0.05).intersects(below.grow(-0.05)), "seed 3, room 6: the Stairwell Down the check turns away would reach into the big room below")
	main.free()
	var again := _level("res://main.tscn", 3, weights)
	await physics_frame
	_check(_names(again) == names, "the same seed builds the same level")
	again.free()
	var other := _level("res://main.tscn", 2, weights)
	await physics_frame
	print("     seed 2: " + ", ".join(_names(other)))
	_check(_names(other) != names, "seed 2 builds another level")
	other.free()

## Facts of the other seeds the video shows: levels where nothing fits at the last exit (without the step back they end there), more floors,
## and the rounding that the margin is for. tuning.gd's replay is the generator without the step back.
func _check_seeds() -> void:
	var weights := PackedFloat32Array(WEIGHTS)
	var dead := _level("res://main.tscn", 6, weights)
	await physics_frame
	var steps := _replay(dead, 6, weights, 12, true, false)
	print("     (b) seed 6 without the step back: %s, turned away %s" % [", ".join(_plain(steps)), _turned_away(steps)])
	_check(_plain(steps) == PackedStringArray(["stairwell_up", "stairwell_down"]) and _turned_away(steps).size() == 10 and steps.size() == 12,
		"(b) seed 6 without the step back: Stairwell Up, Stairwell Down, then all 10 tries overlap, so it would end after 2 rooms")
	## (c) Seed 6 with the step back, step by step: what the first step back frees, and what stands after the Stairwell Up in the end.
	var stepped_6 := _replay(dead, 6, weights)
	var told := PackedStringArray()
	var first_back := -1
	for i in stepped_6.size():
		var step: Array = stepped_6[i]
		told.append("%d %s %s" % [i, "away" if step[2] else ("freed" if step[3] else "placed"), ORDER[step[0]]])
		if step[3] and first_back < 0:
			first_back = i
	print("     (c) seed 6 with the step back: " + ", ".join(told))
	var after_back := PackedStringArray()
	for i in range(first_back + 1, stepped_6.size()):
		if not stepped_6[i][2]:
			after_back.append(("freed " if stepped_6[i][3] else "") + ORDER[stepped_6[i][0]])
		if not stepped_6[i][2] and not stepped_6[i][3]:
			break
	print("     (c) seed 6, after the first step back until a room stays placed: " + ", ".join(after_back))
	_check(first_back == 12 and stepped_6[12][3] and stepped_6[12][0] == 5 and _names(dead)[1] == "hall",
		"(c) seed 6: the first step back frees the Stairwell Down, and the room after the Stairwell Up in the level is a hall")
	_check(after_back == PackedStringArray(["hall"]),
		"(c) seed 6: after that step back the next room that fits at the Stairwell Up's exit is the hall, with no other room placed and freed between")
	dead.free()
	for s in [5, 6, 34]:
		var level := _level("res://main.tscn", s, weights)
		await physics_frame
		var plain := _plain(_replay(level, s, weights, 12, true, false))
		var backs: int = level.get_meta("step_backs")
		var names := _names(level)
		print("     seed %d: without the step back %d rooms (%s); with it %d step(s) back, %d rooms, floors %s: %s" % [s, plain.size(), ", ".join(plain),
			backs, names.size(), _floors(level), ", ".join(names)])
		var again := _level("res://main.tscn", s, weights)
		await physics_frame
		_check(plain.size() < 12 and backs > 0 and names.size() == 12 and _sound(level) and _names(again) == names and again.get_meta("step_backs") == backs,
			"seed %d: where nothing fits the generator steps back (%d times) and builds all 12 rooms, joined and clear, the same each run" % [s, backs])
		level.free()
		again.free()
	var full := 0
	var plain_full := 0
	var stepped := 0
	var most_backs := 0
	var most_picks := 0
	var sound := true
	var mirrored := true
	var downs_after_up := 0
	var refused_back := 0
	var first_odd := ""
	var first_down_seed := -1
	var where_downs := PackedStringArray()
	var short_seeds := []
	var touching := 0
	var rounded := 0
	for s in range(1, 121):
		var probe := _level("res://main.tscn", s, weights)
		await physics_frame
		var rooms := probe.get_node("Generator").get_children()
		if rooms.size() == 12:
			full += 1
		else:
			short_seeds.append(s)
		var backs: int = probe.get_meta("step_backs")
		if backs > 0:
			stepped += 1
		most_backs = maxi(most_backs, backs)
		## A pick per placed room, one more per step back for the room it frees and one for the pick that found nothing.
		most_picks = maxi(most_picks, rooms.size() + 2 * backs)
		sound = sound and _sound(probe)
		if _plain(_replay(probe, s, weights, 12, true, false)).size() == 12:
			plain_full += 1
		## The replay with the step back is the generator: the same rooms in the same places (the reveal shows it).
		var replayed := _replay(probe, s, weights)
		mirrored = mirrored and _plain(replayed) == _names(probe)
		## (a) Every try at the exit of a Stairwell Up that is not the first room: a Stairwell Down there is turned away, and it overlaps the room before.
		var stack := []
		for step: Array in replayed:
			if step[3]:
				stack.pop_back()
				continue
			if stack.size() >= 2 and ORDER[stack.back()[0]] == "stairwell_up" and ORDER[step[0]] == "stairwell_down":
				downs_after_up += 1
				var before: AABB = stack[stack.size() - 2][1]
				if step[2] and (step[1] as AABB).grow(-0.05).intersects(before.grow(-0.05)):
					refused_back += 1
				elif first_odd.is_empty():
					first_odd = "seed %d" % s
				if first_down_seed < 0:
					first_down_seed = s
				if where_downs.size() < 12:
					where_downs.append("%d@room %d" % [s, stack.size()])
			if not step[2]:
				stack.append(step)
		for i in rooms.size():
			for j in range(i + 1, rooms.size()):
				var a: AABB = probe.call("room_box", rooms[i])
				var b: AABB = probe.call("room_box", rooms[j])
				var gap := a.intersection(b)
				var touch := a.grow(0.001).intersects(b.grow(0.001)) and (gap.size.x < 0.001 or gap.size.y < 0.001 or gap.size.z < 0.001)
				if touch:
					touching += 1
					if a.intersects(b):
						rounded += 1
		if s <= 40:
			print("     seed %d: %d rooms, floors %s, %d on top of others: %s" % [s, rooms.size(), _floors(probe), _stacked(probe).size(), ", ".join(_names(probe))])
		probe.free()
	print("     seeds 1 to 120: %d build all 12 rooms (%d without the step back), %d step back, at most %d steps back and %d of %d picks; short: %s; %d pairs of placed rooms touch, intersects() without the margin calls %d of them overlapping" % [
		full, plain_full, stepped, most_backs, most_picks, 100, short_seeds, touching, rounded])
	print("     (a) seeds 1 to 120: %d Stairwell Downs tried right after a Stairwell Up that is not the first room, %d of them turned away and overlapping the room before it (first in seed %d; seed@room: %s)%s" % [
		downs_after_up, refused_back, first_down_seed, ", ".join(where_downs), "" if first_odd.is_empty() else ", not so in " + first_odd])
	_check(downs_after_up > 0 and refused_back == downs_after_up,
		"(a) seeds 1 to 120: every Stairwell Down tried at the exit of a Stairwell Up that is not the first room is turned away by overlaps(), and it overlaps the room before the Stairwell Up (%d of %d)" % [refused_back, downs_after_up])
	_check(mirrored, "seeds 1 to 120: tuning.gd's replay with the step back places the same rooms as the generator")
	_check(plain_full == 82, "(d) seeds 1 to 120 without the step back: 82 build all 12 rooms, the others end where nothing fits (%d)" % plain_full)
	_check(full == 120 and sound and most_picks <= 100, "(d) seeds 1 to 120 with the step back: all build 12 rooms, joined and clear, inside the 100 picks (%d, at most %d picks)" % [full, most_picks])
	_check(rounded > 0, "without the margin, the rounding after turns makes touching rooms count as overlapping (%d of %d touching pairs)" % [rounded, touching])
	var climb := _level("res://main.tscn", 17, weights)
	await physics_frame
	print("     seed 17: %s, floors %s" % [", ".join(_names(climb)), _floors(climb)])
	_check(_floors(climb) == [0.0, 3.0, 6.0] and _names(climb).size() == 12, "seed 17: 12 rooms on three floors")
	climb.free()

## tools/pilot.gd walks the level `main` from where the player stands through the rooms up to `last` and to `tail` in the room after it.
func _walk(main: Node3D, last: int, tail: Vector3, seconds: float) -> Array:
	var pilot: Variant = (load(PILOT) as GDScript).new()
	pilot.setup(main, {"last": last, "tail": [tail.x, tail.y, tail.z]})
	var frames := 0
	while frames < int(seconds * 60.0) and pilot.steer():
		await physics_frame
		frames += 1
	pilot.steer()
	var result := [pilot.reached, pilot.points.size()]
	pilot.free()
	return result

## Seed 3 from the start: through both corners, the big room and the hall, up Stairwell Up, out of its upper door and into the big room on top
## of the hall. Then Stairwell Down on its own: in on its gallery, down both flights and out of the lower door.
func _check_walks() -> void:
	if not ResourceLoader.exists(PILOT):
		print("skip the walks: tools/ is not part of this copy")
		return
	var main := _level("res://main.tscn", 3, PackedFloat32Array(WEIGHTS))
	await physics_frame
	var player := main.get_node("Player") as CharacterBody3D
	var walked: Array = await _walk(main, 4, Vector3(0, 0, -3), 60.0)
	var upper: AABB = main.call("room_box", main.get_node("Generator").get_child(5))
	var hall: AABB = main.call("room_box", main.get_node("Generator").get_child(3))
	print("     walk, seed 3: %d of %d points, the player at %s" % [walked[0], walked[1], player.global_position])
	_check(walked[0] == walked[1] and absf(player.global_position.y - 3.0) < 0.2 and upper.has_point(player.global_position + Vector3.UP),
		"seed 3: the player walks through both corners, up Stairwell Up and into the big room above (y %.2f)" % player.global_position.y)
	var feet := Vector3(player.global_position.x, hall.position.y + 1.0, player.global_position.z)
	_check(hall.has_point(feet), "the player stands right above the hall he walked through")
	main.free()
	var down := _level("res://main.tscn", 1, PackedFloat32Array([0, 0, 0, 0, 0, 1]), 2)
	await physics_frame
	player = down.get_node("Player") as CharacterBody3D
	walked = await _walk(down, 0, Vector3(0, 0, -1.0), 40.0)
	print("     walk, Stairwell Down: %d of %d points, the player at %s" % [walked[0], walked[1], player.global_position])
	_check(walked[0] == walked[1] and absf(player.global_position.y + 3.0) < 0.2, "Stairwell Down: the player walks down both flights and out one floor lower (y %.2f)" % player.global_position.y)
	down.free()
	## The take G2 (02-build line 12, 04-play line 3): from the landing of Stairwell Up (room 4 of seed 3) up the second flight and out.
	var again := _level("res://main.tscn", 3, PackedFloat32Array(WEIGHTS))
	await physics_frame
	var pilot: Variant = (load(PILOT) as GDScript).new()
	pilot.setup(again, {"from": 4, "last": 4, "at": [2.0, 1.55, -5.2], "turn": 180.0, "skip": 3, "tail": [0, 0, -3]})
	var frames := 0
	while frames < 9 * 60 and pilot.steer():
		await physics_frame
		frames += 1
	pilot.steer()
	player = again.get_node("Player") as CharacterBody3D
	var rooms := again.get_node("Generator").get_children()
	var over_hall: bool = (again.call("room_box", rooms[3]) as AABB).has_point(Vector3(player.global_position.x, 1.0, player.global_position.z))
	print("     walk G2: %d of %d points in %.2f s, the player at %s" % [pilot.reached, pilot.points.size(), frames / 60.0, player.global_position])
	_check(pilot.reached == pilot.points.size() and absf(player.global_position.y - 3.0) < 0.1 and over_hall,
		"G2: from the landing up the second flight and out, one floor up, right over the hall")
	pilot.free()
	again.free()

## Why the collision under each flight is a ramp: with collision on the real steps the player stops at the first step.
func _check_steps() -> void:
	var results := {}
	for on_steps: bool in [false, true]:
		var main := _level("res://main.tscn", 1, PackedFloat32Array([0, 0, 0, 0, 1, 0]), 1)
		var first := main.get_node("Generator").get_child(0) as Node3D
		if on_steps:
			var shape := first.get_node("Body/Shape") as CollisionShape3D
			shape.shape = ((first.get_node("Mesh") as MeshInstance3D).mesh).create_trimesh_shape()
		await physics_frame
		var player := main.get_node("Player") as CharacterBody3D
		Input.action_press("ui_up")
		for i in 3 * 60:
			await physics_frame
		Input.action_release("ui_up")
		results[on_steps] = player.position
		print("     Stairwell Up, collision %s: after 3 s at z %.2f, y %.2f" % ["on the steps" if on_steps else "a ramp", player.position.z, player.position.y])
		main.free()
	_check(results[false].y > 0.8, "on the ramp the player climbs the first flight (y %.2f)" % results[false].y)
	_check(results[true].y < 0.3 and results[true].z > -2.0, "on collision of real steps the player stops at the first step (z %.2f, y %.2f)" % [results[true].z, results[true].y])

## The takes of the other common way (every room as often) and of Stairwell Up at weight 4, through tuning.gd as a take sets them.
func _check_takes() -> void:
	var main := load("res://main.tscn").instantiate() as Node3D
	root.add_child(main)
	await process_frame
	for s in [3, 5, 8, 11]:
		main.set("equal_weights", true)
		main.set("level_seed", s)
		var names := _names(main)
		var stairs := 0
		for n in names:
			if n.begins_with("stairwell"):
				stairs += 1
		print("     equal weights, seed %d: %d rooms, %d stairwells, floors %s: %s" % [s, names.size(), stairs, _floors(main), ", ".join(names)])
	main.set("equal_weights", false)
	main.set("level_seed", 3)
	main.set("stairwell_up_weight", 4.0)
	print("     Stairwell Up at 4, seed 3: %s, floors %s" % [", ".join(_names(main)), _floors(main)])
	_check((_floors(main) as Array).size() >= 3, "Stairwell Up at 4 through tuning.gd: the level climbs at least two floors (%s)" % [_floors(main)])
	main.set("stairwell_up_weight", 1.0)
	main.set("reveal_seconds", 0.5)
	var steps: Array = main.get("_steps")
	_check(steps.size() == 14, "the reveal of seed 3 has 14 steps: 12 rooms and the 2 rooms the check turned away (%d)" % steps.size())
	## The reveal with the step back (take H2): seed 6 shows the Stairwell Down that the step back frees as a copy until its step back, then the hall.
	main.set("level_seed", 6)
	steps = main.get("_steps")
	var kinds := PackedStringArray()
	for st: Array in steps:
		kinds.append(st[1])
	var rooms := main.get_node("Generator").get_children()
	_check(steps.size() == 37 and kinds[1] == "room" and kinds[12] == "freed" and steps[1][2] == 12 and steps[12][0] == steps[1][0]
		and not rooms.has(steps[1][0]) and steps[0][0] == rooms[0] and steps[13][0] == rooms[1] and rooms[1].scene_file_path.ends_with("hall.tscn"),
		"the reveal of seed 6: step 1 is a copy of the Stairwell Down that step 12 frees, step 13 is the generator's room 1, the hall")
	main.set("_revealed", 3.1)
	main.call("_step_reveal")
	var at_try := int(main.call("steps_shown")) == 7 and (steps[1][0] as Node3D).visible and (steps[6][0] as Node3D).visible and not (steps[5][0] as Node3D).visible
	main.set("_revealed", 6.6)
	main.call("_step_reveal")
	var at_hall := int(main.call("steps_shown")) == 14 and not (steps[1][0] as Node3D).visible and (steps[13][0] as Node3D).visible and not (steps[11][0] as Node3D).visible
	main.set("highlight_step", 13)
	var marked := int(main.call("highlights_shown")) == 1
	main.set("highlight_step", 1)
	marked = marked and int(main.call("highlights_shown")) == 0
	main.set("highlight_step", -1)
	_check(at_try and at_hall and marked, "the seed 6 reveal at 3.1 s: the Stairwell Down and the 5th try; at 6.6 s: the Stairwell Down freed, the hall in, marked when asked, the freed room never")
	main.set("reveal_seconds", 0.0)
	main.set("without_step_back", true)
	var short_rooms := main.get_node("Generator").get_child_count()
	var b0: AABB = main.call("_bounds")
	main.set("frame_as_step_back", true)
	var b1: AABB = main.call("_bounds")
	main.set("without_step_back", false)
	var b2: AABB = main.call("_bounds")
	main.set("frame_as_step_back", false)
	var own := b0.size.x * b0.size.z < 0.5 * b2.size.x * b2.size.z
	_check(short_rooms == 2 and own and b1.is_equal_approx(b2), "without the step back seed 6 stops after 2 rooms: framed on its 2 rooms (take H1), with frame_as_step_back like the whole level (K1 against K2)")
	main.free()

## The Short: seed 3 without the check puts a room inside another after the stairwells; with the check, none.
func _check_short() -> void:
	var weights := PackedFloat32Array(WEIGHTS)
	var wrong := _level("res://short/no_check.tscn", 3, weights)
	await physics_frame
	var with := _level("res://short/with_check.tscn", 3, weights)
	await physics_frame
	var a := _names(wrong)
	var b := _names(with)
	print("     no check, seed 3: " + ", ".join(a))
	print("     with check, seed 3: " + ", ".join(b))
	var inside := PackedStringArray()
	var rooms := wrong.get_node("Generator").get_children()
	for j in rooms.size():
		for i in j:
			if (wrong.call("room_box", rooms[j]) as AABB).grow(-0.05).intersects((wrong.call("room_box", rooms[i]) as AABB).grow(-0.05)):
				inside.append("%d %s in %d %s" % [j, a[j], i, a[i]])
	print("     no check, seed 3, rooms inside rooms: " + ", ".join(inside))
	_check(a.slice(0, 6) == b.slice(0, 6), "the same seed with and without the check: the same first six rooms")
	_check(a[6] == "stairwell_down" and b[6] != "stairwell_down", "room 6: without the check Stairwell Down, with the check another room (%s)" % b[6])
	_check(int(wrong.call("rooms_inside")) > 0 and int(with.call("rooms_inside")) == 0,
		"without the check %d rooms sit inside another, with the check none" % int(wrong.call("rooms_inside")))
	_check(str(wrong.get_node("Readout").get("code_line")) == "" and str(with.get_node("Readout").get("code_line")) == "if not overlaps(box):",
		"the Short's readouts: no check line, then the check line of generator.gd")
	wrong.free()
	with.free()
