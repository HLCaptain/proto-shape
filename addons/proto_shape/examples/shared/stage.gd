@tool
extends Node3D
## Shared example stage: sky, sun and an endless floor with a metre grid.
## The script only adjusts what a scene file cannot store per renderer.

## The Compatibility renderer adds a light with shadows in sRGB space, which
## makes the same energy look far brighter than in Forward+.
const COMPATIBILITY_SUN_ENERGY := 0.18
## Sharp enough for the shadow of a thin rail 40 m away.
const SHADOW_MAP_SIZE := 8192

@onready var _sun: DirectionalLight3D = $Sun
@onready var _scene_energy := _sun.light_energy

func _ready() -> void:
	_match_renderer()
	if not Engine.is_editor_hint():
		_raise_quality()

func _notification(what: int) -> void:
	# The editor must store the energy of the scene file, not the adjusted one.
	if what == NOTIFICATION_EDITOR_PRE_SAVE:
		_sun.light_energy = _scene_energy
	elif what == NOTIFICATION_EDITOR_POST_SAVE:
		_match_renderer()

func _match_renderer() -> void:
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		_sun.light_energy = COMPATIBILITY_SUN_ENERGY

# A project that only has the addon runs without antialiasing and with coarse
# shadows. Thin rails and stair edges need better ones. A project that already
# asks for more keeps its own settings.
func _raise_quality() -> void:
	var viewport := get_viewport()
	if viewport.msaa_3d == Viewport.MSAA_DISABLED:
		viewport.msaa_3d = Viewport.MSAA_4X
	var shadows := "rendering/lights_and_shadows/directional_shadow/"
	if int(ProjectSettings.get_setting_with_override(shadows + "size")) < SHADOW_MAP_SIZE:
		RenderingServer.directional_shadow_atlas_set_size(SHADOW_MAP_SIZE, true)
	if int(ProjectSettings.get_setting_with_override(shadows + "soft_shadow_filter_quality")) < RenderingServer.SHADOW_QUALITY_SOFT_HIGH:
		RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH)
