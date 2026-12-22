extends SceneTree
## Not part of the lesson: builds the six room scenes of this folder. Each room is made of CSG boxes (and CSG polygons for the flights of a
## stairwell), then baked into a plain mesh and a collision shape, as the CSG docs advise: CSG nodes have a significant CPU cost, a baked mesh
## does not. Run it from the project folder:
##   godot --headless --path . -s rooms/build_rooms.gd
## It writes rooms/<name>.tscn (with its Exit marker), the baked rooms/<name>_mesh.res and rooms/<name>_shape.res, the materials in
## rooms/materials/, and, with `-- --start`, the same rooms without the Exit marker into docs/film-start/rooms/ (the project as the video starts).
##
## Every room starts at its origin: the middle of its entrance door, on its floor. It runs along minus Z, forward in Godot. Its Exit marker sits
## in the middle of its exit door, on that door's floor, turned the way the next room runs (the Exit's minus Z).
## One floor is 3 m: the walls stand 2.8 m above a floor and the floor is 0.2 m thick, so a room on the floor above sits right on the walls
## below, and the two boxes only touch.

const WALL := 0.2 ## wall thickness
const SLAB := 0.2 ## floor thickness
const FLOOR := 3.0 ## one floor: a stairwell climbs or drops this much
const WALLS := FLOOR - SLAB ## how high the walls stand above their floor
const DOOR := Vector2(1.6, 2.4) ## width and height of every door
const STEP_RISE := 0.25
const STEP_RUN := 0.5

## The stairwell, inside: x from -1 to 3 (the door at x 0 opens onto the first flight), z from -0.2 to -6.2. Behind the door a strip of 1.5 m
## (under the gallery), then the first flight of 6 steps along minus Z on x -1 to 0.95, the landing of 1.5 m across the back, the second flight
## back along plus Z on x 1.05 to 3, and the gallery over the strip, one floor up, with the exit door right above the entrance.
const WELL_X := Vector2(-1.0, 3.0)
const WELL_DEPTH := 6.4 ## outside, from the front wall's outer face to the back wall's
const WELL_STRIP := 1.5
const WELL_LANDING := 1.5
const SPLIT := 1.0 ## the wall between the two flights, 0.1 m thick
const RAIL := 1.0 ## how high the dividing wall and the gallery's parapet stand above the gallery

## name: [kind, inside width, outside length, colour, scene root name, exit position, exit turn about Y in degrees, floor offset]
const ROOMS := {
	"hall": ["box", 4.0, 8.0, Color(0.42, 0.62, 0.86), "Hall", Vector3(0, 0, -8), 0.0, 0.0],
	"big_room": ["box", 8.0, 10.0, Color(0.93, 0.76, 0.46), "BigRoom", Vector3(0, 0, -10), 0.0, 0.0],
	"corner_left": ["box", 5.0, 5.4, Color(0.66, 0.55, 0.86), "CornerLeft", Vector3(-2.7, 0, -2.7), 90.0, 0.0],
	"corner_right": ["box", 5.0, 5.4, Color(0.38, 0.76, 0.72), "CornerRight", Vector3(2.7, 0, -2.7), -90.0, 0.0],
	"stairwell_up": ["well", 4.0, WELL_DEPTH, Color(0.5, 0.8, 0.46), "StairwellUp", Vector3(0, FLOOR, 0), 180.0, 0.0],
	"stairwell_down": ["well", 4.0, WELL_DEPTH, Color(0.92, 0.52, 0.42), "StairwellDown", Vector3(0, -FLOOR, 0), 180.0, -FLOOR],
}

func _init() -> void:
	var start_copy := "--start" in OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute("res://rooms/materials")
	var grid := load("res://grid.png") as Texture2D
	var door := _material("door", Color(0.97, 0.97, 0.95), null)
	for name: String in ROOMS:
		var spec: Array = ROOMS[name]
		var inside := _material(name, spec[3], grid)
		var shell := _material(name + "_shell", (spec[3] as Color).lerp(Color(0.55, 0.55, 0.55), 0.35), null)
		var mesh := await _bake(spec, shell, door, inside, false) as ArrayMesh
		var shape := await _bake(spec, shell, door, inside, true) as ConcavePolygonShape3D
		ResourceSaver.save(mesh, "res://rooms/%s_mesh.res" % name)
		ResourceSaver.save(shape, "res://rooms/%s_shape.res" % name)
		mesh = load("res://rooms/%s_mesh.res" % name)
		shape = load("res://rooms/%s_shape.res" % name)
		_save_scene(spec, mesh, shape, true, "res://rooms/%s.tscn" % name)
		if start_copy:
			DirAccess.make_dir_recursive_absolute("res://docs/film-start/rooms")
			_save_scene(spec, mesh, shape, false, "res://docs/film-start/rooms/%s.tscn" % name)
		print("built %s: %d surfaces, %d collision faces, aabb %s" % [name, mesh.get_surface_count(), shape.get_faces().size() / 3, mesh.get_aabb()])
	quit(0)

