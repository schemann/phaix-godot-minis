extends Node3D
## The Short: a walker steps into a puddle of paint and leaves prints up the stairs. Every print is a Decal, set down
## where a boot lands and turned to the surface under it. The walker is on visual layer 2, which the paint leaves out.

const PRINT: PackedScene = preload("res://short/boot_print.tscn")
const COLORS: Array[Color] = [Color("ff2e88"), Color("19c3ff"), Color("ffd21f")]
const START := 2.9 ## where the walk begins, on the floor
const STRIDE := 0.6 ## metres each boot lands ahead of the other one
const STEPS := 10
const SIDE := 0.2 ## metres each boot is off the middle
const STEP_TIME := 0.42 ## seconds one boot is in the air
const LIFT := 0.45 ## metres a boot rises on its way
const HIPS := 0.78 ## metres from the ground to the middle of the body
const WEAR := 0.07 ## how much paint each print takes off the boot
const REST := 0.9 ## seconds at the top before the next walk

var walks := 0
var steps := 0
var paint := 0.0 ## 0 is a clean boot, 1 is fresh from the puddle

var _time := 0.0
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _normal := Vector3.UP
var _prints: Array[Decal] = []

@onready var _boots: Array[Node3D] = [$LeftBoot, $RightBoot]
@onready var _body: Node3D = $Body
@onready var _puddle: Decal = $Puddle


func _ready() -> void:
	_restart()


func _physics_process(delta: float) -> void:
	_time += delta
	if steps >= STEPS:
		if _time >= REST:
			walks += 1
			_restart()
		return
	if steps == 0 and _time <= delta:
		_aim()
	var t := minf(_time / STEP_TIME, 1.0)
	_boots[steps % 2].position = _from.lerp(_to, t) + Vector3.UP * (sin(t * PI) * LIFT)
	_body.position = _body.position.lerp(_hips(), 1.0 - exp(-10.0 * delta))
	if t >= 1.0:
		_land()


## The next boot leaves where it stands for a point one stride further on, on whatever is there.
func _aim() -> void:
	var side := -SIDE if steps % 2 == 0 else SIDE
	var ground := _ground(side, START - STRIDE * (steps + 1))
	_from = _boots[steps % 2].position
	_to = ground["position"]
	_normal = ground["normal"]


func _land() -> void:
	if Vector2(_to.x - _puddle.position.x, _to.z - _puddle.position.z).length() < _puddle.size.x * 0.45:
		paint = 1.0
	elif paint > 0.0:
		_leave_print(_to, _normal)
		paint = maxf(paint - WEAR, 0.0)
	steps += 1
	_time = 0.0
	if steps < STEPS:
		_aim()


func _leave_print(point: Vector3, normal: Vector3) -> void:
	var mark: Decal = PRINT.instantiate()
	add_child(mark)
	mark.position = point
	mark.basis = Basis(Quaternion(Vector3.UP, normal))
	mark.modulate = Color(_puddle.modulate, paint)
	_prints.append(mark)


func _restart() -> void:
	for mark in _prints:
		var fade := mark.create_tween()
		fade.tween_property(mark, "modulate:a", 0.0, 0.6)
		fade.tween_callback(mark.queue_free)
	_prints.clear()
	steps = 0
	paint = 0.0
	_time = 0.0
	_puddle.modulate = COLORS[walks % COLORS.size()]
	for i in _boots.size():
		_boots[i].position = Vector3(-SIDE if i == 0 else SIDE, 0.0, START)
	_body.position = _hips()


func _hips() -> Vector3:
	return (_boots[0].position + _boots[1].position) / 2.0 + Vector3.UP * HIPS


## Where a ray from above meets the floor or a step, and which way that surface faces.
func _ground(x: float, z: float) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(Vector3(x, 5.0, z), Vector3(x, -1.0, z))
	return get_world_3d().direct_space_state.intersect_ray(query)
