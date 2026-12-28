extends Node2D
## Shoots an arrow at the knight and at the slug in turn and tells the one it reaches that it is hit.
## This is only the reason for the hits in the picture, the lesson is the flash.

const PAUSE := 0.9 ## Seconds from a hit to the next arrow.
const FLIGHT := 0.3 ## Seconds an arrow flies.
const REACH := 340.0 ## Pixels an arrow flies, so that it starts outside the picture.


func _ready() -> void:
	var volley := create_tween().set_loops()
	for shot: Array in [[$ArrowLeft, $Knight], [$ArrowRight, $Slug]]:
		var arrow: Sprite2D = shot[0]
		var target: Node = shot[1]
		var end := arrow.position
		var start := end - Vector2.UP.rotated(arrow.rotation) * REACH # the pack's arrow points up
		arrow.hide()
		volley.tween_interval(PAUSE)
		volley.tween_callback(arrow.show)
		volley.tween_property(arrow, "position", end, FLIGHT).from(start)
		volley.tween_callback(arrow.hide)
		volley.tween_callback(_hit.bind(target))


func _hit(target: Node) -> void:
	target.get_node("HitFlash").hit()
