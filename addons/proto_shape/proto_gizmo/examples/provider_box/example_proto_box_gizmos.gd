extends "res://addons/proto_shape/proto_gizmo/proto_gizmo_provider.gd"

const HANDLE_WIDTH := 1
const HANDLE_HEIGHT := 2
const HANDLE_DEPTH := 3

func _init() -> void:
	action_name = "Edit example box"
	properties = {HANDLE_WIDTH: &"width", HANDLE_HEIGHT: &"height", HANDLE_DEPTH: &"depth"}

func _get_visual_size() -> float:
	return maxf(shape.width, maxf(shape.height, shape.depth)) * 0.2

func _get_handle_position(handle_id: int) -> Vector3:
	match handle_id:
		HANDLE_WIDTH:
			return Vector3(shape.width / 2.0, shape.height / 2.0, 0)
		HANDLE_HEIGHT:
			return Vector3(0, shape.height, 0)
	return Vector3(0, shape.height / 2.0, shape.depth / 2.0)

func _get_drag_axis(handle_id: int) -> Vector3:
	return {HANDLE_WIDTH: Vector3.RIGHT, HANDLE_HEIGHT: Vector3.UP, HANDLE_DEPTH: Vector3.BACK}[handle_id]

func _get_dragged_value(handle_id: int, camera: Camera3D, screen_pos: Vector2) -> Variant:
	var axis := _get_drag_axis(handle_id)
	var offset: Variant = gizmo_utils.get_handle_offset(camera, screen_pos, _get_handle_position(handle_id), axis, shape)
	if offset == null:
		return null
	# Width and depth grow on both sides of the center.
	return offset.dot(axis) * (1.0 if handle_id == HANDLE_HEIGHT else 2.0)
