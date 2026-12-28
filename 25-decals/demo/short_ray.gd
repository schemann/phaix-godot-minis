extends "res://short/short.gd"
## The Short's walk with its helpers drawn: the ray that looks for the ground, and the box of the decal that was set down
## last, with the arrow of its up axis (the surface normal). Half speed, so both can be followed.

const SLOW := 0.5
const PRINT_SIZE := Vector3(0.42, 0.4, 0.74) ## the size of short/boot_print.tscn
const BAR := 0.022

var _ray := Node3D.new()
var _box := Node3D.new()
var _paint := StandardMaterial3D.new()


func _ready() -> void:
	_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_paint.albedo_color = Color(1.0, 0.92, 0.25)
	add_child(_ray)
	add_child(_box)
	super()


func _physics_process(delta: float) -> void:
	super(delta * SLOW)


func _aim() -> void:
	super()
	_clear(_ray)
	_bar(_ray, Vector3(0.0, 0.9, 0.0), Vector3(BAR, 1.8, BAR))
	_bar(_ray, Vector3.ZERO, Vector3(0.14, 0.03, 0.14))
	_ray.position = _to


func _leave_print(point: Vector3, normal: Vector3) -> void:
	super(point, normal)
	_clear(_box)
	var half := PRINT_SIZE / 2.0
	for a in [-1.0, 1.0]:
		for b in [-1.0, 1.0]:
			_bar(_box, Vector3(0.0, a * half.y, b * half.z), Vector3(PRINT_SIZE.x, BAR, BAR))
			_bar(_box, Vector3(a * half.x, 0.0, b * half.z), Vector3(BAR, PRINT_SIZE.y, BAR))
			_bar(_box, Vector3(a * half.x, b * half.y, 0.0), Vector3(BAR, BAR, PRINT_SIZE.z))
	_bar(_box, Vector3(0.0, 0.42, 0.0), Vector3(BAR, 0.45, BAR))
	_bar(_box, Vector3(0.0, 0.68, 0.0), Vector3(0.09, 0.09, 0.09))
	_box.position = point
	_box.basis = Basis(Quaternion(Vector3.UP, normal))


func _bar(holder: Node3D, at: Vector3, size: Vector3) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = _paint
	var bar := MeshInstance3D.new()
	bar.mesh = mesh
	bar.layers = 2 # the paint leaves layer 2 alone
	bar.position = at
	holder.add_child(bar)


func _clear(holder: Node3D) -> void:
	for child in holder.get_children():
		child.queue_free()
