extends Node
## Switches between passthrough (the real room is visible) and an opaque
## background (plain VR).
##
## The actual switching is done by the XR Tools start node. This node also
## keeps the environment background in step with it, and applies the wanted
## state again each time the session gains focus.

## Emitted after the state has been applied.
signal passthrough_changed(enabled: bool)

## The XR Tools start node of the stage.
@export var start_xr: XRToolsStartXR

## The environment whose background is cleared for passthrough.
@export var world_environment: WorldEnvironment

## Whether passthrough is wanted. Applied when the session starts.
@export var enabled: bool = true

## Background colour shown while passthrough is off.
@export var opaque_background: Color = Color(0.04, 0.07, 0.12)


func _ready() -> void:
	if not start_xr or not world_environment:
		Log.error("passthrough", "PassthroughSwitch needs a StartXR node and a WorldEnvironment")
		return

	start_xr.xr_started.connect(_apply)


## Turn passthrough on or off.
func set_enabled(value: bool) -> void:
	enabled = value
	_apply()


## Flip between passthrough and the opaque background.
func toggle() -> void:
	set_enabled(not enabled)


func _apply() -> void:
	# XR Tools turns its own flag back off when the headset refuses.
	start_xr.enable_passthrough = enabled
	var active := start_xr.enable_passthrough
	if enabled and not active:
		Log.warn("passthrough", "This headset or runtime did not accept passthrough")

	world_environment.environment.background_color = Color(0, 0, 0, 0) if active else opaque_background
	Log.info("passthrough", "Passthrough is " + ("on" if active else "off"))
	passthrough_changed.emit(active)
