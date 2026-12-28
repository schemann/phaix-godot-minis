class_name PaintBall
extends MeshInstance3D
## A ball of paint: it flies on an arc and leaves a splat where it hits something.

const SPLAT: PackedScene = preload("res://paint_splat.tscn")
const GRAVITY := Vector3(0.0, -9.8, 0.0)

var velocity := Vector3.ZERO
var color := Color.WHITE


func _ready() -> void:
	var paint := StandardMaterial3D.new()
	paint.albedo_color = color
	material_override = paint


func _physics_process(delta: float) -> void:
	var next := global_position + velocity * delta + GRAVITY * (delta * delta / 2.0)
	velocity += GRAVITY * delta
	var query := PhysicsRayQueryParameters3D.create(global_position, next)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		global_position = next
		return
	splat(hit["position"], hit["normal"])
	queue_free()


func splat(point: Vector3, normal: Vector3) -> void:
	var decal: Decal = SPLAT.instantiate()
	add_sibling(decal)
	decal.global_position = point
	decal.global_basis = Basis(Quaternion(Vector3.UP, normal))
	decal.rotate_object_local(Vector3.UP, randf() * TAU)
	decal.modulate = color
	var fade := decal.create_tween()
	fade.tween_property(decal, "modulate:a", 0.0, 1.0).set_delay(2.5)
	fade.tween_callback(decal.queue_free)
