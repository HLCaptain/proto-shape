@tool
extends Node

const ProtoShape = preload("res://addons/proto_shape/proto_shape.gd")
const ProtoRamp = preload("res://addons/proto_shape/proto_ramp/proto_ramp.gd")
const ProtoWall = preload("res://addons/proto_shape/proto_wall/proto_wall.gd")

var failures := 0
var surface: Control
var camera: Camera3D

func _ready() -> void:
	if "--proto-shape-tests" in OS.get_cmdline_user_args() and scene_file_path in OS.get_cmdline_args():
		_run.call_deferred()

func _run() -> void:
	# Let editor startup finish before exercising or shutting down editor objects.
	for index in range(5):
		await get_tree().process_frame
	for action in [&"snap_to_grid", &"fine_snap_to_grid"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.7)
		var event := InputEventKey.new()
		event.keycode = KEY_F9
		InputMap.action_add_event(action, event)
	var original := InputMap.action_get_events(&"snap_to_grid")
	var plugin = ProtoShape.new()
	var signals_received := [0, 0]
	plugin.gizmo_plugin.snapping_changed.connect(func(_enabled): signals_received[0] += 1)
	plugin.gizmo_plugin.fine_snapping_changed.connect(func(_enabled): signals_received[1] += 1)

	_key(plugin, KEY_CTRL, true)
	_expect(plugin.gizmo_plugin.snapping and not plugin.gizmo_plugin.fine_snapping, "Ctrl enables normal snapping")
	_key(plugin, KEY_CTRL, true)
	_expect(signals_received[0] == 1, "Repeated state does not re-emit snapping")
	_key(plugin, KEY_SHIFT, true, true)
	_expect(plugin.gizmo_plugin.snapping and plugin.gizmo_plugin.fine_snapping, "Ctrl+Shift enables fine snapping")
	_key(plugin, KEY_SHIFT, false, true)
	_expect(plugin.gizmo_plugin.snapping and not plugin.gizmo_plugin.fine_snapping, "Shift release restores normal snapping")
	_key(plugin, KEY_CTRL, false)
	_key(plugin, KEY_SHIFT, true)
	_expect(not plugin.gizmo_plugin.snapping and not plugin.gizmo_plugin.fine_snapping, "Shift alone does not snap")
	_key(plugin, KEY_CTRL, true, false, true)
	_expect(plugin.gizmo_plugin.fine_snapping, "Ctrl pressed after Shift enables fine snapping")
	plugin._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_expect(not plugin.gizmo_plugin.snapping and not plugin.gizmo_plugin.fine_snapping, "Focus loss clears modifiers")
	_key(plugin, KEY_CTRL, true)
	plugin._reset_snapping()
	_expect(not plugin.gizmo_plugin.snapping, "Exit reset clears snapping")
	plugin.free()
	var originally_enabled := EditorInterface.is_plugin_enabled("proto_shape")
	EditorInterface.set_plugin_enabled("proto_shape", true)
	for index in range(3):
		await get_tree().process_frame
	_expect(EditorInterface.is_plugin_enabled("proto_shape"), "Installed plugin enables through EditorInterface")
	await _check_viewport_input()
	EditorInterface.set_plugin_enabled("proto_shape", false)
	for index in range(3):
		await get_tree().process_frame
	_expect(not EditorInterface.is_plugin_enabled("proto_shape"), "Installed plugin disables through EditorInterface")
	if originally_enabled:
		EditorInterface.set_plugin_enabled("proto_shape", true)
	_expect(InputMap.action_get_events(&"snap_to_grid") == original, "Host snapping action events are untouched")
	_expect(is_equal_approx(InputMap.action_get_deadzone(&"snap_to_grid"), 0.7), "Host action deadzone is untouched")
	_expect(InputMap.has_action(&"fine_snap_to_grid"), "Host fine-snapping action survives")
	for index in range(3):
		await get_tree().process_frame
	if failures == 0:
		print("PASS: plugin shortcuts")
	get_tree().quit(1 if failures else 0)

