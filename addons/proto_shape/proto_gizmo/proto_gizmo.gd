extends EditorNode3DGizmoPlugin

const ProtoGizmoWrapper = preload("res://addons/proto_shape/proto_gizmo_wrapper/proto_gizmo_wrapper.gd")
const ProtoGizmoUtils = preload("res://addons/proto_shape/proto_gizmo/proto_gizmo_utils.gd")

# Must be initialized externally by ProtoShape plugin
var undo_redo: EditorUndoRedoManager
var gizmo_utils := ProtoGizmoUtils.new()

var hovered_node: Node3D = null
var hovered_arrow_id := -1
var drag_node: Node3D = null
var drag_arrow_id := -1

signal snapping_changed(snapping: bool)
signal fine_snapping_changed(fine_snapping: bool)

# Must be initialized externally by ProtoShape plugin
var _snapping: bool = false
var snapping: bool: set = set_snapping, get = get_snapping
var _fine_snapping: bool = false
var fine_snapping: bool: set = set_fine_snapping, get = get_fine_snapping

func set_snapping(snapping: bool) -> void:
	if _snapping == snapping:
		return
	_snapping = snapping
	snapping_changed.emit(snapping)
	_redraw_selected_nodes()

func set_fine_snapping(fine_snapping: bool) -> void:
	if _fine_snapping == fine_snapping:
		return
	_fine_snapping = fine_snapping
	fine_snapping_changed.emit(fine_snapping)
	_redraw_selected_nodes()

func _redraw_selected_nodes() -> void:
	for node in _get_selected_gizmo_nodes():
		node.update_gizmos()

func shutdown() -> void:
	if is_instance_valid(drag_node):
		_commit_arrow_drag(true)
	drag_node = null
	drag_arrow_id = -1
	var previous_hover := hovered_node
	hovered_node = null
	hovered_arrow_id = -1
	if is_instance_valid(previous_hover):
		previous_hover.update_gizmos()

func get_snapping() -> bool:
	return _snapping

func get_fine_snapping() -> bool:
	return _fine_snapping

func _init() -> void:
	create_material("main", Color(1, 0.3725, 0.3725, 0.5))
	create_material("main_highlight", Color(1, 0.82, 0.18, 0.85))
	create_material("selected", Color(0, 0, 1, 0.1))
	create_handle_material("proto_handler", false, load("res://addons/proto_shape/icons/proto-gizmo-handler.png"))

func _has_gizmo(node: Node3D) -> bool:
	return _get_gizmo_provider(node) != null or _get_gizmo_wrapper(node) != null

func _get_gizmo_name() -> String:
	return "ProtoGizmo"

func _redraw(gizmo: EditorNode3DGizmo) -> void:
	_forward_to_provider(gizmo, &"redraw_gizmos", &"redraw_gizmos_for_child")
	_add_selection_meshes(gizmo, gizmo.get_node_3d())

func _set_handle(
	gizmo: EditorNode3DGizmo,
	handle_id: int,
	secondary: bool,
	camera: Camera3D,
	screen_pos: Vector2) -> void:
	_forward_to_provider(gizmo, &"set_handle", &"set_handle_for_child", [handle_id, secondary, camera, screen_pos])

func _commit_handle(
	gizmo: EditorNode3DGizmo,
	handle_id: int,
	secondary: bool,
	restore: Variant,
	cancel: bool) -> void:
	_forward_to_provider(gizmo, &"commit_handle", &"commit_handle_for_child", [handle_id, secondary, restore, cancel])

# Otherwise a handle released on its press pixel never ends its edit.
func _can_commit_handle_on_click() -> bool:
	return true

func _forward_to_provider(gizmo: EditorNode3DGizmo, method: StringName, wrapper_method: StringName, args: Array = []) -> void:
	var node := gizmo.get_node_3d()
	var provider: Variant = _get_gizmo_provider(node)
	if provider == null:
		provider = _get_gizmo_wrapper(node)
		method = wrapper_method
	if provider != null and provider.has_method(method):
		provider.callv(method, [gizmo, self] + args)

## Calls the provider, or a wrapped child that handles its own arrows.
func _call_arrow_method(node: Node3D, method: StringName, args: Array) -> Variant:
	for target: Variant in [_get_gizmo_provider(node), node if _get_gizmo_wrapper(node) != null else null]:
		if target != null and target.has_method(method):
			return target.callv(method, args)
	return null

