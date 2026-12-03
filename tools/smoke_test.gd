extends SceneTree
## Desktop smoke test: runs the main stage without a headset and checks the
## behaviour that does not need one: physics, the start area, the pinch-to-grab
## adapter, the passthrough switch, the room blueprints, the controls and the
## log.
##
## The headset's room scan is replaced by a stand-in entity that answers the
## same calls as an OpenXRFbSpatialEntity.
##
## Usage: godot --headless --xr-mode off --fixed-fps 60 --path . -s tools/smoke_test.gd

const BALL_SPOT := Vector3(0.12, 1.1, -0.45)

var _failures := 0


## Stands in for an OpenXRFbSpatialEntity: a flat 1.0 x 0.6 m piece of the room.
class FakeEntity:
	extends RefCounted

	var labels: PackedStringArray

	func _init(p_labels: PackedStringArray) -> void:
		labels = p_labels

	func get_semantic_labels() -> PackedStringArray:
		return labels

	func create_collision_shape() -> Node3D:
		var shape := BoxShape3D.new()
		shape.size = Vector3(1.0, 0.6, 0.02)
		var collision_shape := CollisionShape3D.new()
		collision_shape.shape = shape
		return collision_shape

	func create_mesh_instance() -> MeshInstance3D:
		var mesh := QuadMesh.new()
		mesh.size = Vector2(1.0, 0.6)
		var mesh_instance := MeshInstance3D.new()
		mesh_instance.mesh = mesh
		return mesh_instance

	func get_triangle_mesh() -> Array:
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([
				Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(1, 1, 0), Vector3(0, 1, 0)])
		arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
		return arrays


func _check(what: String, ok: bool, detail: Variant = "") -> void:
	print(("  ok    " if ok else "  FAIL  ") + what + ("" if ok else "  -> " + str(detail)))
	if not ok:
		_failures += 1


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


func _initialize() -> void:
	var stage: Node3D = load("res://stages/mr_room.tscn").instantiate()
	root.add_child(stage)
	await _frames(60)  # lets StartArea.place() run after its settle time

	print("scene tree:")
	stage.print_tree_pretty()

	await _test_start_area_and_pickup(stage)
	_test_passthrough_switch(stage)
	await _test_room_surfaces(stage)
	await _test_room_mesh_and_controls(stage)
	await _test_scene_capture(stage)
	await _test_log(stage)

	print("SMOKE RESULT: %d failure(s)" % _failures)
	quit(1 if _failures else 0)


func _test_start_area_and_pickup(stage: Node3D) -> void:
	var area: Node3D = stage.get_node("StartArea")
	var ball: RigidBody3D = stage.get_node("StartArea/Ball")
	var left: XRController3D = stage.get_node("XRRig/LeftController")
	var pickup: Node3D = left.get_node("FunctionPickup")
	var visuals: XRController3D = stage.get_node("XRRig/LeftControllerVisuals")

	_check("ball hovers frozen at its authored spot",
			ball.freeze and ball.position.is_equal_approx(BALL_SPOT), [ball.freeze, ball.position])
	_check("pickup node uses the select_button adapter",
			pickup.get_script().resource_path.ends_with("select_button_pickup.gd"))
	_check("pickup found its controller", pickup._controller == left, pickup._controller)
	_check("ball is on layer 3 and collides with layer 1",
			ball.collision_layer == 4 and (ball.collision_mask & 1) == 1,
			[ball.collision_layer, ball.collision_mask])
	_check("controller visuals hidden without tracking", not visuals.visible)

	# Bring the (untracked) controller node to the hovering, frozen ball and let
	# the pickup's grab area find it through the physics engine.
	_check("far away, the grab area sees nothing", pickup._object_in_grab_area.is_empty())
	left.global_position = ball.global_position + Vector3(0.1, 0.0, 0.1)
	await _frames(6)
	_check("near the frozen ball, the grab area detects it", ball in pickup._object_in_grab_area)
	pickup._update_closest_object()
	_check("the ball is the closest pickable", pickup.closest_object == ball, pickup.closest_object)

	# A pinch with a tracked hand arrives as select_button: the adapter must grab.
	left.button_pressed.emit("select_button")
	await _frames(5)
	_check("select_button press picks the ball up", ball.is_picked_up())
	left.button_released.emit("select_button")
	await _frames(5)
	_check("select_button release drops it", not ball.is_picked_up())
	_check("dropped ball is no longer frozen", not ball.freeze)
	left.position = Vector3(-0.3, 1.1, -0.35)

	await _frames(150)
	_check("ball came to rest on the fallback floor",
			absf(ball.global_position.y - 0.08) < 0.03, ball.global_position)

	area.place()
	await _frames(45)
	_check("place() brings the ball back and holds it",
			ball.freeze and ball.position.is_equal_approx(BALL_SPOT), [ball.freeze, ball.position])


