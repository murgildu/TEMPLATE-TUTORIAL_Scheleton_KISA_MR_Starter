extends Node
## Writes what a tracked node receives to the log. Add it as a child of an
## XRController3D to log buttons, the active interaction profile, tracking and
## pickups; or as a child of a hand XRNode3D to log hand tracking.
##
## This is how to find out which actions a headset emits for tracked hands
## compared with controllers.
##
## Buttons and tracking changes are logged at debug level, because there are
## a lot of them: they are always in the log file, and on the log panel only
## when its lowest level is set to Debug. Profile changes and pickups are
## logged at info level.

var _tag: String = "input"

@onready var _tracked_node := get_parent() as XRNode3D


func _ready() -> void:
	if not _tracked_node:
		Log.error(_tag, "%s must be a child of an XRController3D or XRNode3D" % get_path())
		return

	_tag = "input:" + String(_tracked_node.tracker).trim_prefix("/user/")
	_tracked_node.tracking_changed.connect(_on_tracking_changed)

	var controller := _tracked_node as XRController3D
	if not controller:
		return

	controller.button_pressed.connect(_on_button_pressed)
	controller.button_released.connect(_on_button_released)
	controller.profile_changed.connect(_on_profile_changed)

	var pickup := controller.get_node_or_null(^"FunctionPickup")
	if pickup:
		pickup.has_picked_up.connect(_on_picked_up)
		pickup.has_dropped.connect(_on_dropped)


func _on_tracking_changed(tracking: bool) -> void:
	var data := {}
	var hand_tracker := XRServer.get_tracker(_tracked_node.tracker) as XRHandTracker
	if hand_tracker and tracking:
		data["source"] = _hand_source_name(hand_tracker.hand_tracking_source)
	Log.debug(_tag, "Tracking found" if tracking else "Tracking lost", data)


func _on_button_pressed(action: String) -> void:
	Log.debug(_tag, "Pressed " + action)


func _on_button_released(action: String) -> void:
	Log.debug(_tag, "Released " + action)


func _on_profile_changed(_role: String) -> void:
	var tracker := XRServer.get_tracker(_tracked_node.tracker) as XRControllerTracker
	Log.info(_tag, "Interaction profile is now " + (tracker.profile if tracker else "unknown"))


func _on_picked_up(what: Node) -> void:
	Log.info(_tag, "Picked up " + String(what.name))


func _on_dropped() -> void:
	Log.info(_tag, "Dropped the held object")


func _hand_source_name(source: XRHandTracker.HandTrackingSource) -> String:
	match source:
		XRHandTracker.HAND_TRACKING_SOURCE_UNOBSTRUCTED:
			return "optical"
		XRHandTracker.HAND_TRACKING_SOURCE_CONTROLLER:
			return "inferred from controller"
	return "unknown"
