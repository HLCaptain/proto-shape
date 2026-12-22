@tool
extends Path3D
## Path-based CSG wall and rail generator for fast 3D blockouts.
##
## ProtoWall uses this node's [member Path3D.curve] as the source path and
## generates child CSG meshes for solid walls, rail bars, and optional posts.

## Emitted when [member style] changes.
signal style_changed
## Emitted when [member height] changes.
signal height_changed
## Emitted when [member thickness] changes.
signal thickness_changed
## Emitted when [member side] changes.
signal side_changed
## Emitted when [member collisions_enabled] changes.
signal collisions_enabled_changed
## Emitted when [member material] changes.
signal material_changed
## Emitted when a path sampling or orientation property changes.
signal path_settings_changed
## Emitted when a rail or post property changes.
signal rail_settings_changed

## Selects whether ProtoWall generates one continuous wall body or rail bars.
enum Style {
	## Generates a continuous swept wall mesh.
	SOLID,
	## Generates horizontal rail bars and optional posts.
	RAIL,
}

## Selects how generated geometry is offset relative to the path centerline.
enum WallSide {
	## Centers the generated width on the path.
	CENTER,
	## Places generated geometry to the path's left side.
	LEFT,
	## Places generated geometry to the path's right side.
	RIGHT,
}

## Selects how wall height and side axes are built from the sampled path.
enum PathOrientation {
	## Uses the sampled 3D path tangent as the wall forward axis.
	PATH_PERPENDICULAR,
	## Keeps wall height aligned to [constant Vector3.UP].
	FIXED_UP,
}

## Selects how [member Path3D.curve] is converted into generated wall samples.
enum PathInterpolation {
	## Samples Godot's baked curve linearly using [member path_sample_spacing].
	BAKED_LINEAR,
	## Samples Godot's baked curve cubically using [member path_sample_spacing].
	BAKED_CUBIC,
	## Evaluates each Curve3D Bezier segment directly from its control handles.
	BEZIER,
	## Keeps straight spans and rounds corners with bounded cubic blends.
	CORNER_ROUNDED,
	## Keeps straight spans and rounds corners with circular 3D fillets.
	FILLET_PATH,
	## Creates a smooth centripetal Catmull-Rom curve through control points.
	CENTRIPETAL_CATMULL_ROM,
	## Keeps straight spans and uses horizontal arc turns with linear elevation.
	ARC_LINE,
	## Uses adaptive Bezier samples and optional rotation-minimizing frames.
	PARALLEL_TRANSPORT_BEZIER,
	## Follows Godot's edited Path3D curve through cubic baked sampling.
	FOLLOW_CURVED_PATH3D,
	## Connects control points with straight segments and mitered corner frames.
	LINEAR,
}

## Selects how ProtoWall computes orientation along generated samples.
enum DirectionSource {
	## Aligns direction to the final generated segment after simplification.
	GENERATED_SEGMENT,
	## Uses tangents from the selected interpolation mode.
	INTERPOLATION_TANGENT,
}

## Selects how rail posts are distributed along the generated path.
enum PostPlacement {
	## Places posts at a fixed distance interval.
	SPACING,
	## Places an explicit number of posts across the full path length.
	COUNT,
}

const GENERATED_PREFIX := "GeneratedProtoWall"
const SELECTION_PROXY_SUFFIX := "SelectionProxy"
const MIN_DIMENSION := 0.001
const MAX_HEIGHT := 5.0
const MAX_THICKNESS := 1.0
const MIN_PATH_SAMPLE_SPACING := 0.01
const MAX_PATH_SAMPLE_SPACING := 2.0
const MIN_POST_SPACING := 0.1
const MAX_CORNER_SEGMENT_SHARE := 0.75
const MAX_LINEAR_MITER_SCALE := 8.0
const VERTICAL_SPIKE_PLANAR_ANGLE := 60.0
const VERTICAL_SPIKE_HEIGHT_RATIO := 0.35
const VERTICAL_SPIKE_THICKNESS_RATIO := 1.25
const MIN_VERTICAL_SPIKE_AGGRESSIVENESS := 0.1
const MAX_VERTICAL_SPIKE_AGGRESSIVENESS := 4.0

@export_category("Proto Wall")
## Selects the generated shape type. [enum Style.SOLID] creates one swept wall
## body; [enum Style.RAIL] creates rail bars and optional posts.
@export var style: Style = Style.SOLID:
	set(value):
		style = clampi(value, Style.SOLID, Style.RAIL)
		_changed(style_changed, false, true)
## Enables collision on generated CSG wall, rail, and post nodes.
@export var collisions_enabled: bool = true:
	set(value):
		collisions_enabled = value
		refresh_shape()
		collisions_enabled_changed.emit()
## Material assigned to generated wall meshes, rail meshes, and posts.
@export var material: Material = null:
	set(value):
		material = value
		refresh_shape()
		material_changed.emit()
@export_group("Path")
## Controls whether generated geometry is centered on the path, offset left, or
## offset right according to the sampled wall side axis.
@export var side: WallSide = WallSide.CENTER:
	set(value):
		side = clampi(value, WallSide.CENTER, WallSide.RIGHT)
		_changed(side_changed)
## Controls whether generated sections pitch with the sampled 3D path tangent or
## keep their height upright against [constant Vector3.UP].
@export var path_orientation: PathOrientation = PathOrientation.PATH_PERPENDICULAR:
	set(value):
		path_orientation = clampi(value, PathOrientation.PATH_PERPENDICULAR, PathOrientation.FIXED_UP)
		_mark_sampled_basis_dirty()
		_changed(path_settings_changed)
## Controls how [member Path3D.curve] is sampled before walls, rails, posts, and
## gizmos are generated.
@export var path_interpolation: PathInterpolation = PathInterpolation.CORNER_ROUNDED:
	set(value):
		path_interpolation = clampi(value, PathInterpolation.BAKED_LINEAR, PathInterpolation.LINEAR)
		_changed(path_settings_changed, true, true)
## Follow Curved Path3D only. When enabled, [member Curve3D.bake_interval] is
## used as generated sample spacing within ProtoWall's supported spacing range,
## and [member path_sample_spacing] is ignored.
@export var follow_use_bake_interval: bool = false:
	set(value):
		follow_use_bake_interval = value
		_changed(path_settings_changed, true, true)
## Distance between generated samples for modes that sample by path length. Lower
## values create more sections; higher values create simpler geometry.
@export_range(0.01, 2.0, 0.01) var path_sample_spacing: float = 0.25:
	set(value):
		path_sample_spacing = clamp(value, MIN_PATH_SAMPLE_SPACING, MAX_PATH_SAMPLE_SPACING)
		_changed(path_settings_changed, true)
## Chooses whether orientation follows final generated segments or the selected
## interpolation mode's sampled tangents.
@export var direction_source: DirectionSource = DirectionSource.INTERPOLATION_TANGENT:
	set(value):
		direction_source = clampi(value, DirectionSource.GENERATED_SEGMENT, DirectionSource.INTERPOLATION_TANGENT)
		_changed(path_settings_changed, true)
## Corner smoothing amount for corner-based modes. Higher values use more of each
## adjacent segment for the corner blend or arc.
@export_range(0.0, 1.0, 0.01) var corner_rounding: float = 0.05:
	set(value):
		corner_rounding = clamp(value, 0.0, 1.0)
		_changed(path_settings_changed, true)
## Maximum angular step for generated corner arcs and adaptive Bezier sampling.
## Higher values generate fewer curved sections.
@export_range(1.0, 45.0, 1.0) var corner_angle_step: float = 10.0:
	set(value):
		corner_angle_step = clamp(value, 1.0, 45.0)
		_changed(path_settings_changed, true)
## Bounded-error simplification tolerance in degrees. Set to [code]0[/code] to
## keep all generated samples from the selected interpolation mode.
@export_range(0.0, 15.0, 0.1) var sample_simplify_angle: float = 1.0:
	set(value):
		sample_simplify_angle = clamp(value, 0.0, 15.0)
		_changed(path_settings_changed, true)
## When enabled, abrupt vertical hills or dips on otherwise straight XZ spans are
## kept as sharp control points instead of being smoothed by interpolation.
@export var preserve_vertical_spikes: bool = false:
	set(value):
		preserve_vertical_spikes = value
		_changed(path_settings_changed, true, true)
## Controls how easily [member preserve_vertical_spikes] treats vertical changes
## as protected sharp points. Higher values preserve more hills and dips.
@export_range(0.1, 4.0, 0.05) var vertical_spike_aggressiveness: float = 1.0:
	set(value):
		vertical_spike_aggressiveness = clamp(value, MIN_VERTICAL_SPIKE_AGGRESSIVENESS, MAX_VERTICAL_SPIKE_AGGRESSIVENESS)
		_changed(path_settings_changed, true)
@export_group("Dimensions")
## Total generated wall or rail height in local units. Rail bars and posts are
## clamped to fit inside this height.
@export_range(0.001, 5.0, 0.01) var height: float = 2.0:
	set(value):
		height = clamp(value, MIN_DIMENSION, MAX_HEIGHT)
		_changed(height_changed)
## Width of the generated wall footprint, rail bars, and rail posts. This is
## measured perpendicular to the sampled path.
@export_range(0.001, 1.0, 0.01) var thickness: float = 0.25:
	set(value):
		thickness = clamp(value, MIN_DIMENSION, MAX_THICKNESS)
		_changed(thickness_changed, true)
@export_group("Rail")
## Rail style only. Number of horizontal rail bars to generate.
@export_range(1, 8, 1, "or_greater") var rail_count: int = 2:
	set(value):
		rail_count = max(1, value)
		_changed(rail_settings_changed)
## Rail style only. Authored vertical thickness of each rail bar. Generated
## geometry derives a smaller effective value when needed to fit height/count.
@export_range(0.001, 1.0, 0.01) var rail_thickness: float = 0.12:
	set(value):
		rail_thickness = clamp(value, MIN_DIMENSION, MAX_THICKNESS)
		_changed(rail_settings_changed)
## Rail style only. Authored center height of the lowest rail bar. Generated
## geometry clamps an effective value into the current height.
@export_range(0.0, 5.0, 0.01) var lower_rail_height: float = 0.45:
	set(value):
		lower_rail_height = clamp(value, 0.0, MAX_HEIGHT)
		_changed(rail_settings_changed)
