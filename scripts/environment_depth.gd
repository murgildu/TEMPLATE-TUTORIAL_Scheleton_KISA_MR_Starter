extends OpenXRMetaEnvironmentDepth
## Lets real things hide the virtual things behind them.
##
## The headset can measure how far away the real world is in every direction:
## a depth map. While this node is visible it writes that map into the depth
## buffer before the rest of the scene is drawn, so whatever is virtual and
## lies behind a real surface is not drawn there.
##
## Measuring costs performance, so the headset only does it while asked to.
## This script asks while the node is visible and a session is running, and
## stops asking otherwise. To switch occlusion on or off, show or hide the
## node.

## Leave the user's own hands out of the depth map, so that the hand meshes
## drawn over them are not hidden by them.
@export var remove_hands: bool = true

var _session_running: bool = false


func _ready() -> void:
	visibility_changed.connect(_update)

	var xr_interface := XRServer.find_interface("OpenXR") as OpenXRInterface
	if xr_interface:
		xr_interface.session_begun.connect(_on_session_begun)
		xr_interface.session_stopping.connect(_on_session_stopping)
		_session_running = xr_interface.get_session_state() in [
				OpenXRInterface.SESSION_STATE_SYNCHRONIZED,
				OpenXRInterface.SESSION_STATE_VISIBLE,
				OpenXRInterface.SESSION_STATE_FOCUSED]
	_update()


func _on_session_begun() -> void:
	_session_running = true
	_update()


func _on_session_stopping() -> void:
	_session_running = false
	_update()


func _update() -> void:
	# The part of the plugin that talks to the headset's depth sensor.
	var depth: Object = Engine.get_singleton(&"OpenXRMetaEnvironmentDepthExtension")
	if not depth:
		return

	var wanted := is_visible_in_tree() and _session_running
	if wanted == depth.is_environment_depth_started():
		return

	if not wanted:
		depth.stop_environment_depth()
		Log.info("depth", "Depth occlusion is off")
		return

	if not depth.is_environment_depth_supported():
		Log.warn("depth", "This headset cannot measure depth. Real things will not hide virtual ones.")
		return

	depth.start_environment_depth()
	var hands_removed: bool = remove_hands and depth.is_hand_removal_supported()
	if hands_removed:
		depth.set_hand_removal_enabled(true)
	Log.info("depth", "Depth occlusion is on", {"hands_left_out": hands_removed})
