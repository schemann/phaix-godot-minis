extends CanvasLayer
## Not part of the lesson: the readout of the Short's two scenes, drawn over the picture. Its first line is the overlap check of the Generator's
## script, read from the script file itself (or "no overlap check" when the script has none), its second line counts, every frame, the placed
## rooms whose box overlaps a room placed before them (`rooms_inside()` of the scene's tuning.gd). Nothing in it is typed by hand.

## In pixels of the 1080 x 1920 frame of the Short's takes.
var rect := Rect2(60.0, 1500.0, 960.0, 150.0)
var font_size := 30

var code_line := ""
var code_number := 0
var _label: RichTextLabel

func _ready() -> void:
	var generator := get_node("../Generator")
	var source := FileAccess.get_file_as_string((generator.get_script() as Script).resource_path).split("\n")
	for index: int in source.size():
		if source[index].strip_edges().begins_with("if not overlaps("):
			code_line = source[index].strip_edges()
			code_number = index + 1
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
	_label = RichTextLabel.new()
	_label.bbcode_enabled = true
	_label.fit_content = true
	_label.position = rect.position + Vector2(24.0, 18.0)
	_label.size = rect.size - Vector2(48.0, 36.0)
	_label.add_theme_font_override("normal_font", font)
	_label.add_theme_font_size_override("normal_font_size", font_size)
	add_child(_label)
	_refresh()

func _process(_delta: float) -> void:
	if visible:
		_refresh()

func _refresh() -> void:
	var check := "[color=#9aa4b5]generator.gd, line %d:[/color] [color=#d9dde3]%s[/color]" % [code_number, code_line] if code_line != "" \
		else "[color=#9aa4b5]generator.gd:[/color] [color=#d9dde3]no overlap check[/color]"
	var inside: int = get_parent().call("rooms_inside")
	var colour := "#ff6b5e" if inside > 0 else "#7fd88a"
	_label.text = "%s\n[color=#9aa4b5]rooms inside another room:[/color] [color=%s]%d[/color]" % [check, colour, inside]