func _test_passthrough_switch(stage: Node3D) -> void:
	var switch := stage.get_node("PassthroughSwitch")
	var environment: Environment = stage.get_node("WorldEnvironment").environment
	var seen := []
	switch.passthrough_changed.connect(func(on: bool) -> void: seen.append(on))
	switch.set_enabled(false)
	_check("passthrough off gives an opaque background",
			environment.background_color.a == 1.0 and seen == [false], [environment.background_color, seen])
	switch.toggle()
	_check("toggle() asks for passthrough again", switch.enabled)


func _test_room_surfaces(stage: Node3D) -> void:
	var ball: RigidBody3D = stage.get_node("StartArea/Ball")

	# A table top 75 cm above the floor. The Scene Manager would parent the
	# scene to an XRAnchor3D; a plain Node3D turned to face up does the same job.
	var table_anchor := Node3D.new()
	table_anchor.position = Vector3(1.5, 0.75, 0.0)
	table_anchor.rotation.x = -PI / 2.0
	stage.add_child(table_anchor)
	var table: StaticBody3D = load("res://blueprints/room/surface_furniture.tscn").instantiate()
	table_anchor.add_child(table)
	table.setup_scene(FakeEntity.new(PackedStringArray(["table"])))

	var overlay: Node3D = table.get_node("Overlay")
	var overlay_meshes := overlay.find_children("*", "MeshInstance3D", false, false)
	_check("table: label shows the semantic label", table.get_node("Overlay/Label").text == "Table",
			table.get_node("Overlay/Label").text)
	_check("table: collision shape sits directly under the body",
			table.find_children("*", "CollisionShape3D", false, false).size() == 1)
	_check("table: overlay mesh uses the furniture material",
			overlay_meshes.size() == 1
			and overlay_meshes[0].material_override.resource_path.ends_with("room_furniture.tres"))
	_check("table: on Static World (1) and Pointable Objects (21)", table.collision_layer == 1 + (1 << 20),
			table.collision_layer)
	_check("table: overlay is in the room_overlays group", overlay.is_in_group("room_overlays"))

	ball.freeze = false
	ball.global_position = Vector3(1.5, 1.2, 0.0)
	await _frames(120)
	_check("a ball dropped over the table rests on it",
			absf(ball.global_position.y - 0.84) < 0.03, ball.global_position)

	overlay.visible = false
	await _frames(30)
	_check("hiding the overlay leaves the ball on the table",
			absf(ball.global_position.y - 0.84) < 0.03, ball.global_position)

	# A door frame is shown and can be pointed at, but must not stop objects.
	var door: StaticBody3D = load("res://blueprints/room/surface_door.tscn").instantiate()
	stage.add_child(door)
	door.setup_scene(FakeEntity.new(PackedStringArray(["door_frame"])))
	_check("door: pointable only, not solid", door.collision_layer == 1 << 20, door.collision_layer)
	_check("door: label", door.get_node("Overlay/Label").text == "Door Frame", door.get_node("Overlay/Label").text)

	var unlabelled: StaticBody3D = load("res://blueprints/room/room_surface.tscn").instantiate()
	stage.add_child(unlabelled)
	unlabelled.setup_scene(FakeEntity.new(PackedStringArray()))
	_check("an entity without labels still gets a readable label",
			unlabelled.get_node("Overlay/Label").text == "Unlabelled")

	for node: Node in [table_anchor, door, unlabelled]:
		node.queue_free()
	stage.get_node("StartArea").place()
	await _frames(45)


func _test_room_mesh_and_controls(stage: Node3D) -> void:
	var visibility := stage.get_node("RoomMeshVisibility")
	var room_mesh: Node3D = load("res://blueprints/room/room_mesh.tscn").instantiate()
	stage.add_child(room_mesh)
	room_mesh.setup_scene(FakeEntity.new(PackedStringArray(["global_mesh"])))

	var meshes := room_mesh.find_children("*", "MeshInstance3D", false, false)
	_check("room mesh: every triangle has its own three vertices",
			meshes.size() == 1 and meshes[0].mesh.surface_get_array_len(0) == 6)
	_check("room mesh: uses the wireframe material",
			meshes.size() == 1 and meshes[0].material_override.resource_path.ends_with("room_wireframe.tres"))
	_check("room mesh: hidden until asked for", not room_mesh.visible)

	# A left controller that exists only in this test, to press its buttons.
	var tracker := XRControllerTracker.new()
	tracker.name = &"left_hand"
	XRServer.add_tracker(tracker)
	await _frames(2)

	tracker.set_input(&"trigger_click", true)
	tracker.set_input(&"trigger_click", false)
	_check("left trigger shows the room mesh", room_mesh.visible and visibility.shown)

	var late_mesh: Node3D = load("res://blueprints/room/room_mesh.tscn").instantiate()
	stage.add_child(late_mesh)
	_check("a room mesh created later starts in the current state", late_mesh.visible)

	tracker.set_input(&"trigger_click", true)
	tracker.set_input(&"trigger_click", false)
	_check("left trigger again hides both", not room_mesh.visible and not late_mesh.visible)

	tracker.set_input(&"menu_button", true)
	tracker.set_input(&"menu_button", false)
	await _frames(2)
	_check("left Menu asks for a room scan",
			"\n".join(root.get_node("Log").recent(10)).contains("cannot scan the room"))

	XRServer.remove_tracker(tracker)
	room_mesh.queue_free()
	late_mesh.queue_free()