## Rail style only. Enables posts fitted to the generated rail path.
@export var post_enabled: bool = true:
	set(value):
		post_enabled = value
		_changed(rail_settings_changed, false, true)
@export_group("Posts")
## Rail posts only. Chooses fixed spacing or explicit count distribution.
@export var post_placement: PostPlacement = PostPlacement.SPACING:
	set(value):
		post_placement = clampi(value, PostPlacement.SPACING, PostPlacement.COUNT)
		_changed(rail_settings_changed, false, true)
## Rail posts only. Distance between posts when [member post_placement] is
## [enum PostPlacement.SPACING].
@export_range(0.1, 100.0, 0.1, "or_greater") var post_spacing: float = 1.5:
	set(value):
		post_spacing = max(MIN_POST_SPACING, value)
		_changed(rail_settings_changed)
## Rail posts only. Number of posts when [member post_placement] is
## [enum PostPlacement.COUNT].
@export_range(1, 128, 1, "or_greater") var post_count: int = 4:
	set(value):
		post_count = max(1, value)
		_changed(rail_settings_changed)
## Rail posts only. Post depth along the path, measured horizontally in Fixed Up
## and spatially in Path Perpendicular. Posts bend through covered corners.
@export_range(0.001, 1.0, 0.01) var post_width: float = 0.18:
	set(value):
		post_width = clamp(value, MIN_DIMENSION, MAX_THICKNESS)
		_changed(rail_settings_changed)
## Rail posts only. Adds a post at the start of the path when using spacing mode.
@export var post_at_start: bool = true:
	set(value):
		post_at_start = value
		_changed(rail_settings_changed)
## Rail posts only. Adds a post at the end of an open path when using spacing mode.
@export var post_at_end: bool = true:
	set(value):
		post_at_end = value
		_changed(rail_settings_changed)

var generated_shapes: Array[Node3D] = []
var gizmos = null
var is_refreshing := false
var sampled_path_points := PackedVector3Array()
var sampled_path_offsets := PackedFloat32Array()
var sampled_path_tilts := PackedFloat32Array()
var sampled_path_forwards := PackedVector3Array()
var sampled_path_keep: Array = []
var sampled_path_bases: Array = []
var sampled_path_length := 0.0
var sampled_path_dirty := true
var sampled_basis_dirty := true
var deferred_gizmo_update_pending := false

func _validate_property(property: Dictionary) -> void:
	match property["name"]:
		&"follow_use_bake_interval":
			_hide_property_if(property, path_interpolation != PathInterpolation.FOLLOW_CURVED_PATH3D)
		&"path_sample_spacing":
			_hide_property_if(property, not _uses_path_sample_spacing())
		&"corner_rounding":
			_hide_property_if(property, not _uses_corner_settings())
		&"corner_angle_step":
			_hide_property_if(property, not _uses_angle_step_setting())
		&"sample_simplify_angle":
			_hide_property_if(property, not _uses_sample_simplify())
		&"preserve_vertical_spikes":
			_hide_property_if(property, not _uses_vertical_spike_protection())
		&"vertical_spike_aggressiveness":
			_hide_property_if(property, not _uses_vertical_spike_protection() or not preserve_vertical_spikes)
		&"rail_count", &"rail_thickness", &"lower_rail_height", &"post_enabled":
			_hide_property_if(property, style != Style.RAIL)
		&"post_placement", &"post_width":
			_hide_property_if(property, style != Style.RAIL or not post_enabled)
		&"post_spacing", &"post_at_start", &"post_at_end":
			_hide_property_if(property, style != Style.RAIL or not post_enabled or post_placement != PostPlacement.SPACING)
		&"post_count":
			_hide_property_if(property, style != Style.RAIL or not post_enabled or post_placement != PostPlacement.COUNT)

func _hide_property_if(property: Dictionary, hidden: bool) -> void:
	if hidden:
		property["usage"] = PROPERTY_USAGE_NO_EDITOR

func _changed(changed: Signal, path_dirty := false, relist := false) -> void:
	if path_dirty:
		_mark_sampled_path_dirty()
	if relist:
		notify_property_list_changed()
	refresh_shape()
	changed.emit()
	update_gizmos()

func get_proto_gizmo_provider() -> Variant:
	_ensure_gizmos()
	return gizmos

func get_proto_gizmo_selection_nodes() -> Array:
	return generated_shapes

## Returns the thickness used for generated rails after fitting every rail
## inside the current height.
func get_effective_rail_thickness() -> float:
	return min(rail_thickness, height / float(max(1, rail_count)))

## Returns the lowest generated rail center after reserving enough vertical
## space for every effective rail interval.
func get_effective_lower_rail_height() -> float:
	var effective_thickness := get_effective_rail_thickness()
	var minimum := effective_thickness / 2.0
	var maximum := max(minimum, height - effective_thickness * (float(rail_count) - 0.5))
	return clamp(lower_rail_height, minimum, maximum)

func _uses_corner_settings() -> bool:
	return path_interpolation in [
		PathInterpolation.CORNER_ROUNDED,
		PathInterpolation.FILLET_PATH,
		PathInterpolation.ARC_LINE,
	]

func _uses_angle_step_setting() -> bool:
	return _uses_corner_settings() or path_interpolation == PathInterpolation.PARALLEL_TRANSPORT_BEZIER

func _uses_parallel_transport() -> bool:
	return path_interpolation == PathInterpolation.PARALLEL_TRANSPORT_BEZIER and path_orientation == PathOrientation.PATH_PERPENDICULAR

func _uses_path_sample_spacing() -> bool:
	if path_interpolation == PathInterpolation.LINEAR:
		return false
	if path_interpolation == PathInterpolation.FOLLOW_CURVED_PATH3D and follow_use_bake_interval:
		return false
	return true

func _uses_sample_simplify() -> bool:
	return path_interpolation != PathInterpolation.LINEAR

func _uses_vertical_spike_protection() -> bool:
	return path_interpolation in [
		PathInterpolation.BEZIER,
		PathInterpolation.CORNER_ROUNDED,
		PathInterpolation.FILLET_PATH,
		PathInterpolation.CENTRIPETAL_CATMULL_ROM,
		PathInterpolation.ARC_LINE,
		PathInterpolation.PARALLEL_TRANSPORT_BEZIER,
	]

func refresh_shape() -> void:
	if not is_inside_tree():
		return
	if is_refreshing:
		return

	is_refreshing = true
	_ensure_default_curve()
	_ensure_sampled_path()
	_ensure_sampled_bases()
	_clear_generated_shapes()

	match style:
		Style.SOLID:
			_create_solid_wall()
		Style.RAIL:
			_create_rails()
			_create_posts()
	is_refreshing = false
	_queue_gizmo_update()

func get_path_length() -> float:
	_ensure_sampled_path()
	return sampled_path_length

func is_curve_closed() -> bool:
	return curve != null and curve.closed

func get_middle_path_offset() -> float:
	return get_path_length() / 2.0

func get_path_point(offset: float) -> Vector3:
	_ensure_sampled_path()
	if sampled_path_points.is_empty():
		return Vector3.ZERO
	return _sample_path_point(offset)

func get_wall_basis(offset: float) -> Basis:
	return _sample_path_basis(offset)

func get_segment_aligned_basis(offset: float) -> Basis:
	_ensure_sampled_bases()
	if sampled_path_bases.is_empty():
		return Basis()
	return _sample_segment_aligned_basis(offset)

func get_post_basis(offset: float) -> Basis:
	return get_segment_aligned_basis(offset)

func get_side_center_offset(width: float) -> float:
	match side:
		WallSide.LEFT:
			return -width / 2.0
		WallSide.RIGHT:
			return width / 2.0
	return 0.0

func get_side_outer_offset(width: float) -> float:
	match side:
		WallSide.LEFT:
			return -width
		WallSide.RIGHT:
			return width
	return width / 2.0

func get_rail_center_height(index: int) -> float:
	var effective_thickness := get_effective_rail_thickness()
	var top_center := height - effective_thickness / 2.0
	if rail_count <= 1:
		return top_center

	var bottom_center := get_effective_lower_rail_height()
	var ratio := float(index) / float(max(1, rail_count - 1))
	return lerp(bottom_center, top_center, ratio)

func _enter_tree() -> void:
	_ensure_gizmos()
	_ensure_default_curve()
	if not curve_changed.is_connected(_on_curve_changed):
		curve_changed.connect(_on_curve_changed)
	_mark_sampled_path_dirty()
	refresh_shape()

func _exit_tree() -> void:
	if curve_changed.is_connected(_on_curve_changed):
		curve_changed.disconnect(_on_curve_changed)
	_clear_generated_shapes()
	if Engine.is_editor_hint() and gizmos != null:
		gizmos.remove_shape()
		gizmos = null
	deferred_gizmo_update_pending = false

func _ensure_gizmos() -> void:
	if not Engine.is_editor_hint() or gizmos != null:
		return
	var ProtoWallGizmos = load("res://addons/proto_shape/proto_wall/proto_wall_gizmos.gd")
	gizmos = ProtoWallGizmos.new()
	gizmos.attach_shape(self)

func _queue_gizmo_update() -> void:
	if not Engine.is_editor_hint() or deferred_gizmo_update_pending:
		return
	deferred_gizmo_update_pending = true
	call_deferred("_flush_gizmo_update")

func _flush_gizmo_update() -> void:
	deferred_gizmo_update_pending = false
	if is_inside_tree():
		update_gizmos()

func _ensure_default_curve() -> void:
	if curve != null:
		return
	var default_curve := Curve3D.new()
	default_curve.add_point(Vector3.ZERO)
	default_curve.add_point(Vector3(0, 0, 4))
	curve = default_curve
	_mark_sampled_path_dirty()

func _ensure_sampled_path() -> void:
	if sampled_path_dirty and curve != null:
		_rebuild_sampled_path()

func _ensure_sampled_bases() -> void:
	_ensure_sampled_path()
	if sampled_basis_dirty:
		_rebuild_sampled_bases()

func _mark_sampled_path_dirty() -> void:
	sampled_path_dirty = true
	sampled_basis_dirty = true

func _mark_sampled_basis_dirty() -> void:
	sampled_basis_dirty = true

