extends SceneTree

const ProtoExampleControls = preload("res://addons/proto_shape/examples/proto_example_controls.gd")
const ProtoRampExampleCharacter = preload("res://addons/proto_shape/proto_ramp/example/proto_ramp_example_character.gd")
const ProtoRamp = preload("res://addons/proto_shape/proto_ramp/proto_ramp.gd")

const ACTIONS := [
	ProtoExampleControls.MOVE_LEFT,
	ProtoExampleControls.MOVE_RIGHT,
	ProtoExampleControls.MOVE_FORWARD,
	ProtoExampleControls.MOVE_BACK,
	ProtoExampleControls.JUMP,
	ProtoExampleControls.INTERACT,
	ProtoExampleControls.RESTART,
	ProtoExampleControls.RELEASE_CURSOR,
	ProtoExampleControls.CAPTURE_CURSOR,
]

var failures := 0
var world: Node3D

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	world = Node3D.new()
	root.add_child(world)
	_test_project_actions()
	_test_action_labels()
	_test_missing_only_fallback()
	await _test_character_input_routing()
	await _test_walk_staircase(0.25)
	await _test_walk_staircase(0.4)
	for yaw: float in [-0.6, -0.2, 0.2, 0.6]:
		await _test_walk_staircase_along_wall(yaw)
	await _test_wall_blocks()
	world.queue_free()
	await process_frame
	if failures == 0:
		print("PASS: ramp example controls")
	quit(1 if failures else 0)

func _test_project_actions() -> void:
	for action in ACTIONS:
		_expect(InputMap.has_action(action), "Project Input Map must expose %s" % action)
		_expect_float(InputMap.action_get_deadzone(action), 0.2, "%s must match the runtime fallback deadzone" % action)

	_expect(_has_key(ProtoExampleControls.MOVE_LEFT, KEY_A, true), "Move left must include physical A")
	_expect(_has_key(ProtoExampleControls.MOVE_LEFT, KEY_LEFT), "Move left must include Left Arrow")
	_expect(_has_axis(ProtoExampleControls.MOVE_LEFT, JOY_AXIS_LEFT_X, -1.0), "Move left must include analog stick left")
	_expect(_has_key(ProtoExampleControls.MOVE_RIGHT, KEY_D, true), "Move right must include physical D")
	_expect(_has_key(ProtoExampleControls.MOVE_FORWARD, KEY_W, true), "Move forward must include physical W")
	_expect(_has_key(ProtoExampleControls.MOVE_BACK, KEY_S, true), "Move back must include physical S")
	_expect(_has_key(ProtoExampleControls.JUMP, KEY_SPACE), "Jump must include Space")
	_expect(_has_button(ProtoExampleControls.JUMP, JOY_BUTTON_A), "Jump must include gamepad A")
	_expect(_has_key(ProtoExampleControls.INTERACT, KEY_E), "Interact must include E")
	_expect(_has_key(ProtoExampleControls.RESTART, KEY_R), "Restart must include R")
	_expect(_has_key(ProtoExampleControls.RELEASE_CURSOR, KEY_ESCAPE), "Release cursor must include Escape")
	_expect(_has_button(ProtoExampleControls.RELEASE_CURSOR, JOY_BUTTON_BACK), "Release cursor must include gamepad Back")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	_expect(InputMap.action_has_event(ProtoExampleControls.CAPTURE_CURSOR, click), "Capture cursor must default to left-click")

func _test_action_labels() -> void:
	var expected := {
		ProtoExampleControls.MOVE_FORWARD: "W / Up",
		ProtoExampleControls.MOVE_LEFT: "A / Left",
		ProtoExampleControls.JUMP: "Space / A",
		ProtoExampleControls.INTERACT: "E / X",
	}
	for action in expected:
		var label := ProtoExampleControls.get_action_label(action)
		_expect(label == expected[action], "%s must be labelled '%s', got '%s'" % [action, expected[action], label])

func _test_missing_only_fallback() -> void:
	InputMap.erase_action(ProtoExampleControls.INTERACT)
	InputMap.add_action(ProtoExampleControls.INTERACT, 0.73)
	var custom_event := InputEventKey.new()
	custom_event.keycode = KEY_Q
	InputMap.action_add_event(ProtoExampleControls.INTERACT, custom_event)
	InputMap.erase_action(ProtoExampleControls.RESTART)
	InputMap.erase_action(ProtoExampleControls.CAPTURE_CURSOR)

	ProtoExampleControls.ensure_actions()
	var custom_events := InputMap.action_get_events(ProtoExampleControls.INTERACT)
	_expect_float(InputMap.action_get_deadzone(ProtoExampleControls.INTERACT), 0.73, "Existing custom deadzone must survive fallback setup")
	_expect(custom_events.size() == 1 and custom_events[0] is InputEventKey and custom_events[0].keycode == KEY_Q, "Existing custom events must survive fallback setup")
	_expect(_has_key(ProtoExampleControls.RESTART, KEY_R), "Missing Restart action must receive its default key")
	_expect(_has_button(ProtoExampleControls.RESTART, JOY_BUTTON_START), "Missing Restart action must receive its default gamepad button")

