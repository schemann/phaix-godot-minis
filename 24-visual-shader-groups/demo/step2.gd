extends "res://arrows.gd"
## The sprites as they are after the second step of the video: both shaders use the group, and its colour is
## still white. The colour is changed while the scene runs, nothing is written to flash_group.tres.


func _ready() -> void:
	super()
	var group: VisualShaderGroup = preload("res://flash_group.tres")
	for id: int in group.get_node_list():
		if group.get_node(id) is VisualShaderNodeColorConstant:
			(group.get_node(id) as VisualShaderNodeColorConstant).constant = Color.WHITE
