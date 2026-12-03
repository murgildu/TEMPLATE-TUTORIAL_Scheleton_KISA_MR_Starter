extends Node
## Turns one button of one hand into signals.
##
## Connect [signal pressed] to any method in the editor's Node dock and the
## button mapping is visible in the scene tree instead of hidden in a script.
## The [member action] is a name from the action map (openxr_action_map.tres),
## for example "menu_button", "trigger_click", "ax_button" or "by_button".

## Emitted when the button goes down.
signal pressed

## Emitted when the button comes back up.
signal released

## Which hand the button belongs to.
@export_enum("left_hand", "right_hand") var hand: String = "left_hand"

## Name of the action in the action map.
@export var action: String = "menu_button"

var _tracker: XRPositionalTracker


func _ready() -> void:
	XRServer.tracker_added.connect(_on_tracker_added)
	_bind(XRServer.get_tracker(hand))


func _on_tracker_added(tracker_name: StringName, _type: int) -> void:
	if tracker_name == hand:
		_bind(XRServer.get_tracker(hand))


func _bind(tracker: XRPositionalTracker) -> void:
	if not tracker or tracker == _tracker:
		return
	_tracker = tracker
	_tracker.button_pressed.connect(_on_button_pressed)
	_tracker.button_released.connect(_on_button_released)


func _on_button_pressed(action_name: String) -> void:
	if action_name == action:
		Log.debug("controls", "%s: %s on %s" % [name, action, hand])
		pressed.emit()


func _on_button_released(action_name: String) -> void:
	if action_name == action:
		released.emit()
