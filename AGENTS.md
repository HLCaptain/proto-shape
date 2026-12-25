# AGENTS.md

ProtoShape is a Godot 4.7 editor plugin in GDScript for fast 3D blockouts: `ProtoRamp`, the path-based `ProtoWall`, and reusable editor gizmos for custom nodes.

Users install only `addons/proto_shape/`. Everything it needs must be in that folder and be referenced as `res://addons/proto_shape/...`.

## Where things live

- `addons/proto_shape/proto_shape.gd`: the plugin; registers node types and forwards viewport input
- `addons/proto_shape/proto_ramp/`, `proto_wall/`: one folder per shape with its script, gizmo provider, README and examples
- `addons/proto_shape/proto_gizmo/`: gizmo plugin, projection math, shared provider base and example shapes
- `addons/proto_shape/proto_gizmo_wrapper/`: signal bridge for nodes without their own provider
- `addons/proto_shape/examples/power_cell_delivery/`: playable map, the project's main scene
- `addons/proto_shape/examples/shared/`: light, floor, materials and sign that every example scene uses; keep new examples on it
- `tests/`: regression checks and their runner
- `.claude/skills/release/`: how to release, both store listings and the ZIP scripts; not shipped
- `Changelog.md`: the only list of changes; the store and GitHub releases reuse it

`.gitignore` ignores everything it does not list, so check that a new file outside `addons/proto_shape/`, `tests/` and `.claude/skills/` is tracked. Commit the `.uid` file of every new script.

## Verify

Run `bash tests/run.sh`. It needs Godot 4.7.2 as `godot`, plus `rsync` and `rg`, and works on a copy, so your checkout stays clean. It covers ramp and wall geometry, saving and reloading, duplicating, gizmo drags with undo and cancel, plugin loading, real mouse input in the editor viewport, navigation source geometry, and every example scene.

A test can print `PASS` and exit 0 although a script failed to compile. `PASS` together with a `SCRIPT ERROR` or `ERROR:` line is a failure. The runner checks this; when you run one test yourself, read its log. Run it in a copy, because Godot writes files into the project; the runner prints the path of the copy it made:

```sh
godot --headless --path <copy> --fixed-fps 60 --quit-after 10000 --script res://tests/test_proto_wall.gd
# tests that have a .tscn run inside the editor
godot --headless --path <copy> --editor --quit-after 600 res://tests/test_proto_plugin.tscn -- --proto-shape-tests
```

A bug fix gets a check that fails without the fix, in the existing `tests/test_*.gd` of that area.

When a change affects gizmos, the inspector or plugin loading in a way those tests do not cover, also validate in the Godot editor: enable the plugin, add the node from the Add Child Node menu, drag its handles with and without Ctrl snapping, undo and redo, then save and reload the scene. If you cannot do that, tell the user what still needs a manual check.

## Rules

- Give every export its real default as initial value. The engine uses it to decide what a scene stores and as the revert value; without it, a user's `false` or `0` is lost on reload.
- Property names, defaults, enum values and signals are public. Scenes saved with a released version must keep loading.
- Generated children have no owner and keep a readable name prefix: use `add_child(child, true)` when there are several. `duplicate()` copies them, so the copy must find them by that name again.
- Nothing editor-only reaches a running scene. Scripts that load in games do not name `Editor*` classes, load gizmo code behind `Engine.is_editor_hint()`, and add no helper nodes for picking.
- Each drag is one undo step, and none when nothing changed. A drag ends on release and is cancelled when its node leaves the tree, which restores the start value. `proto_gizmo_provider.gd` does this; extend it instead of repeating it.
- Use tabs and static typing.

For a new shape, follow `addons/proto_shape/SHAPE_DEVELOPMENT.md`. When behavior that users see changes, update the README next to the code.
