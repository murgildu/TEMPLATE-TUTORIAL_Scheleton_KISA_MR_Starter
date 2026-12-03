extends SceneTree
## Desktop smoke test: runs the main stage without a headset and checks the
## behaviour that does not need one: physics, the start area, the pinch-to-grab
## adapter, the passthrough switch, the room blueprints, the controls, the
## anchor token, placer and record, the view toggles, the cube, the help
## panel, and the log.
##
## The headset's room scan and its anchors are replaced by stand-in entities
## that answer the same calls as an OpenXRFbSpatialEntity. Asking the real
## Spatial Anchor Manager for an anchor fails on a computer; the test checks
## that the failure is reported, and the engine prints OpenXR errors while it
## does. Those are expected.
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


## Stands in for the OpenXRFbSpatialEntity of a spatial anchor.
class FakeAnchorEntity:
	extends RefCounted

	var uuid: StringName
	var custom_data: Dictionary

	func _init(p_uuid: StringName, p_custom_data: Dictionary) -> void:
		uuid = p_uuid
		custom_data = p_custom_data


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
	await _test_start_area_and_walls(stage)
	await _test_anchor_token_and_placer(stage)
	await _test_anchor_persistence(stage)
	await _test_view_toggles(stage)
	await _test_cube_and_help_panel(stage)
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
	_check("far away, the grab area does not see the ball", ball not in pickup._object_in_grab_area)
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


func _test_start_area_and_walls(stage: Node3D) -> void:
	var log_node := root.get_node("Log")
	var area: Node3D = stage.get_node("StartArea")
	var log_panel: Node3D = area.get_node("LogPanel")
	var help_panel: Node3D = area.get_node("HelpPanel")
	var ball: Node3D = area.get_node("Ball")
	var log_spot := log_panel.position
	var help_spot := help_panel.position

	# A piece of wall one metre ahead of the user. The log panel belongs 1.4 m
	# ahead, so it would end up behind it. The help panel is off to the side.
	var wall_anchor := Node3D.new()
	stage.add_child(wall_anchor)
	wall_anchor.position = Vector3(-0.1, 1.3, -1.0)
	var wall: StaticBody3D = load("res://blueprints/room/surface_wall.tscn").instantiate()
	wall_anchor.add_child(wall)
	wall.setup_scene(FakeEntity.new(PackedStringArray(["wall_face"])))
	await _frames(3)

	area.place()
	await _frames(45)
	var eye := Vector3(0.0, 1.6, 0.0)
	_check("start area: a panel that would be behind a wall is brought in front of it",
			log_panel.global_position.z > wall_anchor.position.z + 0.2, log_panel.global_position)
	_check("start area: it keeps its height and its direction from the user",
			is_equal_approx(log_panel.global_position.y, log_spot.y)
			and Vector2(log_panel.global_position.x, log_panel.global_position.z).normalized().is_equal_approx(
					Vector2(log_spot.x, log_spot.z).normalized()),
			log_panel.global_position)
	_check("start area: it is not brought closer than needed",
			eye.distance_to(log_panel.global_position) > 0.6, eye.distance_to(log_panel.global_position))
	_check("start area: what has free space stays where it was authored",
			help_panel.position.is_equal_approx(help_spot) and ball.position.is_equal_approx(BALL_SPOT),
			[help_panel.position, ball.position])
	_check("start area: the log says what was moved",
			"\n".join(log_node.recent(3)).contains('"brought_closer":["LogPanel"]'), "\n".join(log_node.recent(3)))

	wall_anchor.queue_free()
	await _frames(3)
	area.place()
	await _frames(45)
	_check("start area: without the wall the panel is back at its authored spot",
			log_panel.position.is_equal_approx(log_spot), log_panel.position)

	# The room can arrive after the placement. Its arrival moves only what is
	# then behind it: not the rest, and not a ball that was already dropped.
	var cube: RigidBody3D = area.get_node("Cube")
	var cube_spot := cube.global_position
	ball.freeze = false
	await _frames(90)
	var ball_rest: Vector3 = ball.global_position
	var placements: int = "\n".join(log_node.recent(500)).count("Placed in front of the user")

	var late_anchor := Node3D.new()
	stage.add_child(late_anchor)
	late_anchor.position = Vector3(-0.1, 1.3, -1.0)
	var late_wall: StaticBody3D = load("res://blueprints/room/surface_wall.tscn").instantiate()
	late_anchor.add_child(late_wall)
	late_wall.setup_scene(FakeEntity.new(PackedStringArray(["wall_face"])))
	var low_anchor := Node3D.new()
	stage.add_child(low_anchor)
	low_anchor.position = Vector3(0.06, 0.9, -0.2)
	var low_wall: StaticBody3D = load("res://blueprints/room/surface_wall.tscn").instantiate()
	low_anchor.add_child(low_wall)
	low_wall.setup_scene(FakeEntity.new(PackedStringArray(["wall_face"])))
	await _frames(3)

	stage.get_node("SceneCapture").room_loaded.emit()
	await _frames(10)
	_check("start area: a room that arrives late still gets the panel in front of it",
			log_panel.global_position.z > late_anchor.position.z + 0.2, log_panel.global_position)
	_check("start area: nothing else is placed again",
			"\n".join(log_node.recent(500)).count("Placed in front of the user") == placements
			and cube.global_position.is_equal_approx(cube_spot) and help_panel.position.is_equal_approx(help_spot))
	_check("start area: a ball that was dropped is left where it lies, even behind a wall",
			ball.global_position.distance_to(ball_rest) < 0.01 and ball_rest.y < low_anchor.position.y,
			[ball_rest, ball.global_position])

	late_anchor.queue_free()
	low_anchor.queue_free()
	await _frames(3)
	area.place()
	await _frames(45)


