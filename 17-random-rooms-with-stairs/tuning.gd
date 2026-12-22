extends Node3D
## Not part of the lesson. A recording sets these from outside, the way the Inspector would: where the camera looks from, the seed and the
## weights of the generator (the level is built again at once), a pin on each exit, the rooms shown one after the other with the rooms the
## check turned away, the boxes where two rooms overlap, and the six room types side by side.

## Where the picture comes from: "walk" the player's eyes, "follow" the overview camera after the player, "level" the whole level from above
## at an angle (turning slowly), "room" the same for the rooms of `focus_rooms`, "orbit" the level camera going a part of the way round the
## level in `orbit_seconds`, "showcase" the six room types from the front (with `showcase`), "free" the overview camera where it was put.
var view := "walk":
	set(value):
		view = value
		_apply_view()

var level_seed := 3:
	set(value):
		level_seed = value
		_regenerate()

const WEIGHTS := [3.0, 2.0, 2.0, 2.0, 1.0, 1.0]

var weights := PackedFloat32Array(WEIGHTS):
	set(value):
		weights = value
		_regenerate()

## One weight from a take, as the Inspector would change it: the weight of Stairwell Up.
var stairwell_up_weight := 1.0:
	set(value):
		stairwell_up_weight = value
		var changed := weights.duplicate()
		changed[4] = value
		weights = changed

## Every room as often as the others (the other common way's share), instead of the weights 3, 2, 2, 2, 1, 1.
var equal_weights := false:
	set(value):
		equal_weights = value
		weights = PackedFloat32Array([1.0, 1.0, 1.0, 1.0, 1.0, 1.0]) if value else PackedFloat32Array(WEIGHTS)

## An orange pin on every exit, where the next room starts: a disc on the door's floor, a pole up through the lintel, a ball over the walls and
## an arrow at the ball pointing the way the next room runs (the Exit's minus Z).
var show_exits := false:
	set(value):
		show_exits = value
		_mark_exits()

## Seconds between two steps of the generator (0: all at once): the rooms appear one after the other, and a room the check turned away shows
## as a red box for `reject_steps` steps before the room that fits.
var reveal_seconds := 0.0:
	set(value):
		reveal_seconds = value
		_revealed = 0.0
		_show_reveal()

## How many steps of the reveal a room the check turned away stays in the picture as its red box, so the voice can point at it.
var reject_steps := 1.0

## Extra seconds each step of the reveal stays alone before the next one, comma separated from the first step on ("0,0,1.8"), so one beat holds while the voice speaks about it.
## A string, since a take's set event turns any list that is not 3 numbers long into a Vector2.
var reveal_holds := "":
	set(value):
		reveal_holds = value
		_holds = value.split_floats(",", false)
var _holds := PackedFloat64Array()

## Red boxes where two placed rooms overlap (only the Short's generator without the check places such rooms).
var show_overlaps := false:
	set(value):
		show_overlaps = value
		_mark_overlaps()

## The six room types side by side, with gaps, instead of the level (the start project's rooms).
var showcase := false:
	set(value):
		showcase = value
		_show_rooms()

## The Short's readout under the picture (the scene's `Readout`, if it has one).
var readout := false:
	set(value):
		readout = value
		var layer := get_node_or_null("Readout") as CanvasLayer
		if layer != null:
			layer.visible = value

var orbit_seconds := 20.0
## Degrees the "orbit" camera goes round the level in `orbit_seconds`.
var orbit_degrees := 70.0
## Radians a second the "level" and "showcase" cameras turn around what they look at, so a take never stands still.
var drift_speed := 0.025
## The "level" camera's direction from the level's middle: from the right, behind and above.
var level_direction := Vector3(1.0, 0.85, 0.75)
## How far the "level" camera stands, against the distance at which the level's whole box would fit (smaller is closer).
var level_fill := 0.72
## The same for the "room" view, which frames only a few rooms.
var room_fill := 1.3
var _drift := 0.0
var _look_centre := Vector3.ZERO
var _look_offset := Vector3.ZERO
var _revealed := 0.0
var _orbit := 0.0
var _steps: Array = [] ## the generator's steps for the reveal: [room node or red box, kind (room, away or freed), step that frees it or -1, box]
var _shown_steps := 0
## The rooms the "room" view frames: from the first index to the second (the generator's children, in order).
var focus_rooms := Vector2(0, 0):
	set(value):
		focus_rooms = value
		_apply_view()