func _rebuild_sampled_path() -> void:
	sampled_path_points.clear()
	sampled_path_offsets.clear()
	sampled_path_tilts.clear()
	sampled_path_forwards.clear()
	sampled_path_keep.clear()
	sampled_path_bases.clear()
	sampled_path_length = 0.0

	if curve == null or curve.get_point_count() < 2:
		sampled_path_dirty = false
		sampled_basis_dirty = true
		return

	match path_interpolation:
		PathInterpolation.BAKED_LINEAR:
			_build_baked_sampled_path(false, path_sample_spacing, path_sample_spacing * 0.5)
		PathInterpolation.BAKED_CUBIC:
			_build_baked_sampled_path(true, path_sample_spacing, path_sample_spacing * 0.5)
		PathInterpolation.BEZIER:
			_build_curve_sampled_path(_get_bezier_points, _sample_bezier, _sample_bezier_tangent, 16)
		PathInterpolation.CORNER_ROUNDED:
			_build_corner_sampled_path(_append_corner_rounded_samples)
		PathInterpolation.FILLET_PATH:
			_build_corner_sampled_path(_append_fillet_samples)
		PathInterpolation.CENTRIPETAL_CATMULL_ROM:
			_build_curve_sampled_path(_get_catmull_points, _sample_centripetal_catmull_rom, _sample_centripetal_catmull_rom_tangent, 12)
		PathInterpolation.ARC_LINE:
			_build_corner_sampled_path(_append_arc_line_samples)
		PathInterpolation.PARALLEL_TRANSPORT_BEZIER:
			_build_parallel_transport_bezier_sampled_path()
		PathInterpolation.FOLLOW_CURVED_PATH3D:
			var spacing := _get_follow_bake_interval_sample_spacing() if follow_use_bake_interval else path_sample_spacing
			_build_baked_sampled_path(true, spacing, minf(0.05, curve.get_baked_length() * 0.001))
		PathInterpolation.LINEAR:
			_build_linear_sampled_path()

	_remove_closed_duplicate_sample()
	_simplify_sampled_path()
	if direction_source == DirectionSource.GENERATED_SEGMENT:
		_rebuild_sampled_forwards_from_segments()
	_rebuild_sample_offsets()
	sampled_path_dirty = false
	sampled_basis_dirty = true

func _build_baked_sampled_path(cubic: bool, spacing: float, forward_step: float) -> void:
	var length := curve.get_baked_length()
	if length <= MIN_DIMENSION:
		return
	forward_step = clampf(forward_step, 0.001, maxf(0.001, length * 0.25))
	var offset := 0.0
	while offset < length:
		_append_baked_sample(offset, length, cubic, forward_step)
		offset += spacing
	if not is_curve_closed():
		_append_baked_sample(length, length, cubic, forward_step)

func _append_baked_sample(offset: float, length: float, cubic: bool, forward_step: float) -> void:
	_append_sample(
		curve.sample_baked(offset, cubic),
		_sample_control_tilt_by_baked_offset(offset, length),
		offset <= MIN_DIMENSION or offset >= length,
		_sample_baked_forward_with_step(offset, length, cubic, forward_step)
	)

func _get_follow_bake_interval_sample_spacing() -> float:
	return clamp(curve.bake_interval, MIN_PATH_SAMPLE_SPACING, MAX_PATH_SAMPLE_SPACING)

func _get_bezier_points(index: int, next_index: int) -> Array:
	var from_point := curve.get_point_position(index)
	var to_point := curve.get_point_position(next_index)
	return [from_point, from_point + curve.get_point_out(index), to_point + curve.get_point_in(next_index), to_point]

func _append_vertical_spike_segment(index: int, next_index: int) -> bool:
	if not _is_vertical_spike_corner(index) and not _is_vertical_spike_corner(next_index):
		return false
	if sampled_path_points.is_empty():
		_append_sample(curve.get_point_position(index), curve.get_point_tilt(index), true, _get_control_segment_forward(index, next_index))
	_append_line_samples(curve.get_point_position(index), curve.get_point_position(next_index), curve.get_point_tilt(index), curve.get_point_tilt(next_index))
	return true

func _build_curve_sampled_path(get_points: Callable, sample: Callable, tangent: Callable, length_steps: int) -> void:
	var point_count := curve.get_point_count()
	var segment_count := point_count if is_curve_closed() else point_count - 1
	for index in range(segment_count):
		var next_index := (index + 1) % point_count
		if _append_vertical_spike_segment(index, next_index):
			continue
		var points: Array = get_points.call(index, next_index)
		var steps := maxi(1, ceili(_estimate_curve_length(sample, points, length_steps) / path_sample_spacing))
		var first := 0 if index == 0 else 1
		var last := steps - 1 if is_curve_closed() and index == segment_count - 1 else steps
		for step in range(first, last + 1):
			var t := float(step) / float(steps)
			_append_sample(
				sample.callv(points + [t]),
				lerp_angle(curve.get_point_tilt(index), curve.get_point_tilt(next_index), t),
				step == 0 or step == steps,
				tangent.callv(points + [t])
			)

func _build_parallel_transport_bezier_sampled_path() -> void:
	var point_count := curve.get_point_count()
	for index in range(point_count if is_curve_closed() else point_count - 1):
		var next_index := (index + 1) % point_count
		if _append_vertical_spike_segment(index, next_index):
			continue
		var points := _get_bezier_points(index, next_index)
		if index == 0:
			_append_sample(points[0], curve.get_point_tilt(index), true, _sample_bezier_tangent.callv(points + [0.0]))
		_append_adaptive_bezier_samples.callv(points + [0.0, 1.0, curve.get_point_tilt(index), curve.get_point_tilt(next_index), 0])

func _append_adaptive_bezier_samples(
	p0: Vector3,
	p1: Vector3,
	p2: Vector3,
	p3: Vector3,
	from_t: float,
	to_t: float,
	from_tilt: float,
	to_tilt: float,
	depth: int
) -> void:
	var from_point := _sample_bezier(p0, p1, p2, p3, from_t)
	var to_point := _sample_bezier(p0, p1, p2, p3, to_t)
	var from_tangent := _sample_bezier_tangent(p0, p1, p2, p3, from_t)
	var to_tangent := _sample_bezier_tangent(p0, p1, p2, p3, to_t)
	var angle_limit := deg_to_rad(corner_angle_step)
	var needs_split := from_point.distance_to(to_point) > path_sample_spacing or from_tangent.angle_to(to_tangent) > angle_limit
	if needs_split and depth < 12:
		var middle_t := (from_t + to_t) * 0.5
		_append_adaptive_bezier_samples(p0, p1, p2, p3, from_t, middle_t, from_tilt, to_tilt, depth + 1)
		_append_adaptive_bezier_samples(p0, p1, p2, p3, middle_t, to_t, from_tilt, to_tilt, depth + 1)
		return

	var tilt_ratio := to_t
	_append_sample(to_point, lerp_angle(from_tilt, to_tilt, tilt_ratio), to_t >= 1.0 - 0.000001, _sample_bezier_tangent(p0, p1, p2, p3, to_t))

func _build_control_polyline_sampled_path() -> void:
	var point_count := curve.get_point_count()
	_append_sample(curve.get_point_position(0), curve.get_point_tilt(0), true, _get_control_point_forward(0))
	var segment_count := point_count if is_curve_closed() else point_count - 1
	for index in range(segment_count):
		var next_index := (index + 1) % point_count
		_append_sample(curve.get_point_position(next_index), curve.get_point_tilt(next_index), true, _get_control_point_forward(next_index))

func _build_linear_sampled_path() -> void:
	var point_count := curve.get_point_count()
	if point_count < 2:
		return
	var sample_count := point_count if is_curve_closed() else point_count
	for index in range(sample_count):
		var keep := not is_curve_closed() and (index == 0 or index == point_count - 1)
		_append_sample(curve.get_point_position(index), curve.get_point_tilt(index), keep, _get_linear_control_point_forward(index))

func _build_corner_sampled_path(corner_appender: Callable) -> void:
	var point_count := curve.get_point_count()
	if point_count < 3 or corner_rounding <= 0.0:
		_build_control_polyline_sampled_path()
		return
	if not is_curve_closed():
		_append_sample(curve.get_point_position(0), curve.get_point_tilt(0), true, _get_control_segment_forward(0, 1))
		for index in range(1, point_count - 1):
			_append_corner(index, corner_appender)
		_append_sample(curve.get_point_position(point_count - 1), curve.get_point_tilt(point_count - 1), true, _get_control_segment_forward(point_count - 2, point_count - 1))
		return
	# A closed path starts after its first corner and returns to it at the end.
	var first_corner := _get_corner_data(0)
	if first_corner["vertical_spike"]:
		_append_vertical_spike_corner_sample(0)
	else:
		_append_sample(first_corner["exit_point"], first_corner["exit_tilt"], true, first_corner["outgoing_forward"])
	for index in range(1, point_count):
		_append_corner(index, corner_appender)
	if not first_corner["vertical_spike"]:
		_append_corner(0, corner_appender)

func _append_corner(index: int, corner_appender: Callable) -> void:
	var corner := _get_corner_data(index)
	if corner["vertical_spike"]:
		_append_vertical_spike_corner_sample(index)
		return
	_append_sample(corner["entry_point"], corner["entry_tilt"], true, corner["incoming_forward"])
	corner_appender.call(corner)

func _get_catmull_points(index: int, next_index: int) -> Array:
	return [_get_catmull_point(index - 1), curve.get_point_position(index), curve.get_point_position(next_index), _get_catmull_point(index + 2)]

func _get_catmull_point(index: int) -> Vector3:
	var point_count := curve.get_point_count()
	if is_curve_closed():
		return curve.get_point_position(posmod(index, point_count))
	if index < 0:
		var first := curve.get_point_position(0)
		return first + first - curve.get_point_position(1)
	if index >= point_count:
		var last := curve.get_point_position(point_count - 1)
		return last + last - curve.get_point_position(point_count - 2)
	return curve.get_point_position(index)

