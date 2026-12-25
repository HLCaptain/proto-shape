@tool
extends Node3D

@export var width := 2.0:
	set(value):
		width = maxf(0.001, value)
		refresh_shape()
		update_gizmos()
@export var height := 1.0:
	set(value):
		height = maxf(0.001, value)
		refresh_shape()
		update_gizmos()
@export var depth := 2.0:
	set(value):
		depth = maxf(0.001, value)
		refresh_shape()
		update_gizmos()

var shape_box: CSGBox3D = null
var gizmos = null

func get_proto_gizmo_provider() -> Variant:
	return gizmos

func get_proto_gizmo_selection_nodes() -> Array:
	return [shape_box]

func refresh_shape() -> void:
	if not is_inside_tree():
		return

	if shape_box == null:
		shape_box = CSGBox3D.new()
		shape_box.name = "GeneratedBox"
		shape_box.use_collision = true
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(0.2, 0.7, 1.0, 0.7)
		shape_box.material = material
		add_child(shape_box)

	shape_box.size = Vector3(width, height, depth)
	shape_box.position = Vector3(0, height / 2.0, 0)

func _enter_tree() -> void:
	refresh_shape()
	if Engine.is_editor_hint():
		var ExampleProtoBoxGizmos = load("res://addons/proto_shape/proto_gizmo/examples/provider_box/example_proto_box_gizmos.gd")
		gizmos = ExampleProtoBoxGizmos.new()
		gizmos.attach_shape(self)

func _exit_tree() -> void:
	if Engine.is_editor_hint() and gizmos != null:
		gizmos.remove_shape()
	if shape_box != null:
		if shape_box.get_parent() == self:
			remove_child(shape_box)
		shape_box.queue_free()
		shape_box = null