@onready var _generator := get_node_or_null("Generator") as Node3D
@onready var _player := $Player as CharacterBody3D
## The ramps under the flights of every stairwell: the sloped faces of the room's own collision shape (Body/Shape), drawn see-through on top of
## the steps, the way Visible Collision Shapes shows a shape, so the picture shows what a character body walks on.
var show_ramps := false:
	set(value):
		show_ramps = value
		_mark_ramps()

## One placed room marked by a see-through box in the series orange while the voice names it (-1: none).
var highlight_room := -1:
	set(value):
		highlight_room = value
		_mark_highlight()

## One step of the reveal marked the same way while the voice names it (-1: none): a room, a room a step back freed while it still stands,
## or the box of a room the check turned away while it shows.
var highlight_step := -1:
	set(value):
		highlight_step = value
		_mark_highlight()

## The level as the generator built it before the step back: it ends at the door where nothing fits (the rooms of `replay` without the step back).
var without_step_back := false:
	set(value):
		without_step_back = value
		_regenerate()

## With `without_step_back`: frame the level as the generator builds it with the step back, so a level that ends early stands where it stands
## in the whole level (the split compare K1 | K2); off, the camera frames the rooms that are there (H1).
var frame_as_step_back := false:
	set(value):
		frame_as_step_back = value
		_regenerate()

@onready var _head := $Player/Head as Camera3D
@onready var _overview := $Overview as Camera3D

func _rooms() -> Array[Node3D]:
	var list: Array[Node3D] = []
	if _generator != null:
		for child in _generator.get_children():
			if child.has_node("Exit"):
				list.append(child as Node3D)
	return list

## The box of a placed room, as the generator computes it (without the margin).
static func room_box(room: Node3D) -> AABB:
	return room.transform * ((room.get_node("Mesh") as MeshInstance3D).mesh as Mesh).get_aabb()

func _regenerate() -> void:
	if _generator == null or not is_node_ready():
		return
	for child in _generator.get_children():
		child.free()
	var boxes: Variant = _generator.get("boxes")
	if boxes is Array:
		(boxes as Array).clear()
	_generator.set("level_seed", level_seed)
	_generator.set("weights", weights)
	_generator.call("_ready")
	if without_step_back and _generator.has_method("overlaps"):
		for child in _generator.get_children():
			child.free()
		var scenes: Array = (load("res://generator.gd") as GDScript).get_script_constant_map()["ROOMS"]
		for step: Array in replay(level_seed, weights, int(_generator.get("room_count")), int(_generator.get("tries")), true, false):
			if not step[2]:
				var room := (scenes[step[0]] as PackedScene).instantiate() as Node3D
				room.transform = step[4]
				_generator.add_child(room)
	_player.global_position = Vector3(0.0, 0.05, -1.0)
	_player.rotation = Vector3.ZERO
	_player.velocity = Vector3.ZERO
	_mark_exits()
	_mark_ramps()
	_mark_overlaps()
	_revealed = 0.0
	_show_reveal()
	_apply_view()

