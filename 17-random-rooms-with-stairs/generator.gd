extends Node3D

const ROOMS: Array[PackedScene] = [
	preload("res://rooms/hall.tscn"),
	preload("res://rooms/big_room.tscn"),
	preload("res://rooms/corner_left.tscn"),
	preload("res://rooms/corner_right.tscn"),
	preload("res://rooms/stairwell_up.tscn"),
	preload("res://rooms/stairwell_down.tscn"),
]

## How often each room comes, in the order of ROOMS.
@export var weights: PackedFloat32Array = [3.0, 2.0, 2.0, 2.0, 1.0, 1.0]
@export var level_seed := 3
@export var room_count := 12
@export var tries := 10
## How many picks the level gets at most, steps back included, so it always ends.
@export var max_picks := 100

var rng := RandomNumberGenerator.new()
var boxes: Array[AABB] = []


func _ready() -> void:
	rng.seed = level_seed
	var exits: Array[Transform3D] = [Transform3D.IDENTITY]
	for i in max_picks:
		if get_child_count() == room_count:
			return
		var room := pick_room(exits.back())
		if room != null:
			add_child(room)
			exits.append(exits.back() * room.get_node("Exit").transform)
		else:
			## Nothing fits: step back, free the last room and pick again at the exit before it.
			get_child(-1).free()
			boxes.pop_back()
			exits.pop_back()


func pick_room(exit: Transform3D) -> Node3D:
	for i in tries:
		var room: Node3D = ROOMS[rng.rand_weighted(weights)].instantiate()
		room.transform = exit
		var box: AABB = exit * room.get_node("Mesh").mesh.get_aabb().grow(-0.05)
		if not overlaps(box):
			boxes.append(box)
			return room
		room.free()
	return null


func overlaps(box: AABB) -> bool:
	for other in boxes:
		if box.intersects(other):
			return true
	return false