func _test_character_input_routing() -> void:
	var player = ProtoRampExampleCharacter.new()
	var camera_pivot := Node3D.new()
	camera_pivot.name = "CameraPivot"
	player.add_child(camera_pivot)
	var camera_arm := SpringArm3D.new()
	camera_arm.name = "SpringArm3D"
	camera_pivot.add_child(camera_arm)
	world.add_child(player)
	await process_frame

	Input.action_press(ProtoExampleControls.MOVE_RIGHT, 0.6)
	var expected_input := Input.get_vector(
		ProtoExampleControls.MOVE_LEFT,
		ProtoExampleControls.MOVE_RIGHT,
		ProtoExampleControls.MOVE_FORWARD,
		ProtoExampleControls.MOVE_BACK
	).limit_length(1.0)
	_expect(expected_input.length() > 0.0 and expected_input.length() < 1.0, "Synthetic movement must retain a partial analog magnitude")
	player._physics_process(0.0)
	var horizontal_velocity := Vector2(player.velocity.x, player.velocity.z)
	_expect_float(horizontal_velocity.length(), expected_input.length() * ProtoRampExampleCharacter.SPEED, "Character speed must preserve analog magnitude")
	_expect(player.velocity.x > 0.0, "Namespaced Move Right must drive character movement")
	Input.action_release(ProtoExampleControls.MOVE_RIGHT)

	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var release_event := InputEventAction.new()
	release_event.action = ProtoExampleControls.RELEASE_CURSOR
	release_event.pressed = true
	player._unhandled_input(release_event)
	_expect(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "Namespaced Release Cursor must restore the cursor")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	var can_capture_mouse := DisplayServer.get_name() != "headless"
	_expect(click.is_action_pressed(ProtoExampleControls.CAPTURE_CURSOR), "Default left-click matches the capture action")
	player._unhandled_input(click)
	if can_capture_mouse:
		_expect(Input.mouse_mode == Input.MOUSE_MODE_CAPTURED, "Missing capture action receives working left-click default")
	player._unhandled_input(release_event)

	InputMap.action_erase_events(ProtoExampleControls.CAPTURE_CURSOR)
	InputMap.action_set_deadzone(ProtoExampleControls.CAPTURE_CURSOR, 0.73)
	var custom_capture := InputEventKey.new()
	custom_capture.keycode = KEY_C
	InputMap.action_add_event(ProtoExampleControls.CAPTURE_CURSOR, custom_capture)
	ProtoExampleControls.ensure_actions()
	_expect(InputMap.action_get_events(ProtoExampleControls.CAPTURE_CURSOR) == [custom_capture], "Custom capture binding survives fallback setup")
	_expect_float(InputMap.action_get_deadzone(ProtoExampleControls.CAPTURE_CURSOR), 0.73, "Custom capture deadzone survives fallback setup")
	player._unhandled_input(click)
	_expect(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "Removed left-click binding must not capture the cursor")
	custom_capture.pressed = true
	_expect(custom_capture.is_action_pressed(ProtoExampleControls.CAPTURE_CURSOR), "Custom key matches the capture action")
	player._unhandled_input(custom_capture)
	if can_capture_mouse:
		_expect(Input.mouse_mode == Input.MOUSE_MODE_CAPTURED, "Remapped capture action must capture the cursor")
	else:
		print("SKIP: headless display cannot capture the cursor; run this test without --headless for capture-state checks")
	player.queue_free()

## Walks up a staircase onto a platform of the same height, then back down.
func _test_walk_staircase(riser: float) -> void:
	var level := _create_level()
	var top := _add_staircase(level, riser)
	var player := await _add_player(level, Vector3(0.0, 0.5, 1.5))

	var highest_velocity := await _walk(player, ProtoExampleControls.MOVE_FORWARD, 70)
	_expect(player.is_on_floor() and absf(player.position.y - 0.5 - top) < 0.05, "Riser %s: walking must reach the top at %s, got %s" % [riser, top, player.position])
	_expect(highest_velocity <= 0.01, "Riser %s: walking up must not jump, got %s" % [riser, highest_velocity])

	highest_velocity = await _walk(player, ProtoExampleControls.MOVE_BACK, 70, true)
	_expect(player.is_on_floor() and absf(player.position.y - 0.5) < 0.05 and player.position.z > 0.5, "Riser %s: walking must return to the floor, got %s" % [riser, player.position])
	_expect(highest_velocity <= 0.01, "Riser %s: walking down must not jump, got %s" % [riser, highest_velocity])
	level.queue_free()
	await process_frame

