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

## How long to wait after the call before reading the head pose, in seconds.
## The pose is not always valid in the same frame the session gains focus.
@export var settle_time: float = 0.5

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

	Log.info("start_area", "Placed in front of the user", {"position": global_position})


func _hold_still(node: Node3D) -> void:
	var body := node as RigidBody3D
	if body:
		body.linear_velocity = Vector3.ZERO
		body.angular_velocity = Vector3.ZERO
		body.freeze = true


func _is_held(node: Node3D) -> bool:
	return node.has_method("is_picked_up") and node.is_picked_up()