func _sample_centripetal_catmull_rom(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: float) -> Vector3:
	var t0 := 0.0
	var t1 := _get_catmull_knot(t0, p0, p1)
	var t2 := _get_catmull_knot(t1, p1, p2)
	var t3 := _get_catmull_knot(t2, p2, p3)
	var sample_t := lerp(t1, t2, t)
	var a1 := _interpolate_knot_point(p0, p1, t0, t1, sample_t)
	var a2 := _interpolate_knot_point(p1, p2, t1, t2, sample_t)
	var a3 := _interpolate_knot_point(p2, p3, t2, t3, sample_t)
	var b1 := _interpolate_knot_point(a1, a2, t0, t2, sample_t)
	var b2 := _interpolate_knot_point(a2, a3, t1, t3, sample_t)
	return _interpolate_knot_point(b1, b2, t1, t2, sample_t)

func _get_catmull_knot(previous_t: float, previous: Vector3, point: Vector3) -> float:
	return previous_t + sqrt(max(MIN_DIMENSION, previous.distance_to(point)))

func _interpolate_knot_point(a: Vector3, b: Vector3, ta: float, tb: float, t: float) -> Vector3:
	var denominator := tb - ta
	if abs(denominator) <= 0.000001:
		return b
	return a * ((tb - t) / denominator) + b * ((t - ta) / denominator)

func _get_corner_data(index: int) -> Dictionary:
	var point_count := curve.get_point_count()
	var previous_index := (index - 1 + point_count) % point_count
	var next_index := (index + 1) % point_count
	var previous := curve.get_point_position(previous_index)
	var point := curve.get_point_position(index)
	var next := curve.get_point_position(next_index)
	var previous_length := max(MIN_DIMENSION, previous.distance_to(point))
	var next_length := max(MIN_DIMENSION, point.distance_to(next))
	var vertical_spike := _is_vertical_spike_corner(index)
	var desired_cut := 0.0 if vertical_spike else _get_desired_corner_cut(index)
	var entry_limit := _get_limited_corner_cut(index, previous_index, previous_length, desired_cut)
	var exit_limit := _get_limited_corner_cut(index, next_index, next_length, desired_cut)
	var corner_cut := min(entry_limit, exit_limit)
	var entry_ratio: float = 1.0 - corner_cut / previous_length
	var exit_ratio: float = corner_cut / next_length
	var incoming_forward := _get_safe_forward(point - previous)
	var outgoing_forward := _get_safe_forward(next - point)
	return {
		"point": point,
		"entry_point": point.lerp(previous, corner_cut / previous_length),
		"exit_point": point.lerp(next, exit_ratio),
		"point_tilt": curve.get_point_tilt(index),
		"entry_tilt": lerp_angle(curve.get_point_tilt(previous_index), curve.get_point_tilt(index), entry_ratio),
		"exit_tilt": lerp_angle(curve.get_point_tilt(index), curve.get_point_tilt(next_index), exit_ratio),
		"incoming_forward": incoming_forward,
		"outgoing_forward": outgoing_forward,
		"vertical_spike": vertical_spike,
	}

func _is_vertical_spike_corner(index: int) -> bool:
	if not _uses_vertical_spike_protection() or not preserve_vertical_spikes:
		return false
	var point_count := curve.get_point_count()
	if point_count < 3:
		return false
	if not is_curve_closed() and (index <= 0 or index >= point_count - 1):
		return false

	var previous := curve.get_point_position((index - 1 + point_count) % point_count)
	var point := curve.get_point_position(index)
	var next := curve.get_point_position((index + 1) % point_count)
	var previous_2d := Vector2(previous.x, previous.z)
	var point_2d := Vector2(point.x, point.z)
	var next_2d := Vector2(next.x, next.z)
	var incoming_2d := point_2d - previous_2d
	var outgoing_2d := next_2d - point_2d
	var incoming_length := incoming_2d.length()
	var outgoing_length := outgoing_2d.length()
	if incoming_length <= MIN_DIMENSION or outgoing_length <= MIN_DIMENSION:
		return false

	var planar_turn := incoming_2d.normalized().angle_to(outgoing_2d.normalized())
	if abs(planar_turn) > deg_to_rad(VERTICAL_SPIKE_PLANAR_ANGLE):
		return false

	var baseline_2d := next_2d - previous_2d
	var baseline_length := baseline_2d.length()
	if baseline_length <= MIN_DIMENSION:
		return false
	var projection_ratio: float = clamp((point_2d - previous_2d).dot(baseline_2d) / (baseline_length * baseline_length), 0.0, 1.0)
	var baseline_y := lerp(previous.y, next.y, projection_ratio)
	var y_delta := abs(point.y - baseline_y)
	var local_planar_length: float = min(incoming_length, outgoing_length)
	var base_threshold: float = max(thickness * VERTICAL_SPIKE_THICKNESS_RATIO, local_planar_length * VERTICAL_SPIKE_HEIGHT_RATIO)
	return y_delta > base_threshold / vertical_spike_aggressiveness

func _get_desired_corner_cut(index: int) -> float:
	var point_count := curve.get_point_count()
	var previous_index := (index - 1 + point_count) % point_count
	var next_index := (index + 1) % point_count
	var previous_length := curve.get_point_position(previous_index).distance_to(curve.get_point_position(index))
	var next_length := curve.get_point_position(index).distance_to(curve.get_point_position(next_index))
	return max(0.0, min(previous_length, next_length) * corner_rounding)

func _get_limited_corner_cut(index: int, neighbor_index: int, segment_length: float, desired_cut: float) -> float:
	if desired_cut <= MIN_DIMENSION:
		return 0.0
	if not is_curve_closed() and (neighbor_index <= 0 or neighbor_index >= curve.get_point_count() - 1):
		return min(desired_cut, segment_length * 0.9)

	var neighbor_desired_cut := _get_desired_corner_cut(neighbor_index)
	var total_desired_cut := desired_cut + neighbor_desired_cut
	var available_length := segment_length * MAX_CORNER_SEGMENT_SHARE
	if total_desired_cut <= available_length:
		return desired_cut
	return desired_cut / max(MIN_DIMENSION, total_desired_cut) * available_length

func _get_control_point_forward(index: int) -> Vector3:
	var point_count := curve.get_point_count()
	if point_count < 2:
		return Vector3.FORWARD
	if is_curve_closed():
		var previous := curve.get_point_position(posmod(index - 1, point_count))
		var next := curve.get_point_position(posmod(index + 1, point_count))
		return _get_safe_forward(next - previous)
	if index <= 0:
		return _get_control_segment_forward(0, 1)
	if index >= point_count - 1:
		return _get_control_segment_forward(point_count - 2, point_count - 1)
	return _get_safe_forward(curve.get_point_position(index + 1) - curve.get_point_position(index - 1))

func _get_control_segment_forward(from_index: int, to_index: int) -> Vector3:
	return _get_safe_forward(curve.get_point_position(to_index) - curve.get_point_position(from_index))

func _get_linear_control_point_forward(index: int) -> Vector3:
	var point_count := curve.get_point_count()
	if point_count < 2:
		return Vector3.FORWARD
	if not is_curve_closed() and index <= 0:
		return _get_control_segment_forward(0, 1)
	if not is_curve_closed() and index >= point_count - 1:
		return _get_control_segment_forward(point_count - 2, point_count - 1)

	var previous_index := posmod(index - 1, point_count)
	var next_index := posmod(index + 1, point_count)
	var incoming := _get_control_segment_forward(previous_index, index)
	var outgoing := _get_control_segment_forward(index, next_index)
	var bisector := incoming + outgoing
	if bisector.length_squared() <= 0.000001:
		return outgoing if outgoing.length_squared() > 0.000001 else incoming
	return bisector.normalized()

func _append_vertical_spike_corner_sample(index: int) -> void:
	_append_sample(curve.get_point_position(index), curve.get_point_tilt(index), true, _get_control_point_forward(index))

func _get_safe_forward(direction: Vector3) -> Vector3:
	if direction.length_squared() <= 0.000001:
		return Vector3.FORWARD
	return direction.normalized()

func _point_at_planar_corner_distance(corner_point: Vector3, segment_point: Vector3, planar_distance: float) -> Vector3:
	var planar_direction := Vector2(segment_point.x - corner_point.x, segment_point.z - corner_point.z)
	var planar_length := planar_direction.length()
	if planar_length <= MIN_DIMENSION:
		return segment_point
	var ratio: float = clamp(planar_distance / planar_length, 0.0, 1.0)
	return corner_point.lerp(segment_point, ratio)

func _append_line_samples(from_point: Vector3, to_point: Vector3, from_tilt: float, to_tilt: float) -> void:
	var length := from_point.distance_to(to_point)
	if length <= MIN_DIMENSION:
		_append_sample(to_point, to_tilt, false, _get_safe_forward(to_point - from_point))
		return
	var steps := max(1, ceili(length / path_sample_spacing))
	var forward := _get_safe_forward(to_point - from_point)
	for step in range(1, steps + 1):
		var t := float(step) / float(steps)
		_append_sample(from_point.lerp(to_point, t), lerp_angle(from_tilt, to_tilt, t), false, forward)

func _append_corner_rounded_samples(corner: Dictionary) -> void:
	var entry: Vector3 = corner["entry_point"]
	var point: Vector3 = corner["point"]
	var exit: Vector3 = corner["exit_point"]
	var incoming_forward: Vector3 = corner["incoming_forward"]
	var outgoing_forward: Vector3 = corner["outgoing_forward"]
	var entry_cut := entry.distance_to(point)
	var exit_cut := exit.distance_to(point)
	if entry_cut <= MIN_DIMENSION or exit_cut <= MIN_DIMENSION:
		_append_sample(exit, corner["exit_tilt"], true, outgoing_forward)
		return

	var turn_angle := incoming_forward.angle_to(outgoing_forward)
	if _should_bevel_tight_corner(min(entry_cut, exit_cut), turn_angle):
		_append_tight_corner_round_samples(corner)
		return

	var handle_ratio := _get_rounded_corner_handle_ratio(turn_angle)
	var entry_handle := entry + incoming_forward * entry_cut * handle_ratio
	var exit_handle := exit - outgoing_forward * exit_cut * handle_ratio
	var estimated_length := _estimate_curve_length(_sample_bezier, [entry, entry_handle, exit_handle, exit], 16)
	var steps := _get_adaptive_arc_steps(turn_angle, estimated_length)
	for step in range(1, steps + 1):
		var t := float(step) / float(steps)
		var sample := exit if step == steps else _sample_bezier(entry, entry_handle, exit_handle, exit, t)
		_append_sample(sample, _corner_tilt(corner, t), step == steps, _sample_bezier_tangent(entry, entry_handle, exit_handle, exit, t))

