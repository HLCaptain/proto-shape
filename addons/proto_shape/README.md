# ProtoShape - Ramps, Shapes and Gizmos

ProtoShape provides dynamic CSG shapes and reusable editor gizmo tooling for Godot 4.7 or later.

## Shapes

- [ProtoRamp](proto_ramp/README.md)
- [ProtoWall](proto_wall/README.md)

## Gizmos

The gizmo for `ProtoRamp` supports editing these properties in the 3D viewport:

- Width
- Height
- Depth
- Fill

It utilizes `ProtoGizmoUtils` for advanced 3D math calculations and plane projections to get the desired handle drag offset and set the properties accordingly.

The gizmo for `ProtoWall` supports editing these properties in the 3D viewport:

- Height
- Thickness
- Lower rail height for rail-style walls
- Post width for rail-style walls with posts

`ProtoWall` is a `Path3D`-based shape, so the wall or rail path is edited with Godot's native path tools while ProtoShape gizmos handle wall dimensions. Its `path_orientation` can tilt geometry with sloped paths or keep wall height upright, `path_interpolation` controls how the shared rail/post sample path is generated, and `Curve3D` point tilt is applied in path-perpendicular mode. Corner-based interpolation modes keep straight spans light while adaptively smoothing corners.

Rail posts fit the same generated surface across their full width, so their caps follow slopes and their footprint bends through corners without changing the rail geometry.

`ProtoGizmo` is a reusable `EditorNode3DGizmoPlugin`. Custom `Node3D` shapes can expose a provider through `get_proto_gizmo_provider()` or use `ProtoGizmoWrapper` as a signal bridge for child nodes. Providers can combine point handles with hoverable arrow-body drag targets.

See [ProtoGizmo examples](proto_gizmo/examples/README.md) for custom shapes using provider-based gizmos, dynamic handle axes, and wrapper signals.

See [Shape Development Guide](SHAPE_DEVELOPMENT.md) for how to add a new shape.

### Undo/Redo support

[ProtoRampGizmos](proto_ramp/proto_ramp_gizmos.gd) supports scene-wide undo/redo functionality. It uses the `EditorUndoRedoManager` to set up ramp properties, so the editor takes gizmo-based modifications into account! Editor now warns you to save on exit if you have unsaved changes made with the gizmos.

### [ProtoGizmoWrapper](proto_gizmo_wrapper/README.md)

`ProtoGizmoWrapper` is an advanced wrapper for creating gizmo functionality for custom 3D nodes. It exposes signals to implement custom gizmos for your nodes to *redraw*, *update*, and *commit* property changes.

The gizmo is an `EditorNode3DGizmoPlugin` and is visible when a node with a gizmo provider or a child of `ProtoGizmoWrapper` is selected. Selection highlights the mesh with a transparent blue color and shows handles and solid arrows, which you can drag to adjust the shape.

https://github.com/HLCaptain/proto-shape/assets/22623259/1db3f18d-4d90-400f-9d33-7b03d44f62c7

## Upgrading to 1.2.0

- Delete the old `addons/proto_shape` folder before you install 1.2.0. Files moved, and the old copies would stay in your project.
- A `ProtoRamp` saved with a `height` or `depth` of zero or less now loads at the minimum size. Godot prints a warning with the node name and the old value. Give such ramps a positive size in 1.1.6 first, and rotate them or change their anchor instead.
- Custom gizmos under a `ProtoGizmoWrapper` need the [new signal arguments](proto_gizmo_wrapper/README.md#upgrading-to-120).

## Playable example

Open [Power Cell Delivery](examples/power_cell_delivery/power_cell_delivery.tscn) for an editable prototype map that combines varied `ProtoRamp` and `ProtoWall` configurations with a short power-cell delivery objective. It demonstrates the addon; it is not a standalone game.

![Power Cell Delivery](examples/power_cell_delivery/assets/power_cell_delivery_thumbnail.png)

## License

[MIT](LICENSE)
