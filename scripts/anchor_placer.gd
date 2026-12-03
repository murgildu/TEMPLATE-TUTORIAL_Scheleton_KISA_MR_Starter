extends Node
## Places and removes spatial anchors with the pointer.
##
## A press on a room surface asks the headset for a new anchor at that spot.
## A press on an existing token removes its anchor. [method place_at_pointer]
## creates one in mid-air, where the controller is.
##
## This node only asks. The Spatial Anchor Manager talks to the headset and,
## once the headset has stored the anchor, adds the token to the scene.

## The Spatial Anchor Manager, a child of the XROrigin3D.
@export var anchor_manager: OpenXRFbSpatialAnchorManager

## The XR Tools pointer whose presses this node acts on.
@export var pointer: XRToolsFunctionPointer

## A new anchor gets one of these colours, picked at random.
@export var colors: PackedColorArray = PackedColorArray([Color.WHITE])

## Nodes in this group are anchor tokens: a press on one removes its anchor.
@export var token_group: StringName = &"anchor_tokens"

## A press places an anchor only on a body in one of these physics layers.
## The pieces of the room are in layer 21, panels are not.
@export_flags_3d_physics var surface_layers: int = 1 << 20

## Distance kept between a surface and the base of a token, in metres.
@export var surface_gap: float = 0.002


## Create an anchor where the pointer starts, standing upright. Does nothing
## while the pointer is switched off, like a press of the pointer itself.
func place_at_pointer() -> void:
	if not pointer.enabled:
		return
	_create(Transform3D(basis_facing(Vector3.UP), pointer.global_position))


## A basis whose Z axis points along [param normal]. A token stands on its Z
## axis, so this makes it stand on a surface that faces that way.
static func basis_facing(normal: Vector3) -> Basis:
	# looking_at() needs an "up" that is not parallel to the direction.
	var up := Vector3.BACK if absf(normal.dot(Vector3.UP)) > 0.99 else Vector3.UP
	return Basis.looking_at(-normal, up)


# Connected to the pointer's pointing_event signal.
func _on_pointing_event(event: XRToolsPointerEvent) -> void:
	if event.event_type != XRToolsPointerEvent.Type.PRESSED:
		return

	if event.target.is_in_group(token_group):
		_remove(event.target)
		return

	var surface := event.target as CollisionObject3D
	if not surface or surface.collision_layer & surface_layers == 0:
		return

	# The event says where the pointer hit, not which way the surface faces.
	# The pointer's own ray knows that.
	var ray: RayCast3D = pointer.get_node(^"RayCast")
	var normal := ray.get_collision_normal()
	if normal.is_zero_approx():
		return
	_create(Transform3D(basis_facing(normal), event.position + normal * surface_gap))


func _create(placement: Transform3D) -> void:
	var color := "#" + colors[randi() % colors.size()].to_html(false)
	Log.debug("anchors", "Asking the headset for an anchor", {"position": str(placement.origin), "color": color})
	# Whatever goes in this dictionary comes back as the anchor's custom_data.
	anchor_manager.create_anchor(placement, {"color": color})


func _remove(token: Node) -> void:
	# The manager parents each token to an XRAnchor3D whose tracker name is
	# the anchor's id.
	var anchor := token.get_parent() as XRAnchor3D
	if not anchor or not anchor_manager.get_anchor_uuids().has(anchor.tracker):
		Log.warn("anchors", "%s is not an anchor of this manager" % token.name)
		return
	anchor_manager.untrack_anchor(anchor.tracker)