func _get_rounded_corner_handle_ratio(turn_angle: float) -> float:
	if turn_angle <= deg_to_rad(0.1):
		return 0.0
	var ratio: float = 4.0 / 3.0 * tan(turn_angle * 0.25) / max(0.001, tan(turn_angle * 0.5))
	return clamp(ratio, 0.0, 0.66)

func _append_tight_corner_round_samples(corner: Dictionary) -> void:
	var entry: Vector3 = corner["entry_point"]
	var point: Vector3 = corner["point"]
	var exit: Vector3 = corner["exit_point"]
	var incoming_forward: Vector3 = corner["incoming_forward"]
	var outgoing_forward: Vector3 = corner["outgoing_forward"]
	var chord := exit - entry
	if chord.length_squared() <= 0.000001:
		_append_sample(exit, corner["exit_tilt"], true, outgoing_forward)
		return

	var midpoint := entry.lerp(exit, 0.5)
	var corner_direction := point - midpoint
	var corner_depth := corner_direction.length()
	var clearance: float = min(thickness * 0.75, corner_depth * 0.8)
	var bulge: float = max(0.0, corner_depth - clearance) * 0.35
	var bulge_direction := corner_direction.normalized() if corner_depth > 0.000001 else Vector3.ZERO
	var turn_angle := incoming_forward.angle_to(outgoing_forward)
	var steps := maxi(3, _get_adaptive_arc_steps(turn_angle, chord.length()))
	for step in range(1, steps + 1):
		var t := float(step) / float(steps)
		var smooth_t := t * t * (3.0 - 2.0 * t)
		var sample := exit if step == steps else entry.lerp(exit, smooth_t) + bulge_direction * sin(PI * t) * bulge
		_append_sample(sample, _corner_tilt(corner, smooth_t), step == steps, _blend_forwards(incoming_forward, outgoing_forward, smooth_t))

func _blend_forwards(from_forward: Vector3, to_forward: Vector3, weight: float) -> Vector3:
	var blended := from_forward.lerp(to_forward, weight)
	if blended.length_squared() <= 0.000001:
		return _get_safe_forward(to_forward)
	return blended.normalized()

func _should_bevel_tight_corner(cut_distance: float, turn_angle: float) -> bool:
	if cut_distance <= thickness * 1.25:
		return true
	return turn_angle >= deg_to_rad(150.0) and cut_distance <= thickness * 2.0

func _append_fillet_samples(corner: Dictionary) -> void:
	var entry: Vector3 = corner["entry_point"]
	var point: Vector3 = corner["point"]
	var exit: Vector3 = corner["exit_point"]
	var incoming := point - entry
	var outgoing := exit - point
	var in_direction := incoming.normalized()
	var normal := in_direction.cross(outgoing.normalized())
	var turn_angle := in_direction.angle_to(outgoing.normalized())
	if normal.length_squared() <= 0.000001 or turn_angle <= deg_to_rad(0.1):
		_append_sample(exit, corner["exit_tilt"], true, corner["outgoing_forward"])
		return
	normal = normal.normalized()
	var radius: float = incoming.length() / max(0.001, tan(turn_angle / 2.0))
	_append_arc_samples(entry + normal.cross(in_direction).normalized() * radius, normal, corner)

func _append_arc_line_samples(corner: Dictionary) -> void:
	var entry: Vector3 = corner["entry_point"]
	var point: Vector3 = corner["point"]
	var exit: Vector3 = corner["exit_point"]
	var point_2d := Vector2(point.x, point.z)
	var incoming := point_2d - Vector2(entry.x, entry.z)
	var outgoing := Vector2(exit.x, exit.z) - point_2d
	if incoming.length_squared() <= 0.000001 or outgoing.length_squared() <= 0.000001:
		_append_corner_rounded_samples(corner)
		return

	var in_direction := incoming.normalized()
	var out_direction := outgoing.normalized()
	var turn_cross := in_direction.cross(out_direction)
	var turn_angle := abs(in_direction.angle_to(out_direction))
	var planar_cut: float = min(incoming.length(), outgoing.length())
	if abs(turn_cross) <= 0.000001 or turn_angle <= deg_to_rad(0.1) or planar_cut <= MIN_DIMENSION:
		_append_sample(exit, corner["exit_tilt"], true, corner["outgoing_forward"])
		return
	if _should_bevel_tight_corner(planar_cut, turn_angle):
		_append_tight_corner_round_samples(corner)
		return

	var arc_entry := _point_at_planar_corner_distance(point, entry, planar_cut)
	var arc_exit := _point_at_planar_corner_distance(point, exit, planar_cut)
	if arc_entry.distance_squared_to(entry) > 0.000001:
		_append_sample(arc_entry, corner["entry_tilt"], true, corner["incoming_forward"])

	var entry_2d := Vector2(arc_entry.x, arc_entry.z)
	var exit_2d := Vector2(arc_exit.x, arc_exit.z)
	var radius: float = planar_cut / max(0.001, tan(turn_angle / 2.0))
	var center_direction: Vector2 = Vector2(-in_direction.y, in_direction.x) * sign(turn_cross)
	var center_2d: Vector2 = entry_2d + center_direction.normalized() * radius
	var start_vector: Vector2 = entry_2d - center_2d
	var end_vector: Vector2 = exit_2d - center_2d
	var signed_angle := atan2(start_vector.cross(end_vector), start_vector.dot(end_vector))
	var arc_length: float = abs(signed_angle) * radius
	var steps := _get_adaptive_arc_steps(abs(signed_angle), arc_length)
	for step in range(1, steps + 1):
		var t := float(step) / float(steps)
		var rotated: Vector2 = start_vector.rotated(signed_angle * t)
		var sample_2d: Vector2 = center_2d + rotated
		var y := lerp(arc_entry.y, arc_exit.y, t)
		_append_sample(arc_exit if step == steps else Vector3(sample_2d.x, y, sample_2d.y), _corner_tilt(corner, t), step == steps, _sample_arc_line_tangent(start_vector, signed_angle, arc_entry.y, arc_exit.y, t))

	if arc_exit.distance_squared_to(exit) > 0.000001:
		_append_sample(exit, corner["exit_tilt"], true, corner["outgoing_forward"])

func _corner_tilt(corner: Dictionary, t: float) -> float:
	return lerp_angle(lerp_angle(corner["entry_tilt"], corner["point_tilt"], t), lerp_angle(corner["point_tilt"], corner["exit_tilt"], t), t)

func _append_arc_samples(center: Vector3, normal: Vector3, corner: Dictionary) -> void:
	var exit: Vector3 = corner["exit_point"]
	var start_vector: Vector3 = corner["entry_point"] - center
	var end_vector := exit - center
	var signed_angle := atan2(normal.dot(start_vector.cross(end_vector)), start_vector.dot(end_vector))
	var steps := _get_adaptive_arc_steps(abs(signed_angle), abs(signed_angle) * start_vector.length())
	for step in range(1, steps + 1):
		var t := float(step) / float(steps)
		var radial := start_vector.rotated(normal, signed_angle * t)
		_append_sample(exit if step == steps else center + radial, _corner_tilt(corner, t), step == steps, _get_safe_forward(normal.cross(radial) * sign(signed_angle)))

func _get_adaptive_arc_steps(angle: float, arc_length: float) -> int:
	var angle_steps := ceili(angle / deg_to_rad(corner_angle_step))
	var length_steps := ceili(arc_length / path_sample_spacing)
	return max(1, max(angle_steps, length_steps))

func _append_sample(point: Vector3, tilt: float, keep: bool = false, forward: Vector3 = Vector3.ZERO) -> void:
	if not sampled_path_points.is_empty() and sampled_path_points[sampled_path_points.size() - 1].distance_squared_to(point) <= 0.000001:
		if keep:
			sampled_path_keep[sampled_path_keep.size() - 1] = true
		if forward.length_squared() > 0.000001:
			sampled_path_forwards[sampled_path_forwards.size() - 1] = forward.normalized()
		return
	sampled_path_points.append(point)
	sampled_path_tilts.append(tilt)
	sampled_path_forwards.append(forward.normalized() if forward.length_squared() > 0.000001 else Vector3.ZERO)
	sampled_path_keep.append(keep)

func _remove_closed_duplicate_sample() -> void:
	var last := sampled_path_points.size() - 1
	if is_curve_closed() and last > 0 and sampled_path_points[0].distance_squared_to(sampled_path_points[last]) <= 0.000001:
		_remove_sample(last)

func _remove_sample(index: int) -> void:
	sampled_path_points.remove_at(index)
	sampled_path_tilts.remove_at(index)
	sampled_path_forwards.remove_at(index)
	sampled_path_keep.remove_at(index)

func _simplify_sampled_path() -> void:
	var point_count := sampled_path_points.size()
	if not _uses_sample_simplify() or sample_simplify_angle <= 0.0 or point_count < 3:
		return
	var angle_threshold := deg_to_rad(sample_simplify_angle)
	var distance_tolerance := _get_simplify_distance_tolerance(angle_threshold)
	var keep_flags: Array[bool] = []
	keep_flags.assign(sampled_path_keep)
	if not is_curve_closed():
		keep_flags[0] = true
		keep_flags[point_count - 1] = true
	elif not keep_flags.has(true):
		keep_flags[0] = true
	var anchors: Array[int] = []
	for index in range(point_count):
		if keep_flags[index]:
			anchors.append(index)
	if is_curve_closed():
		anchors.append(anchors[0] + point_count)
	for index in range(anchors.size() - 1):
		_mark_simplified_span(anchors[index], anchors[index + 1], keep_flags, angle_threshold, distance_tolerance)

	if keep_flags.count(true) < (3 if is_curve_closed() else 2):
		return
	for index in range(point_count - 1, -1, -1):
		if not keep_flags[index]:
			_remove_sample(index)

