# Shape Development Guide

How to add a ProtoShape node. A shape should let a level designer block out a map faster than with raw CSG nodes, and stay simple enough to adjust in the editor.

## Files

A shape named `ProtoPillar` lives in `addons/proto_shape/proto_pillar/`:

```text
proto_pillar.gd            shape: properties, generated CSG, runs in games too
proto_pillar_gizmos.gd     gizmo provider, loaded only in the editor
README.md                  use case, gizmo handles, limitations
icons/proto-pillar-icon.png
examples/proto_pillar_example.tscn
```

Register the node in `_enter_tree()` and `_exit_tree()` of [proto_shape.gd](proto_shape.gd). Commit the `.uid` file that Godot writes next to each script. Shared icons live in `addons/proto_shape/icons/`.

## Shape script

```gdscript
@tool
extends Node3D

signal height_changed

@export_range(0.001, 100.0, 0.001, "or_greater") var height: float = 1.0:
	set(value):
		height = maxf(0.001, value)
		refresh_shape()
		height_changed.emit()
		update_gizmos()

var generated_box: CSGBox3D = null
var gizmos = null

func get_proto_gizmo_provider() -> Variant:
	return gizmos

func get_proto_gizmo_selection_nodes() -> Array:
	return [generated_box]

func refresh_shape() -> void:
	if not is_inside_tree():
		return
	if generated_box == null:
		# duplicate() copies the generated child, but not this variable.
		generated_box = get_node_or_null("GeneratedPillar")
	if generated_box == null:
		generated_box = CSGBox3D.new()
		generated_box.name = "GeneratedPillar"
		add_child(generated_box)
	generated_box.size = Vector3(1.0, height, 1.0)
	generated_box.position.y = height / 2.0

func _enter_tree() -> void:
	refresh_shape()
	if Engine.is_editor_hint():
		gizmos = load("res://addons/proto_shape/proto_pillar/proto_pillar_gizmos.gd").new()
		gizmos.attach_shape(self)

func _exit_tree() -> void:
	if gizmos != null:
		gizmos.remove_shape()
```

- **Defaults.** Give every export its real default as initial value. Godot leaves a value out of the scene file when it equals the script default, and the Inspector's revert arrow uses the same default. An export without an initial value has the default `0` or `false`, so a user's `0` or `false` is lost on reload.
- **Generated children.** Leave `owner` unset, so they are not saved with the scene. `duplicate()` still copies them, so find the copies by name. A shape with several generated children gives them one name prefix, adds them with `add_child(child, true)` and removes every child with that prefix before rebuilding. Without `true`, Godot renames the second child to `@CSGMesh3D@2` and the prefix is gone. See `_clear_generated_shapes()` in [proto_wall.gd](proto_wall/proto_wall.gd).
- **Running games.** Do not name editor classes such as `EditorNode3DGizmo` or `EditorUndoRedoManager` in the shape script: export templates do not have them. Load the provider by path behind `Engine.is_editor_hint()`. Do not add helper nodes for picking: they end up in navigation baking.

## Gizmo provider

Extend [proto_gizmo_provider.gd](proto_gizmo/proto_gizmo_provider.gd). It draws the handles and arrows and takes care of dragging, snapping, cancelling and one undo step per drag. The provider declares which property each handle edits, where the handle is and how a pointer position becomes a value:

```gdscript
extends "res://addons/proto_shape/proto_gizmo/proto_gizmo_provider.gd"

const HANDLE_HEIGHT := 1

func _init() -> void:
	action_name = "Edit pillar"
	properties = {HANDLE_HEIGHT: &"height"}

func _get_handle_position(_handle_id: int) -> Vector3:
	return Vector3(0, shape.height, 0)

func _get_drag_axis(_handle_id: int) -> Vector3:
	return Vector3.UP

func _get_dragged_value(handle_id: int, camera: Camera3D, screen_pos: Vector2) -> Variant:
	var axis := _get_drag_axis(handle_id)
	var offset: Variant = gizmo_utils.get_handle_offset(camera, screen_pos, _get_handle_position(handle_id), axis, shape)
	return null if offset == null else offset.dot(axis)
```

- Handle IDs start at 1; the base uses 0 for "no drag".
- Return `null` when the pointer cannot be projected. The drag then keeps its last valid value.
- Override `_get_visible_handle_ids()` to hide handles and `_get_visual_size()` to scale the arrows.
- Call `remove_shape()` first in `_exit_tree()`. It cancels a drag that is still open and restores the start value.

[ProtoGizmo](proto_gizmo/README.md) describes the full provider contract, for shapes the base does not fit. The [examples](proto_gizmo/examples/README.md) show several handles, changing axes and wrapped children.

## Public API

Property names, defaults, ranges, enum values, signals, anchors and the result of loading an older scene are public once a version is released. Keep them working.

## Documentation

Link the shape README from the root `README.md` and `addons/proto_shape/README.md`. Describe properties in `##` comments, which Godot shows in the Inspector, and use the README for what they cannot say. The example scene shows the default shape, a changed one, and collision or navigation if the shape supports it.

## Verification

Add `tests/test_proto_pillar.gd` and run the whole suite from the repository root:

```sh
bash tests/run.sh
```

It works on a copy of the project and picks up every `tests/test_*.gd` and every example scene. Cover saving and reloading with `0` and `false` values, duplicating the node, and removing it during a drag. `tests/README.md` in the repository explains runtime and editor tests.

Check in the editor what the tests do not cover: add the shape from the Add Child Node menu, drag every handle with and without <kbd>Ctrl</kbd> and <kbd>Ctrl</kbd> + <kbd>Shift</kbd>, undo and redo, and click the shape to select it.
