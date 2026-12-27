class_name Seat
extends Area3D
## One place to sit. The seat stands on the floor, right under where the sitter sits, its blue arrow (+Z) points where the sitter looks.

const BACKREST := -0.14 ## metres behind the seat point where the backrest begins (-Z is behind)
const FRONT := 0.5 ## metres in front of the seat point: the closest the player can stand there

## Who sits here. Empty: the seat is free.
var sitter: Node3D = null


## The floor in front of the seat, `side` metres along it.
func front(side := 0.0) -> Vector3:
	return to_global(Vector3(side, 0, FRONT))


## True when somebody at `place` may sit here: the seat is free, `place` is not behind it and no wall stands between.
func can_sit_from(place: Vector3, body: CharacterBody3D) -> bool:
	return sitter == null and to_local(place).z > BACKREST and can_reach(place, body)


## True when no wall stands between the seat and `place`, checked above the chair backs.
func can_reach(place: Vector3, body: CharacterBody3D) -> bool:
	var height := Vector3.UP * 1.3
	var ray := PhysicsRayQueryParameters3D.create(global_position + height, place + height, body.collision_mask, [body.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


## The first spot under StandSpots where `body` fits with its `shape`, or null when every spot is blocked.
func free_spot(body: CharacterBody3D, shape: CollisionShape3D) -> Marker3D:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape.shape
	query.collision_mask = body.collision_mask
	query.exclude = [body.get_rid()]
	for spot: Marker3D in $StandSpots.get_children():
		# the capsule as it would stand there, lifted 5 cm so the floor does not count
		query.transform = Transform3D(Basis.IDENTITY, spot.global_position + shape.position + Vector3.UP * 0.05)
		var overlaps := get_world_3d().direct_space_state.intersect_shape(query, 1)
		if overlaps.is_empty() and can_reach(spot.global_position, body):
			return spot
	return null
