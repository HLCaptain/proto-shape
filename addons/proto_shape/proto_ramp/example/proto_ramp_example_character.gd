extends CharacterBody3D

const ProtoExampleControls = preload("res://addons/proto_shape/examples/proto_example_controls.gd")
const SPEED := 5.0
const JUMP_VELOCITY := 4.5
const MIN_PITCH := -60.0
const MAX_PITCH := 45.0
const MAX_STEP_HEIGHT := 0.4
## Lands the capsule on a step instead of its edge: at least radius * (1 - sin(floor_max_angle)).
const STEP_REACH := 0.1
const CAMERA_CATCH_UP := 12.0

@export_range(0.01, 1.0, 0.01) var mouse_sensitivity := 0.2

@onready var camera_pivot: Node3D = $CameraPivot
@onready var camera_arm: SpringArm3D = $CameraPivot/SpringArm3D

var gravity := float(ProjectSettings.get_setting("physics/3d/default_gravity"))
var camera_height := 0.0

func _ready() -> void:
	ProtoExampleControls.ensure_actions()
	camera_arm.add_excluded_object(get_rid())
	camera_height = camera_pivot.position.y
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(ProtoExampleControls.RELEASE_CURSOR):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		return

	if event.is_action_pressed(ProtoExampleControls.CAPTURE_CURSOR):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(deg_to_rad(-event.relative.x * mouse_sensitivity))
		camera_pivot.rotation.x = clamp(
			camera_pivot.rotation.x - deg_to_rad(event.relative.y * mouse_sensitivity),
			deg_to_rad(MIN_PITCH),
			deg_to_rad(MAX_PITCH)
		)

func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta

	if Input.is_action_just_pressed(ProtoExampleControls.JUMP) and is_on_floor():
		velocity.y = JUMP_VELOCITY

	var input_direction := Input.get_vector(
		ProtoExampleControls.MOVE_LEFT,
		ProtoExampleControls.MOVE_RIGHT,
		ProtoExampleControls.MOVE_FORWARD,
		ProtoExampleControls.MOVE_BACK
	).limit_length(1.0)
	var direction := transform.basis * Vector3(input_direction.x, 0.0, input_direction.y)
	velocity.x = direction.x * SPEED
	velocity.z = direction.z * SPEED

	camera_pivot.position.y = lerpf(camera_height, camera_pivot.position.y, exp(-CAMERA_CATCH_UP * delta))
	var walking := is_on_floor() and velocity.y <= 0.0
	if walking and _step_up(velocity * Vector3(delta, 0.0, delta)):
		return
	move_and_slide()
	if walking and not is_on_floor():
		_step_down()

func _step_up(motion: Vector3) -> bool:
	var riser := KinematicCollision3D.new()
	if not test_move(global_transform, motion, riser) or riser.get_angle() <= floor_max_angle:
		return false
	var travel := riser.get_travel()
	if _step_onto(travel, -riser.get_normal(), MAX_STEP_HEIGHT):
		return true
	# The first contact can be a wall or handrail beside the stairs. Look for a step along it.
	var along := riser.get_remainder().slide(riser.get_normal()) * Vector3(1.0, 0.0, 1.0)
	if not test_move(global_transform.translated(travel), along, riser) or riser.get_angle() <= floor_max_angle:
		return false
	return _step_onto(travel + riser.get_travel(), -riser.get_normal(), MAX_STEP_HEIGHT)

func _step_down() -> void:
	var edge := KinematicCollision3D.new()
	if test_move(global_transform, Vector3.DOWN * MAX_STEP_HEIGHT, edge) and _step_onto(Vector3.ZERO, edge.get_normal(), 0.0):
		velocity.y = 0.0
		apply_floor_snap()

## Moves over the edge of a step if there is room and a floor to stand on. The camera follows smoothly.
func _step_onto(travel: Vector3, direction: Vector3, lift: float) -> bool:
	var over := travel + Vector3(direction.x, 0.0, direction.z).normalized() * STEP_REACH
	var raised := global_transform.translated(Vector3.UP * lift)
	if test_move(global_transform, Vector3.UP * lift) or test_move(raised, over):
		return false
	var landing := KinematicCollision3D.new()
	raised.origin += over
	if not test_move(raised, Vector3.DOWN * MAX_STEP_HEIGHT, landing) or landing.get_angle() > floor_max_angle:
		return false
	var target := raised.origin + landing.get_travel()
	camera_pivot.position.y += global_position.y - target.y
	global_position = target
	return true
