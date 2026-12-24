# Changelog

## 1.2.0 (unreleased)

Needs Godot 4.7 or later.

### New

- **ProtoWall:** walls and rails along a path, straight, curved or sloped, with posts that follow slopes and corners ([#11](https://github.com/HLCaptain/proto-shape/issues/11)).
- Arrows you can drag directly in the viewport, with snapping, cancel, undo and redo.
- Power Cell Delivery, a playable example map: steps, ramps, curved walls, and walls and rails that climb a bend. Smaller scenes show every wall, rail and step option, and three example shapes have their own gizmos.

### Better

- ProtoRamp keeps its step and staircase settings when you change type, undo, duplicate or reload.
- Editor snapping no longer changes your project's input map.
- New ProtoShape icon: the same gears and arms, simpler and readable at small sizes.

### Upgrading from 1.1

- Delete the old `addons/proto_shape` folder before you install 1.2.0. Files moved, and the old copies would stay in your project.
- A `ProtoRamp` saved with a height or depth of zero or less now loads at the minimum size, with a warning. Give such ramps a positive size in 1.1.6 first, and rotate them or change their anchor instead.
- Custom gizmos: projections can return `null`, and `begin_arrow_drag()` returns whether the drag started.
- `ProtoGizmoWrapper`: `set_handle_for_child_signal` and `commit_handle` now pass `plugin` as the second argument. Older signatures are not adapted.
- Icons moved from `addons/proto_shape/icon/` to `addons/proto_shape/icons/` and the shapes' own `icons/` folders. Update scenes or scripts that use them directly.

### Known limits

- ProtoWall meshes have no UVs or tangents. Plain colors work, and triplanar materials may work; textures that need UVs do not.
- The ProtoRamp example ships without a baked navigation mesh. Bake it in the editor to try it.
