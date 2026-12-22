# Implementing Gizmo
const ProtoGizmoUtils = preload("res://addons/proto_shape/proto_gizmo/proto_gizmo_utils.gd")
const ProtoRamp = preload("res://addons/proto_shape/proto_ramp/proto_ramp.gd")
const ProtoGizmoPlugin = preload("res://addons/proto_shape/proto_gizmo/proto_gizmo.gd")
const depth_gizmo_id := 1
const width_gizmo_id := 2
const height_gizmo_id := 3
const fill_gizmo_id1 := 4
const fill_gizmo_id2 := 5
const MIN_ARROW_VISUAL_LENGTH := 0.25
const MAX_ARROW_VISUAL_LENGTH := 0.75
const HANDLE_PROPERTIES := {
	depth_gizmo_id: &"depth",
	width_gizmo_id: &"width",
	height_gizmo_id: &"height",
	fill_gizmo_id1: &"fill",
	fill_gizmo_id2: &"fill",
}
## Handles that move along one local axis. The fill handles move on a plane.
const HANDLE_AXES := {
	depth_gizmo_id: Vector3.BACK,
	width_gizmo_id: Vector3.RIGHT,
	height_gizmo_id: Vector3.UP,
}
var gizmo_utils := ProtoGizmoUtils.new()
var ramp: ProtoRamp = null

var is_editing := false

func attach_ramp(node: ProtoRamp) -> void:
	ramp = node

func remove_ramp() -> void:
	if is_editing:
		ramp.set(HANDLE_PROPERTIES[debug_gizmo_handler_id], start_value)
	_clear_edit_state()
	ramp = null

func _clear_edit_state() -> void:
	is_editing = false
	screen_pos = Vector2.ZERO
	debug_gizmo_handler_id = 0
	camera_position = Vector3.ZERO

# Snapping to grid
var snap_unit: float = 1.0
var fine_snap_unit: float = 0.1

# Debug purposes
var screen_pos: Vector2
var debug_gizmo_handler_id: int
var camera_position: Vector3

## As gizmos can only be used in the Editor, we can cast the [gizmo] to [EditorNode3DGizmo] and [plugin] to [EditorNode3DGizmoPlugin].
func redraw_gizmos(gizmo: EditorNode3DGizmo, plugin: ProtoGizmoPlugin) -> void:
	if gizmo.get_node_3d() != ramp:
		return

	gizmo.clear()
	if plugin.should_draw_mesh_guides(gizmo):
		for segment: Dictionary in get_arrow_drag_segments(plugin):
			gizmo_utils.add_arrow_mesh(gizmo, plugin.get_handle_arrow_material(gizmo, segment["id"]), segment["from"], segment["to"])

	var handle_positions := _get_handle_positions()
	gizmo.add_handles(PackedVector3Array(handle_positions.values()), plugin.get_material("proto_handler", gizmo), handle_positions.keys())

	# Adding debug lines while a handle is being edited
	if is_editing:
		var handle_position: Vector3 = handle_positions[debug_gizmo_handler_id]
		var on_axis := HANDLE_AXES.has(debug_gizmo_handler_id)
		# Grid size is always the max of the two other dimensions
		var sizes := {depth_gizmo_id: ramp.get_true_depth(), width_gizmo_id: ramp.width, height_gizmo_id: ramp.get_true_height()}
		sizes.erase(debug_gizmo_handler_id if on_axis else width_gizmo_id)
		var grid_size: float = sizes.values().max()
		if on_axis:
			gizmo_utils.debug_draw_handle_grid(camera_position, screen_pos, handle_position, HANDLE_AXES[debug_gizmo_handler_id], ramp, gizmo, plugin, grid_size)
		else:
			gizmo_utils.debug_draw_handle_grid_on_plane(handle_position, -_get_fill_drag_axis(), Vector3.RIGHT, ramp, gizmo, plugin, grid_size)

var start_offset := 0.0
var end_offset := 0.0
var start_value := 0.0
var end_value := 0.0
var drag_start_pointer_offset := 0.0

func set_handle(
	gizmo: EditorNode3DGizmo,
	plugin: ProtoGizmoPlugin,
	handle_id: int,
	secondary: bool,
	camera: Camera3D,
	screen_pos: Vector2) -> void:
	if gizmo.get_node_3d() != ramp:
		return

	if !is_editing:
		if not begin_arrow_drag(plugin, handle_id, camera, screen_pos):
			return
		drag_start_pointer_offset = start_offset
	set_arrow_drag(plugin, handle_id, camera, screen_pos)

