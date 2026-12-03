extends SceneTree
## Checks that the last export kept every property the scenes set.
##
## When Godot exports a project it does not copy scene files. It loads each
## scene, builds it, and saves the result in a compact form under
## .godot/exported/. A property can get lost on the way. That does not show on
## a computer, where the original scene files are used, only on the headset.
##
## This script compares every scene of the project with its exported form and
## lists what differs. Run it after an export:
##
## Usage: godot --headless --xr-mode off --path . -s tools/check_export.gd

const EXPORT_DIR := "res://.godot/exported"

# Properties that may differ without anything being lost. The export stores a
# 3D node's place as one transform, whatever the scene file spelled out. And
# "anchors_preset" only tells the editor which layout button to highlight; the
# anchors themselves are separate properties and are compared.
const NOT_COMPARED := ["transform", "position", "rotation", "scale", "rotation_edit_mode",
		"rotation_order", "top_level", "anchors_preset"]

var _differences := 0
var _compared := 0


func _initialize() -> void:
	var exported := _exported_scenes()
	if exported.is_empty():
		print("No exported scenes found in %s. Export the project first." % EXPORT_DIR)
		quit(1)
		return

	for path in _project_scenes("res://"):
		var key := "export-%s-%s.scn" % [path.md5_text(), path.get_file().get_basename()]
		if not exported.has(key):
			print("  FAIL  %s was not exported" % path)
			_differences += 1
			continue
		_compare(path, exported[key])

	print("Compared %d scenes with their exported form, %d difference(s)." % [_compared, _differences])
	quit(1 if _differences else 0)


func _exported_scenes() -> Dictionary:
	var found := {}
	if not DirAccess.dir_exists_absolute(EXPORT_DIR):
		return found
	for preset in DirAccess.get_directories_at(EXPORT_DIR):
		for file in DirAccess.get_files_at(EXPORT_DIR.path_join(preset)):
			if file.ends_with(".scn"):
				found[file] = EXPORT_DIR.path_join(preset).path_join(file)
	return found


func _project_scenes(folder: String) -> PackedStringArray:
	var scenes := PackedStringArray()
	for sub in DirAccess.get_directories_at(folder):
		if sub.begins_with(".") or (folder == "res://" and sub in ["addons", "android", "builds", "tools"]):
			continue
		scenes.append_array(_project_scenes(folder.path_join(sub)))
	for file in DirAccess.get_files_at(folder):
		if file.ends_with(".tscn"):
			scenes.append(folder.path_join(file))
	return scenes


func _compare(source_path: String, exported_path: String) -> void:
	var source := _properties(source_path)
	var exported := _properties(exported_path)
	_compared += 1

	var problems := PackedStringArray()
	for node: String in source:
		if not exported.has(node):
			problems.append("node %s is missing" % node)
			continue
		for property: String in source[node]:
			if not exported[node].has(property):
				problems.append("%s: %s is missing" % [node, property])
			elif exported[node][property] != source[node][property]:
				problems.append("%s: %s is %s, the scene file says %s" % [
						node, property, exported[node][property], source[node][property]])

	if problems.is_empty():
		print("  ok    " + source_path)
		return
	_differences += problems.size()
	print("  FAIL  " + source_path)
	for problem in problems:
		print("          " + problem)


# Every property the scene sets on its own nodes: node path -> name -> value as text.
func _properties(path: String) -> Dictionary:
	var packed: PackedScene = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
	var state := packed.get_state()
	var result := {}
	for node in state.get_node_count():
		var properties := {}
		for index in state.get_node_property_count(node):
			var property := String(state.get_node_property_name(node, index))
			if property in NOT_COMPARED:
				continue
			properties[property] = _as_text(state.get_node_property_value(node, index))
		result[String(state.get_node_path(node))] = properties
	return result


# Resources are compared by what they are, since each load makes new objects.
func _as_text(value: Variant) -> String:
	if value is Resource:
		if not value.resource_path.is_empty() and not value.resource_path.contains("::"):
			return value.resource_path
		return value.get_class()
	return var_to_str(value)
