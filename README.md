# ProtoShape - Ramps, Shapes and Gizmos

<img src="addons/proto_shape/icons/proto-shape-icon.png" style="height: 25%; width: 25%; margin: 0 auto; display: block">

ProtoShape is a Godot editor plugin for fast 3D blockouts. It provides dynamic CSG ramps, staircases, path-driven walls and rails, plus reusable gizmo tooling for custom nodes.

[Feature Showcase](https://youtube.com/playlist?list=PL1C7-40JVAoKh9hsaS_wFPziyKAF1DTJ2&si=0ItpHT7-StKODXbC)

## Installation

ProtoShape 1.2.0 requires Godot 4.7 or later and is validated with Godot 4.7.2.

Install ProtoShape from the [Asset Store](https://store.godotengine.org/asset/illyan/protoshape/) inside Godot or download the latest package from the [releases page](https://github.com/HLCaptain/proto-shape/releases/latest).

To upgrade from 1.1, first read the [upgrade notes](addons/proto_shape/README.md#upgrading-to-120).

Open the project once and wait for Godot's initial asset import to finish. Then enable the plugin from `Project` -> `Project Settings` -> `Plugins` -> `ProtoShape`.

## Usage

Add these shapes to your scene by searching for them in the `Add Child Node` menu.

### [ProtoRamp](addons/proto_shape/proto_ramp/README.md)

![A ramp and stairs reshaped by dragging handles: freely, with Ctrl and with Ctrl + Shift](https://github.com/user-attachments/assets/24760887-374c-4918-821d-6e1962eb54b0)

Ramp/staircase with adjustable height, width and depth. Adjust step count and other parameters with the Inspector or custom gizmos. Supports collision and navigation-mesh workflows.

https://github.com/HLCaptain/proto-shape/assets/22623259/730a527c-d6ba-4eaa-93b6-dbcbbd8aba52

> [!TIP]
> `ProtoRamp` supports [undo/redo](addons/proto_shape/README.md#undoredo-support) and [grid snapping](addons/proto_shape/proto_ramp/README.md#grid-snapping).

#### Grid snapping and fill

ProtoRamp features standard (1.0 unit) and fine (0.1 unit) grid snapping, besides making the ramp hollow to create an underpass.

https://github.com/user-attachments/assets/abb87cb9-2757-455d-8a05-6a6886eaed40

### [ProtoWall](addons/proto_shape/proto_wall/README.md)

![A rail and a low wall reshaped by dragging handles: freely, with Ctrl and with Ctrl + Shift](https://github.com/user-attachments/assets/b6f0d6b6-2224-420a-a189-39111e027283)

Path-based solid walls and rails for fast level blockouts. Use it for straight or curved walls, low cover, guardrails, fences, balcony rails, ramp-side rails, and variable-elevation paths with selectable orientation and interpolation.

Rail posts automatically fit slopes and bend through corners, including upright posts in Fixed Up mode.

> [!TIP]
> `ProtoWall` extends `Path3D`, so you can shape walls and rails with Godot's native curve tools and adjust wall dimensions with ProtoShape gizmos.

### [ProtoGizmoWrapper](addons/proto_shape/proto_gizmo_wrapper/README.md)

![A box, a beam and a cylinder reshaped by dragging handles: freely, with Ctrl and with Ctrl + Shift](https://github.com/user-attachments/assets/5a105c23-09ff-4de1-b320-d22d6e4f8d47)

Nest your custom nodes under the `ProtoGizmoWrapper` and start adding custom gizmo functionality with a few lines of code. Embrace the power of dragging your cursor on the screen, with all the complex 3D math handled for you with [ProtoGizmoUtils](addons/proto_shape/proto_gizmo/README.md#protogizmoutils).

Supports only `Node3D` nodes for now! Read the [documentation](addons/proto_shape/proto_gizmo_wrapper/README.md) to get to know gizmos and how to make your custom nodes compatible.

## Playable example

Open [Power Cell Delivery](addons/proto_shape/examples/power_cell_delivery/power_cell_delivery.tscn) for an editable prototype map built from varied `ProtoRamp` and `ProtoWall` configurations. Retrieve the power cell and deliver it to the relay terminal. This is a hands-on addon example, not a standalone game.

![Power Cell Delivery](addons/proto_shape/examples/power_cell_delivery/assets/power_cell_delivery_thumbnail.png)

## Contributing

Feel free to open an issue for any bugs or feature requests. See more in [CONTRIBUTING.md](CONTRIBUTING.md).

The library is written in `GDScript` and (mostly) follows the [GDScript style guide](https://docs.godotengine.org/en/stable/tutorials/scripting/gdscript/gdscript_styleguide.html).

When adding new shapes, follow the [Shape Development Guide](addons/proto_shape/SHAPE_DEVELOPMENT.md).

## License

[MIT](LICENSE)
