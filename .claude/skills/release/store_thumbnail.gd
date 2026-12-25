extends SceneTree
## Renders the Asset Store thumbnail (SKILL.md has the command): the logo beside a staircase and a wall with a rail.
## Handles and arrows sit where the plugin draws them in the editor; only their size is exaggerated.
## The logo outline and gradient come from the addon's icon; the two holes and the hub are repeated in HOLES and HUB.

const LOGO := "res://addons/proto_shape/icons/proto-shape-icon.svg"
const STAGE := "res://addons/proto_shape/examples/shared/stage.tscn"
const RAMP := "res://addons/proto_shape/proto_ramp/proto_ramp.gd"
const WALL := "res://addons/proto_shape/proto_wall/proto_wall.gd"
const RAMP_GIZMOS := "res://addons/proto_shape/proto_ramp/proto_ramp_gizmos.gd"
const WALL_GIZMOS := "res://addons/proto_shape/proto_wall/proto_wall_gizmos.gd"
const HANDLE_ICON := "res://addons/proto_shape/icons/proto-gizmo-handler.svg"
const ARROW_COLOR := Color(1, 0.3725, 0.3725) # "main" in proto_gizmo.gd
const UNIT := 1.0 / 105.0 # metres per SVG pixel
const LOGO_DEPTH := 0.6
const HOLES: Array[Vector3] = [Vector3(186, 172, 66), Vector3(186, 434, 23)] # x, y, radius
const HUB := Vector3(195, 176, 34)
const LOGO_SHADER := """shader_type spatial;
render_mode unshaded;
varying vec3 p;
varying vec3 n;
void vertex() { p = VERTEX; n = NORMAL; }
vec3 lin(vec3 c) { return pow(c, vec3(2.2)); }
void fragment() {
	vec2 s = vec2(p.x * 105.0 + 256.0, 490.0 - p.y * 105.0);
	vec2 a = vec2(110.0, 80.0), b = vec2(230.0, 480.0);
	float t = clamp(dot(s - a, b - a) / dot(b - a, b - a), 0.0, 1.0);
	vec3 top = lin(vec3(0.333, 0.322, 1.0)), mid = lin(vec3(0.122, 0.592, 1.0)), low = lin(vec3(0.086, 0.867, 0.651));
	ALBEDO = (t < 0.5 ? mix(top, mid, t * 2.0) : mix(mid, low, t * 2.0 - 1.0)) * (abs(n.z) > 0.5 ? 1.0 : 0.58);
}"""


func _initialize() -> void:
	_render.call_deferred()


