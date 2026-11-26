extends Control
## Not part of the lesson. The code window of the Short (the line "It is the last line of fragment, under ALBEDO and ALPHA."): the end of the
## fragment() function of the project's own water.gdshader (SHOWN lines, with the numbers they have in the file), read from the file, coloured like the Godot
## editor's theme and like the code clips of the long video. Every line is dimmed but ROUGHNESS = 0.05, which carries a frame, so the font is as large as the
## window allows. show_panel() and hide_panel() fade it in and out.

const SOURCE := "res://water.gdshader"
const SHOWN := 5 ## the last lines of fragment(): NORMAL_MAP, ALBEDO, ALPHA, ROUGHNESS and the closing brace
const WIDTH := 960.0 ## inside the Short's safe area (x 60 to 1020 of 1080)
const PAD := Vector2(22.0, 26.0)
const GUTTER_WIDTH := 84.0
const MAX_FONT := 44
const DIM := 0.5
const FADE_IN := 0.2
const FADE_OUT := 0.25
const MARKED := "ROUGHNESS"

const BACKGROUND := Color("#202531")
const GUTTER := Color("#1b2029")
const TEXT := Color("#c7c8cb")
const SYMBOL := Color("#abc9ff")
const KEYWORD := Color("#ff7085")
const BASE_TYPE := Color("#42ffc2")
const MEMBER := Color("#bce0ff")
const FUNCTION := Color("#57b3ff")
const NUMBER := Color("#a1ffe0")
const KEYWORDS := ["void", "uniform", "const", "if", "else", "for", "return"]
const TYPES := ["float", "int", "bool", "vec2", "vec3", "vec4", "mat3", "mat4", "sampler2D"]

var lines: Array[String] = [] ## the shown lines of fragment(), tabs as four spaces
var first_line := 1 ## the line number of the file that the first shown line has
var marked := -1 ## the index of the line with the frame
var _font: Font
var _size := 26 ## the font size: the longest shown line fills the window
var _advance := 0.0
var _line_height := 46.0
var _tween: Tween

func _ready() -> void:
	var system := SystemFont.new()
	system.font_names = PackedStringArray(["Menlo", "SF Mono", "Consolas", "DejaVu Sans Mono", "Courier New"])
	_font = system
	_read_source()
	var columns := 1
	for line in lines:
		columns = maxi(columns, line.length())
	var per_pixel := _font.get_string_size("M", HORIZONTAL_ALIGNMENT_LEFT, -1, 100).x / 100.0
	_size = clampi(int(floor((WIDTH - GUTTER_WIDTH - 2.0 * PAD.x) / (columns * per_pixel))), 20, MAX_FONT)
	_advance = _font.get_string_size("M", HORIZONTAL_ALIGNMENT_LEFT, -1, _size).x
	_line_height = _size * 1.75
	var shown := get_viewport_rect().size
	size = Vector2(WIDTH, lines.size() * _line_height + 2.0 * PAD.y)
	position = Vector2((shown.x - size.x) / 2.0, shown.y * 0.38)
	modulate.a = 0.0
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE

## The last SHOWN lines of fragment() of the lesson's shader, the closing brace included.
func _read_source() -> void:
	var all := FileAccess.get_file_as_string(SOURCE).split("\n")
	var start := -1
	for index in all.size():
		if all[index].begins_with("void fragment"):
			start = index
		elif start >= 0 and all[index].begins_with("}"):
			first_line = index - SHOWN + 2
			for take in range(index - SHOWN + 1, index + 1):
				lines.append(all[take].replace("\t", "    "))
			break
	for index in lines.size():
		if lines[index].contains(MARKED):
			marked = index

func show_panel() -> void:
	_fade(1.0, FADE_IN)

func hide_panel() -> void:
	_fade(0.0, FADE_OUT)

func _fade(to: float, seconds: float) -> void:
	if _tween != null:
		_tween.kill()
	if to > 0.0:
		visible = true
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", to, seconds)
	if to <= 0.0:
		_tween.tween_callback(func() -> void: visible = false)

func _draw() -> void:
	if _font == null:
		return
	var body := StyleBoxFlat.new()
	body.bg_color = BACKGROUND
	body.set_corner_radius_all(18)
	draw_style_box(body, Rect2(Vector2.ZERO, size))
	var rail := StyleBoxFlat.new()
	rail.bg_color = GUTTER
	rail.corner_radius_top_left = 18
	rail.corner_radius_bottom_left = 18
	draw_style_box(rail, Rect2(0.0, 0.0, GUTTER_WIDTH, size.y))
	var ascent := _font.get_ascent(_size)
	for index in lines.size():
		var top := PAD.y + index * _line_height
		var base := top + (_line_height - _font.get_height(_size)) / 2.0 + ascent
		var alpha := 1.0 if index == marked else DIM
		var number := str(first_line + index)
		var number_width := _font.get_string_size(number, HORIZONTAL_ALIGNMENT_LEFT, -1, _size).x
		draw_string(_font, Vector2(GUTTER_WIDTH - 18.0 - number_width, base), number, HORIZONTAL_ALIGNMENT_LEFT, -1, _size, Color(1, 1, 1, 0.55 if index == marked else 0.28))
		var x := GUTTER_WIDTH + PAD.x
		for part: Dictionary in _tokens(lines[index]):
			var word := str(part["text"])
			var colour := part["colour"] as Color
			colour.a = alpha
			draw_string(_font, Vector2(x, base), word, HORIZONTAL_ALIGNMENT_LEFT, -1, _size, colour)
			x += _advance * word.length()
	if marked >= 0:
		var frame := StyleBoxFlat.new()
		frame.bg_color = Color(1, 1, 1, 0.07)
		frame.set_border_width_all(3)
		frame.border_color = Color(1, 1, 1, 0.95)
		frame.set_corner_radius_all(8)
		draw_style_box(frame, Rect2(GUTTER_WIDTH + 8.0, PAD.y + marked * _line_height + 3.0, size.x - GUTTER_WIDTH - 16.0, _line_height - 6.0))

## One line cut into [{text, colour}]: keywords, base types, UPPERCASE built-ins, function calls, numbers and symbols the way the editor colours them.
func _tokens(line: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var matcher := RegEx.new()
	matcher.compile("[A-Za-z_][A-Za-z0-9_]*|[0-9]+\\.?[0-9]*|\\s+|.")
	for found in matcher.search_all(line):
		var word := found.get_string()
		var colour := TEXT
		var head := word.substr(0, 1)
		if word.strip_edges() == "":
			colour = TEXT
		elif head.is_valid_int():
			colour = NUMBER
		elif KEYWORDS.has(word):
			colour = KEYWORD
		elif TYPES.has(word):
			colour = BASE_TYPE
		elif word.length() > 1 and word == word.to_upper() and head.is_valid_identifier():
			colour = MEMBER
		elif head.is_valid_identifier():
			colour = FUNCTION if line.substr(found.get_end(), 1) == "(" else TEXT
		else:
			colour = SYMBOL
		out.append({"text": word, "colour": colour})
	return out
