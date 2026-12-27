extends CharacterBody2D

@export var speed := 120.0

func _ready() -> void:
	$Health.died.connect(get_tree().reload_current_scene)

func _physics_process(_delta: float) -> void:
	velocity = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down") * speed
	move_and_slide()
