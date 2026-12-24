# ProtoWall

ProtoWall is a path-based wall and rail shape for blocking out game environments. It extends `Path3D`, so the same node can create straight walls, curved walls, low cover, guardrails, fences, balcony rails, and ramp-side rails by changing the path and style.

<img src="icons/proto-wall-icon.svg" style="height: 30%; width: 30%; margin: 0 auto; display: block">

## Usage

Add `ProtoWall` from the Add Child Node menu. The default node creates a straight solid wall along a two-point `Path3D` curve.

Edit the path with Godot's normal `Path3D` curve tools. `ProtoWall` regenerates the generated CSG geometry whenever the curve changes.

## Styles

- `Solid` creates one continuous wall body: room and arena walls, low cover, parapets, curved blockers.
- `Rail` creates horizontal bars and optional posts: guardrails, balcony and ramp-side rails, fences, pipes.

## Properties

The Inspector describes every property when you hover over its name. These notes cover what it does not say:

- `curve.closed` on the `Path3D` curve makes a looped wall or rail.
- `Curve3D` point tilt rolls the wall around the path when `path_orientation` is `Path Perpendicular`.
- `rail_thickness` and `lower_rail_height` keep the values you entered. When they do not fit the current height and rail count, only the generated geometry is adjusted, so changing the height back restores the rails.
- `follow_use_bake_interval` uses `Curve3D.bake_interval` as the distance between generated samples, limited to 0.01-2.0. ProtoWall never changes the interval itself.
- `sample_simplify_angle` also limits how far the simplified path may move, turn and tilt. End points, control points and the ends of rounded corners always stay.
- `vertical_spike_aggressiveness` appears when `preserve_vertical_spikes` is on. Turn that on to keep a short, steep hill or dip sharp in the smoothing modes.

Generated meshes have positions and normals but no UVs or tangents. Use solid-color or world/triplanar materials.

### Interpolation

`path_interpolation` controls how the curve becomes wall sections:

| Mode | Result |
|---|---|
| `Baked Linear` | Even segments from Godot's baked curve. |
| `Baked Cubic` | Smoother samples between the baked points. |
| `Bezier` | Follows the in and out handles of each control point. |
| `Corner Rounded` | Straight spans with smoothly blended corners. |
| `Fillet Path` | Straight spans with circular corners. |
| `Centripetal Catmull-Rom` | One smooth curve through all control points. |
| `Arc Line` | Straight spans with horizontal arcs and an even slope through the turn, for roads and mountain rails. |
| `Parallel Transport Bezier` | Bezier with as little twist as possible in `Path Perpendicular`. |
| `Follow Curved Path3D` | Follows Godot's baked curve as closely as possible. |
| `Linear` | Straight lines between control points; ignores handles, sample spacing and simplification. |

The corner modes round a corner more than `corner_rounding` asks for when the inner wall edge would otherwise fold over itself, if the adjoining segments are long enough. Set `corner_rounding` to `0` for sharp, mitered corners. `direction_source` selects whether wall sections follow the generated segments or the tangents of the interpolation mode.

## Gizmos

`ProtoWall` uses the shared `ProtoGizmo` provider workflow. Solid 3D arrows start at each handle icon and point in the direction the handle can be dragged. Hovering an arrow highlights it, and dragging the arrow body edits the same property as the small handle icon. Select a `ProtoWall` node to edit:

- Height handle - adjusts `height`.
- Thickness handle - adjusts `thickness` according to the current `side` alignment.
- Lower rail handle - adjusts `lower_rail_height` when `style` is `Rail` and two or more rails are generated. The handle starts at the effective rendered height when the authored value is outside the current wall.
- Post width handle - adjusts the along-path `post_width` when posts are enabled.

Hold <kbd>Ctrl</kbd> for 1.0 unit snapping and <kbd>Ctrl</kbd> + <kbd>Shift</kbd> for 0.1 unit fine snapping.

## Examples

Every wall in these scenes is a normal node. Select one and change its properties or its path.

- [Solid examples](examples/proto_wall_solid_examples.tscn) - a straight, a curved and a banked wall, low cover, a closed loop, and the three `side` settings on one path line.
- [Rail examples](examples/proto_wall_rail_examples.tscn) - a guard rail, a round deck, a climbing rail that shares its curve with the wall below it, a fence, a closed pen and a kerb.
- [Mixed blockout](examples/proto_wall_mixed_blockout.tscn) - a small terrace with stairs, a ramp, rails, a parapet, a court wall and low cover.
- [Interpolation showcase](examples/proto_wall_interpolation_showcase.tscn) - all ten interpolation modes on the same curve.

In the interpolation showcase the ten walls share one curve. Edit a point or a handle on any wall to compare the modes: all ten change. The dark balls and lines mark the original control points and do not move with the curve. The top row uses only the points, the bottom row also follows the handles.

Some modes look alike on this curve, and their signs say so: `Fillet Path` matches `Corner Rounded`, and `Follow Curved Path3D` matches `Baked Cubic`. The curve has a `bake_interval` of 1 m, so that `Baked Linear` shows its flat pieces. With Godot's default of 0.2 m the baked modes look almost like `Bezier`. `Parallel Transport Bezier` takes the same path as `Bezier`, but the wall leans where the path climbs through a turn.

In the mixed blockout, the stairs and the ramp hang from the terrace by their top anchor, so their top edge stays in place when you change the steps or the size. The rails are separate nodes: move the lower points of their curves to match.

Try [Power Cell Delivery](../examples/power_cell_delivery/README.md) to reshape walls and rails in a playable blockout.

## Posts

Posts are cut from the same sweep as the rails, so their caps follow slopes and their footprint bends through corners. Changing post settings does not alter the curve or the rails. Posts at an open end keep their full width, and posts on a closed path wrap across the seam.

Where a fitted post would turn inside out, at a vertical step or a very tight bend, ProtoWall uses a plain box instead.

![Before and after fitting posts to sloped and turning rails](assets/post_fitting.png)

## Limitations

Keep paths mostly horizontal or gently sloped. The inner edge can still fold on turns sharper than 150 degrees and on corners between very short segments.
