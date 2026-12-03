extends StaticBody3D
## One detected piece of the real room: a floor, a wall, a table...
##
## The Scene Manager creates one instance of this scene for every entity of
## the headset's room scan, parents it to an XRAnchor3D that the headset keeps
## in the right place, and then calls [method setup_scene].
##
## The physics shape goes directly under this body, so real surfaces stop
## virtual objects. Everything visible goes under the Overlay node, so the
## overlay can be hidden without removing the collision.

## Material drawn over the surface. Each variant of this scene sets its own.
@export var material: Material

@onready var _overlay: Node3D = $Overlay
@onready var _label: Label3D = $Overlay/Label


## Called by the Scene Manager. [param entity] is an OpenXRFbSpatialEntity.
func setup_scene(entity: Object) -> void:
	var labels: PackedStringArray = entity.get_semantic_labels()
	_label.text = ", ".join(labels).capitalize() if not labels.is_empty() else "Unlabelled"

	var collision_shape: Node3D = entity.create_collision_shape()
	if collision_shape:
		add_child(collision_shape)

	var mesh_instance: MeshInstance3D = entity.create_mesh_instance()
	if mesh_instance:
		mesh_instance.material_override = material
		mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_overlay.add_child(mesh_instance)
