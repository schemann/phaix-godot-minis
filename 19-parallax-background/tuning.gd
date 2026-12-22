extends Node2D
## Not part of the lesson. A recording sets these from outside: which layers the scene has (the start project, after the first step, the
## finished hall), both layers at the floor's speed, where the knight starts, a counter of how far the wall has scrolled through its
## picture, the camera offset of the thumbnail, and the Short's map. The Short's scenes (short/) use this script too: they have the wall only.

## 0: the start project (no layer, docs/film-start/main.tscn), 1: after the first step (the wall only), 2: the finished hall.
@export_range(0, 2) var step := 2:
	set(value):
		step = value
		if is_node_ready():
			_far.visible = step >= 1
			if _near != null:
				_near.visible = step >= 2

## Both layers at Scroll Scale 1, the speed of the camera: the hall without parallax.
@export var flat := false:
	set(value):
		flat = value
		if is_node_ready():
			_far.scroll_scale.x = 1.0 if flat else _far_scale
			if _near != null:
				_near.scroll_scale.x = 1.0 if flat else _near_scale

## Where the knight stands (his x), set in a take's head; the camera is his child, so it comes along.
@export var start_x := 320.0:
	set(value):
		start_x = value
		if is_node_ready():
			_player.position.x = value
			_player.velocity = Vector2.ZERO

## The counter at the top right: how far the wall has scrolled through its picture, Far's screen_offset minus its position. The engine
## sets that position to screen_offset - fposmod(screen_offset * scroll_scale - scroll_offset, repeat_size), so the value runs from 0 up to
## the repeat size and starts again at 0 when Far jumps back one picture.
@export var counter := false:
	set(value):
		counter = value
		if _panel != null:
			_panel.visible = value

## The thumbnail's camera: the knight in the right third of the picture.
@export var thumb := false:
	set(value):
		thumb = value
		if is_node_ready():
			(_player.get_node("Camera2D") as Camera2D).offset = Vector2(-160.0, 0.0) if value else Vector2.ZERO

## The Short's map (the scene's `Readout`, if it has one).
@export var readout := false:
	set(value):
		readout = value
		var layer := get_node_or_null("Readout") as CanvasLayer
		if layer != null:
			layer.visible = value

var _far_scale := 0.2
var _near_scale := 0.5
var _panel: PanelContainer = null
var _value: Label = null

@onready var _far := $Background/Far as Parallax2D
@onready var _near := get_node_or_null("Background/Near") as Parallax2D
@onready var _player := $Player as CharacterBody2D

func _ready() -> void:
	_far_scale = _far.scroll_scale.x
	if _near != null:
		_near_scale = _near.scroll_scale.x
	_build_panel()
	step = step
	flat = flat
	readout = readout

func _process(_delta: float) -> void:
	if _panel != null and _panel.visible:
		_value.text = "%d of %d px" % [scrolled(), int(_far.repeat_size.x)]

## How far the wall has scrolled through its picture, in pixels (see `counter`).
func scrolled() -> int:
	return int(floorf(_far.screen_offset.x - _far.position.x))

func _build_panel() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Menlo", "Monaco", "Consolas", "DejaVu Sans Mono", "Courier New"])
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#1b1f26")
	style.border_color = Color("#4a5364")
	style.set_border_width_all(2)
	style.set_content_margin_all(10)
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", style)
	_panel.position = Vector2(930.0, 10.0)
	_panel.custom_minimum_size = Vector2(330.0, 0.0)
	_panel.visible = counter
	layer.add_child(_panel)
	var rows := VBoxContainer.new()
	_panel.add_child(rows)
	var title := Label.new()
	title.text = "Wall scrolled"
	title.add_theme_font_override("font", font)
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color("#9aa4b5"))
	rows.add_child(title)
	_value = Label.new()
	_value.add_theme_font_override("font", font)
	_value.add_theme_font_size_override("font_size", 30)
	_value.add_theme_color_override("font_color", Color("#ffd166"))
	rows.add_child(_value)
