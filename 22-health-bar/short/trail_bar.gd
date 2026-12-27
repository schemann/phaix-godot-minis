extends ProgressBar
## The Short's trick: a lighter bar behind the health bar. After a hit it waits, then follows, so the lost part stays in view for a moment.
## Another hit restarts the wait. Healing moves it at once, together with the bar in front.

@export var source: Health

var _health := 0
var _tween: Tween

func _ready() -> void:
	max_value = source.max_health
	value = source.health
	_health = source.health
	source.changed.connect(_on_health_changed)

func _on_health_changed(health: int) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	var follow := _tween.tween_property(self, "value", health, 0.2)
	if health < _health:
		follow.set_delay(0.4)
	_health = health
