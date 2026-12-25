@tool
extends Node3D
## Low card with a title and one short line. The origin is on the floor and the
## card faces local +Z. It grows with its text; longer text gets smaller.

const MARGIN := 0.1
const MIN_WIDTH := 0.9

@export var title: String = "Title":
	set(value):
		title = value
		_refresh()
@export var body: String = "One short line":
	set(value):
		body = value
		_refresh()
@export_range(0.9, 4.0, 0.1, "suffix:m") var max_width: float = 2.0:
	set(value):
		max_width = value
		_refresh()

@onready var _board: MeshInstance3D = $Card/Board
@onready var _title: Label3D = $Card/Title
@onready var _body: Label3D = $Card/Body

func _ready() -> void:
	_refresh()

func _refresh() -> void:
	if not is_node_ready():
		return
	var text_width := maxf(_fit(_title, title), _fit(_body, body))
	var width := maxf(text_width + MARGIN * 2.0, MIN_WIDTH)
	# The board mesh is one metre wide.
	_board.scale.x = width
	_title.position.x = MARGIN - width * 0.5
	_body.position.x = _title.position.x

## Shows the text, shrinks it when it is too wide and returns its width.
func _fit(label: Label3D, text: String) -> float:
	label.text = text
	var width := ThemeDB.fallback_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.font_size).x * label.pixel_size
	var shrink := minf(1.0, (max_width - MARGIN * 2.0) / maxf(width, 0.001))
	label.scale = Vector3.ONE * shrink
	return width * shrink