## Leaning into a wall or handrail beside the stairs must not stop the character.
func _test_walk_staircase_along_wall(yaw: float) -> void:
	var level := _create_level()
	var top := _add_staircase(level, 0.3)
	for side: float in [-1.0, 1.0]:
		_add_box(level, Vector3(0.2, 5.0, 10.0), Vector3(side * 1.1, 2.5, -3.0))
	var player := await _add_player(level, Vector3(0.0, 0.5, 1.5))
	player.rotation.y = yaw
	await _walk(player, ProtoExampleControls.MOVE_FORWARD, 80)
	_expect(player.is_on_floor() and absf(player.position.y - 0.5 - top) < 0.05, "Yaw %s: walking along a side wall must reach the top at %s, got %s" % [yaw, top, player.position])
	level.queue_free()
	await process_frame

func _test_wall_blocks() -> void:
	var level := _create_level()
	_add_box(level, Vector3(4.0, 0.75, 1.0), Vector3(0.0, 0.375, -0.5))
	var player := await _add_player(level, Vector3(0.0, 0.5, 1.5))
	await _walk(player, ProtoExampleControls.MOVE_FORWARD, 70)
	_expect(player.position.z > 0.2 and player.position.y < 0.55, "A 0.75 m wall must block the character, got %s" % player.position)
	level.queue_free()
	await process_frame

func _create_level() -> Node3D:
	var level := Node3D.new()
	world.add_child(level)
	_add_box(level, Vector3(20.0, 1.0, 20.0), Vector3(0.0, -0.5, 0.0))
	return level

## Adds stairs that rise towards -Z and a platform behind them. Returns the platform height.
func _add_staircase(level: Node3D, riser: float) -> float:
	const STEPS := 5
	const TREAD := 0.5
	var stairs := ProtoRamp.new()
	stairs.type = ProtoRamp.Type.STAIRCASE
	stairs.calculation = ProtoRamp.Calculation.STEP_DIMENSIONS
	stairs.steps = STEPS
	stairs.width = 2.0
	stairs.height = riser
	stairs.depth = TREAD
	# The staircase rises away from the player, who walks towards -Z.
	stairs.rotation.y = PI
	level.add_child(stairs)
	var top := riser * STEPS
	_add_box(level, Vector3(2.0, top, 4.0), Vector3(0.0, top * 0.5, -TREAD * STEPS - 2.0))
	return top

func _add_box(level: Node3D, size: Vector3, position: Vector3) -> void:
	var body := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	collision.shape = box
	body.add_child(collision)
	body.position = position
	level.add_child(body)

func _add_player(level: Node3D, position: Vector3) -> ProtoRampExampleCharacter:
	var player := ProtoRampExampleCharacter.new()
	var camera_pivot := Node3D.new()
	camera_pivot.name = "CameraPivot"
	player.add_child(camera_pivot)
	var camera_arm := SpringArm3D.new()
	camera_arm.name = "SpringArm3D"
	camera_pivot.add_child(camera_arm)
	var collision := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.25
	capsule.height = 1.0
	collision.shape = capsule
	player.add_child(collision)
	player.position = position
	level.add_child(player)
	for frame in 10:
		await physics_frame
	return player

## Holds a direction and returns the highest upward velocity on the way.
func _walk(player: CharacterBody3D, action: StringName, frames: int, stays_grounded := false) -> float:
	var highest := -INF
	var airborne := 0
	Input.action_press(action)
	for frame in frames:
		await physics_frame
		highest = maxf(highest, player.velocity.y)
		if not player.is_on_floor():
			airborne += 1
	Input.action_release(action)
	for frame in 5:
		await physics_frame
	if stays_grounded:
		_expect(airborne == 0, "Walking down must follow the steps, but the character was in the air for %s frames" % airborne)
	return highest

func _has_key(action: StringName, key: Key, physical := false) -> bool:
	for event in InputMap.action_get_events(action):
		if event is InputEventKey:
			if physical and event.physical_keycode == key:
				return true
			if not physical and event.keycode == key:
				return true
	return false

func _has_button(action: StringName, button: JoyButton) -> bool:
	for event in InputMap.action_get_events(action):
		if event is InputEventJoypadButton and event.button_index == button:
			return true
	return false

func _has_axis(action: StringName, axis: JoyAxis, value: float) -> bool:
	for event in InputMap.action_get_events(action):
		if event is InputEventJoypadMotion and event.axis == axis and is_equal_approx(event.axis_value, value):
			return true
	return false

func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	failures += 1
	push_error(message)

func _expect_float(actual: float, expected: float, message: String) -> void:
	_expect(is_equal_approx(actual, expected), "%s: expected %s, got %s" % [message, expected, actual])
