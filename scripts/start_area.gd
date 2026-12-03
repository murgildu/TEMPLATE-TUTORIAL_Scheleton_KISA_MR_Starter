extends Node3D
## The spot where the user starts.
##
## Lay out its children in the editor as if this node's origin were the floor
## under the user's feet and -Z the direction they look: a ball at chest
## height half a metre ahead, a panel a little further away.
##
## [method place] moves this node under the user's head, turns it the way they
## face, and puts every child back at its authored spot. Physics bodies are
## held still there until something moves them, such as a hand picking them up.
##
## The real room may not have space for that layout. A child that would end up
## behind a wall or a cupboard, seen from the user, is brought closer until it
## is in front of it. Otherwise it could be seen through the wall but not
## reached, because the pointer stops at the wall.

## How long to wait after the call before reading the head pose, in seconds.
## The pose is not always valid in the same frame the session gains focus.
@export var settle_time: float = 0.5

## Physics layers of the real room: Static World and Pointable Objects. A
## child is never left behind a body in one of these.
@export_flags_3d_physics var room_layers: int = (1 << 0) | (1 << 20)

## Space kept between a child and the surface behind it, in metres. It has to
## cover half the width of a panel, since only its centre is measured.
@export var clearance: float = 0.25

## A child is not brought closer to the user than this, in metres.
@export var closest: float = 0.35

# Authored local transform of each child.
var _authored: Dictionary[Node3D, Transform3D] = {}


func _ready() -> void:
	for child in get_children():
		var node := child as Node3D
		if node:
			_authored[node] = node.transform
			_hold_still(node)


## Bring the start area, and everything in it, to the user.
func place() -> void:
	await get_tree().create_timer(settle_time).timeout

	var camera := get_viewport().get_camera_3d()
	if not camera:
		Log.warn("start_area", "No active camera, cannot place the start area")
		return

	var head := camera.global_transform
	var facing := -head.basis.z
	facing.y = 0.0
	if facing.length() < 0.01:
		facing = Vector3.FORWARD

	# The floor is the height of the camera's parent, the XROrigin3D.
	var floor_height := (camera.get_parent() as Node3D).global_position.y
	global_transform = Transform3D(
			Basis.looking_at(facing.normalized()),
			Vector3(head.origin.x, floor_height, head.origin.z))

	for child in _authored:
		if not is_instance_valid(child) or _is_held(child):
			continue
		_hold_still(child)
		child.transform = _authored[child]

	var details := {"position": global_position}
	var brought_closer := await _clear_the_room(head.origin)
	if not brought_closer.is_empty():
		details["brought_closer"] = brought_closer
	Log.info("start_area", "Placed in front of the user", details)


## Check again that no child is behind a piece of the room, and move only
## those that are. The room can arrive after [method place] has run, so this
## is called when it has loaded.
func keep_clear() -> void:
	var camera := get_viewport().get_camera_3d()
	if not camera:
		return

	var brought_closer := await _clear_the_room(camera.global_position)
	if not brought_closer.is_empty():
		Log.info("start_area", "Brought closer, out of the room's way", {"moved": brought_closer})


# Returns the names of the children that had to be moved.
func _clear_the_room(eye: Vector3) -> PackedStringArray:
	# The physics world may only be asked between two physics steps.
	await get_tree().physics_frame

	var brought_closer := PackedStringArray()
	for child in _authored:
		if is_instance_valid(child) and _is_waiting(child) and _bring_in_front(child, eye):
			brought_closer.append(child.name)
	return brought_closer


# Moves a child towards the user if a piece of the room is in the way.
# Returns whether it had to.
func _bring_in_front(child: Node3D, eye: Vector3) -> bool:
	var target := child.global_position
	var distance := eye.distance_to(target)
	if distance <= closest:
		return false

	# Look a little past the child: a wall just behind it is too close as well.
	var direction := eye.direction_to(target)
	var query := PhysicsRayQueryParameters3D.create(eye, target + direction * clearance, room_layers)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return false

	var allowed := maxf(eye.distance_to(hit.position) - clearance, closest)
	if allowed >= distance:
		return false

	# Same direction from the user and same height, only nearer.
	var nearer := eye.lerp(target, allowed / distance)
	child.global_position = Vector3(nearer.x, target.y, nearer.z)
	return true


func _hold_still(node: Node3D) -> void:
	var body := node as RigidBody3D
	if body:
		body.linear_velocity = Vector3.ZERO
		body.angular_velocity = Vector3.ZERO
		body.freeze = true


func _is_held(node: Node3D) -> bool:
	return node.has_method("is_picked_up") and node.is_picked_up()


# Whether a child is still where the start area put it: a panel always is, a
# physics body only until something has set it moving.
func _is_waiting(node: Node3D) -> bool:
	var body := node as RigidBody3D
	return not body or (body.freeze and not _is_held(node))
