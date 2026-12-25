extends SceneTree
## Renders the Asset Store thumbnail, and one picture per shape for the README. SKILL.md has the commands.
## Arguments: the target file, then optionally "ramp", "wall" or "gizmo" for a README picture.
## Handles and arrows sit where the plugin draws them in the editor; only their size is exaggerated.
## The logo outline and gradient come from the addon's icon; the two holes and the hub are repeated in HOLES and HUB.

const LOGO := "res://addons/proto_shape/icons/proto-shape-icon.svg"
const STAGE := "res://addons/proto_shape/examples/shared/stage.tscn"
const RAMP := "res://addons/proto_shape/proto_ramp/proto_ramp.gd"
const WALL := "res://addons/proto_shape/proto_wall/proto_wall.gd"
const RAMP_GIZMOS := "res://addons/proto_shape/proto_ramp/proto_ramp_gizmos.gd"
const WALL_GIZMOS := "res://addons/proto_shape/proto_wall/proto_wall_gizmos.gd"
const HANDLE_ICON := "res://addons/proto_shape/icons/proto-gizmo-handler.svg"
const EXAMPLES := "res://addons/proto_shape/proto_gizmo/examples/"
const ARROW_COLOR := Color(1, 0.3725, 0.3725) # "main" in proto_gizmo.gd
const HOVER_COLOR := Color(1, 0.82, 0.18) # "main_highlight" in proto_gizmo.gd
const ORANGE := Color(0.95, 0.43, 0.15)
const BLUE := Color(0.60, 0.70, 0.86)
const TEAL := Color(0.06, 0.50, 0.62)
const CURSOR := """<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32">
<path d="M16 16V29.5L19.2 26.6L21.3 31.2L24 30L21.9 25.5H26Z" fill="#fff" stroke="#22262e" stroke-width="1.3" stroke-linejoin="round"/></svg>""" # its tip is the center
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
	var arguments := OS.get_cmdline_user_args()
	var target := arguments[0]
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

	match arguments[1] if arguments.size() > 1 else "store":
		"store":
			await _store(world)
		"ramp":
			await _ramps(world)
		"wall":
			await _walls(world)
		"gizmo":
			await _custom_shapes(world)
		var other:
			push_error("Unknown picture: " + other)
			quit(1)
			return

	for i in 50:
		await process_frame
	var error := root.get_texture().get_image().save_png(target)
	print("Saved " if error == OK else "Could not save ", target)
	quit(error)


func _store(world: Node3D) -> void:
	_camera(world, Vector3(0.36, 5.55, 14.2), Vector3(0.12, 2.2, 0))

	var logo := _logo()
	world.add_child(logo)
	logo.scale = Vector3.ONE * 1.15
	logo.position = Vector3(-3.1, 0, 0.7)
	logo.rotation.y = deg_to_rad(12)

	var stairs := _ramp(world, Vector3(1.85, 0, 1.2), 200, _orange(),
		{"type": 1, "width": 2.7, "height": 1.7, "depth": 2.9, "steps": 4})

	# Runs from the far end to the near one, so the thickness handle is on the inside of the curve.
	var curve := Curve3D.new()
	for i in 41:
		var angle := deg_to_rad(88.0 - 118.0 * i / 40.0)
		curve.add_point(Vector3(cos(angle), 0, -sin(angle)) * 2.9)
	var wall := _wall(world, curve, Vector3(2.75, 0, 0.3), _material(BLUE), {"height": 1.7, "thickness": 0.35})
	var rail := _wall(world, curve, Vector3(2.75, 1.7, 0.3), _material(TEAL),
		{"style": 1, "height": 0.95, "post_spacing": 1.5, "rail_thickness": 0.16, "post_width": 0.2})

	await _build()
	_gizmos(stairs, RAMP_GIZMOS, ["width", "height"])
	_gizmos(wall, WALL_GIZMOS, ["thickness"])
	_gizmos(rail, WALL_GIZMOS, ["height"])


