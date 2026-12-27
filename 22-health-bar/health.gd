class_name Health
extends Node
## The health of whatever this node is a child of. It only holds the number and says when it changes.

signal changed(health: int)
signal died

@export var max_health := 100

@onready var health := max_health:
	set(value):
		value = clampi(value, 0, max_health)
		if value == health:
			return
		health = value
		changed.emit(health)
		if health == 0:
			died.emit()

func take_damage(amount: int) -> void:
	health -= amount

func heal(amount: int) -> void:
	health += amount