func _check_viewport_input() -> void:
	EditorInterface.set_main_screen_editor("3D")
	await _frames(10)
	var viewport := EditorInterface.get_editor_viewport_3d(0)
	camera = viewport.get_camera_3d()
	for control: Control in viewport.get_parent().get_parent().find_children("*", "Control", false, false):
		if control.gui_input.get_connections().any(func(connection): return "_sinput" in str(connection["callable"])):
			surface = control

	var wall := ProtoWall.new()
	wall.curve = Curve3D.new()
	wall.curve.add_point(Vector3(-1.5, 0.0, 0.0))
	wall.curve.add_point(Vector3(1.5, 0.0, 0.0))
	await _select(wall)
	var arrow := _screen(wall, _get_arrow(wall, 1), 0.6)
	_drag([arrow, arrow + Vector2(0, -60)], true)
	await _frames(20)
	_expect(not is_equal_approx(wall.height, 2.0), "Ctrl-drag on an arrow edits the wall")
	_expect(wall.curve.point_count == 2, "Ctrl-drag on an arrow adds no curve point")
	_drag([Vector2(40, 40)], true)
	await _frames(20)
	_expect(wall.curve.point_count == 3, "Ctrl-click beside the arrows still reaches the Path3D editor once")
	await _discard(wall)

	var path := Path3D.new()
	path.curve = Curve3D.new()
	await _select(path)
	_drag([Vector2(40, 40)], true)
	await _frames(20)
	_expect(path.curve.point_count == 1, "Input passes through while no ProtoShape node is selected")
	await _discard(path)

	var ramp := ProtoRamp.new()
	await _select(ramp)
	var segment := _get_arrow(ramp, 1)
	var behind := _screen(ramp, segment, 0.0)
	behind = (behind + (behind - _screen(ramp, segment, 1.0)).normalized() * 5.0).round()
	_drag([behind, behind + Vector2(8, 8), behind])
	_expect(not ramp.gizmos.is_editing, "Releasing a handle on its press pixel ends the edit")
	await _discard(ramp)

	var rails := ProtoWall.new()
	rails.style = ProtoWall.Style.RAIL
	rails.post_enabled = false
	await _select(rails)
	EditorInterface.get_selection().clear()
	await _frames(5)
	_drag([camera.unproject_position(rails.get_path_point(1.0) + Vector3(0, 1.3, 0))])
	await _frames(5)
	_expect(EditorInterface.get_selection().get_selected_nodes() == [rails], "Clicking a rail opening selects the wall")
	var source := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(NavigationMesh.new(), source, rails)
	var vertices := source.get_vertices()
	_expect(not vertices.is_empty(), "Navigation baking sees the rails")
	_expect(range(1, vertices.size(), 3).all(func(index): return vertices[index] > 0.3), "Navigation baking in the editor ignores the rail openings")
	await _discard(rails)

func _select(node: Node3D) -> void:
	add_child(node)
	node.owner = self
	EditorInterface.get_selection().clear()
	EditorInterface.edit_node(node)
	EditorInterface.get_selection().add_node(node)
	await _frames(10)

func _discard(node: Node3D) -> void:
	EditorInterface.edit_node(null)
	EditorInterface.get_selection().clear()
	await _frames(3)
	node.queue_free()
	await _frames(3)

func _get_arrow(node: Node3D, handle_id: int) -> Dictionary:
	return node.get_proto_gizmo_provider().get_arrow_drag_segments(null).filter(func(segment): return segment["id"] == handle_id)[0]

func _screen(node: Node3D, segment: Dictionary, weight: float) -> Vector2:
	return camera.unproject_position(node.global_transform * segment["from"].lerp(segment["to"], weight))

## Presses at the first point, moves through all of them and releases at the last.
func _drag(points: Array, ctrl := false) -> void:
	var button := InputEventMouseButton.new()
	button.button_index = MOUSE_BUTTON_LEFT
	button.ctrl_pressed = ctrl
	button.button_mask = MOUSE_BUTTON_MASK_LEFT
	button.pressed = true
	button.position = points[0]
	surface.gui_input.emit(button)
	for point: Vector2 in points:
		var motion := InputEventMouseMotion.new()
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		motion.ctrl_pressed = ctrl
		motion.position = point
		surface.gui_input.emit(motion)
	button = button.duplicate()
	button.button_mask = 0
	button.pressed = false
	button.position = points[-1]
	surface.gui_input.emit(button)

func _frames(count: int) -> void:
	for index in range(count):
		await get_tree().process_frame

func _key(plugin, key: Key, pressed: bool, ctrl := false, shift := false) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = pressed
	event.ctrl_pressed = ctrl
	event.shift_pressed = shift
	plugin._shortcut_input(event)

func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
