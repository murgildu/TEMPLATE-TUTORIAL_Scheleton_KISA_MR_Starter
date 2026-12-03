extends XRController3D
## Shows this node's children (controller model, button hints) only while a
## physical controller drives the tracker.
##
## With hands and controllers both enabled, the same tracker follows a tracked
## hand once the controller is put down. Without this the controller model
## would be drawn in an empty hand.

## A profile containing any of these is treated as a tracked hand.
@export var hand_profile_markers: PackedStringArray = PackedStringArray(["hand_interaction", "simple_controller"])


func _ready() -> void:
	profile_changed.connect(_on_profile_changed)
	tracking_changed.connect(_on_tracking_changed)
	_refresh()


func _on_profile_changed(_role: String) -> void:
	_refresh()


func _on_tracking_changed(_tracking: bool) -> void:
	_refresh()


func _refresh() -> void:
	visible = get_has_tracking_data() and not _is_hand_profile()


func _is_hand_profile() -> bool:
	var controller_tracker := XRServer.get_tracker(tracker) as XRControllerTracker
	if not controller_tracker:
		return false

	for marker in hand_profile_markers:
		if controller_tracker.profile.contains(marker):
			return true
	return false