func _test_anchor_token_and_placer(stage: Node3D) -> void:
	var log_node := root.get_node("Log")
	var rig: XROrigin3D = stage.get_node("XRRig")
	var manager := rig.get_node("AnchorManager")
	var right_pointer: XRController3D = rig.get_node("RightPointer")
	var pointer: Node3D = right_pointer.get_node("FunctionPointer")
	var ray: RayCast3D = pointer.get_node("RayCast")
	var placer_script: GDScript = load("res://scripts/anchor_placer.gd")
	var token_scene: PackedScene = load("res://blueprints/anchors/anchor_token.tscn")

	_check("anchor manager is a child of the XR origin and uses the token blueprint",
			manager.get_parent() == rig and manager.scene == token_scene)
	_check("pointer follows the right hand's aim pose and can hit areas",
			right_pointer.tracker == &"right_hand" and right_pointer.pose == &"aim" and ray.collide_with_areas)
	_check("pointer is hidden while no controller is tracked", not pointer.is_visible_in_tree())

	var facing_ok := true
	for normal: Vector3 in [Vector3.UP, Vector3.DOWN, Vector3.RIGHT, Vector3.BACK,
			Vector3(1, 1, 0).normalized(), Vector3(0.2, -0.9, 0.4).normalized()]:
		var basis: Basis = placer_script.basis_facing(normal)
		if not (basis.z.is_equal_approx(normal) and basis.is_equal_approx(basis.orthonormalized())
				and is_equal_approx(basis.determinant(), 1.0)):
			facing_ok = false
	_check("placer: a token's Z axis points away from the surface, whichever way it faces", facing_ok)

	# What the plugin does for every anchor, done by hand: a tracker and an
	# XRAnchor3D named after the anchor's id, with the token scene under it.
	var id := &"0123456789abcdef0123456789abcdef"
	var anchor_tracker := XRPositionalTracker.new()
	anchor_tracker.type = XRServer.TRACKER_ANCHOR
	anchor_tracker.name = id
	XRServer.add_tracker(anchor_tracker)
	var anchor := XRAnchor3D.new()
	anchor.name = id
	anchor.tracker = id
	rig.add_child(anchor)
	var token: Area3D = token_scene.instantiate()
	anchor.add_child(token)
	token.setup_scene(FakeAnchorEntity.new(id, {"color": "#ff8000"}))
	await _frames(3)

	var orb_material: StandardMaterial3D = token.get_node("Orb").get_surface_override_material(0)
	var shape: CollisionShape3D = token.get_node("CollisionShape3D")
	_check("token: takes the colour saved with its anchor",
			orb_material.albedo_color.is_equal_approx(Color("#ff8000")), orb_material.albedo_color)
	_check("token: shows the start of the anchor's id", token.get_node("Label").text == "012345")
	_check("token: is on the pointable layer only and in the token group",
			token.collision_layer == 1 << 20 and token.is_in_group(&"anchor_tokens"))
	_check("token: hidden and out of the pointer's way until the headset has located it",
			not token.visible and shape.disabled, [token.visible, shape.disabled])

	var other_token: Area3D = token_scene.instantiate()
	stage.add_child(other_token)
	var other_material: StandardMaterial3D = other_token.get_node("Orb").get_surface_override_material(0)
	_check("token: colouring one leaves the others alone",
			other_material != orb_material and not other_material.albedo_color.is_equal_approx(Color("#ff8000")))
	other_token.free()

	# The headset locates the anchor.
	anchor_tracker.set_pose(&"default", Transform3D(Basis(), Vector3(1.5, 1.0, -1.0)),
			Vector3.ZERO, Vector3.ZERO, XRPose.XR_TRACKING_CONFIDENCE_HIGH)
	await _frames(3)
	_check("token: appears where the headset located the anchor, and can be pointed at",
			token.visible and not shape.disabled and token.global_position.is_equal_approx(Vector3(1.5, 1.0, -1.0)),
			[token.visible, shape.disabled, token.global_position])

	# Aim the real XR Tools pointer at the token and let it find it.
	right_pointer.global_transform = Transform3D(Basis(), Vector3(1.5, 1.0, 0.0))
	await _frames(4)
	_check("pointer: its ray hits the token", ray.is_colliding() and ray.get_collider() == token, ray.get_collider())
	_check("token: highlighted while pointed at", token.get_node("Highlight").visible)

	# A right controller that exists only in this test, to press its buttons.
	var tracker := XRControllerTracker.new()
	tracker.name = &"right_hand"
	XRServer.add_tracker(tracker)
	await _frames(2)

	tracker.set_input(&"trigger_click", true)
	tracker.set_input(&"trigger_click", false)
	await _frames(2)
	_check("placer: a press on a token asks for its removal, and refuses a token that is not the manager's",
			"\n".join(log_node.recent(5)).contains("is not an anchor of this manager"))

	right_pointer.global_transform = Transform3D(Basis(), Vector3(-1.5, 1.0, 5.0))
	await _frames(4)
	_check("token: highlight goes when the pointer leaves", not token.get_node("Highlight").visible)

	anchor_tracker.invalidate_pose(&"default")
	await _frames(3)
	_check("token: steps aside again when the headset loses the anchor",
			not token.visible and shape.disabled, [token.visible, shape.disabled])

	# A wall for the pointer to hit, then a press on it.
	var wall_anchor := Node3D.new()
	stage.add_child(wall_anchor)
	wall_anchor.position = Vector3(-1.5, 1.0, -1.0)
	var wall: StaticBody3D = load("res://blueprints/room/surface_wall.tscn").instantiate()
	wall_anchor.add_child(wall)
	wall.setup_scene(FakeEntity.new(PackedStringArray(["wall_face"])))
	right_pointer.global_transform = Transform3D(Basis(), Vector3(-1.5, 1.0, 0.0))
	await _frames(4)
	_check("pointer: its ray hits a room surface",
			ray.is_colliding() and ray.get_collider() == wall and ray.get_collision_normal().is_equal_approx(Vector3.BACK),
			[ray.get_collider(), ray.get_collision_normal()])

	print("(expected on a computer: OpenXR errors while the anchor requests below fail)")
	tracker.set_input(&"trigger_click", true)
	tracker.set_input(&"trigger_click", false)
	await _frames(3)
	var recent := "\n".join(log_node.recent(6))
	_check("placer: a press on a surface asks for an anchor just in front of it",
			recent.contains("Asking the headset for an anchor") and recent.contains(", -0.988)"), recent)
	_check("a refused anchor is reported", recent.contains("The headset could not create the anchor"), recent)
	var placer := stage.get_node("AnchorPlacer")
	var asked_color := recent.get_slice('"color":"', 1).left(7)
	_check("placer: the colour comes from the palette set in the stage",
			placer.colors.size() == 4 and Color(asked_color) in Array(placer.colors).map(
					func(color: Color) -> Color: return Color("#" + color.to_html(false))),
			[asked_color, placer.colors])

	tracker.set_input(&"ax_button", true)
	tracker.set_input(&"ax_button", false)
	await _frames(3)
	recent = "\n".join(log_node.recent(4))
	_check("right A asks for an anchor at the pointer",
			recent.contains("Asking the headset for an anchor") and recent.contains("(-1.5, 1.0, 0.0)"), recent)

	XRServer.remove_tracker(tracker)
	XRServer.remove_tracker(anchor_tracker)
	right_pointer.transform = Transform3D(Basis(), Vector3(0.3, 1.1, -0.35))
	anchor.queue_free()
	wall_anchor.queue_free()
	await _frames(3)


