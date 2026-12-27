extends Node3D
## Not part of the lesson: somebody who already sits when the game starts, so one seat of the sofa is taken.

@export var seat: Seat
@export var skin: Material


func _ready() -> void:
	($Model.find_child("characterMedium") as MeshInstance3D).material_override = skin
	seat.sitter = self
	global_transform = seat.global_transform
	($AnimationPlayer as AnimationPlayer).play("sit/Sit")
