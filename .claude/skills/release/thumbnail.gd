extends SceneTree
## Renders the Power Cell Delivery thumbnail. SKILL.md has the command.

const SCENE := "res://addons/proto_shape/examples/power_cell_delivery/power_cell_delivery.tscn"
const SIZE := Vector2i(1920, 1080)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	# Rendered at twice the size for clean edges on thin rails.
	var viewport := SubViewport.new()
	viewport.size = SIZE * 2
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var demo: Node = load(SCENE).instantiate()
	viewport.add_child(demo)
	demo.get_node("Hud").hide()
	for sign in demo.find_children("Sign*", "Node3D"):
		sign.hide()
	demo.get_node("Player").global_position = Vector3(0.6, 1.2, 6.1)
	demo.get_node("ThumbnailCamera").make_current()
	for frame in 60:
		await process_frame
	var image := viewport.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	image.resize(SIZE.x, SIZE.y, Image.INTERPOLATE_LANCZOS)
	var error := image.save_png(OS.get_cmdline_user_args()[0])
	quit(error)
