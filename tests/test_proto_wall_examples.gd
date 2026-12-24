extends SceneTree

const ProtoWall = preload("res://addons/proto_shape/proto_wall/proto_wall.gd")

const EXAMPLES := "res://addons/proto_shape/proto_wall/examples/"
const SHOWCASE := "proto_wall_interpolation_showcase.tscn"
const SCENES: Array[String] = [
	"proto_wall_solid_examples.tscn",
	"proto_wall_rail_examples.tscn",
	"proto_wall_mixed_blockout.tscn",
	SHOWCASE,
]

var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	for scene_name in SCENES:
		await _test_scene(scene_name)
	await _test_stage()
	if failures == 0:
		print("PASS: wall example scenes")
	quit(1 if failures else 0)

func _test_scene(scene_name: String) -> void:
	var scene: Node = load(EXAMPLES + scene_name).instantiate()
	_expect(scene.get_script() == null, "%s: the root must have no script" % scene_name)
	# Before the scene enters the tree it holds only what the file stores.
	_expect(_generated_children(scene).is_empty(), "%s: generated children must not be saved" % scene_name)
	var walls: Array[ProtoWall] = []
	for node in scene.find_children("*", "Path3D", true, false):
		if node is ProtoWall:
			walls.append(node)
	_expect(not walls.is_empty(), "%s: must hold authored walls" % scene_name)

	root.add_child(scene)
	await process_frame
	await process_frame
	for wall in walls:
		_expect(wall.material != null, "%s: %s needs a material" % [scene_name, wall.name])
		_expect(_has_geometry(wall), "%s: %s must generate geometry" % [scene_name, wall.name])
	if scene_name == SHOWCASE:
		_test_showcase(walls)
	scene.queue_free()
	await process_frame
	await process_frame

func _test_showcase(walls: Array[ProtoWall]) -> void:
	var modes: Array[int] = []
	for wall in walls:
		modes.append(wall.path_interpolation)
		_expect(wall.curve == walls[0].curve, "%s must share the showcase curve" % wall.name)
	modes.sort()
	var expected: Array[int] = []
	expected.assign(ProtoWall.PathInterpolation.values())
	expected.sort()
	_expect(modes == expected, "The showcase must hold every interpolation mode once, got %s" % [modes])

## Every example scene uses the stage, so it must not keep or lose any setting.
func _test_stage() -> void:
	var msaa := root.msaa_3d
	root.msaa_3d = Viewport.MSAA_DISABLED
	var stage: Node3D = load("res://addons/proto_shape/examples/shared/stage.tscn").instantiate()
	root.add_child(stage)
	var sun: DirectionalLight3D = stage.get_node("Sun")
	sun.light_energy = 2.5
	stage.notification(Node.NOTIFICATION_EDITOR_PRE_SAVE)
	_expect(is_equal_approx(sun.light_energy, 2.5), "Saving must keep an edited sun energy, got %s" % sun.light_energy)
	stage.queue_free()
	await process_frame
	await process_frame
	_expect(root.msaa_3d == Viewport.MSAA_DISABLED, "Closing the stage must restore the antialiasing of the viewport")
	root.msaa_3d = msaa

func _generated_children(node: Node) -> Array[Node]:
	return node.find_children(ProtoWall.GENERATED_PREFIX + "*", "", true, false)

func _has_geometry(wall: ProtoWall) -> bool:
	for child in _generated_children(wall):
		if child is CSGShape3D and child.get_aabb().has_volume():
			return true
	return false

func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
