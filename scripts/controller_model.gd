extends OpenXRFbRenderModel
## Draws the controller model before the depth of the real world is written.
##
## With depth occlusion on, whatever is virtual and lies behind a real surface
## is hidden. The model of a controller sits exactly where the real controller
## is, so it would flicker or vanish. A material with a lower render priority
## than the EnvironmentDepth node is drawn before it and is never hidden.

## Has to be lower than Render Priority on the EnvironmentDepth node.
@export var render_priority: int = -100


func _ready() -> void:
	openxr_fb_render_model_loaded.connect(_on_render_model_loaded)
	if has_render_model_node():
		_on_render_model_loaded()


# The model comes from the headset once the session runs, so its materials
# can only be reached from here.
func _on_render_model_loaded() -> void:
	for mesh_instance: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		for surface in mesh_instance.mesh.get_surface_count():
			var material := mesh_instance.mesh.surface_get_material(surface)
			if material:
				material.render_priority = render_priority
