extends XRToolsFunctionPickup

## XRToolsFunctionPickup expects an analog pickup axis. On Quest hand tracking,
## the runtime may expose pinch only as a select_button press/release.
@export var select_pickup_button: String = "select_button"


func _on_button_pressed(button) -> void:
	if button == select_pickup_button:
		_on_grip_pressed()
	else:
		super._on_button_pressed(button)


func _on_button_released(button) -> void:
	if button == select_pickup_button:
		_on_grip_release()
	else:
		super._on_button_released(button)