func _render() -> void:
	var target: String = OS.get_cmdline_user_args()[0]
	root.size = Vector2i(1920, 1080)
	root.msaa_3d = Viewport.MSAA_8X
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world

	var stage: Node3D = (load(STAGE) as PackedScene).instantiate()
	world.add_child(stage)
	var sun := stage.get_node("Sun") as DirectionalLight3D
	sun.look_at_from_position(Vector3(0.6, 11, 6.5), Vector3.ZERO)
	sun.shadow_opacity = 0.55
	sun.shadow_blur = 2.5
	sun.directional_shadow_max_distance = 25.0

	var camera := Camera3D.new()
	camera.fov = 30
	world.add_child(camera)
	camera.look_at_from_position(Vector3(0.36, 5.55, 14.2), Vector3(0.12, 2.2, 0))
	camera.make_current()

	var logo := _logo()
	world.add_child(logo)
	logo.scale = Vector3.ONE * 1.15
	logo.position = Vector3(-3.1, 0, 0.7)
	logo.rotation.y = deg_to_rad(12)

	var stairs: Node3D = (load(RAMP) as GDScript).new()
	world.add_child(stairs)
	stairs.set("type", 1)
	stairs.set("width", 2.7)
	stairs.set("height", 1.7)
	stairs.set("depth", 2.9)
	stairs.set("steps", 4)
	var orange := _material(Color(0.95, 0.43, 0.15))
	orange.emission_enabled = true
	orange.emission = Color(0.95, 0.38, 0.1)
	orange.emission_energy_multiplier = 0.16
	stairs.set("material", orange)
	stairs.position = Vector3(1.85, 0, 1.2)
	stairs.rotation.y = deg_to_rad(200)

	# Runs from the far end to the near one, so the thickness handle is on the inside of the curve.
	var curve := Curve3D.new()
	for i in 41:
		var angle := deg_to_rad(88.0 - 118.0 * i / 40.0)
		curve.add_point(Vector3(cos(angle), 0, -sin(angle)) * 2.9)
	var wall := _wall(world, curve, 0.0, _material(Color(0.60, 0.70, 0.86)))
	wall.set("height", 1.7)
	wall.set("thickness", 0.35)
	var rail := _wall(world, curve, 1.7, _material(Color(0.06, 0.50, 0.62)))
	rail.set("style", 1)
	rail.set("height", 0.95)
	rail.set("post_spacing", 1.5)
	rail.set("rail_thickness", 0.16)
	rail.set("post_width", 0.2)

	# The curve is sampled and the shapes are built over the first frames.
	for i in 5:
		await process_frame
	var ramp_gizmos: Variant = (load(RAMP_GIZMOS) as GDScript).new()
	ramp_gizmos.attach_ramp(stairs)
	_gizmos(stairs, ramp_gizmos, [ramp_gizmos.width_gizmo_id, ramp_gizmos.height_gizmo_id])
	var wall_gizmos: Variant = (load(WALL_GIZMOS) as GDScript).new()
	wall_gizmos.attach_shape(wall)
	_gizmos(wall, wall_gizmos, [wall_gizmos.HANDLE_THICKNESS])
	var rail_gizmos: Variant = (load(WALL_GIZMOS) as GDScript).new()
	rail_gizmos.attach_shape(rail)
	_gizmos(rail, rail_gizmos, [rail_gizmos.HANDLE_HEIGHT])

	for i in 50:
		await process_frame
	var error := root.get_texture().get_image().save_png(target)
	print("Saved " if error == OK else "Could not save ", target)
	quit(error)


func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.9
	return material


func _wall(parent: Node3D, curve: Curve3D, y: float, material: Material) -> Path3D:
	var wall: Path3D = (load(WALL) as GDScript).new()
	wall.curve = curve
	wall.set("path_interpolation", 0)
	wall.set("material", material)
	parent.add_child(wall)
	wall.position = Vector3(2.75, y, 0.3)
	return wall


func _flat_mesh(parent: Node3D, mesh: Mesh, color: Color) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	instance.mesh = mesh
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	return instance


func _gizmos(node: Node3D, provider: Variant, handle_ids: Array) -> void:
	var icon := Image.new()
	icon.load_svg_from_string(FileAccess.get_file_as_string(HANDLE_ICON), 8.0)
	for segment: Dictionary in provider.get_arrow_drag_segments(null):
		if segment["id"] not in handle_ids:
			continue
		var from: Vector3 = segment["from"]
		var to: Vector3 = segment["to"]
		_arrow(node, from, from.direction_to(to))
		var handle := Sprite3D.new()
		handle.texture = ImageTexture.create_from_image(icon)
		handle.pixel_size = 0.62 / icon.get_width()
		handle.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		handle.no_depth_test = true
		handle.render_priority = 2
		node.add_child(handle)
		handle.position = from


func _arrow(parent: Node3D, from: Vector3, direction: Vector3) -> void:
	var arrow := Node3D.new()
	parent.add_child(arrow)
	arrow.position = from
	if not direction.is_equal_approx(Vector3.UP):
		arrow.basis = Basis(Quaternion(Vector3.UP, direction))
	var shaft := CylinderMesh.new()
	shaft.top_radius = 0.085
	shaft.bottom_radius = 0.085
	shaft.height = 0.95
	_flat_mesh(arrow, shaft, ARROW_COLOR).position.y = 0.475
	var tip := CylinderMesh.new()
	tip.top_radius = 0.0
	tip.bottom_radius = 0.25
	tip.height = 0.5
	_flat_mesh(arrow, tip, ARROW_COLOR).position.y = 1.2


