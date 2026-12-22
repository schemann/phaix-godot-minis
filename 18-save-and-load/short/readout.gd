extends CanvasLayer
## Not part of the lesson: the readout of the Short's two scenes, drawn over the picture. It shows the counter's load_game() as it stands in
## its script file (read from the file itself), the save file as it stands on disk, and the errors the engine prints (taken from a Logger,
## word for word; the place is the file's name and line, without its folder). Nothing in it is typed by hand.

const ERROR_COLOR := "#ff7085"
const CODE_COLOR := "#d9dde3"
const VALUE_COLOR := "#9fe0a0"
const DIM_COLOR := "#9aa4b5"
const BAR_COLOR := Color("#2b3240")
const BAR_ERROR_COLOR := Color("#8a2b3c")

class Capture extends Logger:
	var readout: Node

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, _error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		readout.call_deferred("add_error", rationale if rationale != "" else code, "at: %s (%s:%d)" % [function, file.get_file(), line])

## In pixels of the 1080 x 1920 frame of the Short's takes.
var rect := Rect2(60.0, 1150.0, 960.0, 390.0)
var font_size := 21

var errors: Array[String] = [] ## The last error and where it was, as the engine printed it.
var error_count := 0

var _counter: Label
var _save_path := ""
var _code: Array[String] = []
var _first_number := 0
var _label: RichTextLabel
var _bar: ColorRect
var _capture := Capture.new()

func _enter_tree() -> void:
	## Before the counter's own _ready(): an error of the scene's first start is caught too.
	_capture.readout = self
	OS.add_logger(_capture)

func _ready() -> void:
	_counter = get_node("../HUD/CoinCounter") as Label
	var script := _counter.get_script() as Script
	_save_path = String(script.get_script_constant_map().get("SAVE_PATH", "user://save.json"))
	var source := FileAccess.get_file_as_string(script.resource_path).strip_edges(false, true).split("\n")
	for index: int in source.size():
		if source[index].begins_with("func load_game"):
			_first_number = index + 1
		if _first_number > 0:
			_code.append(source[index])
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Menlo", "Monaco", "Consolas", "DejaVu Sans Mono", "Courier New"])
	var border := ColorRect.new()
	border.color = Color("#4a5364")
	border.position = rect.position - Vector2.ONE * 2.0
	border.size = rect.size + Vector2.ONE * 4.0
	add_child(border)
	var panel := ColorRect.new()
	panel.color = Color("#1b1f26")
	panel.position = rect.position
	panel.size = rect.size
	add_child(panel)
	var bar_height := font_size * 1.7
	_bar = ColorRect.new()
	_bar.color = BAR_COLOR
	_bar.position = rect.position
	_bar.size = Vector2(rect.size.x, bar_height)
	add_child(_bar)
	var title := Label.new()
	title.text = script.resource_path.get_file()
	title.add_theme_font_override("font", font)
	title.add_theme_font_size_override("font_size", font_size)
	title.add_theme_color_override("font_color", Color(DIM_COLOR))
	title.position = rect.position + Vector2(font_size * 0.6, font_size * 0.25)
	add_child(title)
	_label = RichTextLabel.new()
	_label.bbcode_enabled = true
	_label.scroll_active = false
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.add_theme_font_override("normal_font", font)
	_label.add_theme_font_size_override("normal_font_size", font_size)
	_label.add_theme_constant_override("line_separation", 2)
	_label.position = rect.position + Vector2(font_size * 0.6, bar_height + 8.0)
	_label.size = rect.size - Vector2(font_size * 1.2, bar_height + 12.0)
	add_child(_label)

func _exit_tree() -> void:
	OS.remove_logger(_capture)

## An error the engine printed, and the place it names.
func add_error(text: String, place: String) -> void:
	error_count += 1
	errors = [text, place]

func _process(_delta: float) -> void:
	var lines: Array[String] = []
	for index: int in _code.size():
		lines.append("[color=%s]%2d[/color]  [color=%s]%s[/color]" % [DIM_COLOR, _first_number + index, CODE_COLOR, _code[index].replace("\t", "    ").replace("[", "[lb]")])
	lines.append("")
	if FileAccess.file_exists(_save_path):
		lines.append("[color=%s]%s[/color]  [color=%s]%s[/color]" % [DIM_COLOR, _save_path, VALUE_COLOR, FileAccess.get_file_as_string(_save_path).replace("[", "[lb]")])
	else:
		lines.append("[color=%s]%s[/color]  [color=%s]no file[/color]" % [DIM_COLOR, _save_path, ERROR_COLOR])
	if errors.is_empty():
		lines.append("[color=%s]Output: no errors[/color]" % DIM_COLOR)
	else:
		lines.append("[color=%s]ERROR: %s[/color]" % [ERROR_COLOR, errors[0].replace("[", "[lb]")])
		lines.append("[color=%s]%s[/color]" % [ERROR_COLOR, errors[1].replace("[", "[lb]")])
	_bar.color = BAR_ERROR_COLOR if not errors.is_empty() else BAR_COLOR
	_label.text = "\n".join(lines)
