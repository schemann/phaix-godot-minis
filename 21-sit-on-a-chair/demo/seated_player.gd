extends "res://player.gd"
## For the video only: the player is already on `start_seat` when the scene starts, so the take opens with him seated.

@export var start_seat: Seat


func _ready() -> void:
	if start_seat == null:
		return
	seat = start_seat
	seat.sitter = self
	shape.disabled = true
	global_position = seat.global_position
	figure.global_rotation.y = seat.global_rotation.y
	animation.play("sit/Sit")