func handle_3d_gui_input(camera: Camera3D, event: InputEvent) -> bool:
	if not is_instance_valid(drag_node):
		drag_node = null
		drag_arrow_id = -1
	if not is_instance_valid(hovered_node):
		hovered_node = null
		hovered_arrow_id = -1
	if drag_node != null:
		return _handle_active_arrow_drag(camera, event)

	if event is InputEventMouseMotion:
		_update_arrow_hover(camera, event.position)
		return false

	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			_update_arrow_hover(camera, event.position)
			if hovered_node == null:
				return false
			return _begin_arrow_drag(hovered_node, hovered_arrow_id, camera, event.position)

	return false

func is_arrow_handle_active(node: Node3D, arrow_id: int) -> bool:
	if node == null:
		return false
	return (node == hovered_node and arrow_id == hovered_arrow_id) or (node == drag_node and arrow_id == drag_arrow_id)

func _handle_active_arrow_drag(camera: Camera3D, event: InputEvent) -> bool:
	if event is InputEventMouseMotion:
		_set_arrow_drag(camera, event.position)
		return true

	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			_commit_arrow_drag(false)
			_update_arrow_hover(camera, event.position)
			return true
		if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			_commit_arrow_drag(true)
			_update_arrow_hover(camera, event.position)
			return true

	if event is InputEventKey:
		if event.pressed and event.keycode == KEY_ESCAPE:
			_commit_arrow_drag(true)
			return true
		return false

	return true

func _update_arrow_hover(camera: Camera3D, screen_pos: Vector2) -> void:
	var hit := _get_hovered_arrow(camera, screen_pos)
	var next_node: Node3D = hit["node"]
	var next_arrow_id: int = hit["id"]
	if next_node == hovered_node and next_arrow_id == hovered_arrow_id:
		return

	var old_hovered_node := hovered_node
	hovered_node = next_node
	hovered_arrow_id = next_arrow_id
	_update_node_gizmos(old_hovered_node)
	_update_node_gizmos(hovered_node)

func _get_hovered_arrow(camera: Camera3D, screen_pos: Vector2) -> Dictionary:
	var closest_node: Node3D = null
	var closest_id := -1
	var closest_distance := INF
	for node in _get_selected_gizmo_nodes():
		var segments: Variant = _call_arrow_method(node, &"get_arrow_drag_segments", [self])
		for segment: Variant in segments if segments is Array else []:
			if not (segment is Dictionary and segment.has_all(["id", "from", "to"])):
				continue

			var distance := gizmo_utils.get_screen_arrow_signed_distance(camera, screen_pos, node, segment["from"], segment["to"], segment.get("radius_scale", 1.0))
			if distance <= ProtoGizmoUtils.ARROW_PICK_EDGE_TOLERANCE_PIXELS and distance < closest_distance:
				closest_node = node
				closest_id = segment["id"]
				closest_distance = distance

	return {"node": closest_node, "id": closest_id}

func _get_selected_nodes() -> Array:
	if not Engine.has_singleton("EditorInterface"):
		return []
	return Engine.get_singleton("EditorInterface").get_selection().get_selected_nodes()

func _get_selected_gizmo_nodes() -> Array[Node3D]:
	var nodes: Array[Node3D] = []
	for node: Node in _get_selected_nodes():
		if node is Node3D and _has_gizmo(node):
			nodes.push_back(node)
	return nodes

func _begin_arrow_drag(node: Node3D, arrow_id: int, camera: Camera3D, screen_pos: Vector2) -> bool:
	if _call_arrow_method(node, &"begin_arrow_drag", [self, arrow_id, camera, screen_pos]) != true:
		return false
	drag_node = node
	drag_arrow_id = arrow_id
	node.tree_exiting.connect(_commit_arrow_drag.bind(true), CONNECT_ONE_SHOT)
	_update_node_gizmos(node)
	return true

func _set_arrow_drag(camera: Camera3D, screen_pos: Vector2) -> void:
	_call_arrow_method(drag_node, &"set_arrow_drag", [self, drag_arrow_id, camera, screen_pos])

func _commit_arrow_drag(cancel: bool) -> void:
	var node := drag_node
	var arrow_id := drag_arrow_id
	drag_node = null
	drag_arrow_id = -1
	if node != null and node.tree_exiting.is_connected(_commit_arrow_drag):
		node.tree_exiting.disconnect(_commit_arrow_drag)
	_call_arrow_method(node, &"commit_arrow_drag", [self, arrow_id, cancel])
	_update_node_gizmos(node)