func _material(name: String, colour: Color, grid: Texture2D) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = colour
	m.roughness = 0.9
	if grid != null:
		m.albedo_texture = grid
		m.uv1_triplanar = true
		m.uv1_scale = Vector3(0.5, 0.5, 0.5) ## the texture repeats every 2 m, so one grid cell is 1 m
	var path := "res://rooms/materials/%s.tres" % name
	ResourceSaver.save(m, path)
	return load(path) as StandardMaterial3D

## Builds one room in CSG and bakes it: the picture (steps as steps) or the collision (a ramp under each flight, so a character body walks up
## and down without catching on each step).
func _bake(spec: Array, shell: Material, door: Material, inside: Material, collision: bool) -> Resource:
	## A combiner at the room's origin is the CSG root, so the baked mesh and shape are in the room's own space. Its children are applied in
	## order: the outer block, the inside taken out, flights, walls and pillars added, the two doors taken out.
	var combiner := CSGCombiner3D.new()
	root.add_child(combiner)
	if spec[0] == "box":
		_box_room(combiner, spec, shell, door, inside)
	else:
		_stairwell(combiner, spec, shell, door, inside, collision)
	await process_frame
	await process_frame
	var baked: Resource = combiner.bake_collision_shape() if collision else combiner.bake_static_mesh()
	combiner.queue_free()
	await process_frame
	return baked

## A room with four walls and an open top: the entrance door in the wall at z 0, the exit door where the Exit marker sits (the far wall, or a
## side wall for a corner).
func _box_room(parent: CSGShape3D, spec: Array, shell: Material, door: Material, inside: Material) -> void:
	var width: float = spec[1]
	var length: float = spec[2]
	_add_box(parent, Vector3(-width * 0.5 - WALL, -SLAB, -length), Vector3(width * 0.5 + WALL, WALLS, 0.0), shell, CSGShape3D.OPERATION_UNION)
	_add_box(parent, Vector3(-width * 0.5, 0.0, -length + WALL), Vector3(width * 0.5, WALLS + 1.0, -WALL), inside, CSGShape3D.OPERATION_SUBTRACTION)
	if spec[4] == "BigRoom":
		for x: float in [-2.0, 2.0]:
			for z: float in [-3.5, -6.5]:
				_add_box(parent, Vector3(x - 0.3, 0.0, z - 0.3), Vector3(x + 0.3, WALLS, z + 0.3), shell, CSGShape3D.OPERATION_UNION)
	_add_door(parent, Vector3.ZERO, 0.0, door)
	_add_door(parent, spec[5], spec[6], door)