func _mark_simplified_span(from_index: int, to_index: int, keep_flags: Array[bool], angle_threshold: float, distance_tolerance: float) -> void:
	if to_index - from_index <= 1:
		return

	var best_index := -1
	var best_score := 0.0
	for virtual_index in range(from_index + 1, to_index):
		var score := _get_simplify_sample_score(from_index, to_index, virtual_index, angle_threshold, distance_tolerance)
		if score > best_score:
			best_score = score
			best_index = virtual_index

	if best_index == -1 or best_score <= 1.0:
		return

	keep_flags[posmod(best_index, keep_flags.size())] = true
	_mark_simplified_span(from_index, best_index, keep_flags, angle_threshold, distance_tolerance)
	_mark_simplified_span(best_index, to_index, keep_flags, angle_threshold, distance_tolerance)

func _get_simplify_sample_score(from_index: int, to_index: int, sample_index: int, angle_threshold: float, distance_tolerance: float) -> float:
	var from_point := _get_virtual_sample_point(from_index)
	var to_point := _get_virtual_sample_point(to_index)
	var point := _get_virtual_sample_point(sample_index)
	var distance_score: float = point.distance_to(Geometry3D.get_closest_point_to_segment(point, from_point, to_point)) / max(MIN_DIMENSION, distance_tolerance)
	var segment_forward := _get_safe_forward(to_point - from_point)
	var tangent_score: float = sampled_path_forwards[posmod(sample_index, sampled_path_points.size())].angle_to(segment_forward) / max(0.0001, angle_threshold)
	var tilt_score: float = _get_simplify_tilt_error(from_index, to_index, sample_index) / max(0.0001, angle_threshold)
	return max(distance_score, max(tangent_score, tilt_score))

func _get_virtual_sample_point(index: int) -> Vector3:
	return sampled_path_points[posmod(index, sampled_path_points.size())]

func _get_simplify_tilt_error(from_index: int, to_index: int, sample_index: int) -> float:
	var from_tilt := sampled_path_tilts[posmod(from_index, sampled_path_tilts.size())]
	var to_tilt := sampled_path_tilts[posmod(to_index, sampled_path_tilts.size())]
	var sample_tilt := sampled_path_tilts[posmod(sample_index, sampled_path_tilts.size())]
	var ratio := float(sample_index - from_index) / float(max(1, to_index - from_index))
	return absf(angle_difference(sample_tilt, lerp_angle(from_tilt, to_tilt, ratio)))

func _get_simplify_distance_tolerance(angle_threshold: float) -> float:
	var total_length := 0.0
	var point_count := sampled_path_points.size()
	var segment_count := point_count if is_curve_closed() else point_count - 1
	for index in range(segment_count):
		total_length += sampled_path_points[index].distance_to(sampled_path_points[(index + 1) % point_count])
	var average_length := total_length / float(max(1, segment_count))
	return max(MIN_DIMENSION, average_length * sin(angle_threshold))

func _rebuild_sampled_forwards_from_segments() -> void:
	var count := sampled_path_points.size()
	for index in range(count):
		var from := index if is_curve_closed() or index < count - 1 else maxi(0, index - 1)
		sampled_path_forwards[index] = _get_safe_forward(sampled_path_points[(from + 1) % count] - sampled_path_points[from])

func _rebuild_sample_offsets() -> void:
	if sampled_path_points.is_empty():
		return

	sampled_path_offsets.append(0.0)
	var offset := 0.0
	for index in range(1, sampled_path_points.size()):
		offset += sampled_path_points[index - 1].distance_to(sampled_path_points[index])
		sampled_path_offsets.append(offset)
	sampled_path_length = offset
	if is_curve_closed() and sampled_path_points.size() > 1:
		sampled_path_length += sampled_path_points[sampled_path_points.size() - 1].distance_to(sampled_path_points[0])

func _rebuild_sampled_bases() -> void:
	sampled_path_bases.clear()
	if _uses_parallel_transport():
		_rebuild_parallel_transport_bases()
		sampled_basis_dirty = false
		return
	for index in range(sampled_path_points.size()):
		sampled_path_bases.append(_get_sample_basis(index))
	sampled_basis_dirty = false

func _rebuild_parallel_transport_bases() -> void:
	var point_count := sampled_path_points.size()
	if point_count == 0:
		return

	var previous_forward := _get_sample_forward(0, true)
	var side_axis := _get_base_wall_side_axis(previous_forward)
	var up_axis := side_axis.cross(previous_forward).normalized()
	sampled_path_bases.append(_create_tilted_basis(side_axis, up_axis, previous_forward, sampled_path_tilts[0] if not sampled_path_tilts.is_empty() else 0.0))

	for index in range(1, point_count):
		var forward := _get_sample_forward(index, true)
		var rotation_axis := previous_forward.cross(forward)
		if rotation_axis.length_squared() > 0.000001:
			var rotation_angle := previous_forward.angle_to(forward)
			rotation_axis = rotation_axis.normalized()
			side_axis = side_axis.rotated(rotation_axis, rotation_angle)
			up_axis = up_axis.rotated(rotation_axis, rotation_angle)

		side_axis = (side_axis - forward * side_axis.dot(forward))
		if side_axis.length_squared() <= 0.000001:
			side_axis = _get_base_wall_side_axis(forward)
		else:
			side_axis = side_axis.normalized()
		up_axis = side_axis.cross(forward).normalized()
		sampled_path_bases.append(_create_tilted_basis(side_axis, up_axis, forward, sampled_path_tilts[index] if index < sampled_path_tilts.size() else 0.0))
		previous_forward = forward

func _create_tilted_basis(side_axis: Vector3, up_axis: Vector3, forward: Vector3, tilt: float) -> Basis:
	if abs(tilt) > 0.000001:
		side_axis = side_axis.rotated(forward, tilt).normalized()
		up_axis = up_axis.rotated(forward, tilt).normalized()
	return Basis(side_axis, up_axis, forward).orthonormalized()

func _get_sample_basis(index: int) -> Basis:
	return _create_frame(_get_sample_forward(index, path_orientation == PathOrientation.PATH_PERPENDICULAR), _get_sample_forward(index, false), sampled_path_tilts[index])

func _create_frame(forward: Vector3, planar_forward: Vector3, tilt: float) -> Basis:
	var side_axis := _get_base_wall_side_axis(planar_forward)
	if path_orientation == PathOrientation.FIXED_UP:
		return Basis(side_axis, Vector3.UP, forward).orthonormalized()
	return _create_tilted_basis(side_axis, side_axis.cross(forward).normalized(), forward, tilt)

func _get_sample_forward(index: int, include_vertical: bool) -> Vector3:
	var last := sampled_path_points.size() - 1
	var previous := index - 1 if index > 0 else (last if is_curve_closed() else 0)
	var next := index + 1 if index < last else (0 if is_curve_closed() else last)
	for forward: Vector3 in [sampled_path_forwards[index], sampled_path_points[next] - sampled_path_points[previous]]:
		if not include_vertical:
			forward.y = 0.0
		if forward.length_squared() > 0.000001:
			return forward.normalized()
	return Vector3(0, 0, 1)

func _get_base_wall_side_axis(forward: Vector3) -> Vector3:
	var side_axis := Vector3.UP.cross(forward)
	if side_axis.length_squared() <= 0.000001:
		return -Vector3.RIGHT
	return -side_axis.normalized()

func _sample_path_basis(offset: float) -> Basis:
	_ensure_sampled_bases()
	if sampled_path_bases.is_empty():
		return Basis()
	if direction_source == DirectionSource.GENERATED_SEGMENT:
		return _sample_segment_aligned_basis(offset)
	var at := _locate(offset)
	return _interpolate_basis(sampled_path_bases[at[0]], sampled_path_bases[at[1]], at[2])

func _interpolate_basis(from_basis: Basis, to_basis: Basis, weight: float) -> Basis:
	return Basis(
		from_basis.x.lerp(to_basis.x, weight).normalized(),
		from_basis.y.lerp(to_basis.y, weight).normalized(),
		from_basis.z.lerp(to_basis.z, weight).normalized()
	).orthonormalized()

func _sample_segment_aligned_basis(offset: float) -> Basis:
	var at := _locate(offset)
	var forward := sampled_path_points[at[1]] - sampled_path_points[at[0]]
	if path_orientation == PathOrientation.FIXED_UP:
		forward.y = 0.0
	if forward.length_squared() <= 0.000001:
		return sampled_path_bases[at[0]]
	return _create_frame(forward.normalized(), Vector3(forward.x, 0.0, forward.z), lerp_angle(sampled_path_tilts[at[0]], sampled_path_tilts[at[1]], at[2]))

func _get_normalized_path_offset(offset: float) -> float:
	return fposmod(offset, sampled_path_length) if is_curve_closed() else clamp(offset, 0.0, sampled_path_length)

# Returns the sample before the offset, the one after it, and the blend weight.
func _locate(offset: float) -> Array:
	var count := sampled_path_offsets.size()
	if count < 2 or sampled_path_length <= MIN_DIMENSION:
		return [0, 0, 0.0]
	var sample_offset := _get_normalized_path_offset(offset)
	var last := count - 1 if is_curve_closed() else count - 2
	var index := clampi(sampled_path_offsets.bsearch(sample_offset, false) - 1, 0, last)
	var start := sampled_path_offsets[index]
	var end := sampled_path_offsets[index + 1] if index + 1 < count else sampled_path_length
	return [index, (index + 1) % count, clampf((sample_offset - start) / maxf(MIN_DIMENSION, end - start), 0.0, 1.0)]

func _sample_path_point(offset: float) -> Vector3:
	var at := _locate(offset)
	return sampled_path_points[at[0]].lerp(sampled_path_points[at[1]], at[2])

func _sample_control_tilt_by_baked_offset(offset: float, baked_length: float) -> float:
	var point_count := curve.get_point_count()
	if point_count <= 1:
		return 0.0

	var segment_count := point_count if is_curve_closed() else point_count - 1
	var control_lengths := PackedFloat32Array()
	var total_length := 0.0
	for index in range(segment_count):
		var next_index := (index + 1) % point_count
		var segment_length := curve.get_point_position(index).distance_to(curve.get_point_position(next_index))
		control_lengths.append(segment_length)
		total_length += segment_length
	if total_length <= MIN_DIMENSION:
		return curve.get_point_tilt(0)

	var control_offset: float = (fposmod(offset, baked_length) if is_curve_closed() else clamp(offset, 0.0, baked_length)) / max(MIN_DIMENSION, baked_length) * total_length
	var walked := 0.0
	for index in range(segment_count):
		var segment_length := control_lengths[index]
		if control_offset <= walked + segment_length:
			var next_index := (index + 1) % point_count
			return lerp_angle(curve.get_point_tilt(index), curve.get_point_tilt(next_index), (control_offset - walked) / max(MIN_DIMENSION, segment_length))
		walked += segment_length
	return curve.get_point_tilt(point_count - 1)

