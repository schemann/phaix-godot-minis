extends "res://demo/seated_player.gd"
## For the Short only: the first try. E puts the player in front of the seat, whatever stands there, and the walking code moves the body
## only while a key is held, so nothing pushes him out again. The project's player does neither.


func walk(delta: float) -> void:
	if Input.get_vector("move_left", "move_right", "move_forward", "move_back") != Vector2.ZERO:
		super(delta)
	else:
		animation.play("idle/Idle", 0.2)


func stand_up() -> void:
	moving = true
	animation.play("idle/Idle", SIT_TIME)
	await slide_to(seat.front())
	await walk_to(seat.get_node("StandSpots/Front").global_position)
	shape.set_deferred("disabled", false)
	seat.sitter = null
	seat = null
	moving = false


func show_prompt() -> void:
	super()
	if seat and not moving:
		prompt.text = "E  stand up" # it never asks whether that place is free
