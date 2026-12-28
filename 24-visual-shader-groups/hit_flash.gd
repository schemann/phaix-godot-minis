extends Node
## One call to hit() flashes the sprite this node sits on, once: the shader's `flash` is set to 1 and tweened back to 0.


func hit() -> void:
	var sprite: CanvasItem = get_parent()
	var flash: ShaderMaterial = sprite.material
	flash.set_shader_parameter("flash", 1.0) # a material that never stored the value has nothing to tween yet
	create_tween().tween_property(flash, "shader_parameter/flash", 0.0, 0.4)