func _test_scene_capture(stage: Node3D) -> void:
	var capture := stage.get_node("SceneCapture")
	var log_node := root.get_node("Log")

	for label: String in ["floor", "wall_face", "wall_face"]:
		capture._on_scene_anchor_created(null, FakeEntity.new(PackedStringArray([label])))
	await _frames(45)
	var recent := "\n".join(log_node.recent(10))
	_check("room entities are reported together",
			recent.contains("Room loaded: 3 pieces") and recent.contains('"wall_face":2'), recent)

	capture._on_scene_capture_completed(false)
	_check("a cancelled scan keeps the room",
			"\n".join(log_node.recent(3)).contains("cancelled or failed"))


func _test_log(stage: Node3D) -> void:
	var log_node := root.get_node("Log")
	var panel_text: String = stage.get_node("StartArea/LogPanel/Text").text

	# Handlers that only fire on a headset, called with what exists on desktop.
	stage.get_node("SessionLog")._on_xr_started()
	stage.get_node("XRRig/LeftHand/InputLog")._on_tracking_changed(true)
	stage.get_node("XRRig/LeftController/InputLog")._on_profile_changed("left")

	var everything := "\n".join(log_node.recent(500))
	for expected: String in ["Pressed select_button", "Picked up Ball", "Dropped the held object",
			"Session has focus", "Tracking found", "Interaction profile is now",
			"Placed in front of the user", "ScanRoom: menu_button on left_hand"]:
		_check("log has: " + expected, everything.contains(expected))

	_check("log panel shows what happened", panel_text.contains("Room loaded: 3 pieces"), panel_text)
	_check("log panel leaves out the button stream", not panel_text.contains("Pressed select_button"))
	_check("the button stream is still available on request",
			"\n".join(log_node.recent(500, 0)).contains("Pressed select_button"))

	# Plenty happens after the room has loaded. The rolling part of the panel
	# moves on; the pinned part must keep the room entry, however long it is.
	var panel := stage.get_node("StartArea/LogPanel")
	var text: Label3D = panel.get_node("Text")
	var pinned: Label3D = panel.get_node("Pinned")
	_check("log panel: the room entry is pinned", pinned.text.contains("Room loaded: 3 pieces"), pinned.text)

	var every_label := {}
	for label: String in ["bed", "ceiling", "couch", "door_frame", "floor", "global_mesh",
			"invisible_wall_face", "lamp", "other", "plant", "screen", "storage", "table",
			"wall_art", "wall_face", "window_frame"]:
		every_label[label] = 12
	log_node.info("room", "Room loaded: 192 pieces", every_label)
	for i in 40:
		log_node.info("input:right_hand", "Interaction profile is now /interaction_profiles/ext/hand_interaction_ext")
	await _frames(3)

	_check("log panel: rolling part has moved on", not text.text.contains("Room loaded"))
	_check("log panel: pinned part keeps the whole room entry",
			pinned.text.contains("Room loaded: 192 pieces") and pinned.text.ends_with('"window_frame":12}'),
			pinned.text)
	_check("log panel: the latest entry per tag is what is pinned",
			log_node.latest("room").contains("192 pieces") and log_node.latest("no_such_tag") == "")

	# Label sizes are known without drawing anything, so the layout can be checked here.
	var slate: Vector2 = panel.get_node("Slate").mesh.size
	var text_box := text.get_aabb()
	var pinned_box := pinned.get_aabb()
	var text_bottom := text.position.y + text_box.position.y
	var pinned_top := pinned.position.y + pinned_box.end.y
	_check("log panel: twelve rolling entries were measured", text_box.size.y > 0.3, str(text_box))
	_check("log panel: pinned part is wrapped over several rows",
			pinned_box.size.y > 2.5 * text_box.size.y / panel.max_lines, str(pinned_box))
	_check("log panel: pinned part stays clear of the rolling part",
			pinned_top < text_bottom - 0.02, "%.3f against %.3f" % [pinned_top, text_bottom])
	_check("log panel: everything fits on the slate",
			pinned.position.y + pinned_box.position.y > -slate.y / 2.0
			and pinned.position.x + pinned_box.end.x < slate.x / 2.0
			and text.position.x + text_box.end.x < slate.x / 2.0,
			"pinned %s, text %s, slate %s" % [pinned_box, text_box, slate])

	print("log panel, rolling part:")
	print(text.text)
	print("log panel, pinned part:")
	print(pinned.text)
