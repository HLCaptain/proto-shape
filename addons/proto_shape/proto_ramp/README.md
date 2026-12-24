# ProtoRamp

ProtoRamp is a dynamic ramp/staircase shape based on Godot's Constructive Solid Geometry (CSG). It is designed to be used for prototyping levels and game mechanics.

<!-- Icon (addons/proto_shape/proto_ramp/icons/proto-ramp-icon.png) -->
<img src="icons/proto-ramp-icon.png" style="height: 40%; width: 40%; margin: 0 auto; display: block">

## Usage

### Create a ProtoRamp

When adding a new child node, search for `ProtoRamp` and add it to the scene.

https://github.com/HLCaptain/proto-shape/assets/22623259/bccfb0e7-6799-4a94-82c4-84e5aa9d9563

Since `1.1.4`, ProtoRamp node is now independent from `CSGShape3D` base class for correct shape generation.

### Run the example

Open [proto_ramp_example.tscn](example/proto_ramp_example.tscn) and run the current scene. You can walk up every ramp and staircase. Running the whole project opens the shared [Power Cell Delivery](../examples/power_cell_delivery/README.md) showcase. Move with <kbd>WASD</kbd> or the arrow keys, jump with <kbd>Space</kbd>, look around with the mouse, and press <kbd>Esc</kbd> to release the cursor. Click to capture it again.

The repository exposes these namespaced demo actions, including `proto_shape_demo_capture_cursor` for recapturing the mouse, in `Project Settings` -> `Input Map`. Addon-only installs create any missing actions at runtime without replacing project-specific mappings.

The scene has five groups. Select a staircase in the editor and change its values to see what they do.

| Group | What it shows |
|---|---|
| Same size | `Staircase Dimensions`: 5, 10 and 20 steps in the same total size |
| Same step | `Step Dimensions`: 3, 6 and 9 steps of the same size, so the staircase grows |
| Ramp or stairs | a ramp and a staircase to the same landing, ready to bake a navigation mesh; the dots are only a drawing of a possible route |
| Fill | the same staircase with fill 1 (solid), 0.3 (slab) and 0 (steps only) |
| Anchor | the same staircase with a Bottom Right, Base Right and Top Right anchor; the bright dot marks the node origin, which stays in place when you change the steps |

### Use Gizmos

ProtoRamp supports custom gizmos to adjust the shape. Solid 3D arrows start at each handle icon and point in the direction the handle can be dragged. Hovering an arrow highlights it, and dragging the arrow body edits the same property as the small handle icon.

Width and generated total height and depth stay at least `0.001`. Height and depth remain authored Inspector values: in `Step Dimensions` mode they describe one step, and changing the step count does not overwrite them. If those authored values would make the complete shape smaller than `0.001`, generated geometry uses evenly sized effective steps without changing the Inspector values. Switching calculation mode or shape type converts the authored units while preserving their complete-shape equivalent.

`Calculation` and `Steps` are hidden while the node is a ramp, but their values are retained when switching types or saving and reopening the scene.

https://github.com/HLCaptain/proto-shape/assets/22623259/1db3f18d-4d90-400f-9d33-7b03d44f62c7

#### Undo/Redo

You can also undo/redo changes made with the gizmos.

### Enable collisions and bake Navigation Meshes

ProtoRamp supports navigation mesh generation. It also features a toggle to enable collisions (aqua blue if enabled).

The example scene intentionally ships with an empty `NavigationMesh`, because baked data would become stale when the generated ramp changes. Its `NavigationRegion3D` holds a ramp and a staircase that lead to the same landing, and its own ground, because baking only reads the children of the region. Open the scene and wait for the ramp's CSG geometry to finish updating, select `NavigationRegion3D`, then use **Bake NavMesh** in Godot's 3D editor. Re-bake after changing the ramp or surrounding level geometry. The playable example demonstrates collision-based movement and does not include a `NavigationAgent3D`.

![Navigation mesh on ProtoRamp](navigation_mesh_proto_ramp.png)

#### ProtoRampGizmos

Gizmo functionality is delegated to [ProtoRampGizmos](proto_ramp_gizmos.gd). It is a provider class returned by `ProtoRamp.get_proto_gizmo_provider()` and only gets instantiated in the editor. This way, the packaged game will not rely on any editor-plugin specific code.

`Engine.is_editor_hint()` is used in `ProtoRamp` itself to check if the game is running in the editor. If it is, the `ProtoRampGizmos` class is instantiated and stored as the ramp's gizmo provider.

### Adjust parameters

Modify height, width, depth, anchor position and more!

https://github.com/HLCaptain/proto-shape/assets/22623259/cee061ee-5c15-4e56-9c48-6eedb77409db

### Grid snapping

Grid snapping is supported for `ProtoRamp` since `1.1.3`! Holding down <kbd>Ctrl</kbd> enables regular snapping by 1.0 units (ramp size, not node scale unit), while holding down <kbd>Ctrl</kbd> + <kbd>Shift</kbd> enables fine snapping by 0.1 units.

### Change step counts in multiple ways

There are two ways of changing the step count:

- Fitting into `Staircase` dimensions: current width-height-depth of the staircase is respected, step dimensions will adjust.
- Using `Step` dimensions as a base: step dimensions are constant, staircase will shrink or grow to fit the steps.

Fitting in more steps:

https://github.com/HLCaptain/proto-shape/assets/22623259/f14dd269-fa6b-4ee7-a195-23d64c7cb15a

You can also use both!

https://github.com/HLCaptain/proto-shape/assets/22623259/1fdcc87e-3231-4c03-bc8f-ab0252557574
