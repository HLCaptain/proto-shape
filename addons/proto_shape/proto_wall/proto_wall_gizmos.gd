extends "res://addons/proto_shape/proto_gizmo/proto_gizmo_provider.gd"

const ProtoWall = preload("res://addons/proto_shape/proto_wall/proto_wall.gd")

const HANDLE_HEIGHT := 1
const HANDLE_THICKNESS := 2
const HANDLE_LOWER_RAIL_HEIGHT := 3
const HANDLE_POST_WIDTH := 4

var drag_thickness_axis := Vector3.ZERO
var drag_thickness_handle_position := Vector3.ZERO
var drag_thickness_path_point := Vector3.ZERO

func _init() -> void:
	action_name = "Edit wall"
	properties = {HANDLE_HEIGHT: &"height", HANDLE_THICKNESS: &"thickness", HANDLE_LOWER_RAIL_HEIGHT: &"lower_rail_height", HANDLE_POST_WIDTH: &"post_width"}

func redraw_gizmos(gizmo, plugin) -> void:
	super(gizmo, plugin)
	var selection_mesh: ArrayMesh = shape.create_selection_mesh() if shape != null and shape.style == ProtoWall.Style.RAIL else null
	if selection_mesh != null:
		gizmo.add_collision_triangles(selection_mesh.generate_triangle_mesh())

func _get_visual_size() -> float:
	return maxf(shape.height, maxf(shape.thickness, shape.post_width)) * 0.25

func _begin_drag(handle_id: int, pointer_value: float) -> void:
	if handle_id == HANDLE_THICKNESS:
		drag_thickness_axis = _get_thickness_side_axis()
		drag_thickness_handle_position = _get_thickness_handle_position()
		drag_thickness_path_point = shape.get_path_point(_get_handle_path_offset())
	super(handle_id, pointer_value)

func _apply_dragged_pointer_value(plugin, handle_id: int, pointer_value: Variant) -> void:
	if editing_handle != handle_id or pointer_value == null:
		return
	# Snap only after real motion, and restore the authored value without any.
	var value: float = drag_start_value + pointer_value - drag_start_pointer_value
	if not is_equal_approx(value, drag_start_value):
		value = _apply_snapping(value, plugin)
	_set_dragged_value(handle_id, start_value if is_equal_approx(value, drag_start_value) else value)

func _get_handle_position(handle_id: int) -> Vector3:
	match handle_id:
		HANDLE_HEIGHT:
			return _get_height_handle_position()
		HANDLE_THICKNESS:
			return _get_thickness_handle_position()
		HANDLE_LOWER_RAIL_HEIGHT:
			return _get_lower_rail_height_handle_position()
		HANDLE_POST_WIDTH:
			return _get_post_width_handle_position()
	return Vector3.ZERO

func _get_handle_path_offset() -> float:
	return shape.get_middle_path_offset()

func _get_wall_basis() -> Basis:
	return shape.get_wall_basis(_get_handle_path_offset())

func _get_post_basis() -> Basis:
	return shape.get_post_basis(_get_handle_path_offset())

func _get_thickness_basis() -> Basis:
	return shape.get_segment_aligned_basis(_get_handle_path_offset())

func _get_wall_up_axis() -> Vector3:
	return _get_wall_basis().y

func _get_thickness_side_axis() -> Vector3:
	return _get_thickness_basis().x

func _get_post_forward_axis() -> Vector3:
	return _get_post_basis().z

func _get_center_position() -> Vector3:
	var offset := _get_handle_path_offset()
	var basis := _get_wall_basis()
	var center: Vector3 = shape.get_path_point(offset)
	center += basis.x * shape.get_side_center_offset(shape.thickness)
	return center

func _get_height_handle_position() -> Vector3:
	return _get_center_position() + _get_wall_up_axis() * shape.height

func _get_thickness_handle_position() -> Vector3:
	var offset := _get_handle_path_offset()
	var basis := _get_thickness_basis()
	var point: Vector3 = shape.get_path_point(offset)
	return point + basis.x * shape.get_side_outer_offset(shape.thickness) + basis.y * shape.height / 2.0

func _get_lower_rail_height_handle_position() -> Vector3:
	return _get_center_position() + _get_wall_up_axis() * shape.get_effective_lower_rail_height()

func _get_post_center_position() -> Vector3:
	var offset := _get_handle_path_offset()
	var basis := _get_post_basis()
	var center: Vector3 = shape.get_path_point(offset)
	center += basis.x * shape.get_side_center_offset(shape.thickness)
	center += basis.y * shape.height / 2.0
	return center

func _get_post_width_handle_position() -> Vector3:
	return _get_post_center_position() + _get_post_forward_axis() * shape.post_width / 2.0

func _get_visible_handle_ids() -> Array:
	var ids := [HANDLE_HEIGHT, HANDLE_THICKNESS]
	if shape.style == ProtoWall.Style.RAIL:
		if shape.rail_count > 1:
			ids.push_back(HANDLE_LOWER_RAIL_HEIGHT)
		if shape.post_enabled:
			ids.push_back(HANDLE_POST_WIDTH)
	return ids

func _get_drag_axis(handle_id: int) -> Vector3:
	match handle_id:
		HANDLE_HEIGHT, HANDLE_LOWER_RAIL_HEIGHT:
			return _get_wall_up_axis()
		HANDLE_THICKNESS:
			return _get_thickness_drag_axis()
		HANDLE_POST_WIDTH:
			return _get_post_forward_axis()
	return Vector3.ZERO

func _get_thickness_drag_axis() -> Vector3:
	var side_axis := _get_thickness_side_axis()
	if shape.side == ProtoWall.WallSide.LEFT:
		return -side_axis
	return side_axis

func _get_dragged_value(handle_id: int, camera: Camera3D, screen_pos: Vector2) -> Variant:
	var axis := _get_drag_axis(handle_id)
	var handle_position := _get_handle_position(handle_id)
	var origin := _get_post_center_position() if handle_id == HANDLE_POST_WIDTH else _get_center_position()
	if handle_id == HANDLE_THICKNESS:
		var frozen_frame := editing_handle == HANDLE_THICKNESS
		axis = drag_thickness_axis if frozen_frame else _get_thickness_side_axis()
		handle_position = drag_thickness_handle_position if frozen_frame else handle_position
		origin = drag_thickness_path_point if frozen_frame else shape.get_path_point(_get_handle_path_offset())
	var offset: Variant = gizmo_utils.get_handle_offset(camera, screen_pos, handle_position, axis, shape)
	if offset == null:
		return null
	var distance: float = (offset - origin).dot(axis)
	match handle_id:
		HANDLE_THICKNESS:
			return {ProtoWall.WallSide.CENTER: absf(distance) * 2.0, ProtoWall.WallSide.LEFT: -distance, ProtoWall.WallSide.RIGHT: distance}[shape.side]
		HANDLE_POST_WIDTH:
			return distance * 2.0
	return distance

func _get_rendered_handle_value(handle_id: int) -> float:
	return shape.get_effective_lower_rail_height() if handle_id == HANDLE_LOWER_RAIL_HEIGHT else super(handle_id)
