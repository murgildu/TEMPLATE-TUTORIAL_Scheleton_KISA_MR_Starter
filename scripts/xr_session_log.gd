extends Node
## Writes the XR session's life cycle to the log: whether XR started, what the
## headset supports, and when the app gains or loses focus.

## The XR Tools start node of the stage.
@export var start_xr: XRToolsStartXR


func _ready() -> void:
	if not start_xr:
		Log.error("xr", "XRSessionLog has no StartXR node assigned")
		return

	start_xr.xr_started.connect(_on_xr_started)
	start_xr.xr_ended.connect(_on_xr_ended)
	start_xr.xr_failed_to_initialize.connect(_on_xr_failed_to_initialize)


func _on_xr_started() -> void:
	var xr_interface := start_xr.xr_interface
	Log.info("xr", "Session has focus", {
		"interface": xr_interface.get_name(),
		"refresh_hz": start_xr.xr_frame_rate,
		"physics_hz": Engine.physics_ticks_per_second,
		"blend_mode": _blend_mode_name(xr_interface.environment_blend_mode),
		"blend_modes_supported": xr_interface.get_supported_environment_blend_modes().map(_blend_mode_name),
		"transparent_background": start_xr.get_xr_viewport().transparent_bg,
	})


func _on_xr_ended() -> void:
	Log.info("xr", "Session lost focus (headset removed or system menu open)")


func _on_xr_failed_to_initialize() -> void:
	Log.warn("xr", "XR did not start. Running as a flat desktop preview.")


func _blend_mode_name(mode: int) -> String:
	match mode:
		XRInterface.XR_ENV_BLEND_MODE_OPAQUE:
			return "opaque"
		XRInterface.XR_ENV_BLEND_MODE_ADDITIVE:
			return "additive"
		XRInterface.XR_ENV_BLEND_MODE_ALPHA_BLEND:
			return "alpha_blend"
	return str(mode)