## A ramp, and stairs with an underpass.
func _ramps(world: Node3D) -> void:
	_camera(world, Vector3(0.3, 4.9, 12.4), Vector3(0.1, 1.45, 0))
	var ramp := _ramp(world, Vector3(-3.3, 0, 2.2), 158, _material(TEAL), {"width": 2.3, "height": 1.8, "depth": 3.6})
	var stairs := _ramp(world, Vector3(4.1, 0, 2.0), -130, _orange(),
		{"type": 1, "width": 2.0, "height": 2.8, "depth": 4.0, "steps": 7, "fill": 0.3})
	await _build()
	_gizmos(ramp, RAMP_GIZMOS, ["width", "height"])
	_gizmos(stairs, RAMP_GIZMOS, ["fill"])


## A wall that rises along a winding path, with a rail on top that follows the slope, and a low closed wall.
func _walls(world: Node3D) -> void:
	_camera(world, Vector3(0.3, 5.2, 12.4), Vector3(0.1, 1.35, 0))
	var curve := Curve3D.new()
	for i in 61:
		var t := i / 60.0
		# The path starts below the floor, which hides the lower part of the wall.
		curve.add_point(Vector3(lerpf(-4.7, 4.7, t), lerpf(-1.4, 0.0, smoothstep(0.1, 0.9, t)), -1.7 * sin(t * TAU)))
	var wall := _wall(world, curve, Vector3(0, 0, -0.2), _material(BLUE), {"height": 2.1, "thickness": 0.4})
	var rail := _wall(world, curve, Vector3(0, 2.1, -0.2), _material(TEAL),
		{"style": 1, "height": 0.95, "post_spacing": 1.4, "rail_thickness": 0.16, "post_width": 0.22})
	var loop := Curve3D.new()
	for corner: Vector2 in [Vector2(-1.2, -0.75), Vector2(1.2, -0.75), Vector2(1.2, 0.75), Vector2(-1.2, 0.75)]:
		loop.add_point(Vector3(corner.x, 0, corner.y))
	loop.closed = true
	var low := _wall(world, loop, Vector3(-2.6, 0, 2.5), _orange(), {"height": 0.7, "thickness": 0.16, "corner_rounding": 0.35})
	low.set("path_interpolation", 3)
	low.rotation.y = deg_to_rad(14)
	await _build()
	_gizmos(wall, WALL_GIZMOS, ["thickness"])
	_gizmos(rail, WALL_GIZMOS, ["height"])


## The three example shapes, one with the cursor on a hovered arrow.
func _custom_shapes(world: Node3D) -> void:
	_camera(world, Vector3(0.3, 4.9, 12.4), Vector3(0.1, 1.45, 0))
	var box := _example(world, "provider_box/example_proto_box", Vector3(-3.0, 0, 0.2), -38,
		{"width": 2.1, "height": 2.0, "depth": 2.1})
	(box.get("shape_box") as CSGBox3D).material = _orange()
	var beam := _example(world, "directional_beam/example_directional_beam", Vector3(-0.4, 0, 1.9), 0,
		{"length": 2.6, "height": 0.8, "thickness": 0.8, "direction_degrees": 68.0})
	(beam.get("shape_box") as CSGBox3D).material = _material(TEAL)
	var volume := _example(world, "wrapper_volume/example_wrapped_volume", Vector3(2.9, 0, -0.9), 0,
		{"radius": 1.15, "height": 2.5})
	(volume.get("cylinder") as CSGCylinder3D).material = _material(BLUE)
	(volume.get("cylinder") as CSGCylinder3D).sides = 64
	await _build()
	_gizmos(box, EXAMPLES + "provider_box/example_proto_box_gizmos.gd", ["height", "depth"], "height")
	_gizmos(beam, EXAMPLES + "directional_beam/example_directional_beam_gizmos.gd", ["length"])
	_gizmos(volume, EXAMPLES + "wrapper_volume/example_wrapped_volume_gizmos.gd", ["radius", "height"])


## The curves are sampled and the shapes are built over the first frames.
func _build() -> void:
	for i in 5:
		await process_frame


func _camera(world: Node3D, from: Vector3, target: Vector3) -> void:
	var camera := Camera3D.new()
	camera.fov = 30
	world.add_child(camera)
	camera.look_at_from_position(from, target)
	camera.make_current()


