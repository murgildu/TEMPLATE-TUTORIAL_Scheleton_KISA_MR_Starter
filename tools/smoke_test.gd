extends SceneTree
## Desktop smoke test: runs the main stage without a headset and checks the
## behaviour that does not need one: physics, the start area, the pinch-to-grab
## adapter, the passthrough switch and the log hooks.
##
## Usage: godot --headless --xr-mode off --fixed-fps 60 --path . -s tools/smoke_test.gd

var _fail := 0

func _check(what: String, ok: bool, detail = "") -> void:
	print(("  ok    " if ok else "  FAIL  ") + what + ("" if ok else "  -> " + str(detail)))
	if not ok: _fail += 1

func _frames(n: int) -> void:
	for i in n:
		await physics_frame

func _initialize() -> void:
	var stage: Node3D = load("res://stages/mr_room.tscn").instantiate()
	root.add_child(stage)
	await _frames(60)   # lets StartArea.place() (0.5 s timer) run

	var log_node := root.get_node("Log")
	var area: Node3D = stage.get_node("StartArea")
	var ball: RigidBody3D = stage.get_node("StartArea/Ball")
	var rig := stage.get_node("XRRig")
	var left: XRController3D = rig.get_node("LeftController")
	var pickup = left.get_node("FunctionPickup")
	var visuals: XRController3D = rig.get_node("LeftControllerVisuals")
	var panel_text: Label3D = stage.get_node("StartArea/LogPanel/Text")

	print("scene tree:"); stage.print_tree_pretty()

	_check("ball hovers frozen at its authored spot", ball.freeze and ball.position.is_equal_approx(Vector3(0.12, 1.1, -0.45)), [ball.freeze, ball.position])
	_check("pickup node uses the select_button adapter", pickup.get_script().resource_path.ends_with("select_button_pickup.gd"), pickup.get_script().resource_path)
	_check("pickup found its controller", pickup._controller == left, pickup._controller)
	_check("ball is on layer 3 and collides with layer 1", ball.collision_layer == 4 and (ball.collision_mask & 1) == 1, [ball.collision_layer, ball.collision_mask])
	_check("controller visuals hidden without tracking", not visuals.visible)
	_check("log panel shows entries", panel_text.text.contains("[app]"), panel_text.text.left(80))

	# Pinch with a tracked hand arrives as select_button: the adapter must grab.
	# Real detection path: bring the (untracked) controller node to the hovering,
	# frozen ball and let the pickup's grab area find it through the physics engine.
	_check("far away, the grab area sees nothing", pickup._object_in_grab_area.is_empty(), pickup._object_in_grab_area)
	left.global_position = ball.global_position + Vector3(0.1, 0.0, 0.1)
	await _frames(6)
	_check("near the frozen ball, the grab area detects it", ball in pickup._object_in_grab_area, pickup._object_in_grab_area)
	pickup._update_closest_object()
	_check("the ball is the closest pickable", pickup.closest_object == ball, pickup.closest_object)
	left.button_pressed.emit("select_button")
	await _frames(5)
	_check("select_button press picks the ball up", ball.is_picked_up(), ball.is_picked_up())
	left.button_released.emit("select_button")
	await _frames(5)
	_check("select_button release drops it", not ball.is_picked_up())
	_check("dropped ball is no longer frozen", not ball.freeze)

	await _frames(150)
	_check("ball came to rest on the fallback floor", absf(ball.global_position.y - 0.08) < 0.03, ball.global_position)

	area.place()
	await _frames(45)
	_check("place() brings the ball back and holds it", ball.freeze and ball.position.is_equal_approx(Vector3(0.12, 1.1, -0.45)), [ball.freeze, ball.position])

	# Passthrough switch: state changes must reach the environment and the log.
	var switch := stage.get_node("PassthroughSwitch")
	var environment: Environment = stage.get_node("WorldEnvironment").environment
	var seen := []
	switch.passthrough_changed.connect(func(on): seen.append(on))
	switch.set_enabled(false)
	_check("passthrough off gives an opaque background", environment.background_color.a == 1.0 and seen == [false], [environment.background_color, seen])
	switch.toggle()
	_check("toggle() asks for passthrough again", switch.enabled, switch.enabled)

	# Session log handler with whatever interface object exists on desktop.
	stage.get_node("SessionLog")._on_xr_started()
	stage.get_node("XRRig/LeftHand/InputLog")._on_tracking_changed(true)
	left.get_node("InputLog")._on_profile_changed("left")
	var recent := "\n".join(log_node.recent(40))
	for expected in ["Pressed select_button", "Picked up Ball", "Dropped the held object", "Session has focus", "Tracking found", "Interaction profile is now", "Placed in front of the user"]:
		_check("log has: " + expected, recent.contains(expected))
	print("recent log:"); print(recent)

	print("SMOKE RESULT: %d failure(s)" % _fail)
	quit(1 if _fail else 0)