func _sample_baked_forward_with_step(offset: float, baked_length: float, cubic: bool, step: float) -> Vector3:
	var before_offset: float
	var after_offset: float
	if is_curve_closed():
		before_offset = fposmod(offset - step, baked_length)
		after_offset = fposmod(offset + step, baked_length)
	else:
		before_offset = clamp(offset - step, 0.0, baked_length)
		after_offset = clamp(offset + step, 0.0, baked_length)
		if is_equal_approx(before_offset, after_offset):
			before_offset = max(0.0, offset - step)
			after_offset = min(baked_length, offset + step)
	return _get_safe_forward(curve.sample_baked(after_offset, cubic) - curve.sample_baked(before_offset, cubic))

func _sample_bezier(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: float) -> Vector3:
	var inverse := 1.0 - t
	return inverse * inverse * inverse * p0 + 3.0 * inverse * inverse * t * p1 + 3.0 * inverse * t * t * p2 + t * t * t * p3

func _sample_bezier_tangent(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: float) -> Vector3:
	var inverse := 1.0 - t
	var tangent := 3.0 * inverse * inverse * (p1 - p0) + 6.0 * inverse * t * (p2 - p1) + 3.0 * t * t * (p3 - p2)
	return _get_safe_forward(tangent if tangent.length_squared() > 0.000001 else p3 - p0)

func _sample_centripetal_catmull_rom_tangent(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: float) -> Vector3:
	var delta := 0.001
	var from_t := max(0.0, t - delta)
	var to_t := min(1.0, t + delta)
	if is_equal_approx(from_t, to_t):
		return _get_safe_forward(p2 - p1)
	return _get_safe_forward(_sample_centripetal_catmull_rom(p0, p1, p2, p3, to_t) - _sample_centripetal_catmull_rom(p0, p1, p2, p3, from_t))

func _sample_arc_line_tangent(start_vector: Vector2, signed_angle: float, entry_y: float, exit_y: float, t: float) -> Vector3:
	var radial := start_vector.rotated(signed_angle * t)
	var planar_tangent := Vector2(-radial.y, radial.x) * signed_angle
	var y_tangent := exit_y - entry_y
	return _get_safe_forward(Vector3(planar_tangent.x, y_tangent, planar_tangent.y))

func _estimate_curve_length(sample: Callable, points: Array, steps: int) -> float:
	var length := 0.0
	var previous: Vector3 = sample.callv(points + [0.0])
	for step in range(1, steps + 1):
		var point: Vector3 = sample.callv(points + [float(step) / float(steps)])
		length += previous.distance_to(point)
		previous = point
	return length

func _on_curve_changed() -> void:
	_mark_sampled_path_dirty()
	refresh_shape()

func _clear_generated_shapes() -> void:
	var nodes: Array = generated_shapes.duplicate()
	for child in get_children():
		if child is Node3D and String(child.name).begins_with(GENERATED_PREFIX) and not nodes.has(child):
			nodes.append(child)

	for node in nodes:
		if node != null and is_instance_valid(node):
			if node.get_parent() == self:
				remove_child(node)
			node.queue_free()
	generated_shapes.clear()

func _create_solid_wall() -> void:
	_create_path_mesh("%sBody" % GENERATED_PREFIX, _create_wall_profile(thickness, 0.0, height))

func _create_rails() -> void:
	var profiles: Array = []
	for interval: Vector2 in _get_merged_rail_intervals():
		profiles.append(_create_wall_profile(thickness, interval.x, interval.y))
	_create_path_meshes("%sRails" % GENERATED_PREFIX, profiles)
	_create_selection_proxy()

func _create_posts() -> void:
	if not post_enabled or curve == null or sampled_path_points.size() < 2:
		return

	var sections := _build_sweep_sections(_create_wall_profile(thickness, 0.0, height))
	var distances := _get_post_path_distances()
	for post_offset in _get_post_offsets():
		var mesh := _create_post_mesh(post_offset, sections, distances)
		var post: CSGPrimitive3D
		if mesh != null:
			var fitted := CSGMesh3D.new()
			fitted.mesh = mesh
			fitted.material = material
			post = fitted
		else:
			# Fixed Up has no usable horizontal footprint on vertical segments.
			# Keep the existing box behavior instead of emitting a collapsed mesh.
			var box := CSGBox3D.new()
			box.size = Vector3(thickness, height, post_width)
			box.material = material
			var basis := get_post_basis(post_offset)
			var position := get_path_point(post_offset) + basis.x * get_side_center_offset(thickness) + basis.y * height / 2.0
			box.transform = Transform3D(basis, position)
			post = box
		post.name = "%sPost" % GENERATED_PREFIX
		post.use_collision = collisions_enabled
		add_child(post, true)
		generated_shapes.append(post)
		# A footprint covering a closed path fills it once, not once per post.
		if mesh != null and is_curve_closed() and (post_width >= distances[distances.size() - 1] or is_equal_approx(post_width, distances[distances.size() - 1])):
			break

func _get_post_path_distances() -> PackedFloat32Array:
	var distances := PackedFloat32Array([0.0])
	var count := sampled_path_points.size()
	var segment_count := count if is_curve_closed() else count - 1
	for index in range(segment_count):
		var delta := sampled_path_points[(index + 1) % count] - sampled_path_points[index]
		var distance := delta.length()
		if path_orientation == PathOrientation.FIXED_UP:
			var horizontal_distance := Vector2(delta.x, delta.z).length()
			# Fully vertical spans still need finite, increasing footprint distances.
			if horizontal_distance > 0.000001:
				distance = horizontal_distance
		distances.append(distances[distances.size() - 1] + distance)
	return distances

func _is_degenerate_post_span(index: int) -> bool:
	if path_orientation != PathOrientation.FIXED_UP:
		return false
	var delta := sampled_path_points[(index + 1) % sampled_path_points.size()] - sampled_path_points[index]
	return Vector2(delta.x, delta.z).length_squared() <= MIN_DIMENSION * MIN_DIMENSION

func _create_post_mesh(offset: float, sections: Array, distances: PackedFloat32Array) -> ArrayMesh:
	var length := distances[distances.size() - 1]
	if length <= MIN_DIMENSION:
		return null
	if is_curve_closed() and (post_width >= length or is_equal_approx(post_width, length)):
		for index in range(sections.size()):
			if _is_degenerate_post_span(index):
				return null
		return _create_swept_meshes([_create_wall_profile(thickness, 0.0, height)])

	var at := _locate(offset)
	var index: int = at[0]
	var center := lerpf(distances[index], distances[index + 1], at[2])
	var from := center - post_width / 2.0
	var to := center + post_width / 2.0
	if is_curve_closed():
		from = fposmod(from, length)
		to = from + post_width

	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var first_cap := PackedVector3Array()
	var last_cap := PackedVector3Array()
	var count := sections.size()
	if not is_curve_closed() and from < 0.0:
		if _is_degenerate_post_span(0):
			return null
		var extension := (sampled_path_points[1] - sampled_path_points[0]) * (from / distances[1])
		var extended := Transform3D(Basis(), extension) * (sections[0] as PackedVector3Array)
		_append_post_span(vertices, normals, indices, extended, sections[0], 0.0, 1.0)
		first_cap = _get_sweep_cut_section(extended, sections[0], 0.0)

	var segment_count := count if is_curve_closed() else count - 1
	var virtual_index: int = clampi(distances.bsearch(maxf(0.0, from), false) - 1, 0, segment_count - 1)
	while virtual_index < segment_count * (2 if is_curve_closed() else 1):
		index = virtual_index % segment_count
		var lap := length if virtual_index >= segment_count else 0.0
		var start := distances[index] + lap
		var end := distances[index + 1] + lap
		if start >= to:
			break
		var low := clampf((from - start) / (end - start), 0.0, 1.0)
		var high := clampf((to - start) / (end - start), 0.0, 1.0)
		if high > low:
			if _is_degenerate_post_span(index):
				return null
			var next: PackedVector3Array = sections[(index + 1) % count]
			_append_post_span(vertices, normals, indices, sections[index], next, low, high)
			if first_cap.is_empty():
				first_cap = _get_sweep_cut_section(sections[index], next, low)
			last_cap = _get_sweep_cut_section(sections[index], next, high)
		virtual_index += 1

	if not is_curve_closed() and to > length:
		if _is_degenerate_post_span(count - 2):
			return null
		var extension := (sampled_path_points[count - 1] - sampled_path_points[count - 2]) * ((to - length) / (length - distances[count - 2]))
		var extended := Transform3D(Basis(), extension) * (sections[count - 1] as PackedVector3Array)
		_append_post_span(vertices, normals, indices, sections[count - 1], extended, 0.0, 1.0)
		last_cap = _get_sweep_cut_section(sections[count - 1], extended, 1.0)

	_append_post_cap(vertices, normals, indices, first_cap, true)
	_append_post_cap(vertices, normals, indices, last_cap, false)
	return _create_mesh_from_arrays(vertices, normals, indices)

func _append_post_span(vertices: PackedVector3Array, normals: PackedVector3Array, indices: PackedInt32Array, from: PackedVector3Array, to: PackedVector3Array, low: float, high: float) -> void:
	for index in range(from.size()):
		var next := (index + 1) % from.size()
		var a := from[index]
		var b := from[next]
		var c := to[next]
		var d := to[index]
		# Clip the existing A-B-C / A-C-D triangles, not a newly triangulated
		# section: on a sloped turn the original quad may not be planar.
		var ac_low := a.lerp(c, low)
		var ac_high := a.lerp(c, high)
		var bc_low := b.lerp(c, low)
		var bc_high := b.lerp(c, high)
		var ad_low := a.lerp(d, low)
		var ad_high := a.lerp(d, high)
		# Exact endpoints avoid float-sized sliver faces at a shared corner.
		if low == 0.0:
			ac_low = a
			bc_low = b
			ad_low = a
		if high == 1.0:
			ac_high = c
			bc_high = c
			ad_high = d
		_append_post_triangle(vertices, normals, indices, ac_low, bc_low, bc_high)
		_append_post_triangle(vertices, normals, indices, ac_low, bc_high, ac_high)
		_append_post_triangle(vertices, normals, indices, ac_low, ac_high, ad_high)
		_append_post_triangle(vertices, normals, indices, ac_low, ad_high, ad_low)

