extends "res://demo/seated_player.gd"
## For the video only: what two lines of player.gd prevent. `keep_capsule` leaves the collision shape on while he sits; `physics`, set by
## the take, then runs move_and_slide() on the seated player, as walk() would if it were still called.

@export var keep_capsule := false
var physics := false


func _ready() -> void:
	super()
	if keep_capsule:
		shape.disabled = false


func _physics_process(delta: float) -> void:
	if physics and seat != null and not moving:
		velocity += get_gravity() * delta
		move_and_slide()
		prompt.text = ""
		return
	super(delta)
