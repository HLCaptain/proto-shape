## Shared arrow-drag behaviour for gizmo providers. A subclass declares its
## properties by handle ID and answers where each handle is and how it moves.
const ProtoGizmoUtils = preload("res://addons/proto_shape/proto_gizmo/proto_gizmo_utils.gd")

const MIN_ARROW_VISUAL_LENGTH := 0.25
const MAX_ARROW_VISUAL_LENGTH := 0.75

var shape: Node3D = null
var gizmo_utils := ProtoGizmoUtils.new()
var editing_handle := 0
var start_value := 0.0
var drag_start_value := 0.0
var end_value := 0.0
var drag_start_pointer_value := 0.0
## Undo action prefix, followed by the property name.
var action_name := "Edit"
## Property edited by each handle ID.
var properties: Dictionary = {}

func attach_shape(node: Node3D) -> void:
	shape = node

# Runs in the shape's _exit_tree(), before the plugin can cancel an open drag.
func remove_shape() -> void:
	if editing_handle != 0:
		shape.set(properties[editing_handle], start_value)
	editing_handle = 0
	shape = null

# Overridden by each provider.
func _get_handle_position(_handle_id: int) -> Vector3:
	return Vector3.ZERO

func _get_drag_axis(_handle_id: int) -> Vector3:
	return Vector3.ZERO

func _get_dragged_value(_handle_id: int, _camera: Camera3D, _screen_pos: Vector2) -> Variant:
	return null

func _get_visual_size() -> float:
	return 1.0

func _get_visible_handle_ids() -> Array:
	return properties.keys()

func _get_rendered_handle_value(handle_id: int) -> float:
	return shape.get(properties[handle_id])

func redraw_gizmos(gizmo, plugin) -> void:
	if shape == null or gizmo.get_node_3d() != shape:
		return
	gizmo.clear()
	if not plugin.has_method("should_draw_mesh_guides") or plugin.should_draw_mesh_guides(gizmo):
		for segment: Dictionary in get_arrow_drag_segments(plugin):
			var material: Material = plugin.get_handle_arrow_material(gizmo, segment["id"]) if plugin.has_method("get_handle_arrow_material") else plugin.get_material("main", gizmo)
			gizmo_utils.add_arrow_mesh(gizmo, material, segment["from"], segment["to"])
	var ids := _get_visible_handle_ids()
	gizmo.add_handles(PackedVector3Array(ids.map(_get_handle_position)), plugin.get_material("proto_handler", gizmo), ids)

func get_arrow_drag_segments(_plugin) -> Array:
	var segments := []
	var length := clampf(_get_visual_size(), MIN_ARROW_VISUAL_LENGTH, MAX_ARROW_VISUAL_LENGTH)
	for handle_id: int in _get_visible_handle_ids():
		var direction := _get_drag_axis(handle_id)
		if direction.length_squared() > 0.000001:
			var from := _get_handle_position(handle_id)
			segments.append({"id": handle_id, "from": from, "to": from + direction.normalized() * length})
	return segments

func is_handle_highlighted(_gizmo, _plugin, handle_id: int, _secondary: bool) -> bool:
	return editing_handle == handle_id

func set_handle(gizmo, plugin, handle_id: int, _secondary: bool, camera: Camera3D, screen_pos: Vector2) -> void:
	if shape == null or gizmo.get_node_3d() != shape:
		return
	if editing_handle == 0:
		if not begin_arrow_drag(plugin, handle_id, camera, screen_pos):
			return
		drag_start_pointer_value = drag_start_value
	set_arrow_drag(plugin, handle_id, camera, screen_pos)

func begin_arrow_drag(_plugin, handle_id: int, camera: Camera3D, screen_pos: Vector2) -> bool:
	var pointer_value: Variant = _get_dragged_value(handle_id, camera, screen_pos) if editing_handle == 0 else null
	if pointer_value == null:
		return false
	_begin_drag(handle_id, pointer_value)
	return true

func set_arrow_drag(plugin, handle_id: int, camera: Camera3D, screen_pos: Vector2) -> void:
	if editing_handle == handle_id and is_instance_valid(shape):
		_apply_dragged_pointer_value(plugin, handle_id, _get_dragged_value(handle_id, camera, screen_pos))

func _begin_drag(handle_id: int, pointer_value: float) -> void:
	editing_handle = handle_id
	start_value = shape.get(properties[handle_id])
	drag_start_value = _get_rendered_handle_value(handle_id)
	drag_start_pointer_value = pointer_value
	end_value = start_value

func _apply_dragged_pointer_value(plugin, handle_id: int, pointer_value: Variant) -> void:
	if pointer_value == null:
		return
	_set_dragged_value(handle_id, _apply_snapping(maxf(0.001, drag_start_value + pointer_value - drag_start_pointer_value), plugin))

func _set_dragged_value(handle_id: int, value: float) -> void:
	shape.set(properties[handle_id], value)
	end_value = shape.get(properties[handle_id])
	shape.update_gizmos()

func _apply_snapping(value: float, plugin) -> float:
	if plugin.fine_snapping:
		return gizmo_utils.snap_to_grid(value, 0.1)
	return gizmo_utils.snap_to_grid(value, 1.0) if plugin.snapping else value

func commit_arrow_drag(plugin, _handle_id: int, cancel: bool) -> void:
	if editing_handle != 0:
		_commit_current_edit(plugin, cancel)

func commit_handle(gizmo, plugin, _handle_id: int, _secondary: bool, _restore: Variant, cancel: bool) -> void:
	if shape != null and gizmo.get_node_3d() == shape and editing_handle != 0:
		_commit_current_edit(plugin, cancel)

func _commit_current_edit(plugin, cancel: bool) -> void:
	var property: StringName = properties[editing_handle]
	editing_handle = 0
	if cancel:
		shape.set(property, start_value)
	elif not is_equal_approx(end_value, start_value):
		plugin.undo_redo.create_action("%s %s" % [action_name, property], 0, shape, true)
		plugin.undo_redo.add_do_property(shape, property, end_value)
		plugin.undo_redo.add_undo_property(shape, property, start_value)
		plugin.undo_redo.commit_action()
		return
	shape.update_gizmos()