func _logo() -> CSGCombiner3D:
	var parts := _svg_outlines(FileAccess.get_file_as_string(LOGO))
	var outline: PackedVector2Array = parts.pop_front()
	# The icon is drawn as overlapping parts; join the ones that touch until one outline is left.
	for attempt in 50:
		if parts.is_empty():
			break
		var part: PackedVector2Array = parts.pop_front()
		var joined := Geometry2D.merge_polygons(outline, part).filter(
			func(polygon: PackedVector2Array) -> bool: return not Geometry2D.is_polygon_clockwise(polygon))
		if joined.size() == 1:
			outline = joined[0]
		else:
			parts.append(part)
	if not parts.is_empty():
		push_error("The logo parts do not form one outline")
	var material := ShaderMaterial.new()
	material.shader = Shader.new()
	material.shader.code = LOGO_SHADER
	var logo := CSGCombiner3D.new()
	var body := CSGPolygon3D.new()
	body.polygon = outline
	body.depth = LOGO_DEPTH
	body.position.z = LOGO_DEPTH / 2
	body.material = material
	logo.add_child(body)
	for hole in HOLES:
		_disc(logo, hole, LOGO_DEPTH * 3, material).operation = CSGShape3D.OPERATION_SUBTRACTION
	# The hub sits inside the first hole, so it is added after the holes are cut.
	_disc(logo, HUB, LOGO_DEPTH, material)
	return logo


func _disc(parent: Node3D, circle: Vector3, depth: float, material: Material) -> CSGCylinder3D:
	var disc := CSGCylinder3D.new()
	disc.radius = circle.z * UNIT
	disc.height = depth
	disc.sides = 64
	disc.rotation.x = PI / 2
	disc.position = Vector3((circle.x - 256.0) * UNIT, (490.0 - circle.y) * UNIT, 0)
	disc.material = material
	parent.add_child(disc)
	return disc


## Flattens the absolute M, L, A, Q and Z commands the icon uses.
func _svg_outlines(svg: String) -> Array[PackedVector2Array]:
	var path := RegEx.create_from_string(" d=\"([^\"]+)\"")
	var command := RegEx.create_from_string("([A-Za-z])([^A-Za-z]*)")
	var number := RegEx.create_from_string("-?\\d*\\.?\\d+")
	var outlines: Array[PackedVector2Array] = []
	for found in path.search_all(svg.substr(svg.find("<g mask"))):
		var points := PackedVector2Array()
		for step in command.search_all(found.get_string(1)):
			var v := PackedFloat64Array()
			for text in number.search_all(step.get_string(2)):
				v.append(text.get_string().to_float())
			match step.get_string(1):
				"M", "L":
					for i in range(0, v.size(), 2):
						points.append(Vector2(v[i], v[i + 1]))
				"A":
					points.append_array(_svg_arc(points[-1], v[0], v[3] > 0.5, v[4] > 0.5, Vector2(v[5], v[6])))
				"Q":
					var from := points[-1]
					for i in range(1, 7):
						points.append(from.bezier_interpolate(from.lerp(Vector2(v[0], v[1]), 2.0 / 3.0),
							Vector2(v[2], v[3]).lerp(Vector2(v[0], v[1]), 2.0 / 3.0), Vector2(v[2], v[3]), i / 6.0))
				"Z":
					pass
				var other:
					push_error("Unsupported SVG command: " + other)
		var outline := PackedVector2Array()
		for point in points:
			outline.append(Vector2(point.x - 256.0, 490.0 - point.y) * UNIT)
		if Geometry2D.is_polygon_clockwise(outline):
			outline.reverse()
		outlines.append(outline)
	return outlines


func _svg_arc(from: Vector2, radius: float, large: bool, sweep: bool, to: Vector2) -> PackedVector2Array:
	var half := (from - to) / 2.0
	radius = maxf(radius, half.length())
	var offset := sqrt(maxf(0.0, radius * radius - half.length_squared())) * (-1.0 if large == sweep else 1.0)
	var center := (from + to) / 2.0 + Vector2(half.y, -half.x).normalized() * offset
	var start := (from - center).angle()
	var turn := (to - center).angle() - start
	if sweep and turn < 0:
		turn += TAU
	elif not sweep and turn > 0:
		turn -= TAU
	var points := PackedVector2Array()
	var count := maxi(4, int(absf(turn) * radius / 4.0))
	for i in range(1, count + 1):
		points.append(center + Vector2.from_angle(start + turn * i / count) * radius)
	return points