func get_arrow_drag_segments(_gizmo_plugin: ProtoGizmoPlugin) -> Array:
	var segments := []
	var handle_positions := _get_handle_positions()
	for handle_id: int in handle_positions:
		var from: Vector3 = handle_positions[handle_id]
		segments.append({"id": handle_id, "from": from, "to": from + _get_handle_drag_axis(handle_id) * _get_arrow_visual_length()})
	return segments

func begin_arrow_drag(_plugin: ProtoGizmoPlugin, handle_id: int, camera: Camera3D, screen_pos: Vector2) -> bool:
	if is_editing:
		return false
	var pointer_offset: Variant = _get_screen_handle_offset(handle_id, camera, screen_pos)
	if pointer_offset == null:
		return false
	# Set debug parameters for redraw
	self.screen_pos = screen_pos
	self.camera_position = camera.global_position
	debug_gizmo_handler_id = handle_id
	start_offset = _get_current_handle_offset(handle_id)
	start_value = ramp.get(HANDLE_PROPERTIES[handle_id])
	drag_start_pointer_offset = pointer_offset
	end_offset = start_offset
	end_value = start_value
	is_editing = true
	return true

func set_arrow_drag(plugin: ProtoGizmoPlugin, handle_id: int, camera: Camera3D, screen_pos: Vector2) -> void:
	var pointer_offset: Variant = _get_screen_handle_offset(handle_id, camera, screen_pos)
	if pointer_offset == null:
		return
	_drag_handle_to(plugin, handle_id, start_offset + pointer_offset - drag_start_pointer_offset)
	self.screen_pos = screen_pos
	self.camera_position = camera.global_position
	ramp.update_gizmos()

func commit_arrow_drag(plugin: ProtoGizmoPlugin, handle_id: int, cancel: bool) -> void:
	if is_editing:
		_commit_current_edit(plugin, handle_id, cancel)

func _drag_handle_to(plugin: ProtoGizmoPlugin, handle_id: int, offset: float) -> void:
	var property: StringName = HANDLE_PROPERTIES[handle_id]
	if not is_equal_approx(offset, start_offset):
		if plugin.fine_snapping:
			offset = gizmo_utils.snap_to_grid(offset, fine_snap_unit)
		elif plugin.snapping:
			offset = gizmo_utils.snap_to_grid(offset, snap_unit)
	if not is_equal_approx(offset, start_offset):
		ramp.set(property, _get_value_at_offset(handle_id, offset))
		end_value = ramp.get(property)
		end_offset = _get_current_handle_offset(handle_id)
		if not is_equal_approx(end_offset, start_offset):
			return
	# Back at the start: restore the exact authored value.
	if ramp.get(property) != start_value:
		ramp.set(property, start_value)
	end_offset = start_offset
	end_value = start_value

func _get_screen_handle_offset(handle_id: int, camera: Camera3D, screen_pos: Vector2) -> Variant:
	var handle_position: Vector3 = _get_handle_positions()[handle_id]
	if HANDLE_AXES.has(handle_id):
		var axis: Vector3 = HANDLE_AXES[handle_id]
		var axis_offset: Variant = gizmo_utils.get_handle_offset(camera, screen_pos, handle_position, axis, ramp)
		return null if axis_offset == null else axis_offset.dot(axis)

	var plane_offset: Variant = gizmo_utils.get_handle_offset_by_plane(camera, screen_pos, handle_position, Vector3.RIGHT, ramp)
	var fill_span := _get_fill_max_offset()
	fill_span.z = -fill_span.z
	if plane_offset == null or fill_span.length_squared() <= 0.000001:
		return null
	plane_offset -= Vector3(0, 0, ramp.get_true_depth()) + ramp.get_anchor_offset(ramp.anchor)
	return 1.0 - plane_offset.dot(fill_span) / fill_span.length_squared()

func _is_width_centered() -> bool:
	return ramp.anchor in [ProtoRamp.Anchor.BOTTOM_CENTER, ProtoRamp.Anchor.TOP_CENTER, ProtoRamp.Anchor.BASE_CENTER]

## Returns -1 for a handle on the negative side of its axis.
## When on the left, width gizmo is on the right
## When in the back (top, base), depth gizmo is on the front
## When on the top, height gizmo is on the bottom
func _get_handle_side(handle_id: int) -> float:
	var flipped := false
	match handle_id:
		depth_gizmo_id:
			flipped = ramp.anchor >= ProtoRamp.Anchor.TOP_CENTER
		width_gizmo_id:
			flipped = ramp.anchor in [ProtoRamp.Anchor.BOTTOM_LEFT, ProtoRamp.Anchor.TOP_LEFT, ProtoRamp.Anchor.BASE_LEFT]
		height_gizmo_id:
			flipped = ramp.anchor in [ProtoRamp.Anchor.TOP_CENTER, ProtoRamp.Anchor.TOP_LEFT, ProtoRamp.Anchor.TOP_RIGHT]
	return -1.0 if flipped else 1.0

