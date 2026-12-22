# AGENTS.md

Guidance for AI agents making changes in this repository.

## Project Summary

ProtoShape is a Godot 4.7 editor plugin for fast 3D prototyping. It adds the CSG-based `ProtoRamp` and path-driven `ProtoWall` shapes, reusable editor gizmo tooling through `ProtoGizmo`, `ProtoGizmoUtils`, and `ProtoGizmoWrapper`, and editable example scenes such as Power Cell Delivery.

The addon lives under `addons/proto_shape/`. Keep plugin resources, preloads, icons, scenes, and `plugin.cfg` paths compatible with Godot's `res://addons/proto_shape/...` layout.

## Change Principles

- Prefer small, focused changes that preserve existing editor behavior.
- Follow Godot's GDScript style guide and the local style: tabs for indentation, static typing where practical, and typed signals/properties unless editor-only types would break packaged games.
- Treat inspector-facing properties, signals, defaults, and `_property_can_revert` / `_property_get_revert` behavior as public API.
- Keep runtime-safe shape logic separate from editor-only gizmo/plugin logic. Use `Engine.is_editor_hint()` and dynamic typing around `EditorNode3DGizmo`, `EditorNode3DGizmoPlugin`, and related editor classes when needed to avoid export/package issues.
- Preserve gizmo workflows: handle dragging should update the node, redraw gizmos, support grid snapping, and use `EditorUndoRedoManager` for committed editor changes.
- Avoid adding broad abstractions unless a feature clearly needs reuse across multiple shapes or gizmos.

## Documentation

- Follow `addons/proto_shape/SHAPE_DEVELOPMENT.md` when adding new shapes or larger shape features.
- Update `README.md` and the relevant `addons/proto_shape/**/README.md` when adding larger features, shapes, gizmos, or user-visible behavior.
- Keep feature docs understandable but not excessive, and link related files or docs when useful.
- Put diagrams, sketches, videos, or screenshots in an appropriate local `assets` folder only when they clarify the feature.

## Verification

Run `bash tests/run.sh` with Godot 4.7.2 to validate an isolated copy of the project. Runtime tests use SceneTree scripts; editor tests use ordinary `@tool` scenes with `-- --proto-shape-tests`. Require completion markers and clean error output as well as successful exit status. For individual checks, use a fresh import and bounded `--editor --quit-after 120` startup rather than treating an immediate editor exit as sufficient verification.

When a change affects gizmos, the inspector or plugin loading in a way those tests do not cover, also validate in the Godot editor: enable the `ProtoShape` plugin, add affected nodes from the Add Child Node menu, check for script errors, drag gizmo handles, test grid snapping and undo/redo, save/reload affected scenes, and confirm exported/runtime scenes do not depend on editor-only classes. If manual editor regression checks are necessary but cannot be run, clearly tell the user what still needs manual validation.