## The stairwell: two floors high, entered through the door at z 0 on its lower floor (Stairwell Up) or its upper floor (Stairwell Down), left
## through the door right above or below it in the same wall. `offset` moves the whole shaft down one floor for Stairwell Down, so its origin is
## at the upper door; the shaft is the same.
func _stairwell(parent: CSGShape3D, spec: Array, shell: Material, door: Material, inside: Material, collision: bool) -> void:
	var b: float = spec[7]
	var strip_end := WALL + WELL_STRIP ## 1.7: where the first flight starts and the gallery ends (along minus Z)
	var flight_end := strip_end + 6.0 * STEP_RUN ## 4.7: where the flights meet the landing
	var back := WELL_DEPTH - WALL ## 6.2: the inside face of the back wall
	_add_box(parent, Vector3(WELL_X.x - WALL, b - SLAB, -WELL_DEPTH), Vector3(WELL_X.y + WALL, b + FLOOR + WALLS, 0.0), shell, CSGShape3D.OPERATION_UNION)
	_add_box(parent, Vector3(WELL_X.x, b, -back), Vector3(WELL_X.y, b + 2.0 * FLOOR + 1.0, -WALL), inside, CSGShape3D.OPERATION_SUBTRACTION)
	## The first flight climbs from the strip to the landing, the second from the landing back to the gallery. Solid down to the floor.
	var first := PackedVector2Array([Vector2(strip_end, 0.0)])
	var second := PackedVector2Array([Vector2(strip_end, 0.0)])
	if collision:
		first.append_array([Vector2(flight_end, FLOOR * 0.5), Vector2(flight_end, 0.0)])
		second.append_array([Vector2(strip_end, FLOOR), Vector2(flight_end, FLOOR * 0.5), Vector2(flight_end, 0.0)])
	else:
		for k in 6:
			first.append(Vector2(strip_end + STEP_RUN * k, STEP_RISE * (k + 1)))
			first.append(Vector2(strip_end + STEP_RUN * (k + 1), STEP_RISE * (k + 1)))
		first.append(Vector2(flight_end, 0.0))
		for k in 6:
			second.append(Vector2(strip_end + STEP_RUN * k, FLOOR - STEP_RISE * k))
			second.append(Vector2(strip_end + STEP_RUN * (k + 1), FLOOR - STEP_RISE * k))
		second.append(Vector2(flight_end, 0.0))
	_add_profile(parent, first, Vector2(WELL_X.x, SPLIT - 0.05), b, inside)
	_add_profile(parent, second, Vector2(SPLIT + 0.05, WELL_X.y), b, inside)
	## The landing across the back, the wall between the flights, the gallery over the strip with a parapet over the first flight.
	_add_box(parent, Vector3(WELL_X.x, b, -back), Vector3(WELL_X.y, b + FLOOR * 0.5, -flight_end), inside, CSGShape3D.OPERATION_UNION)
	_add_box(parent, Vector3(SPLIT - 0.05, b, -flight_end), Vector3(SPLIT + 0.05, b + FLOOR + RAIL, -strip_end), inside, CSGShape3D.OPERATION_UNION)
	_add_box(parent, Vector3(WELL_X.x, b + FLOOR - SLAB, -strip_end), Vector3(WELL_X.y, b + FLOOR, -WALL), inside, CSGShape3D.OPERATION_UNION)
	_add_box(parent, Vector3(WELL_X.x, b + FLOOR, -strip_end), Vector3(SPLIT - 0.05, b + FLOOR + RAIL, -strip_end + 0.1), inside, CSGShape3D.OPERATION_UNION)
	_add_door(parent, Vector3(0.0, b, 0.0), 0.0, door)
	_add_door(parent, Vector3(0.0, b + FLOOR, 0.0), 0.0, door)

## A box from corner `low` to corner `high`.
func _add_box(parent: CSGShape3D, low: Vector3, high: Vector3, mat: Material, op: CSGShape3D.Operation) -> CSGBox3D:
	var box := CSGBox3D.new()
	box.size = high - low
	box.position = (low + high) * 0.5
	box.material = mat
	box.operation = op
	parent.add_child(box)
	return box

## A door hole through a wall: its middle bottom at `at`, turned like the marker of that door.
func _add_door(parent: CSGShape3D, at: Vector3, turn: float, mat: Material) -> void:
	var box := CSGBox3D.new()
	box.size = Vector3(DOOR.x, DOOR.y, 2.0 * WALL + 0.02)
	box.position = at + Vector3(0.0, DOOR.y * 0.5, 0.0)
	box.rotation_degrees = Vector3(0.0, turn, 0.0)
	box.material = mat
	box.operation = CSGShape3D.OPERATION_SUBTRACTION
	parent.add_child(box)

## A side profile (X along the room, that is along minus Z; Y up from `base`) extruded across the room from x `across.x` to `across.y`.
## Turned a quarter about Y, the profile's X runs along minus Z and the extrusion along minus X.
func _add_profile(parent: CSGShape3D, profile: PackedVector2Array, across: Vector2, base: float, mat: Material) -> void:
	var shape := CSGPolygon3D.new()
	shape.polygon = profile
	shape.mode = CSGPolygon3D.MODE_DEPTH
	shape.depth = across.y - across.x
	shape.material = mat
	shape.operation = CSGShape3D.OPERATION_UNION
	shape.rotation = Vector3(0.0, PI * 0.5, 0.0)
	shape.position = Vector3(across.y, base, 0.0)
	parent.add_child(shape)

func _save_scene(spec: Array, mesh: ArrayMesh, shape: ConcavePolygonShape3D, with_exit: bool, path: String) -> void:
	var room := Node3D.new()
	room.name = spec[4]
	var mesh_node := MeshInstance3D.new()
	mesh_node.name = "Mesh"
	mesh_node.mesh = mesh
	room.add_child(mesh_node)
	mesh_node.owner = room
	var body := StaticBody3D.new()
	body.name = "Body"
	room.add_child(body)
	body.owner = room
	var shape_node := CollisionShape3D.new()
	shape_node.name = "Shape"
	shape_node.shape = shape
	body.add_child(shape_node)
	shape_node.owner = room
	if with_exit:
		var exit := Marker3D.new()
		exit.name = "Exit"
		exit.position = spec[5]
		exit.rotation_degrees = Vector3(0.0, spec[6], 0.0)
		room.add_child(exit)
		exit.owner = room
	var packed := PackedScene.new()
	packed.pack(room)
	ResourceSaver.save(packed, path)
	room.free()
