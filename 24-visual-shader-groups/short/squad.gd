extends Node2D
## The Short: six sprites with a shader of their own each, and one flash group in all six. Six arrows hit at
## once; every second volley the colour inside the group changes, in one place, and all six flash in the new one.

const COLORS: Array[Color] = [Color.WHITE, Color(1, 0.18039216, 0.18039216), Color(1, 0.8, 0.2)]
const VOLLEYS_PER_COLOR := 2
const PAUSE := 1.2 ## Seconds from a hit to the next arrows.
const FLIGHT := 0.3 ## Seconds an arrow flies.
const REACH := 340.0 ## Pixels an arrow flies.

var volleys := 0

var _constant: VisualShaderNodeColorConstant

@onready var _swatch: ColorRect = $Swatch


func _ready() -> void:
	var group: VisualShaderGroup = preload("res://flash_group.tres")
	for id in group.get_node_list():
		if group.get_node(id) is VisualShaderNodeColorConstant:
			_constant = group.get_node(id)
	_set_color(COLORS[0])
	for arrow: Sprite2D in $Arrows.get_children():
		arrow.set_meta("end", arrow.position)
		arrow.hide()
	var beat := create_tween().set_loops()
	beat.tween_interval(PAUSE)
	beat.tween_callback(_shoot)
	beat.tween_interval(FLIGHT)
	beat.tween_callback(_hit_all)


func _shoot() -> void:
	_set_color(COLORS[floori(volleys / float(VOLLEYS_PER_COLOR)) % COLORS.size()])
	for arrow: Sprite2D in $Arrows.get_children():
		var end: Vector2 = arrow.get_meta("end")
		var flight := arrow.create_tween()
		arrow.show()
		flight.tween_property(arrow, "position", end, FLIGHT).from(end - Vector2.UP.rotated(arrow.rotation) * REACH)
		flight.tween_callback(arrow.hide)


func _hit_all() -> void:
	for sprite in $Squad.get_children():
		sprite.get_node("HitFlash").hit()
	volleys += 1


## The one change: the colour constant inside the group file. All six shaders are built with it again.
func _set_color(color: Color) -> void:
	_constant.constant = color
	_swatch.color = color
