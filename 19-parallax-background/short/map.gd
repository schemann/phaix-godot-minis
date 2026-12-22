extends Control
## The Short's map, only for the video: the wall layer seen from above, in the layer's own coordinates. The orange box is the Sprite2D's
## picture, the blue box the copy the Parallax2D draws one repeat size to the right, the line marked 0 the layer's (0, 0), and the white box
## what the camera sees, converted into the layer's coordinates. Where the white box leaves both pictures, the screen shows nothing: red.
## Every number comes from the engine each frame: the sprite's rect, the layer's position and repeat size, the camera's centre and zoom.

const LEFT := -700.0 ## The layer x at the map's left edge.
const RIGHT := 2300.0 ## The layer x at the map's right edge.
const PICTURE := Color("#ff9f43")
const COPY := Color("#54a0ff")
const VIEW := Color("#ffffff")
const GAP := Color("#ff4d4d")

@export var layer_path: NodePath
@export var sprite_path: NodePath
@export var camera_path: NodePath

var _font: Font = null

func _ready() -> void:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Inter", "Helvetica Neue", "Arial", "DejaVu Sans"])
	font.font_weight = 700
	_font = font

func _process(_delta: float) -> void:
	queue_redraw()

## The picture, the copy and the camera's view in the layer's x, and the parts of the view that neither picture covers.
func spans() -> Dictionary:
	var layer := get_node(layer_path) as Parallax2D
	var sprite := get_node(sprite_path) as Sprite2D
	var camera := get_node(camera_path) as Camera2D
	var rect := sprite.get_rect()
	var picture := Vector2(sprite.position.x + rect.position.x, sprite.position.x + rect.end.x)
	var copy := picture + Vector2(layer.repeat_size.x, layer.repeat_size.x)
	var width := get_viewport_rect().size.x / camera.zoom.x
	var left := camera.get_screen_center_position().x - width / 2.0 - layer.global_position.x
	var view := Vector2(left, left + width)
	var gaps: Array[Vector2] = []
	if view.x < picture.x:
		gaps.append(Vector2(view.x, minf(view.y, picture.x)))
	if view.y > copy.y:
		gaps.append(Vector2(maxf(view.x, copy.y), view.y))
	return {"picture": picture, "copy": copy, "view": view, "gaps": gaps}

func _x(layer_x: float) -> float:
	return (layer_x - LEFT) / (RIGHT - LEFT) * size.x

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.08, 0.09, 0.11, 0.86))
	var s := spans()
	var row := Rect2(0.0, 70.0, 0.0, 96.0)
	_box(s.picture, row, PICTURE, "picture")
	_box(s.copy, row, COPY, "copy")
	var view_row := Rect2(0.0, 196.0, 0.0, 76.0)
	var view: Vector2 = s.view
	draw_rect(Rect2(_x(view.x), view_row.position.y, _x(view.y) - _x(view.x), view_row.size.y), Color(1, 1, 1, 0.18))
	for gap: Vector2 in s.gaps:
		draw_rect(Rect2(_x(gap.x), view_row.position.y, _x(gap.y) - _x(gap.x), view_row.size.y), Color(GAP, 0.85))
	draw_rect(Rect2(_x(view.x), view_row.position.y, _x(view.y) - _x(view.x), view_row.size.y), VIEW, false, 4.0)
	draw_string(_font, Vector2(_x(view.x), view_row.end.y + 44.0), "camera", HORIZONTAL_ALIGNMENT_LEFT, -1, 38, VIEW)
	var zero := _x(0.0)
	draw_line(Vector2(zero, 26.0), Vector2(zero, view_row.end.y + 4.0), Color(1, 1, 1, 0.9), 4.0)
	draw_string(_font, Vector2(zero + 10.0, 58.0), "0", HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Color(1, 1, 1, 0.9))

func _box(span: Vector2, row: Rect2, color: Color, text: String) -> void:
	var rect := Rect2(_x(span.x), row.position.y, _x(span.y) - _x(span.x), row.size.y)
	draw_rect(rect, Color(color, 0.25))
	draw_rect(rect, color, false, 4.0)
	draw_string(_font, rect.position + Vector2(16.0, 62.0), text, HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 24.0, 42, color)
