extends SceneTree

const Demo = preload("res://addons/proto_shape/examples/power_cell_delivery/power_cell_delivery.gd")
const ProtoExampleControls = preload("res://addons/proto_shape/examples/proto_example_controls.gd")
const ProtoWall = preload("res://addons/proto_shape/proto_wall/proto_wall.gd")
const SCENE_PATH := "res://addons/proto_shape/examples/power_cell_delivery/power_cell_delivery.tscn"

var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	_seed_existing_interact_action()
	root.size = Vector2i(480, 360)
	var source := load(SCENE_PATH) as PackedScene
	_expect(source != null, "Demo scene must load")
	if source == null:
		quit(1)
		return

	var gameplay = source.instantiate()
	root.add_child(gameplay)
	await process_frame
	_test_gameplay_camera(gameplay)
	_expect(is_equal_approx(InputMap.action_get_deadzone(ProtoExampleControls.INTERACT), 0.23), "Existing demo actions must not be overwritten")
	_expect(InputMap.action_get_events(ProtoExampleControls.INTERACT).size() == 1, "Existing demo action events must be preserved")
	_test_player_visual_matches_collider(gameplay)
	_test_hud_layout(gameplay)
	await _test_controls_hint(gameplay)
	_test_map_shapes(gameplay)

	var beam: Node3D = gameplay.goal_beam
	_expect(beam.visible and beam.global_position.is_equal_approx(gameplay.power_cell.global_position), "The beam must mark the cell first")
	gameplay._on_pickup_area_body_entered(gameplay.player)
	_expect(ProtoExampleControls.get_action_label(ProtoExampleControls.INTERACT) == "Q", "Remapped interaction label must use Q")
	_expect(gameplay.hud_label.text.contains("Q: Pick up power cell"), "HUD interaction prompt must use the preserved Q binding")
	_expect(not gameplay.hud_label.text.contains("E / X"), "HUD interaction prompt must not advertise replaced bindings")
	await process_frame
	_test_hud_layout(gameplay)
	gameplay.interact()
	await process_frame
	_expect(gameplay.delivery_state == Demo.DeliveryState.CARRIED, "Nearby interaction must pick up the cell")
	_expect(gameplay.power_cell.get_parent() == gameplay.carry_socket, "Carried cell must attach to CarrySocket")
	_expect(beam.global_position.is_equal_approx(gameplay.terminal_socket.global_position), "The beam must mark the terminal while the cell is carried")
	_expect(not gameplay.pickup_area.monitoring, "Pickup area must stop monitoring after collection")

	gameplay._on_terminal_area_body_entered(gameplay.player)
	gameplay.interact()
	_expect(gameplay.delivery_state == Demo.DeliveryState.DELIVERED, "Terminal interaction must complete delivery")
	_expect(gameplay.power_cell.get_parent() == gameplay.terminal_socket, "Delivered cell must attach to TerminalSocket")
	_expect(gameplay.active_terminal.visible and not gameplay.inactive_terminal.visible, "Terminal visuals must show completion")
	_expect(not beam.visible, "The beam must hide after the delivery")
	gameplay.queue_free()
	await process_frame

	var editable = source.instantiate()
	root.add_child(editable)
	await process_frame
	var plaza_ramp := editable.get_node("MapGeometry/Plaza/PlazaRamp")
	plaza_ramp.width = 4.25
	plaza_ramp.name = "EditedPlazaRamp"
	var road_rail := editable.get_node("MapGeometry/HillRoad/InnerRail") as Path3D
	road_rail.curve = road_rail.curve.duplicate()
	road_rail.curve.set_point_position(1, Vector3(5, -0.8, 0))
	editable.get_node("MapGeometry/CoverYard/CoverStraight").free()
	var marker := Node3D.new()
	marker.name = "UserMarker"
	editable.get_node("MapGeometry").add_child(marker)
	marker.owner = editable
	var saved := PackedScene.new()
	_expect(saved.pack(editable) == OK, "Edited demo must pack")
	_expect(ResourceSaver.save(saved, "user://edited_power_cell_delivery.tscn") == OK, "Edited demo must save")
	editable.queue_free()
	await process_frame

	var reloaded_source := load("user://edited_power_cell_delivery.tscn") as PackedScene
	var reloaded = reloaded_source.instantiate()
	root.add_child(reloaded)
	await process_frame
	_test_gameplay_camera(reloaded)
	_expect(is_equal_approx(reloaded.get_node("MapGeometry/Plaza/EditedPlazaRamp").width, 4.25), "Saved ramp edits must persist")
	_expect(reloaded.has_node("MapGeometry/UserMarker"), "User-added nodes must persist")
	_expect(not reloaded.has_node("MapGeometry/CoverYard/CoverStraight"), "User-deleted nodes must stay deleted")
	_test_map_shapes(reloaded)
	var restored_rail := reloaded.get_node("MapGeometry/HillRoad/InnerRail") as Path3D
	_expect(restored_rail.curve.get_point_position(1).is_equal_approx(Vector3(5, -0.8, 0)), "Rail curve edits must survive save/reload")
	reloaded.queue_free()
	await process_frame
	if failures == 0:
		print("PASS: delivery state and editing")
	quit(1 if failures else 0)

func _test_gameplay_camera(gameplay: Node3D) -> void:
	var player_camera := gameplay.get_node("Player/CameraPivot/SpringArm3D/Camera3D") as Camera3D
	var thumbnail_camera := gameplay.get_node("ThumbnailCamera") as Camera3D
	_expect(gameplay.get_viewport().get_camera_3d() == player_camera, "Gameplay must use the following player camera")
	_expect(not thumbnail_camera.current, "ThumbnailCamera must remain inactive during gameplay")

