extends Area2D
## A red flask: heals whoever walks into it and is hurt, and is gone. At full health it stays.

@export var amount := 50

func _ready() -> void:
	body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node2D) -> void:
	var health := body.get_node_or_null("Health")
	if health == null or health.health == health.max_health:
		return
	health.heal(amount)
	queue_free()
