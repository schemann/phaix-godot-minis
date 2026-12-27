extends CharacterBody2D
## Walks to and fro: `distance` to the right of where he starts, and back.

@export var speed := 50.0
@export var distance := 384.0

var _direction := 1.0

@onready var _start := position.x

func _ready() -> void:
	$Health.died.connect(queue_free)

func _physics_process(_delta: float) -> void:
	if position.x > _start + distance:
		_direction = -1.0
	elif position.x < _start:
		_direction = 1.0
	velocity = Vector2(_direction * speed, 0.0)
	move_and_slide()
