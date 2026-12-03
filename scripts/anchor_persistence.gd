extends Node
## Remembers which anchors exist, so they come back the next time the app runs.
##
## The headset stores where each anchor is, under an id, and nothing else
## about it. So the app keeps its own record: a JSON file with the id of every
## anchor and the data that belongs to it (here, a colour). [method load_saved]
## gives those ids back to the Spatial Anchor Manager, which asks the headset
## where they are.
##
## The record changes in two cases only: the headset confirms a new anchor, or
## the user removes one. An anchor that cannot be loaded keeps its record.

## The Spatial Anchor Manager, a child of the XROrigin3D.
@export var anchor_manager: OpenXRFbSpatialAnchorManager

## Where the record is kept.
@export var file_path: String = "user://anchors.json"

# Anchor id -> the custom data saved with it.
var _records: Dictionary = {}

# Ids the headset has been asked for and has not answered yet.
var _requested: Dictionary[String, bool] = {}


func _ready() -> void:
	_read()
	if not anchor_manager:
		Log.error("anchors", "AnchorPersistence has no Spatial Anchor Manager assigned")
		return

	anchor_manager.openxr_fb_spatial_anchor_tracked.connect(_on_anchor_tracked)
	anchor_manager.openxr_fb_spatial_anchor_untracked.connect(_on_anchor_untracked)
	anchor_manager.openxr_fb_spatial_anchor_create_failed.connect(_on_anchor_create_failed)
	anchor_manager.openxr_fb_spatial_anchor_load_failed.connect(_on_anchor_load_failed)
	anchor_manager.openxr_fb_spatial_anchor_track_failed.connect(_on_anchor_track_failed)

	var xr_interface := XRServer.find_interface("OpenXR")
	if xr_interface:
		xr_interface.session_stopping.connect(_on_session_stopping)


## Ask the headset for every saved anchor that is not in the scene yet.
##
## Safe to call more than once. It has to be called again after a session
## restart, such as the one a room scan causes, because the manager drops its
## anchors when a session stops.
func load_saved() -> void:
	var in_scene: Dictionary = {}
	for id: StringName in anchor_manager.get_anchor_uuids():
		in_scene[String(id)] = true

	var wanted: Array[StringName] = []
	var wanted_data: Dictionary = {}
	for id: String in _records:
		if not in_scene.has(id) and not _requested.has(id):
			wanted.append(StringName(id))
			wanted_data[id] = _records[id]
			_requested[id] = true

	if wanted.is_empty():
		return

	Log.info("anchors", "Loading saved anchors", {"count": wanted.size()})
	# The last argument would erase every anchor the headset knows and this
	# list does not name. Only part of the record may be asked for here, so
	# that must stay off.
	anchor_manager.load_anchors(wanted, wanted_data, OpenXRFbSpatialEntity.STORAGE_LOCAL, false)


## Number of anchors in the record.
func saved_count() -> int:
	return _records.size()


# When a session stops the manager drops every anchor, and with them any
# answer still on its way.
func _on_session_stopping() -> void:
	_requested.clear()


# The manager emits this once the anchor is stored on the headset and its
# token is in the scene: is_new for one just created, not for one loaded.
func _on_anchor_tracked(_anchor_node: Object, entity: Object, is_new: bool) -> void:
	var id := String(entity.uuid)
	if is_new:
		_records[id] = entity.custom_data
		_write()
		Log.info("anchors", "Anchor %s saved" % _short(id), _counts())
		return

	Log.debug("anchors", "Anchor %s loaded" % _short(id))
	_answered(id)


# The manager emits this only when an anchor is removed on purpose, with
# untrack_anchor(). It also erases the anchor from the headset.
func _on_anchor_untracked(_anchor_node: Object, entity: Object) -> void:
	var id := String(entity.uuid)
	_records.erase(id)
	_write()
	Log.info("anchors", "Anchor %s removed" % _short(id), _counts())


func _on_anchor_create_failed(_placement: Transform3D, _custom_data: Dictionary) -> void:
	Log.warn("anchors", "The headset could not create the anchor")


func _on_anchor_load_failed(uuid: StringName, _custom_data: Dictionary, _location: int) -> void:
	Log.warn("anchors", "Anchor %s could not be loaded. Its record is kept." % _short(uuid))
	_answered(String(uuid))


func _on_anchor_track_failed(entity: Object) -> void:
	Log.warn("anchors", "Anchor %s could not be tracked. Its record is kept." % _short(entity.uuid))
	_answered(String(entity.uuid))


# One summary once the headset has answered for every anchor asked for.
func _answered(id: String) -> void:
	if _requested.erase(id) and _requested.is_empty():
		Log.info("anchors", "Saved anchors loaded", _counts())


func _counts() -> Dictionary:
	return {"in_room": anchor_manager.get_anchor_uuids().size(), "saved": _records.size()}


func _short(id: String) -> String:
	return id.left(6).to_upper()


func _read() -> void:
	if not FileAccess.file_exists(file_path):
		return

	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(file_path))
	if parsed is Dictionary:
		_records = parsed
		Log.info("anchors", "Found a record of %d saved anchors" % _records.size())
	else:
		Log.error("anchors", "The anchor record cannot be read: " + file_path)


func _write() -> void:
	var file := FileAccess.open(file_path, FileAccess.WRITE)
	if not file:
		Log.error("anchors", "The anchor record cannot be written: " + error_string(FileAccess.get_open_error()))
		return
	file.store_string(JSON.stringify(_records, "\t"))
