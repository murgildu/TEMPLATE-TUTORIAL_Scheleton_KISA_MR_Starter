extends SceneTree
## Loads every scene, script and resource of the project (addons excluded) and
## instantiates every scene, to catch broken references and script errors
## without a headset.
##
## Usage: godot --headless --xr-mode off --path . -s tools/check_project.gd

const SKIPPED_FOLDERS: PackedStringArray = ["res://addons", "res://.godot", "res://android", "res://builds"]
const CHECKED_EXTENSIONS: PackedStringArray = ["tscn", "tres", "gd", "gdshader"]


func _initialize() -> void:
	var failures: PackedStringArray = []
	var checked := 0

	for path in _collect("res://"):
		checked += 1
		var resource := ResourceLoader.load(path)
		if resource == null:
			failures.append(path + ": could not be loaded")
		elif resource is GDScript and not resource.can_instantiate():
			failures.append(path + ": script has errors")
		elif resource is PackedScene:
			var instance: Node = resource.instantiate()
			if instance == null:
				failures.append(path + ": scene could not be instantiated")
			else:
				instance.free()

	for failure in failures:
		printerr("FAILED  " + failure)
	print("Checked %d files, %d failed." % [checked, failures.size()])
	quit(1 if not failures.is_empty() else 0)


func _collect(folder: String) -> PackedStringArray:
	var found: PackedStringArray = []
	if folder.trim_suffix("/") in SKIPPED_FOLDERS:
		return found

	for file in DirAccess.get_files_at(folder):
		if file.get_extension() in CHECKED_EXTENSIONS:
			found.append(folder.path_join(file))
	for subfolder in DirAccess.get_directories_at(folder):
		found.append_array(_collect(folder.path_join(subfolder)))
	return found