func _get_value_at_offset(handle_id: int, offset: float) -> float:
	if handle_id == width_gizmo_id:
		offset *= 2.0 if _is_width_centered() else 1.0
	elif HANDLE_AXES.has(handle_id) and ramp.calculation == ProtoRamp.Calculation.STEP_DIMENSIONS and ramp.type == ProtoRamp.Type.STAIRCASE:
		offset /= ramp.steps
	return offset * _get_handle_side(handle_id)

## Returns the point of the slope closest to the bottom edge, as height and depth.
func _get_fill_max_offset() -> Vector3:
	var height := ramp.get_true_height()
	var depth := ramp.get_true_depth()
	return Vector3(0, depth, height) * (height * depth / (height * height + depth * depth))

func _get_handle_ids() -> Array:
	return HANDLE_PROPERTIES.keys()

func _get_handle_positions() -> Dictionary:
	var depth := ramp.get_true_depth()
	var height := ramp.get_true_height()
	var half_width := ramp.width / 2.0
	var anchor_offset := ramp.get_anchor_offset(ramp.anchor)
	var fill_offset := _get_fill_max_offset() * (1.0 - ramp.fill)
	var positions := {
		depth_gizmo_id: Vector3(0, height / 2.0, 0) + anchor_offset,
		width_gizmo_id: Vector3(0, height / 2.0, depth / 2.0) + anchor_offset,
		height_gizmo_id: Vector3(0, 0, depth / 2.0) + anchor_offset,
		fill_gizmo_id1: Vector3(-half_width, fill_offset.y, depth - fill_offset.z) + anchor_offset,
		fill_gizmo_id2: Vector3(half_width, fill_offset.y, depth - fill_offset.z) + anchor_offset,
	}
	positions[depth_gizmo_id].z = depth * _get_handle_side(depth_gizmo_id)
	positions[width_gizmo_id].x = (half_width if _is_width_centered() else ramp.width) * _get_handle_side(width_gizmo_id)
	positions[height_gizmo_id].y = height * _get_handle_side(height_gizmo_id)
	return positions

func _get_arrow_visual_length() -> float:
	return clamp(max(ramp.width, max(ramp.get_true_depth(), ramp.get_true_height())) * 0.2, MIN_ARROW_VISUAL_LENGTH, MAX_ARROW_VISUAL_LENGTH)

func _get_fill_drag_axis() -> Vector3:
	var axis := _get_fill_max_offset().normalized()
	axis.z = -axis.z
	return -axis

func _get_handle_drag_axis(handle_id: int) -> Vector3:
	return HANDLE_AXES[handle_id] * _get_handle_side(handle_id) if HANDLE_AXES.has(handle_id) else _get_fill_drag_axis()

func _get_current_handle_offset(handle_id: int) -> float:
	return _get_handle_positions()[handle_id].dot(HANDLE_AXES[handle_id]) if HANDLE_AXES.has(handle_id) else ramp.fill

func is_handle_highlighted(_gizmo: EditorNode3DGizmo, _plugin: ProtoGizmoPlugin, handle_id: int, _secondary: bool) -> bool:
	return is_editing and debug_gizmo_handler_id == handle_id

func _commit_current_edit(plugin: ProtoGizmoPlugin, handle_id: int, cancel: bool) -> void:
	var property: StringName = HANDLE_PROPERTIES[handle_id]
	_clear_edit_state()
	if cancel or end_value == start_value:
		if ramp.get(property) != start_value:
			ramp.set(property, start_value)
		ramp.update_gizmos()
		return

	var undo_redo := plugin.undo_redo
	undo_redo.create_action("Edit ramp %s" % property, 0, ramp, true)
	undo_redo.add_do_property(ramp, property, end_value)
	undo_redo.add_undo_property(ramp, property, start_value)
	undo_redo.commit_action()

func commit_handle(
	gizmo: EditorNode3DGizmo,
	plugin: ProtoGizmoPlugin,
	handle_id: int,
	secondary: bool,
	restore: Variant,
	cancel: bool) -> void:
	if gizmo.get_node_3d() == ramp:
		commit_arrow_drag(plugin, handle_id, cancel)