func _get_sweep_cut_section(from: PackedVector3Array, to: PackedVector3Array, weight: float) -> PackedVector3Array:
	if weight == 0.0:
		return from
	if weight == 1.0:
		return to
	var section := PackedVector3Array()
	for index in range(from.size()):
		section.append(from[index].lerp(to[index], weight))
		# Keep diagonal intersections so cap edges match the clipped faces.
		section.append(from[index].lerp(to[(index + 1) % from.size()], weight))
	return section

func _append_post_cap(vertices: PackedVector3Array, normals: PackedVector3Array, indices: PackedInt32Array, section: PackedVector3Array, reverse: bool) -> void:
	if section.is_empty():
		return
	var center := Vector3.ZERO
	for point in section:
		center += point
	center /= float(section.size())
	for index in range(section.size()):
		var next := (index + 1) % section.size()
		if reverse:
			_append_post_triangle(vertices, normals, indices, center, section[next], section[index])
		else:
			_append_post_triangle(vertices, normals, indices, center, section[index], section[next])

func _append_post_triangle(vertices: PackedVector3Array, normals: PackedVector3Array, indices: PackedInt32Array, a: Vector3, b: Vector3, c: Vector3) -> void:
	if (b - a).cross(c - a).length_squared() > 1.0e-20:
		_add_mesh_triangle(vertices, normals, indices, a, b, c)

func _create_wall_profile(width: float, bottom: float, top: float) -> PackedVector2Array:
	var min_x := -width / 2.0
	var max_x := width / 2.0
	match side:
		WallSide.LEFT:
			min_x = -width
			max_x = 0.0
		WallSide.RIGHT:
			min_x = 0.0
			max_x = width

	return PackedVector2Array([
		Vector2(min_x, bottom),
		Vector2(max_x, bottom),
		Vector2(max_x, top),
		Vector2(min_x, top),
	])

func _create_path_mesh(node_name: String, profile: PackedVector2Array) -> CSGMesh3D:
	return _create_path_meshes(node_name, [profile])

func _create_path_meshes(node_name: String, profiles: Array) -> CSGMesh3D:
	if sampled_path_points.size() < 2:
		return null

	var mesh := _create_swept_meshes(profiles)
	if mesh == null:
		return null

	var csg_mesh := CSGMesh3D.new()
	csg_mesh.name = node_name
	csg_mesh.mesh = mesh
	csg_mesh.use_collision = collisions_enabled
	add_child(csg_mesh)
	generated_shapes.append(csg_mesh)
	return csg_mesh

func _create_selection_proxy() -> void:
	if sampled_path_points.size() < 2:
		return

	var mesh := _create_swept_meshes([_create_wall_profile(thickness, 0.0, height)])
	if mesh == null:
		return

	var proxy := MeshInstance3D.new()
	proxy.name = "%s%s" % [GENERATED_PREFIX, SELECTION_PROXY_SUFFIX]
	proxy.mesh = mesh
	proxy.visible = false
	add_child(proxy)
	generated_shapes.append(proxy)

func _create_swept_meshes(profiles: Array) -> ArrayMesh:
	if profiles.is_empty():
		return null

	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for profile: PackedVector2Array in profiles:
		_append_swept_profile(vertices, normals, indices, profile)
	return _create_mesh_from_arrays(vertices, normals, indices)

func _create_mesh_from_arrays(vertices: PackedVector3Array, normals: PackedVector3Array, indices: PackedInt32Array) -> ArrayMesh:
	if vertices.is_empty():
		return null

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices

	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	if material is Material:
		mesh.surface_set_material(0, material)
	return mesh

func _append_swept_profile(vertices: PackedVector3Array, normals: PackedVector3Array, indices: PackedInt32Array, profile: PackedVector2Array) -> void:
	var sections := _build_sweep_sections(profile)
	var section_count := sections.size()
	var profile_count := profile.size()
	var segment_count := section_count if is_curve_closed() else section_count - 1
	for section_index in range(segment_count):
		var next_section_index := (section_index + 1) % section_count
		var section: PackedVector3Array = sections[section_index]
		var next_section: PackedVector3Array = sections[next_section_index]
		for profile_index in range(profile_count):
			var next_profile_index := (profile_index + 1) % profile_count
			_add_mesh_quad(vertices, normals, indices, section[profile_index], section[next_profile_index], next_section[next_profile_index], next_section[profile_index])

	if not is_curve_closed():
		_add_mesh_cap(vertices, normals, indices, sections[0], true)
		_add_mesh_cap(vertices, normals, indices, sections[section_count - 1], false)

func _build_sweep_sections(profile: PackedVector2Array) -> Array:
	var sections: Array = []
	for index in range(sampled_path_points.size()):
		var basis: Basis = sampled_path_bases[index]
		var side_scale := _get_sweep_section_side_scale(index)
		var section := PackedVector3Array()
		for profile_point in profile:
			section.append(sampled_path_points[index] + basis.x * profile_point.x * side_scale + basis.y * profile_point.y)
		sections.append(section)
	return sections

func _get_sweep_section_side_scale(index: int) -> float:
	if path_interpolation != PathInterpolation.LINEAR or sampled_path_points.size() < 3:
		return 1.0
	if not is_curve_closed() and (index <= 0 or index >= sampled_path_points.size() - 1):
		return 1.0

	var point_count := sampled_path_points.size()
	var previous := sampled_path_points[(index - 1 + point_count) % point_count]
	var current := sampled_path_points[index]
	var next := sampled_path_points[(index + 1) % point_count]
	var incoming := current - previous
	var outgoing := next - current
	incoming.y = 0.0
	outgoing.y = 0.0
	if incoming.length_squared() <= 0.000001 or outgoing.length_squared() <= 0.000001:
		return 1.0

	var miter_side: Vector3 = sampled_path_bases[index].x
	miter_side.y = 0.0
	if miter_side.length_squared() <= 0.000001:
		return 1.0
	miter_side = miter_side.normalized()
	var incoming_side := _get_base_wall_side_axis(incoming.normalized())
	var outgoing_side := _get_base_wall_side_axis(outgoing.normalized())
	var denominator: float = min(abs(miter_side.dot(incoming_side)), abs(miter_side.dot(outgoing_side)))
	if denominator <= 0.0001:
		return MAX_LINEAR_MITER_SCALE
	return clamp(1.0 / denominator, 1.0, MAX_LINEAR_MITER_SCALE)

func _add_mesh_quad(vertices: PackedVector3Array, normals: PackedVector3Array, indices: PackedInt32Array, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	var normal := _get_triangle_normal(a, b, c)
	var vertex_index := vertices.size()
	vertices.append_array(PackedVector3Array([a, b, c, d]))
	for index in range(4):
		normals.append(normal)
	indices.append_array(PackedInt32Array([vertex_index, vertex_index + 1, vertex_index + 2, vertex_index, vertex_index + 2, vertex_index + 3]))

func _add_mesh_cap(vertices: PackedVector3Array, normals: PackedVector3Array, indices: PackedInt32Array, section: PackedVector3Array, reverse: bool) -> void:
	for index in range(1, section.size() - 1):
		if reverse:
			_add_mesh_triangle(vertices, normals, indices, section[0], section[index + 1], section[index])
		else:
			_add_mesh_triangle(vertices, normals, indices, section[0], section[index], section[index + 1])

func _add_mesh_triangle(vertices: PackedVector3Array, normals: PackedVector3Array, indices: PackedInt32Array, a: Vector3, b: Vector3, c: Vector3) -> void:
	var normal := _get_triangle_normal(a, b, c)
	var vertex_index := vertices.size()
	vertices.append_array(PackedVector3Array([a, b, c]))
	for index in range(3):
		normals.append(normal)
	indices.append_array(PackedInt32Array([vertex_index, vertex_index + 1, vertex_index + 2]))

func _get_triangle_normal(a: Vector3, b: Vector3, c: Vector3) -> Vector3:
	var normal := (b - a).cross(c - a)
	if normal.length_squared() <= 0.000001:
		return Vector3.UP
	return normal.normalized()

func _get_post_offsets() -> PackedFloat32Array:
	var offsets := PackedFloat32Array()
	var length := get_path_length()
	if length <= MIN_DIMENSION:
		return offsets

	if post_placement == PostPlacement.COUNT:
		return _get_counted_post_offsets(length)

	if post_at_start:
		offsets.append(0.0)

	var offset := post_spacing
	while offset < length - MIN_DIMENSION:
		offsets.append(offset)
		offset += post_spacing

	if post_at_end and not is_curve_closed():
		if offsets.is_empty() or abs(offsets[offsets.size() - 1] - length) > MIN_DIMENSION:
			offsets.append(length)

	return offsets

func _get_counted_post_offsets(length: float) -> PackedFloat32Array:
	var offsets := PackedFloat32Array()
	if post_count <= 1:
		offsets.append(0.0 if is_curve_closed() else length / 2.0)
		return offsets

	var denominator := post_count if is_curve_closed() else post_count - 1
	for index in range(post_count):
		offsets.append(length * float(index) / float(denominator))
	return offsets

func _get_merged_rail_intervals() -> Array[Vector2]:
	var intervals: Array[Vector2] = []
	var effective_thickness := get_effective_rail_thickness()
	for index in range(rail_count):
		var center := get_rail_center_height(index)
		var interval := Vector2(
			max(0.0, center - effective_thickness / 2.0),
			min(height, center + effective_thickness / 2.0)
		)
		if intervals.is_empty() or interval.x > intervals[intervals.size() - 1].y + 0.000001:
			intervals.append(interval)
			continue

		var merged := intervals[intervals.size() - 1]
		merged.y = max(merged.y, interval.y)
		intervals[intervals.size() - 1] = merged
	return intervals