func _set_all(node: Node3D, values: Dictionary) -> void:
	for property: String in values:
		node.set(property, values[property])


func _ramp(world: Node3D, position: Vector3, degrees: float, material: Material, values: Dictionary) -> Node3D:
	var ramp: Node3D = (load(RAMP) as GDScript).new()
	world.add_child(ramp)
	_set_all(ramp, values)
	ramp.set("material", material)
	ramp.position = position
	ramp.rotation.y = deg_to_rad(degrees)
	return ramp


func _example(world: Node3D, path: String, position: Vector3, degrees: float, values: Dictionary) -> Node3D:
	var shape: Node3D = (load(EXAMPLES + path + ".gd") as GDScript).new()
	world.add_child(shape)
	_set_all(shape, values)
	shape.position = position
	shape.rotation.y = deg_to_rad(degrees)
	return shape


func _orange() -> StandardMaterial3D:
	var material := _material(ORANGE)
	material.emission_enabled = true
	material.emission = Color(0.95, 0.38, 0.1)
	material.emission_energy_multiplier = 0.16
	return material


func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.9
	return material


func _wall(parent: Node3D, curve: Curve3D, position: Vector3, material: Material, values: Dictionary) -> Path3D:
	var wall: Path3D = (load(WALL) as GDScript).new()
	wall.curve = curve
	wall.set("path_interpolation", 0)
	wall.set("material", material)
	parent.add_child(wall)
	wall.position = position
	_set_all(wall, values)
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


## Draws the handles that edit the given properties. The hovered one gets the highlight color and the cursor.
func _gizmos(node: Node3D, provider_script: String, properties: Array[String], hovered := "") -> void:
	var provider: Variant = (load(provider_script) as GDScript).new()
	var names: Dictionary
	if provider_script == RAMP_GIZMOS:
		provider.attach_ramp(node)
		names = provider.HANDLE_PROPERTIES
	else:
		provider.attach_shape(node)
		names = provider.properties
	var camera := root.get_camera_3d()
	var segments: Array = provider.get_arrow_drag_segments(null)
	# The fill of a ramp has a handle on both sides; only the one nearest to the camera is drawn.
	segments.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return camera.global_position.distance_to(node.to_global(a["from"])) < camera.global_position.distance_to(node.to_global(b["from"])))
	for segment: Dictionary in segments:
		var property := String(names[segment["id"]])
		if property not in properties:
			continue
		properties.erase(property)
		var from: Vector3 = segment["from"]
		var direction := from.direction_to(segment["to"])
		_arrow(node, from, direction, HOVER_COLOR if property == hovered else ARROW_COLOR)
		_icon(node, from, FileAccess.get_file_as_string(HANDLE_ICON), 0.62, 2)
		if property == hovered:
			# On the corner of the arrow head, so that the arrow stays visible.
			var side := node.global_basis.inverse() * camera.global_basis.x
			_icon(node, from + direction * 1.02 + side * 0.15, CURSOR, 1.15, 3)


func _icon(parent: Node3D, position: Vector3, svg: String, size: float, priority: int) -> void:
	var image := Image.new()
	image.load_svg_from_string(svg, 8.0)
	var icon := Sprite3D.new()
	icon.texture = ImageTexture.create_from_image(image)
	icon.pixel_size = size / image.get_width()
	icon.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	icon.no_depth_test = true
	icon.render_priority = priority
	parent.add_child(icon)
	icon.position = position


func _arrow(parent: Node3D, from: Vector3, direction: Vector3, color: Color) -> void:
	var arrow := Node3D.new()
	parent.add_child(arrow)
	arrow.position = from
	if not direction.is_equal_approx(Vector3.UP):
		arrow.basis = Basis(Quaternion(Vector3.UP, direction))
	var shaft := CylinderMesh.new()
	shaft.top_radius = 0.085
	shaft.bottom_radius = 0.085
	shaft.height = 0.95
	_flat_mesh(arrow, shaft, color).position.y = 0.475
	var tip := CylinderMesh.new()
	tip.top_radius = 0.0
	tip.bottom_radius = 0.25
	tip.height = 0.5
	_flat_mesh(arrow, tip, color).position.y = 1.2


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
