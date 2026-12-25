# ProtoGizmo Examples

These examples show how to use `ProtoGizmo` and `ProtoGizmoUtils` for custom reactive `Node3D` shapes.

Each scene has one shape on a small stage with a light and a sign. Select the shape node, not the scene root, to see its handles, then drag one. If Godot's own move and rotate gizmo covers them, switch to Select Mode (<kbd>V</kbd>). To use a shape in your own level, add a `Node3D` and attach the shape script. The scene would bring its stage along.

The wrapped volume must stay a child of a `ProtoGizmoWrapper`.

## Provider Box

Open [example_proto_box.tscn](provider_box/example_proto_box.tscn) to see the direct provider pattern. The shape exposes `get_proto_gizmo_provider()` and returns an editor-only helper that draws solid arrow guides plus width, height, and depth handles.

## Directional Beam

Open [example_directional_beam.tscn](directional_beam/example_directional_beam.tscn) to see dynamic handle axes. The length and thickness handle directions are recalculated from the current `direction_degrees` value every time the gizmo is redrawn or dragged. The dark line on the floor shows where 0 degrees points.

## Wrapped Volume

Open [example_wrapped_volume.tscn](wrapper_volume/example_wrapped_volume.tscn) to see the `ProtoGizmoWrapper` signal pattern. The child shape connects to wrapper signals instead of exposing a provider directly.

Each example supports handle dragging, hover-highlighted solid arrows that can be dragged from their bodies, grid snapping through `Ctrl`, fine snapping through `Ctrl + Shift`, and undo/redo through `EditorUndoRedoManager`.

The example shapes expose `get_proto_gizmo_selection_nodes()` so their generated CSG bodies can be clicked to select the owner node, not just the small gizmo handles.
