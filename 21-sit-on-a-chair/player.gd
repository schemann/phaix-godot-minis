extends CharacterBody3D
## Walks with WASD or the arrow keys. E sits down on the nearest free seat, E again stands up.

const SPEED := 1.5 ## metres a second
const TURN_TIME := 0.2 ## seconds to turn our back to a seat
const SIT_TIME := 0.4 ## seconds to sit down, and to rise

var seat: Seat = null ## the seat we sit on, null while we walk
var moving := false ## true while we sit down or stand up

@onready var shape: CollisionShape3D = $CollisionShape3D
@onready var figure: Node3D = $Figure
@onready var animation: AnimationPlayer = $Figure/AnimationPlayer
@onready var reach: Area3D = $Reach
@onready var prompt: Label3D = $Prompt


func _physics_process(delta: float) -> void:
	if moving:
		return # sit_down() or stand_up() carries us: no walking, no E
	if seat == null:
		walk(delta)
	if Input.is_action_just_pressed("interact"):
		if seat == null:
			sit_down()
		else:
			stand_up()
	show_prompt()


func walk(delta: float) -> void:
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	velocity.x = input.x * SPEED
	velocity.z = input.y * SPEED
	velocity += get_gravity() * delta
	move_and_slide()
	if input:
		figure.rotation.y = atan2(input.x, input.y)
		animation.play("walk/Walk", 0.2, 1.6) # 1.6 times as fast, so the feet keep up
	else:
		animation.play("idle/Idle", 0.2)


## The closest seat in reach that nobody sits on, or null.
func nearest_free_seat() -> Seat:
	var nearest: Seat = null
	var shortest := INF
	for area: Area3D in reach.get_overlapping_areas():
		var found := area as Seat
		if found == null or not found.can_sit_from(global_position, self):
			continue
		var distance := global_position.distance_to(found.global_position)
		if distance < shortest:
			nearest = found
			shortest = distance
	return nearest


func sit_down() -> void:
	var found := nearest_free_seat()
	if found == null:
		return
	seat = found
	seat.sitter = self
	moving = true
	velocity = Vector3.ZERO
	shape.set_deferred("disabled", true)
	var local := seat.to_local(global_position)
	if local.z < Seat.FRONT: # we stand beside the seat: forward past its corner first
		await walk_to(seat.front(local.x))
	await walk_to(seat.front())
	await turn_to(seat.global_rotation.y) # our back to the seat
	animation.play("sit/Sit", SIT_TIME)
	await slide_to(seat.global_position)
	moving = false


func stand_up() -> void:
	var spot := seat.free_spot(self, shape)
	if spot == null:
		return # every spot is blocked: we stay seated
	moving = true
	animation.play("idle/Idle", SIT_TIME)
	await slide_to(seat.front())
	await walk_to(spot.global_position)
	shape.set_deferred("disabled", false)
	seat.sitter = null
	seat = null
	moving = false


## Walks to `place` at walking speed, looking where it goes.
func walk_to(place: Vector3) -> void:
	var way := place - global_position
	if way.length() < 0.01:
		return # we are there already
	figure.rotation.y = atan2(way.x, way.z)
	animation.play("walk/Walk", 0.2, 1.6)
	var tween := create_tween()
	tween.tween_property(self, "global_position", place, way.length() / SPEED)
	await tween.finished


## Turns the figure to the angle `yaw`, the short way round.
func turn_to(yaw: float) -> void:
	animation.play("idle/Idle", TURN_TIME)
	var tween := create_tween()
	tween.tween_property(figure, "rotation:y", angle_difference(figure.rotation.y, yaw), TURN_TIME).as_relative()
	await tween.finished


## A short, soft slide: down onto the seat, or up from it.
func slide_to(place: Vector3) -> void:
	var tween := create_tween().set_trans(Tween.TRANS_SINE)
	tween.tween_property(self, "global_position", place, SIT_TIME)
	await tween.finished


func show_prompt() -> void:
	if moving:
		prompt.text = ""
	elif seat:
		prompt.text = "E  stand up" if seat.free_spot(self, shape) else "No room to stand up"
	else:
		prompt.text = "E  sit down" if nearest_free_seat() else ""
