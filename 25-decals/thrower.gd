extends Node3D
## Throws a ball of paint at the next target every `interval` seconds, so there is always a fresh splat to look at.

const BALL: PackedScene = preload("res://paint_ball.tscn")
const COLORS: Array[Color] = [Color("ff2e88"), Color("19c3ff"), Color("ffd21f")]
const FLIGHT := 0.7 ## seconds from the throw to the hit

@export var from := Vector3(3.6, 2.3, 2.4) ## where the balls start
@export var interval := 1.5 ## seconds between two throws

var thrown := 0
var _wait := 0.3

@onready var targets: Node3D = $Targets


func _physics_process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait += interval
	var target: Marker3D = targets.get_child(thrown % targets.get_child_count())
	var ball: PaintBall = BALL.instantiate()
	ball.position = from
	ball.velocity = (target.position - from) / FLIGHT - PaintBall.GRAVITY * FLIGHT / 2.0
	ball.color = COLORS[thrown % COLORS.size()]
	add_child(ball)
	thrown += 1
