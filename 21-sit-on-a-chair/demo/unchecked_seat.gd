extends "res://seat.gd"
## For the video only: a seat that asks nothing but whether it is free, without the check behind it and without the wall check.


func can_sit_from(_place: Vector3, _body: CharacterBody3D) -> bool:
	return sitter == null
