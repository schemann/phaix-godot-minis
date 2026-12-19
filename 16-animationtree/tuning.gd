extends Node3D
## Not part of the lesson. A recording sets these from outside, the way the Inspector would: the project as it opens (no AnimationTree yet, the
## AnimationPlayer plays idle), where the camera looks from, which way the figure faces when a take starts, a blend position held from
## outside (the tree before the code sets it, and the value swept the way the editor's blend space does), the other common way (play() with a
## cross-fade), and a slow walk (the up arrow pressed part way, as a stick would).

## Where the camera looks from, as its offset to the Player (the camera script keeps it) and its field of view.
const VIEWS := {
	"follow": {"offset": Vector3(2.4, 1.3, 2.4), "fov": 50.0},
	"side": {"offset": Vector3(3.2, 1.0, 0.0), "fov": 45.0},
	"thumb": {"offset": Vector3(1.4, 1.05, 2.3), "fov": 45.0},
	"short": {"offset": Vector3(2.2, 1.1, 0.0), "fov": 60.0},
	"short_readout": {"offset": Vector3(5.0, 1.2, 0.0), "fov": 60.0}, ## the Short's typo scenes: the figure above the readout
}

@onready var _tree := $Player/AnimationTree as AnimationTree
@onready var _player := $Player/AnimationPlayer as AnimationPlayer
@onready var _camera := $Camera3D as Camera3D

## The project as it opens, before step 1 (false): the AnimationTree is not there yet and the AnimationPlayer plays idle by itself, as its
## Autoplay on Load does in the start project.
var tree_on := true:
	set(value):
		tree_on = value
		_tree.active = value
		if value:
			_player.stop()
		else:
			_player.play("idle/Idle")

var view := "follow":
	set(value):
		view = value
		var place: Dictionary = VIEWS[value]
		_camera.set("offset", place["offset"])
		_camera.fov = place["fov"]

## Which way the figure faces when a take starts, in degrees about Y (0 faces +Z).
var start_heading := 0.0:
	set(value):
		start_heading = value
		($Player/Model as Node3D).rotation.y = deg_to_rad(value)

## A blend position held from outside (-1: the player script sets it). Set after the Player's own line every physics frame, so 0.0 is the tree
## before the code step (the figure moves and stays in idle).
var hold_blend := -1.0

## Seconds a sweep of the held blend position takes from 0.0 to the walk point (0.9) and stays there: the steps grow on the spot, as when the
## value is dragged in the editor's blend space. 0: no sweep.
var sweep_seconds := 0.0:
	set(value):
		sweep_seconds = value
		_swept = 0.0
		hold_blend = 0.0

var _swept := 0.0

func _ready() -> void:
	process_physics_priority = 1 ## after the Player's _physics_process, so a held value wins

## The other common way, for its take: no tree; the AnimationPlayer plays walk while the Player moves and idle when it stands, each with
## play() and a cross-fade of `CROSS_FADE` seconds.
const CROSS_FADE := 0.3
var other_way := false:
	set(value):
		other_way = value
		_tree.active = not value
		if value:
			_player.play("idle/Idle")

## The up arrow pressed part way, as a stick would, from outside: the share of the top speed (0.4 walks at 0.36 m/s). Input.get_vector
## rescales a strength above the action's deadzone to 0 to 1, so the press is the deadzone plus that share of the rest. 0 lets go.
var slow_up := 0.0:
	set(value):
		slow_up = value
		if value <= 0.0:
			Input.action_release("ui_up")

func _physics_process(delta: float) -> void:
	if slow_up > 0.0:
		var deadzone := InputMap.action_get_deadzone("ui_up")
		Input.action_press("ui_up", deadzone + slow_up * (1.0 - deadzone))
	if other_way:
		var moving := ($Player as CharacterBody3D).velocity.length() > 0.05
		var wanted := &"walk/Walk" if moving else &"idle/Idle"
		if _player.current_animation != wanted:
			_player.play(wanted, CROSS_FADE)
	if sweep_seconds > 0.0:
		_swept += delta
		hold_blend = minf(_swept / sweep_seconds, 1.0) * 0.9
	if hold_blend >= 0.0:
		_tree["parameters/blend_position"] = hold_blend
