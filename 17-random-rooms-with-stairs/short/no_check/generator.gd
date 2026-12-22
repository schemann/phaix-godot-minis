extends Node3D
## Not part of the lesson: the Short's common mistake. The lesson's generator without the overlap check: every room goes to the last exit,
## whatever is already there.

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

var rng := RandomNumberGenerator.new()


func _ready() -> void:
	rng.seed = level_seed
	var exit := Transform3D.IDENTITY
	for i in room_count:
		var room := pick_room(exit)
		add_child(room)
		exit = exit * room.get_node("Exit").transform


func pick_room(exit: Transform3D) -> Node3D:
	var room: Node3D = ROOMS[rng.rand_weighted(weights)].instantiate()
	room.transform = exit
	return room