func _new_persistence(stage: Node3D, path: String) -> Node:
	var persistence := Node.new()
	persistence.set_script(load("res://scripts/anchor_persistence.gd"))
	persistence.anchor_manager = stage.get_node("XRRig/AnchorManager")
	persistence.file_path = path
	stage.add_child(persistence)
	return persistence


func _test_anchor_persistence(stage: Node3D) -> void:
	var log_node := root.get_node("Log")
	var path := "user://smoke_test_anchors.json"
	var id := &"0123456789abcdef0123456789abcdef"
	var loaded_id := &"fedcba9876543210fedcba9876543210"
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)

	var first := _new_persistence(stage, path)
	_check("record: empty when there is no file", first.saved_count() == 0)

	first._on_anchor_tracked(null, FakeAnchorEntity.new(id, {"color": "#ff8000"}), true)
	var written: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	_check("record: a new anchor is written to the file with its data",
			written is Dictionary and written.get(String(id), {}).get("color") == "#ff8000", written)

	first._on_anchor_tracked(null, FakeAnchorEntity.new(loaded_id, {}), false)
	_check("record: an anchor that was only loaded adds nothing", first.saved_count() == 1)
	first.free()

	# The next run of the app.
	var second := _new_persistence(stage, path)
	_check("record: read back on the next start", second.saved_count() == 1)

	second.load_saved()
	await _frames(3)
	var recent := "\n".join(log_node.recent(8))
	_check("record: saved anchors are asked for", recent.contains("Loading saved anchors"), recent)
	_check("record: an anchor that cannot be loaded keeps its record",
			recent.contains("could not be loaded. Its record is kept") and second.saved_count() == 1, recent)
	_check("record: one summary once every anchor is answered for",
			recent.contains('Saved anchors loaded {"in_room":0,"saved":1}'), recent)

	second._on_anchor_untracked(null, FakeAnchorEntity.new(id, {}))
	written = JSON.parse_string(FileAccess.get_file_as_string(path))
	_check("record: a removed anchor leaves the file", written is Dictionary and written.is_empty(), written)
	second.free()

	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string("this is not JSON")
	file.close()
	print("(expected: an error about an unreadable anchor record)")
	var third := _new_persistence(stage, path)
	_check("record: an unreadable file is reported and treated as empty",
			third.saved_count() == 0 and "\n".join(log_node.recent(2)).contains("cannot be read"))
	third.free()
	DirAccess.remove_absolute(path)


