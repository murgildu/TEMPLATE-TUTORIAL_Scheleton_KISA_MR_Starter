extends Node3D
## The triangle mesh the headset captured of the whole room, drawn as a
## wireframe. It is for looking at only and has no collision: physics uses
## the labelled surfaces instead.
##
## The Scene Manager creates this scene for the entity labelled "global_mesh"
## and calls [method setup_scene].

## Material used to draw the mesh.
@export var material: Material


## Called by the Scene Manager. [param entity] is an OpenXRFbSpatialEntity.
func setup_scene(entity: Object) -> void:
	var source: Array = entity.get_triangle_mesh()
	if source.is_empty():
		return

	# The wireframe shader finds triangle edges from the vertex number, which
	# only works when no vertex is shared between triangles. So every triangle
	# gets three vertices of its own.
	var source_vertices: PackedVector3Array = source[Mesh.ARRAY_VERTEX]
	var source_indices: PackedInt32Array = source[Mesh.ARRAY_INDEX]
	var vertices := PackedVector3Array()
	vertices.resize(source_indices.size())
	for i in source_indices.size():
		vertices[i] = source_vertices[source_indices[i]]

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

	var mesh_instance := MeshInstance3D.new()
	mesh_instance.mesh = mesh
	mesh_instance.material_override = material
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh_instance)
