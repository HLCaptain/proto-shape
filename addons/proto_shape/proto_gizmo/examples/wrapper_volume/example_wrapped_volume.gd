@tool
extends Node3D

const ProtoGizmoWrapper = preload("res://addons/proto_shape/proto_gizmo_wrapper/proto_gizmo_wrapper.gd")

@export var radius := 1.0:
	set(value):
		radius = maxf(0.001, value)
		refresh_shape()
		update_gizmos()
@export var height := 1.5:
	set(value):
		height = maxf(0.001, value)
		refresh_shape()
		update_gizmos()

var cylinder: CSGCylinder3D = null
var gizmos = null

func get_proto_gizmo_selection_nodes() -> Array:
	return [cylinder]

func refresh_shape() -> void:
	if not is_inside_tree():
		return

	if cylinder == null:
		cylinder = CSGCylinder3D.new()
		cylinder.name = "GeneratedVolume"
		cylinder.sides = 24
		cylinder.use_collision = true
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(0.4, 1.0, 0.35, 0.7)
		cylinder.material = material
		add_child(cylinder)

	cylinder.radius = radius
	cylinder.height = height
	cylinder.position = Vector3(0, height / 2.0, 0)

func _enter_tree() -> void:
	refresh_shape()
	if Engine.is_editor_hint() and get_parent() is ProtoGizmoWrapper:
		gizmos = load("res://addons/proto_shape/proto_gizmo/examples/wrapper_volume/example_wrapped_volume_gizmos.gd").new()
		gizmos.attach_shape(self)
		var parent: ProtoGizmoWrapper = get_parent()
		parent.redraw_gizmos_for_child_signal.connect(gizmos.redraw_gizmos)
		parent.set_handle_for_child_signal.connect(gizmos.set_handle)
		parent.commit_handle.connect(gizmos.commit_handle)

func _exit_tree() -> void:
	if gizmos != null and get_parent() is ProtoGizmoWrapper:
		gizmos.remove_shape()
		var parent: ProtoGizmoWrapper = get_parent()
		parent.redraw_gizmos_for_child_signal.disconnect(gizmos.redraw_gizmos)
		parent.set_handle_for_child_signal.disconnect(gizmos.set_handle)
		parent.commit_handle.disconnect(gizmos.commit_handle)
	if cylinder != null:
		if cylinder.get_parent() == self:
			remove_child(cylinder)
		cylinder.queue_free()
		cylinder = null

# ProtoGizmo calls the wrapped child directly for arrows.
func get_arrow_drag_segments(plugin) -> Array:
	return gizmos.get_arrow_drag_segments(plugin)

func begin_arrow_drag(plugin, handle_id: int, camera: Camera3D, screen_pos: Vector2) -> bool:
	return gizmos.begin_arrow_drag(plugin, handle_id, camera, screen_pos)

func set_arrow_drag(plugin, handle_id: int, camera: Camera3D, screen_pos: Vector2) -> void:
	gizmos.set_arrow_drag(plugin, handle_id, camera, screen_pos)

func commit_arrow_drag(plugin, handle_id: int, cancel: bool) -> void:
	gizmos.commit_arrow_drag(plugin, handle_id, cancel)

func is_handle_highlighted(gizmo, plugin, handle_id: int, secondary: bool) -> bool:
	return gizmos.is_handle_highlighted(gizmo, plugin, handle_id, secondary)
