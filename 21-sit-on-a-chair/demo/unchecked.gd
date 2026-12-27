extends Node3D
## For the video only: gives the chair the seat without its two checks.


func _ready() -> void:
	$Chair/Seat.set_script(preload("res://demo/unchecked_seat.gd"))