func _press(tracker: XRControllerTracker, action: StringName) -> void:
	tracker.set_input(action, true)
	tracker.set_input(action, false)
	await _frames(2)


func _test_view_toggles(stage: Node3D) -> void:
	var log_node := root.get_node("Log")
	var manager := stage.get_node("XRRig/AnchorManager")
	var pointer := stage.get_node("XRRig/RightPointer/FunctionPointer")
	var placer := stage.get_node("AnchorPlacer")
	var switch := stage.get_node("PassthroughSwitch")
	var depth: Node3D = stage.get_node("XRRig/XRCamera3D/EnvironmentDepth")

	# One piece of the room, to watch its overlay and its collision.
	var table_anchor := Node3D.new()
	stage.add_child(table_anchor)
	table_anchor.position = Vector3(3.0, 0.8, 3.0)
	var table: StaticBody3D = load("res://blueprints/room/surface_furniture.tscn").instantiate()
	table_anchor.add_child(table)
	table.setup_scene(FakeEntity.new(PackedStringArray(["table"])))
	var overlay: Node3D = table.get_node("Overlay")
	var shapes := table.find_children("*", "CollisionShape3D", false, false)

	var left := XRControllerTracker.new()
	left.name = &"left_hand"
	XRServer.add_tracker(left)
	var right := XRControllerTracker.new()
	right.name = &"right_hand"
	XRServer.add_tracker(right)
	await _frames(2)

	_check("at start: overlays, tokens and pointer on, depth occlusion off",
			overlay.visible and manager.visible and pointer.enabled and not depth.visible,
			[overlay.visible, manager.visible, pointer.enabled, depth.visible])
	_check("the depth node belongs to the camera and draws after the controller models",
			depth.get_parent() is XRCamera3D
			and depth.render_priority > stage.get_node("XRRig/LeftControllerVisuals/Model").render_priority)

	await _press(left, &"ax_button")
	_check("left X hides the overlays, the tokens and the pointer",
			not overlay.visible and not manager.visible and not pointer.enabled,
			[overlay.visible, manager.visible, pointer.enabled])
	_check("left X leaves the room solid",
			shapes.size() == 1 and not shapes[0].disabled and table.get_collision_layer_value(1))

	var asked_before: int = "\n".join(log_node.recent(500)).count("Asking the headset for an anchor")
	await _press(right, &"ax_button")
	_check("right A places nothing while the pointer is off",
			"\n".join(log_node.recent(500)).count("Asking the headset for an anchor") == asked_before)

	await _press(left, &"ax_button")
	_check("left X again brings all three back", overlay.visible and manager.visible and pointer.enabled)

	await _press(left, &"by_button")
	_check("left Y switches passthrough off", not switch.enabled)
	await _press(left, &"by_button")
	_check("left Y again switches it back on", switch.enabled)

	await _press(right, &"by_button")
	_check("right B shows the depth node", depth.visible)
	await _press(right, &"by_button")
	_check("right B again hides it", not depth.visible)

	# The controller model arrives from the headset. Give the node a stand-in.
	var model := stage.get_node("XRRig/RightControllerVisuals/Model")
	var part := MeshInstance3D.new()
	part.mesh = BoxMesh.new()
	part.mesh.material = StandardMaterial3D.new()
	model.add_child(part)
	model._on_render_model_loaded()
	_check("controller model: its materials are drawn before the depth is written",
			part.mesh.material.render_priority == model.render_priority
			and part.mesh.material.render_priority < depth.render_priority,
			[part.mesh.material.render_priority, depth.render_priority])
	part.free()

	XRServer.remove_tracker(left)
	XRServer.remove_tracker(right)
	table_anchor.queue_free()
	await _frames(2)


