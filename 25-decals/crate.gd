extends MeshInstance3D
## The crate slides back and forth through the paint. It has no collision: the balls hit the floor behind it.

@export var reach := 1.15 ## how far it goes to each side
@export var period := 7.5 ## seconds there and back

var _time := 0.0

@onready var _middle := position.x


func _physics_process(delta: float) -> void:
	_time += delta
	position.x = _middle - reach * cos(TAU * _time / period)
