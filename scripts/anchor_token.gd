extends XRToolsInteractableArea
## The visible part of a spatial anchor: a marker fixed to a spot in the room.
##
## The Spatial Anchor Manager creates one instance of this scene for every
## anchor, parents it to an XRAnchor3D that the headset keeps in place, and
## then calls [method setup_scene].
##
## The token stands on its local Z axis: the base is at the origin and the orb
## is above it along +Z. Whoever places an anchor points Z away from the
## surface.

## Colour of a token whose anchor carries none.
@export var default_color: Color = Color(0.392, 0.91, 0.863)

@onready var _orb: MeshInstance3D = $Orb
@onready var _ring: MeshInstance3D = $Ring
@onready var _highlight: MeshInstance3D = $Highlight
@onready var _shape: CollisionShape3D = $CollisionShape3D
@onready var _label: Label3D = $Label


## Called by the Spatial Anchor Manager. [param entity] is an
## OpenXRFbSpatialEntity. Its custom data is what the app saved with the
## anchor: here, a colour.
func setup_scene(entity: Object) -> void:
	var data: Dictionary = entity.custom_data
	var color := Color.from_string(str(data.get("color", "")), default_color)

	# Both materials are marked "local to scene" in the token scene, so every
	# token already has its own copy and colouring one leaves the others alone.
	var orb_material: StandardMaterial3D = _orb.get_surface_override_material(0)
	orb_material.albedo_color = color
	orb_material.emission = color
	var ring_material: StandardMaterial3D = _ring.get_surface_override_material(0)
	ring_material.albedo_color = color

	_label.text = str(entity.uuid).left(6).to_upper()
	_label.modulate = color.lightened(0.3)

	# A saved anchor exists before the headset has recognised its place in the
	# room, and the headset can lose it again. The XRAnchor3D reports both.
	var anchor := get_parent() as XRAnchor3D
	if anchor:
		anchor.tracking_changed.connect(_on_tracking_changed)
		_on_tracking_changed(anchor.get_has_tracking_data())


# An anchor that is not located has no position: its node sits wherever it
# was last. Keep the token out of sight and out of the pointer's way.
func _on_tracking_changed(tracking: bool) -> void:
	visible = tracking
	_shape.set_deferred(&"disabled", not tracking)
	Log.debug("anchors", "Anchor %s is %s" % [_label.text, "in place" if tracking else "not located"])


# Connected to this node's own pointer_event signal, which XR Tools' pointer
# emits on whatever it points at.
func _on_pointer_event(event: XRToolsPointerEvent) -> void:
	match event.event_type:
		XRToolsPointerEvent.Type.ENTERED:
			_highlight.visible = true
		XRToolsPointerEvent.Type.EXITED:
			_highlight.visible = false