## The generator's run replayed with the same calls to the same RandomNumberGenerator: every room it tried, in order, with its box and whether
## the check turned it away, and every step back. `checked` false replays the Short's generator without the check (one pick a room, it never
## fails); `step_back` false replays the generator as it was before the step back, which stops at the door where nothing fits. Returns
## [[scene index, box, turned away, freed, transform], ...]: a step back is an entry with freed true and the room it frees.
func replay(seed_value: int, weights_used: PackedFloat32Array, count: int, tries: int, checked: bool, step_back := true, picks := 100) -> Array:
	var rooms: Array = (load("res://generator.gd") as GDScript).get_script_constant_map()["ROOMS"]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var exits: Array[Transform3D] = [Transform3D.IDENTITY]
	var placed: Array[AABB] = []
	var kept := []
	var out := []
	for p in (picks if checked and step_back else count):
		if kept.size() == count:
			break
		var exit: Transform3D = exits.back()
		var done := false
		for t in (tries if checked else 1):
			var index := rng.rand_weighted(weights_used)
			var room := (rooms[index] as PackedScene).instantiate() as Node3D
			var local := ((room.get_node("Mesh") as MeshInstance3D).mesh as Mesh).get_aabb()
			var box := exit * local.grow(-0.05)
			var hit := false
			for other in placed:
				if box.intersects(other):
					hit = true
			if hit and checked:
				out.append([index, exit * local, true, false, exit])
				room.free()
				continue
			placed.append(box)
			var entry := [index, exit * local, false, false, exit]
			out.append(entry)
			kept.append(entry)
			exits.append(exit * (room.get_node("Exit") as Node3D).transform)
			room.free()
			done = true
			break
		if not done:
			if not step_back:
				break
			var last: Array = kept.pop_back()
			out.append([last[0], last[1], false, true, last[4]])
			placed.pop_back()
			exits.pop_back()
	return out

