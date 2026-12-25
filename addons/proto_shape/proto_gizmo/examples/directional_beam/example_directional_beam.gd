@tool
extends Node3D

@export var length := 3.0:
	set(value):
		length = maxf(0.001, value)
		refresh_shape()
		update_gizmos()
@export var height := 0.5:
	set(value):
		height = maxf(0.001, value)
		refresh_shape()
		update_gizmos()
@export var thickness := 0.5:
	set(value):
		thickness = maxf(0.001, value)
		refresh_shape()
		update_gizmos()
@export var direction_degrees := 35.0:
	set(value):
		direction_degrees = value
		refresh_shape()
		update_gizmos()

var shape_box: CSGBox3D = null
var gizmos = null

func get_proto_gizmo_provider() -> Variant:
	return gizmos

func get_proto_gizmo_selection_nodes() -> Array:
	return [shape_box]

func get_direction_axis() -> Vector3:
	var angle := deg_to_rad(direction_degrees)
	return Vector3(sin(angle), 0, cos(angle)).normalized()

func get_right_axis() -> Vector3:
	var direction := get_direction_axis()
	return Vector3(direction.z, 0, -direction.x).normalized()

func refresh_shape() -> void:
	if not is_inside_tree():
		return

	if shape_box == null:
		shape_box = CSGBox3D.new()
		shape_box.name = "GeneratedBeam"
		shape_box.use_collision = true
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(1.0, 0.55, 0.15, 0.7)
		shape_box.material = material
		add_child(shape_box)

	shape_box.size = Vector3(thickness, height, length)
	shape_box.rotation = Vector3(0, deg_to_rad(direction_degrees), 0)
	shape_box.position = get_direction_axis() * length / 2.0 + Vector3(0, height / 2.0, 0)

func _enter_tree() -> void:
	refresh_shape()
	if Engine.is_editor_hint():
		var ExampleDirectionalBeamGizmos = load("res://addons/proto_shape/proto_gizmo/examples/directional_beam/example_directional_beam_gizmos.gd")
		gizmos = ExampleDirectionalBeamGizmos.new()
		gizmos.attach_shape(self)

func _exit_tree() -> void:
	if Engine.is_editor_hint() and gizmos != null:
		gizmos.remove_shape()
	if shape_box != null:
		if shape_box.get_parent() == self:
			remove_child(shape_box)
		shape_box.queue_free()
		shape_box = null
