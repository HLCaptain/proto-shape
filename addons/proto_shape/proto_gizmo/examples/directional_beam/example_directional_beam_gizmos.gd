extends "res://addons/proto_shape/proto_gizmo/proto_gizmo_provider.gd"

const HANDLE_LENGTH := 1
const HANDLE_HEIGHT := 2
const HANDLE_THICKNESS := 3

func _init() -> void:
	action_name = "Edit directional beam"
	properties = {HANDLE_LENGTH: &"length", HANDLE_HEIGHT: &"height", HANDLE_THICKNESS: &"thickness"}

func _get_visual_size() -> float:
	return maxf(shape.length, maxf(shape.height, shape.thickness)) * 0.2

func _get_center_position() -> Vector3:
	return shape.get_direction_axis() * shape.length / 2.0 + Vector3(0, shape.height / 2.0, 0)

func _get_handle_position(handle_id: int) -> Vector3:
	match handle_id:
		HANDLE_LENGTH:
			return shape.get_direction_axis() * shape.length + Vector3(0, shape.height / 2.0, 0)
		HANDLE_HEIGHT:
			return shape.get_direction_axis() * shape.length / 2.0 + Vector3(0, shape.height, 0)
	return _get_center_position() + shape.get_right_axis() * shape.thickness / 2.0

func _get_drag_axis(handle_id: int) -> Vector3:
	match handle_id:
		HANDLE_LENGTH:
			return shape.get_direction_axis()
		HANDLE_HEIGHT:
			return Vector3.UP
	return shape.get_right_axis()

func _get_dragged_value(handle_id: int, camera: Camera3D, screen_pos: Vector2) -> Variant:
	var axis := _get_drag_axis(handle_id)
	var offset: Variant = gizmo_utils.get_handle_offset(camera, screen_pos, _get_handle_position(handle_id), axis, shape)
	if offset == null:
		return null
	if handle_id == HANDLE_THICKNESS:
		return (offset - _get_center_position()).dot(axis) * 2.0
	return offset.dot(axis)