func _material(colour: Color, alpha: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(colour, alpha)
	material.emission_enabled = true
	material.emission = colour
	material.emission_energy_multiplier = 0.6
	if alpha < 1.0:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return material

## A see-through red box with a slightly darker edge frame, in the group `group`.
func _red_box(box: AABB, group: String) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = box.size + Vector3.ONE * 0.06
	var material := _material(Color(0.95, 0.12, 0.1), 0.42)
	## Drawn over the walls, so a box inside a room or a wall still shows.
	material.no_depth_test = true
	material.render_priority = 1
	mesh.material = material
	node.mesh = mesh
	node.add_to_group(group)
	add_child(node)
	node.global_position = box.get_center()
	return node

func _mark_highlight() -> void:
	if not is_inside_tree():
		return
	for old in get_tree().get_nodes_in_group("highlight_box"):
		old.free()
	var rooms := _rooms()
	var box := AABB()
	if highlight_step >= 0 and highlight_step < _steps.size() and (_steps[highlight_step][0] as Node3D).visible:
		box = _steps[highlight_step][3]
	elif highlight_room >= 0 and highlight_room < rooms.size():
		box = room_box(rooms[highlight_room])
	else:
		return
	var node := _red_box(box, "highlight_box")
	var material := _material(Color(1.0, 0.604, 0.235), 0.4) ## #ff9a3c, the orange of the exit pins and the editor frames
	material.no_depth_test = true
	material.render_priority = 1
	(node.mesh as BoxMesh).material = material

## How many highlight boxes are in the picture (a take's check reads it).
func highlights_shown() -> int:
	return get_tree().get_nodes_in_group("highlight_box").size() if is_inside_tree() else 0

const SLAB_DEPTH := 0.2 ## every room's floor is 0.2 m thick
const PIN_HEIGHT := 3.6 ## the exit pin's head stands 0.8 m over the walls (2.8 m)

func _mark_exits() -> void:
	for old in get_tree().get_nodes_in_group("exit_pin"):
		old.free()
	if not show_exits:
		return
	var material := _material(Color(1.0, 0.55, 0.1), 1.0)
	for room in _rooms():
		var exit := (room.get_node("Exit") as Node3D).global_transform
		var foot := exit.origin + Vector3(0.0, 0.02, 0.0)
		var disc := _part(CylinderMesh.new(), material, foot)
		(disc.mesh as CylinderMesh).top_radius = 0.45
		(disc.mesh as CylinderMesh).bottom_radius = 0.45
		(disc.mesh as CylinderMesh).height = 0.04
		## The disc sits under the door's lintel, out of sight of a camera above: the pole rises from it through the lintel to the ball.
		var pole := _part(CylinderMesh.new(), material, foot + Vector3(0.0, PIN_HEIGHT * 0.5, 0.0))
		(pole.mesh as CylinderMesh).top_radius = 0.06
		(pole.mesh as CylinderMesh).bottom_radius = 0.06
		(pole.mesh as CylinderMesh).height = PIN_HEIGHT
		var ball := _part(SphereMesh.new(), material, foot + Vector3(0.0, PIN_HEIGHT, 0.0))
		(ball.mesh as SphereMesh).radius = 0.3
		(ball.mesh as SphereMesh).height = 0.6
		## The arrow: a cone lying flat at the ball, its tip along the Exit's minus Z.
		var forward := -exit.basis.z.normalized()
		var arrow := _part(CylinderMesh.new(), material, foot + Vector3(0.0, PIN_HEIGHT, 0.0) + forward * 0.75)
		(arrow.mesh as CylinderMesh).top_radius = 0.0
		(arrow.mesh as CylinderMesh).bottom_radius = 0.28
		(arrow.mesh as CylinderMesh).height = 0.9
		arrow.basis = Basis(forward.cross(Vector3.UP).normalized(), forward, Vector3.UP).orthonormalized()

## How many ramp marks are in the picture (a take's check reads it).
func ramps_marked() -> int:
	return get_tree().get_nodes_in_group("ramp_mark").size() if is_inside_tree() else 0

func _mark_ramps() -> void:
	if not is_inside_tree():
		return
	for old in get_tree().get_nodes_in_group("ramp_mark"):
		old.free()
	if not show_ramps:
		return
	var material := StandardMaterial3D.new() ## lit, so each slope shows its own shade; drawn on top, since the ramp runs through the step corners
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.no_depth_test = true
	material.albedo_color = Color(0.15, 0.55, 1.0, 0.5)
	material.emission_enabled = true
	material.emission = Color(0.05, 0.2, 0.45)
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var marked := _rooms()
	if showcase: ## on the showcase only the rooms the "room" view frames (`focus_rooms`)
		var pieces := _showcase_rooms()
		marked = []
		for i in range(clampi(int(focus_rooms.x), 0, pieces.size() - 1), clampi(int(focus_rooms.y), 0, pieces.size() - 1) + 1):
			marked.append(pieces[i])
	for room in marked:
		var holder := room.get_node_or_null("Body/Shape") as CollisionShape3D
		if holder == null or not (holder.shape is ConcavePolygonShape3D):
			continue
		var faces := (holder.shape as ConcavePolygonShape3D).get_faces()
		var sloped := PackedVector3Array()
		for i in range(0, faces.size() - 2, 3):
			var normal := (faces[i + 1] - faces[i]).cross(faces[i + 2] - faces[i]).normalized()
			if absf(normal.y) > 0.3 and absf(normal.y) < 0.97: ## neither floor nor wall: a ramp
				sloped.append_array([faces[i], faces[i + 1], faces[i + 2]])
		if sloped.is_empty():
			continue
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = sloped
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var mark := MeshInstance3D.new()
		mark.mesh = mesh
		mark.material_override = material
		mark.add_to_group("ramp_mark")
		holder.add_child(mark)

func _part(mesh: PrimitiveMesh, material: Material, at: Vector3) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	mesh.material = material
	node.mesh = mesh
	node.add_to_group("exit_pin")
	add_child(node)
	node.global_position = at
	return node

func _mark_overlaps() -> void:
	for old in get_tree().get_nodes_in_group("overlap_box"):
		old.free()
	if not show_overlaps:
		return
	var rooms := _shown_rooms()
	for i in rooms.size():
		for j in range(i + 1, rooms.size()):
			var a := room_box(rooms[i]).grow(-0.05)
			var b := room_box(rooms[j]).grow(-0.05)
			if a.intersects(b):
				_red_box(a.intersection(b), "overlap_box")

## Rooms placed by the Short's generator without the check that sit inside another room (the Short's readout counts them).
func rooms_inside() -> int:
	var rooms := _shown_rooms()
	var count := 0
	for j in range(1, rooms.size()):
		for i in j:
			if room_box(rooms[j]).grow(-0.05).intersects(room_box(rooms[i]).grow(-0.05)):
				count += 1
				break
	return count

## How many steps of the reveal are in the picture so far (a take's check reads it).
func steps_shown() -> int:
	return _shown_steps

## The rooms in the picture: all of them, or during the reveal the ones shown so far.
func _shown_rooms() -> Array[Node3D]:
	var list: Array[Node3D] = []
	for room in _rooms():
		if room.visible:
			list.append(room)
	return list

## The reveal: the generator's steps (rooms, the rooms the check turned away and the rooms a step back freed) one after the other. A room a
## step back frees is not in the level any more: the reveal shows a copy of it until its step back.
func _show_reveal() -> void:
	for old in get_tree().get_nodes_in_group("reveal_box"):
		old.free()
	_steps.clear()
	_shown_steps = 0
	if reveal_seconds <= 0.0 or _generator == null or not is_node_ready():
		for room in _rooms():
			room.visible = true
		return
	var rooms := _rooms()
	var checked := _generator.has_method("overlaps")
	var tries: int = _generator.get("tries") if checked else 1
	var steps := replay(level_seed, weights, int(_generator.get("room_count")), tries, checked, not without_step_back)
	## Which placed steps stay in the level (the k-th of them is the generator's k-th room), and which step back frees the others.
	var stack := []
	var freed_by := {}
	for i in steps.size():
		if steps[i][3]:
			freed_by[stack.pop_back()] = i
		elif not steps[i][2]:
			stack.append(i)
	var scenes: Array = (load("res://generator.gd") as GDScript).get_script_constant_map()["ROOMS"]
	var standing := []
	for i in steps.size():
		var step: Array = steps[i]
		if step[2]:
			var ghost := _red_box(step[1], "reveal_box")
			ghost.visible = false
			_steps.append([ghost, "away", -1, step[1]])
		elif step[3]:
			_steps.append([standing.pop_back(), "freed", -1, step[1]])
		else:
			var node: Node3D
			if stack.has(i):
				node = rooms[stack.find(i)]
			else:
				node = (scenes[step[0]] as PackedScene).instantiate() as Node3D
				node.transform = step[4]
				node.add_to_group("reveal_box")
				add_child(node)
			node.visible = false
			standing.append(node)
			_steps.append([node, "room", freed_by.get(i, -1), step[1]])

func _step_reveal() -> void:
	var shown := 0
	var at := 0.0
	while shown < _steps.size() and at <= _revealed:
		at += reveal_seconds * (reject_steps if _steps[shown][1] == "away" else 1.0)
		if shown < _holds.size():
			at += _holds[shown]
		shown += 1
	if shown == _shown_steps:
		return
	_shown_steps = shown
	print("REVEAL steps=%d frame=%d" % [shown, Engine.get_frames_drawn()])
	for i in _steps.size():
		var node := _steps[i][0] as Node3D
		if _steps[i][1] == "away":
			node.visible = i == shown - 1
		elif _steps[i][1] == "room":
			node.visible = i < shown and (_steps[i][2] < 0 or _steps[i][2] >= shown)
	_mark_overlaps()
	_mark_highlight()

func _show_rooms() -> void:
	if _generator != null:
		_generator.visible = not showcase
	for old in get_tree().get_nodes_in_group("showcase"):
		old.free()
	if not showcase:
		return
	var x := -19.0
	for path in ["res://rooms/hall.tscn", "res://rooms/big_room.tscn", "res://rooms/corner_left.tscn", "res://rooms/corner_right.tscn",
			"res://rooms/stairwell_up.tscn", "res://rooms/stairwell_down.tscn"]:
		var room := (load(path) as PackedScene).instantiate() as Node3D
		room.add_to_group("showcase")
		var box := ((room.get_node("Mesh") as MeshInstance3D).mesh as Mesh).get_aabb()
		add_child(room)
		x -= box.position.x
		## Stairwell Down hangs one floor below its origin: lifted, it stands on the same ground as the others.
		room.position = Vector3(x, -box.position.y - SLAB_DEPTH, 5.0)
		x += box.end.x + 2.0

func _showcase_rooms() -> Array[Node3D]:
	var list: Array[Node3D] = []
	for child in get_children():
		if child.is_in_group("showcase"):
			list.append(child as Node3D)
	return list

## The whole level: the boxes of all its rooms. With `without_step_back` the boxes of the level the generator builds with the step back, so
## the level that ends early stands in the same picture as the whole one would (a compare of the two cuts both at the same frame).
func _bounds() -> AABB:
	if without_step_back and frame_as_step_back and _generator != null and _generator.has_method("overlaps"):
		var full := AABB()
		var kept := []
		for step: Array in replay(level_seed, weights, int(_generator.get("room_count")), int(_generator.get("tries")), true, true):
			if step[3]:
				kept.pop_back()
			elif not step[2]:
				kept.append(step[1])
		for i in kept.size():
			full = kept[i] if i == 0 else full.merge(kept[i])
		if not kept.is_empty():
			return full
	var rooms := _rooms()
	if rooms.is_empty():
		return AABB(Vector3.ZERO, Vector3.ONE)
	var box := room_box(rooms[0])
	for room in rooms:
		box = box.merge(room_box(room))
	return box

func _apply_view() -> void:
	if not is_node_ready():
		return
	_overview.set("fixed", view != "follow")
	if view == "walk":
		_head.current = true
		return
	_overview.current = true
	_drift = 0.0
	_orbit = 0.0
	if view == "showcase":
		## The six rooms stand from x -19 to 23.4 (`_show_rooms`), their doors at z 5.
		_look_centre = Vector3(2.2, 1.5, 0.0)
		_look_offset = Vector3(0.0, 17.0, 36.0)
	if view == "level" or view == "orbit" or view == "room":
		var box := _bounds() if view != "room" else _focus_bounds()
		_look_centre = box.get_center()
		var radius := box.size.length() * 0.5
		## The camera's fov is vertical; in a portrait picture (the Short) the narrower horizontal angle decides how far it stands.
		var size := get_viewport().get_visible_rect().size
		var half := tan(deg_to_rad(_overview.fov * 0.5)) * minf(1.0, size.x / maxf(size.y, 1.0))
		var distance := radius / half * (room_fill if view == "room" else level_fill)
		_look_offset = level_direction.normalized() * distance
	_place_drift()

## The rooms of `focus_rooms`, for the "room" view (with `showcase`: the six room types in their order, 4 is Stairwell Up).
func _focus_bounds() -> AABB:
	var rooms := _rooms() if not showcase else _showcase_rooms()
	if rooms.is_empty():
		return AABB(Vector3.ZERO, Vector3.ONE)
	var first := clampi(int(focus_rooms.x), 0, rooms.size() - 1)
	var last := clampi(int(focus_rooms.y), first, rooms.size() - 1)
	var box := room_box(rooms[first])
	for i in range(first, last + 1):
		box = box.merge(room_box(rooms[i]))
	return box

## The "level", "room", "orbit" and "showcase" cameras: the framed offset, turned by the drift or the orbit so far.
func _place_drift() -> void:
	if view != "level" and view != "showcase" and view != "orbit" and view != "room":
		return
	var angle := drift_speed * (_drift - 6.5)
	if view == "orbit":
		var t := _orbit * _orbit * (3.0 - 2.0 * _orbit)
		angle = deg_to_rad(orbit_degrees) * (t - 0.5)
	_overview.global_position = _look_centre + _look_offset.rotated(Vector3.UP, angle)
	_overview.look_at(_look_centre)

func _ready() -> void:
	_show_reveal()
	_apply_view()

func _physics_process(delta: float) -> void:
	if reveal_seconds > 0.0 and not _steps.is_empty():
		_revealed += delta
		_step_reveal()
	if view == "level" or view == "showcase" or view == "room":
		_drift += delta
		_place_drift()
	if view == "orbit":
		_orbit = minf(_orbit + delta / maxf(orbit_seconds, 0.1), 1.0)
		_place_drift()
