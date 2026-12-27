extends Node3D
## For the video only: it draws what seat.gd's free_spot() asks. A disc for each place to get up, the player's own shape at the place under
## test, and the ray to it. Green and red come from the engine: the shape shows intersect_shape(), the ray can_reach(), the disc both.

@export var seat: Seat
@export var player: CharacterBody3D
@export var shown := 0 ## how many of the places get a disc, in the order of StandSpots
@export var named := -1 ## the disc the voice names right now, drawn bigger
@export var tested := -1 ## the place whose shape is drawn, -1: none
@export var judged := false ## the shape and its disc turn green or red
@export var judge_all := false ## every disc turns green or red
@export var ray := false ## the ray from the seat to the tested place

const FREE := Color(0.25, 0.85, 0.35)
const TAKEN := Color(0.95, 0.25, 0.2)
const ASKED := Color(1.0, 0.85, 0.3)

var discs: Array[MeshInstance3D] = []
var capsule: MeshInstance3D = null
var line: MeshInstance3D = null
var time := 0.0


func _ready() -> void:
	for spot: Marker3D in seat.get_node("StandSpots").get_children():
		var disc := CylinderMesh.new()
		disc.top_radius = 0.24
		disc.bottom_radius = 0.24
		disc.height = 0.01
		discs.append(_add(disc, spot.global_position + Vector3.UP * 0.02, true))
	var body := CapsuleMesh.new()
	body.radius = (player.get_node("CollisionShape3D") as CollisionShape3D).shape.radius
	body.height = (player.get_node("CollisionShape3D") as CollisionShape3D).shape.height
	capsule = _add(body, Vector3.ZERO, false)
	var rod := BoxMesh.new()
	rod.size = Vector3(0.025, 0.025, 1.0)
	line = _add(rod, Vector3.ZERO, true)


func _process(delta: float) -> void:
	time += delta
	var pulse := 0.5 + 0.5 * sin(time * 4.0) # the marks breathe, so the picture never stands
	var spots := seat.get_node("StandSpots").get_children()
	for i: int in discs.size():
		discs[i].visible = i < shown
		var color := ASKED
		if judge_all or (judged and i == tested):
			color = FREE if _free(spots[i] as Marker3D) else TAKEN
		_paint(discs[i], color, 0.85)
		var size := (1.35 if i == named else 1.0) + 0.08 * pulse
		discs[i].scale = Vector3(size, 1.0, size)
	capsule.visible = tested >= 0
	line.visible = ray and tested >= 0
	if tested < 0:
		return
	var spot := spots[tested] as Marker3D
	var shape := player.get_node("CollisionShape3D") as CollisionShape3D
	capsule.global_position = spot.global_position + shape.position + Vector3.UP * 0.05
	_paint(capsule, (FREE if _fits(spot) else TAKEN) if judged else ASKED, 0.35 + 0.2 * pulse)
	var from := seat.global_position + Vector3.UP * 1.3
	var to := spot.global_position + Vector3.UP * 1.3
	line.global_position = (from + to) * 0.5
	line.look_at(to)
	line.scale = Vector3(1.0, 1.0, from.distance_to(to))
	_paint(line, FREE if seat.can_reach(spot.global_position, player) else TAKEN, 1.0)


## The same test free_spot() makes for one place: the capsule fits, and no wall stands between.
func _free(spot: Marker3D) -> bool:
	return _fits(spot) and seat.can_reach(spot.global_position, player)


## intersect_shape(): does the player's shape touch anything at this place?
func _fits(spot: Marker3D) -> bool:
	var shape := player.get_node("CollisionShape3D") as CollisionShape3D
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape.shape
	query.collision_mask = player.collision_mask
	query.exclude = [player.get_rid()]
	query.transform = Transform3D(Basis.IDENTITY, spot.global_position + shape.position + Vector3.UP * 0.05)
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func _add(mesh: Mesh, place: Vector3, on_top: bool) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.no_depth_test = on_top
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	node.global_position = place
	return node


func _paint(node: MeshInstance3D, color: Color, alpha: float) -> void:
	(node.material_override as StandardMaterial3D).albedo_color = Color(color, alpha)