func _test_cube_and_help_panel(stage: Node3D) -> void:
	var log_node := root.get_node("Log")
	var cube: RigidBody3D = stage.get_node("StartArea/Cube")
	var panel: Node3D = stage.get_node("StartArea/HelpPanel")
	var body: StaticBody3D = panel.get_node("StaticBody3D")
	var right_pointer: XRController3D = stage.get_node("XRRig/RightPointer")
	var ray: RayCast3D = right_pointer.get_node("FunctionPointer/RayCast")

	_check("cube: a second pickable, held still in the start area like the ball",
			cube.has_method("pick_up") and cube.freeze and cube.collision_layer == 4,
			[cube.freeze, cube.collision_layer])

	var content: Control = panel.get_scene_instance()
	var tabs := content.get_node("Tabs") as TabContainer if content else null
	_check("help panel: shows a 2D scene with two pages", tabs != null and tabs.get_tab_count() == 2)
	_check("help panel: is on the UI layer only, so the ball passes and the pointer hits",
			body.collision_layer == 1 << 22 and (ray.collision_mask & body.collision_layer) != 0,
			body.collision_layer)
	_check("help panel: starts on the controller page", tabs != null and tabs.current_tab == 0)
	if not tabs:
		return

	# Where the header of the second tab is, first on the 2D page, then in the room.
	var header := tabs.get_tab_bar().get_tab_rect(1)
	var pixel := tabs.get_tab_bar().get_global_rect().position + header.get_center()
	var on_screen := Vector3(
			(pixel.x / panel.viewport_size.x - 0.5) * panel.screen_size.x,
			(0.5 - pixel.y / panel.viewport_size.y) * panel.screen_size.y,
			0.0)
	var target := panel.global_transform * on_screen
	var eye := panel.global_transform * (on_screen + Vector3(0.0, 0.013, 0.6))
	right_pointer.global_transform = Transform3D(Basis.looking_at(target - eye), eye)
	await _frames(4)
	_check("pointer: its ray hits the help panel", ray.is_colliding() and ray.get_collider() == body, ray.get_collider())

	var right := XRControllerTracker.new()
	right.name = &"right_hand"
	XRServer.add_tracker(right)
	await _frames(2)
	var asked_before: int = "\n".join(log_node.recent(500)).count("Asking the headset for an anchor")
	await _press(right, &"trigger_click")
	await _frames(3)
	_check("help panel: a trigger press on a tab opens that page", tabs.current_tab == 1, tabs.current_tab)
	_check("placer: a press on a panel places no anchor",
			"\n".join(log_node.recent(500)).count("Asking the headset for an anchor") == asked_before)

	XRServer.remove_tracker(right)
	right_pointer.transform = Transform3D(Basis(), Vector3(0.3, 1.1, -0.35))
	tabs.current_tab = 0
	await _frames(2)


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

	_check("log panel shows what happened", panel_text.contains("Anchor 012345 removed"), panel_text)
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
			pinned.text.contains("Room loaded: 192 pieces") and pinned.text.contains('"window_frame":12}'),
			pinned.text)
	_check("log panel: the latest entry per tag is what is pinned",
			log_node.latest("room").contains("192 pieces") and log_node.latest("no_such_tag") == "")
	_check("log panel: the anchors entry is pinned under the room entry",
			pinned.text.contains("[anchors]") and pinned.text.find("[room]") < pinned.text.find("[anchors]"),
			pinned.text)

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
