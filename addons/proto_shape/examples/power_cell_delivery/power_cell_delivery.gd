extends Node3D

const ProtoExampleControls = preload("res://addons/proto_shape/examples/proto_example_controls.gd")

enum DeliveryState {
	AT_SOURCE,
	CARRIED,
	DELIVERED,
}

const CONTROLS_HINT_DISTANCE := 4.0

@onready var player: CharacterBody3D = %Player
@onready var power_cell: Node3D = %PowerCell
@onready var pickup_area: Area3D = %PowerCellPickupArea
@onready var terminal_area: Area3D = %TerminalArea
@onready var carry_socket: Node3D = %CarrySocket
@onready var terminal_socket: Node3D = %TerminalSocket
@onready var inactive_terminal: GeometryInstance3D = %InactiveTerminal
@onready var active_terminal: GeometryInstance3D = %ActiveTerminal
@onready var goal_beam: Node3D = %GoalBeam
@onready var hud_label: Label = %HudLabel
@onready var controls_label: Label = %ControlsLabel
@onready var start_position := player.global_position

var delivery_state := DeliveryState.AT_SOURCE
var cell_nearby := false
var terminal_nearby := false
var reset_pending := false

func _enter_tree() -> void:
	ProtoExampleControls.ensure_actions()

func _ready() -> void:
	pickup_area.body_entered.connect(_on_pickup_area_body_entered)
	pickup_area.body_exited.connect(_on_pickup_area_body_exited)
	terminal_area.body_entered.connect(_on_terminal_area_body_entered)
	terminal_area.body_exited.connect(_on_terminal_area_body_exited)
	controls_label.text = _controls_text()
	_update_hud()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(ProtoExampleControls.RESTART):
		reset_demo()
	elif event.is_action_pressed(ProtoExampleControls.INTERACT):
		interact()

func _physics_process(_delta: float) -> void:
	if reset_pending:
		return
	if player.global_position.y < -5.0:
		reset_demo()
	elif controls_label.visible and player.global_position.distance_to(start_position) > CONTROLS_HINT_DISTANCE:
		controls_label.hide()

func interact() -> void:
	if delivery_state == DeliveryState.AT_SOURCE and cell_nearby:
		pick_up_cell()
	elif delivery_state == DeliveryState.CARRIED and terminal_nearby:
		deliver_cell()

func pick_up_cell() -> void:
	if delivery_state != DeliveryState.AT_SOURCE:
		return
	delivery_state = DeliveryState.CARRIED
	cell_nearby = false
	pickup_area.set_deferred("monitoring", false)
	power_cell.reparent(carry_socket)
	power_cell.transform = Transform3D.IDENTITY
	goal_beam.global_position = terminal_socket.global_position
	_update_hud()

func deliver_cell() -> void:
	if delivery_state != DeliveryState.CARRIED:
		return
	delivery_state = DeliveryState.DELIVERED
	terminal_nearby = false
	power_cell.reparent(terminal_socket)
	power_cell.transform = Transform3D.IDENTITY
	inactive_terminal.visible = false
	active_terminal.visible = true
	goal_beam.hide()
	_update_hud()

func reset_demo() -> void:
	if reset_pending:
		return
	reset_pending = true
	get_tree().reload_current_scene()

func _on_pickup_area_body_entered(body: Node3D) -> void:
	if body == player and delivery_state == DeliveryState.AT_SOURCE:
		cell_nearby = true
		_update_hud()

func _on_pickup_area_body_exited(body: Node3D) -> void:
	if body == player:
		cell_nearby = false
		_update_hud()

func _on_terminal_area_body_entered(body: Node3D) -> void:
	if body == player:
		terminal_nearby = true
		_update_hud()

func _on_terminal_area_body_exited(body: Node3D) -> void:
	if body == player:
		terminal_nearby = false
		_update_hud()

func _update_hud() -> void:
	var objective := "Fetch the glowing cell from the top deck."
	var prompt := ""
	var interact_label := ProtoExampleControls.get_action_label(ProtoExampleControls.INTERACT)
	match delivery_state:
		DeliveryState.AT_SOURCE:
			if cell_nearby:
				prompt = "%s: Pick up power cell" % interact_label
		DeliveryState.CARRIED:
			objective = "Take the cell down to the relay terminal."
			if terminal_nearby:
				prompt = "%s: Insert power cell" % interact_label
		DeliveryState.DELIVERED:
			objective = "Relay restored!"
			prompt = "%s: Play again" % ProtoExampleControls.get_action_label(ProtoExampleControls.RESTART)
	hud_label.text = objective if prompt.is_empty() else objective + "\n" + prompt

## One line, so it names only the first binding of each action.
func _controls_text() -> String:
	return "Move %s %s %s %s   Jump %s   Restart %s   Free mouse %s" % [
		ProtoExampleControls.MOVE_FORWARD,
		ProtoExampleControls.MOVE_LEFT,
		ProtoExampleControls.MOVE_BACK,
		ProtoExampleControls.MOVE_RIGHT,
		ProtoExampleControls.JUMP,
		ProtoExampleControls.RESTART,
		ProtoExampleControls.RELEASE_CURSOR,
	].map(func(action: StringName) -> String: return ProtoExampleControls.get_action_label(action).get_slice(" / ", 0))
