extends ProgressBar
## Shows one Health node. It reads it once and then only listens.

@export var source: Health

var _tween: Tween

func _ready() -> void:
	if not source.is_node_ready():
		await source.ready # the Health node has no value before it is ready
	max_value = source.max_health
	value = source.health
	source.changed.connect(_on_health_changed)

func _on_health_changed(health: int) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "value", health, 0.2)
