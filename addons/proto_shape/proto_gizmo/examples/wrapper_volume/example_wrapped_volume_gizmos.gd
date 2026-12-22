extends "res://addons/proto_shape/proto_gizmo/proto_gizmo_provider.gd"

const HANDLE_RADIUS := 1
const HANDLE_HEIGHT := 2

func _init() -> void:
	action_name = "Edit wrapped volume"
	properties = {HANDLE_RADIUS: &"radius", HANDLE_HEIGHT: &"height"}

func _get_visual_size() -> float:
	return maxf(shape.radius * 2.0, shape.height) * 0.2

func _get_handle_position(handle_id: int) -> Vector3:
	return Vector3(shape.radius, shape.height / 2.0, 0) if handle_id == HANDLE_RADIUS else Vector3(0, shape.height, 0)

func _get_drag_axis(handle_id: int) -> Vector3:
	return Vector3.RIGHT if handle_id == HANDLE_RADIUS else Vector3.UP

func _get_dragged_value(handle_id: int, camera: Camera3D, screen_pos: Vector2) -> Variant:
	var axis := _get_drag_axis(handle_id)
	var offset: Variant = gizmo_utils.get_handle_offset(camera, screen_pos, _get_handle_position(handle_id), axis, shape)
	return null if offset == null else offset.dot(axis)
