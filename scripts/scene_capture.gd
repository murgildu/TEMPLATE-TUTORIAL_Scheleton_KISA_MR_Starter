extends Node
## Keeps the virtual copy of the room in step with the headset's room scan.
##
## The Scene Manager loads the saved scan by itself when the session starts.
## This node handles the cases around that: no scan exists yet, the user asks
## for a new one, a scan was just finished or cancelled, or the app has not
## been given permission to read spatial data.
##
## Log entries use two tags. "room" says what is loaded at the moment, and the
## log panel keeps the newest of those in view. "scan" follows a scan request.

## Emitted when every piece of the room has been created, at start and after
## each scan.
signal room_loaded

## The Scene Manager, a child of the XROrigin3D.
@export var scene_manager: OpenXRFbSceneManager

## Shortest time between two scan requests, in seconds.
@export var rescan_cooldown: float = 1.0

const SCENE_PERMISSION := "com.oculus.permission.USE_SCENE"

# Entities arrive one by one with no "finished" signal. Their labels are
# counted and reported together once no more have arrived for a moment.
const SUMMARY_DELAY := 0.5

var _last_request_msec: int = -100000
var _label_counts: Dictionary[String, int] = {}
var _summary_timer: Timer


func _ready() -> void:
	if not scene_manager:
		Log.error("room", "SceneCapture has no Scene Manager assigned")
		return

	_summary_timer = Timer.new()
	_summary_timer.one_shot = true
	_summary_timer.wait_time = SUMMARY_DELAY
	_summary_timer.timeout.connect(_log_summary)
	add_child(_summary_timer)

	scene_manager.openxr_fb_scene_data_missing.connect(_on_scene_data_missing)
	scene_manager.openxr_fb_scene_capture_completed.connect(_on_scene_capture_completed)
	scene_manager.openxr_fb_scene_anchor_created.connect(_on_scene_anchor_created)
	get_tree().on_request_permissions_result.connect(_on_request_permissions_result)


## Ask the headset to scan the room. This opens the system's room setup and
## the app loses focus until the user finishes or cancels it.
func rescan() -> void:
	var now := Time.get_ticks_msec()
	if now - _last_request_msec < rescan_cooldown * 1000.0:
		return
	_last_request_msec = now

	if not scene_manager.is_scene_capture_supported():
		Log.warn("scan", "This headset or runtime cannot scan the room from an app")
		return

	Log.info("scan", "Asking the headset for a room scan")
	if not scene_manager.request_scene_capture():
		Log.warn("scan", "The headset did not start the room scan")


func _on_scene_data_missing() -> void:
	if not _has_scene_permission():
		Log.warn("room", "The app may not read spatial data yet. Asking for permission.")
		OS.request_permission(SCENE_PERMISSION)
		return

	Log.info("room", "The headset has no scan of this room")
	rescan()


func _on_scene_capture_completed(success: bool) -> void:
	if not success:
		Log.warn("scan", "The room scan was cancelled or failed. The previous room is kept.")
		return

	# The user may have changed anything, so the room is built again from scratch.
	Log.info("scan", "Room scan finished. Rebuilding the room.")
	_reload_room()


func _on_request_permissions_result(permission: String, granted: bool) -> void:
	if permission != SCENE_PERMISSION:
		return
	if granted:
		Log.info("room", "Spatial data permission granted. Loading the room.")
		_reload_room()
	else:
		Log.warn("room", "Spatial data permission denied. The room cannot be loaded.")


func _on_scene_anchor_created(_scene_node: Object, spatial_entity: Object) -> void:
	var labels: PackedStringArray = spatial_entity.get_semantic_labels()
	var label := labels[0] if not labels.is_empty() else "unlabelled"
	_label_counts[label] = _label_counts.get(label, 0) + 1
	_summary_timer.start()


func _reload_room() -> void:
	if scene_manager.are_scene_anchors_created():
		scene_manager.remove_scene_anchors()

	var result := scene_manager.create_scene_anchors()
	if result != OK:
		Log.error("room", "Could not load the room: " + error_string(result))


func _log_summary() -> void:
	var total := 0
	for count in _label_counts.values():
		total += count
	Log.info("room", "Room loaded: %d pieces" % total, _label_counts)
	_label_counts = {}
	room_loaded.emit()


func _has_scene_permission() -> bool:
	return OS.get_name() != "Android" or SCENE_PERMISSION in OS.get_granted_permissions()
