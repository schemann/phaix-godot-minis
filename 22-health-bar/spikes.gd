extends Area2D
## Floor spikes: whoever stands on them while they are all the way out loses health, once each time they come up.

const OUT := 3 ## The animation frame with the spikes all the way out.

@export var damage := 25

var _stung: Array[Node2D] = []

@onready var _picture: AnimatedSprite2D = $AnimatedSprite2D

func _physics_process(_delta: float) -> void:
	if _picture.frame != OUT:
		_stung.clear()
		return
	for body: Node2D in get_overlapping_bodies():
		if body not in _stung and body.has_node("Health"):
			_stung.append(body)
			body.get_node("Health").take_damage(damage)