func _update_node_gizmos(node: Node3D) -> void:
	if node != null and is_instance_valid(node):
		node.update_gizmos()

func _is_handle_highlighted(gizmo: EditorNode3DGizmo, handle_id: int, secondary: bool) -> bool:
	return is_proto_handle_highlighted(gizmo, handle_id, secondary)

func get_handle_arrow_material(gizmo: EditorNode3DGizmo, handle_id: int, secondary: bool = false) -> Material:
	if is_proto_handle_highlighted(gizmo, handle_id, secondary):
		return get_material("main_highlight", gizmo)
	return get_material("main", gizmo)

func is_proto_handle_highlighted(gizmo: EditorNode3DGizmo, handle_id: int, secondary: bool = false) -> bool:
	var node := gizmo.get_node_3d()
	return is_arrow_handle_active(node, handle_id) or _call_arrow_method(node, &"is_handle_highlighted", [gizmo, self, handle_id, secondary]) == true

func should_draw_mesh_guides(gizmo: EditorNode3DGizmo) -> bool:
	return _get_selected_nodes().has(gizmo.get_node_3d())

func _get_gizmo_provider(node: Node3D) -> Variant:
	if not is_instance_valid(node) or not node.has_method("get_proto_gizmo_provider"):
		return null

	var provider: Variant = node.get_proto_gizmo_provider()
	if provider is Object and provider.has_method("redraw_gizmos") and provider.has_method("set_handle"):
		return provider
	return null

func _get_gizmo_wrapper(node: Node3D) -> ProtoGizmoWrapper:
	return node.get_parent() as ProtoGizmoWrapper if is_instance_valid(node) else null

func _add_selection_meshes(gizmo: EditorNode3DGizmo, node: Node3D) -> void:
	for selection_node: Variant in _get_selection_nodes(node):
		if selection_node == null or not (selection_node is Node3D):
			continue

		var mesh_data := _get_selection_mesh_data(selection_node)
		if mesh_data.is_empty():
			continue

		var mesh: Mesh = mesh_data["mesh"]
		var mesh_global_transform: Transform3D = mesh_data["global_transform"]
		var local_transform: Transform3D = node.global_transform.affine_inverse() * mesh_global_transform
		var transformed_mesh := _transform_mesh(mesh, local_transform)
		if transformed_mesh == null:
			continue

		var triangle_mesh := transformed_mesh.generate_triangle_mesh()
		if triangle_mesh != null:
			gizmo.add_collision_triangles(triangle_mesh)

		if selection_node.is_visible_in_tree():
			var outline_mesh := transformed_mesh.create_outline(0.001)
			if outline_mesh != null:
				gizmo.add_mesh(outline_mesh, get_material("selected", gizmo))

func _get_selection_nodes(node: Node3D) -> Array:
	for source: Variant in [_get_gizmo_provider(node), node]:
		if source != null and source.has_method("get_proto_gizmo_selection_nodes"):
			var nodes: Variant = source.get_proto_gizmo_selection_nodes()
			if nodes is Array:
				return nodes
	return []

func _get_selection_mesh_data(selection_node: Node3D) -> Dictionary:
	if selection_node is MeshInstance3D and selection_node.mesh != null:
		return {"mesh": selection_node.mesh, "global_transform": selection_node.global_transform}

	if selection_node is CSGShape3D:
		var meshes: Array = selection_node.get_meshes()
		if meshes.size() > 1 and meshes[1] is Mesh:
			var mesh_transform := Transform3D.IDENTITY
			if meshes[0] is Transform3D:
				mesh_transform = meshes[0]

			var global_transform := selection_node.global_transform
			if mesh_transform != Transform3D.IDENTITY and selection_node.get_parent() is Node3D:
				global_transform = selection_node.get_parent().global_transform * mesh_transform

			return {"mesh": meshes[1], "global_transform": global_transform}

	return {}

func _transform_mesh(mesh: Mesh, transform: Transform3D) -> ArrayMesh:
	var transformed_mesh := ArrayMesh.new()
	for surface_index in range(mesh.get_surface_count()):
		var arrays := mesh.surface_get_arrays(surface_index)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for vertex_index in range(vertices.size()):
			vertices[vertex_index] = transform * vertices[vertex_index]
		arrays[Mesh.ARRAY_VERTEX] = vertices
		transformed_mesh.add_surface_from_arrays(mesh.surface_get_primitive_type(surface_index), arrays)

	return transformed_mesh