func _test_map_shapes(gameplay: Node3D) -> void:
	var map := gameplay.get_node("MapGeometry")
	var rails: Array[String] = []
	for node in map.find_children("*", "Path3D", true, false):
		if node is ProtoWall and node.style == ProtoWall.Style.RAIL:
			rails.append(String(node.name))
	rails.sort()
	_expect(rails == ["FeedPipe", "InnerHandrail", "InnerRail", "OuterHandrail", "OuterRail", "TerraceFence"], "Demo must have its six rails, found %s" % [rails])
	var rail := map.get_node("HillRoad/InnerRail") as Path3D
	var last := rail.curve.get_point_count() - 1
	_expect(last == 2, "The road rail must be one path with an editable bend")
	_expect(is_equal_approx(rail.to_global(rail.curve.get_point_position(0)).y, 3.6), "The road rail must start on the deck")
	_expect(absf(rail.to_global(rail.curve.get_point_position(last)).y) < 0.001, "The road rail must end on the ground")
	_expect((map.get_node("RelayYard/RelayRing") as Path3D).curve.closed, "The relay ring must be a closed curve")
	var seats := map.get_node("Seats/SeatsWest")
	var aisle := map.get_node("Seats/Aisle")
	_expect(is_equal_approx(seats.height, aisle.height) and is_equal_approx(seats.depth, aisle.depth), "Seats and aisle must have the same height and depth")
	_expect(seats.steps != aisle.steps, "Seats and aisle must differ in steps")
	var flight := map.get_node("Skyline/Flight4")
	for flight_name in ["Flight8", "Flight12"]:
		var other := map.get_node("Skyline/" + flight_name)
		_expect(other.calculation == flight.calculation and is_equal_approx(other.height, flight.height) and is_equal_approx(other.depth, flight.depth), "%s must use the same step size as Flight4" % flight_name)

func _test_player_visual_matches_collider(gameplay: Node3D) -> void:
	var visual := gameplay.get_node("Player/Body") as MeshInstance3D
	var collision := gameplay.get_node("Player/CollisionShape3D") as CollisionShape3D
	var visual_shape := visual.mesh as CapsuleMesh
	var collision_shape := collision.shape as CapsuleShape3D
	_expect(visual_shape != null, "Player visual must use a CapsuleMesh")
	_expect(collision_shape != null, "Player collision must use a CapsuleShape3D")
	if visual_shape == null or collision_shape == null:
		return
	_expect(is_equal_approx(visual_shape.radius, collision_shape.radius), "Player visual radius must match its collider")
	_expect(is_equal_approx(visual_shape.height, collision_shape.height), "Player visual height must match its collider")
	var vertices: PackedVector3Array = visual_shape.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var visual_bottom := INF
	for vertex: Vector3 in vertices:
		visual_bottom = minf(visual_bottom, (visual.transform * vertex).y)
	var collider_bottom := (collision.transform * Vector3(0.0, -collision_shape.height * 0.5, 0.0)).y
	_expect(is_equal_approx(visual_bottom, collider_bottom), "Player visual and collider feet must align")

func _test_hud_layout(gameplay: Node3D) -> void:
	var backdrop := gameplay.get_node("Hud/Backdrop") as Control
	var label := gameplay.hud_label as Label
	var viewport_width := gameplay.get_viewport().get_visible_rect().size.x
	var backdrop_rect := backdrop.get_global_rect()
	var label_rect := label.get_global_rect()
	_expect(is_equal_approx(viewport_width, 480.0), "HUD test must use a 480-pixel-wide viewport")
	_expect(backdrop.position.x >= 0.0 and backdrop.position.x + backdrop.size.x <= viewport_width, "HUD backdrop must fit a narrow viewport")
	_expect(backdrop.size.x >= viewport_width * 0.75, "HUD backdrop must use the available viewport width")
	_expect(label_rect.position.x >= backdrop_rect.position.x and label_rect.end.x <= backdrop_rect.end.x, "HUD label must stay inside its backdrop")
	_expect(label.autowrap_mode != TextServer.AUTOWRAP_OFF, "HUD label must wrap at narrow widths")
	_expect(label.get_combined_minimum_size().y <= label.size.y, "HUD label must reserve enough height for wrapped text")
	_expect(label.get_visible_line_count() == label.get_line_count(), "HUD must show every wrapped text line")
	_expect(backdrop_rect.end.y >= label_rect.end.y + 8.0, "HUD backdrop must contain wrapped text with a bottom margin")

func _test_controls_hint(gameplay: Node3D) -> void:
	var controls := gameplay.controls_label as Label
	_expect(controls.is_visible_in_tree() and not controls.text.is_empty(), "Controls must show at the start")
	_expect(controls.get_visible_line_count() == controls.get_line_count(), "HUD must show every line of the controls")
	gameplay.player.global_position.z -= 5.0
	await physics_frame
	await physics_frame
	_expect(not controls.visible, "Controls must hide once the player has walked off")

func _seed_existing_interact_action() -> void:
	if not InputMap.has_action(ProtoExampleControls.INTERACT):
		InputMap.add_action(ProtoExampleControls.INTERACT)
	InputMap.action_set_deadzone(ProtoExampleControls.INTERACT, 0.23)
	InputMap.action_erase_events(ProtoExampleControls.INTERACT)
	var event := InputEventKey.new()
	event.keycode = KEY_Q
	InputMap.action_add_event(ProtoExampleControls.INTERACT, event)

func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	failures += 1
	push_error(message)
