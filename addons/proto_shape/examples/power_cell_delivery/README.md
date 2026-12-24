# Power Cell Delivery

A small playable map built with ProtoShape. Climb to the top deck, take the glowing cell, and bring it down to the relay terminal in the round basin. A thin beam of light marks the next goal. You never need to jump.

## Zones

A sign in each zone names what it shows.

| Zone | What it shows |
| --- | --- |
| `RelayYard` | A closed `ProtoWall` curve as a basin, and a rail without posts as a pipe. This is the goal. |
| `Seats` | Staircases with the same height and depth: 5 steps make seats, 10 steps make an aisle. Two sloped `ProtoWall` kerbs separate them. |
| `Plaza` | Wide steps with a ramp beside them. |
| `Skyline` | One step size with 4, 8 or 12 steps. The tallest flight is a shortcut to the deck. A three-rail fence guards the edge. |
| `Switchback` | Two flights with a landing. The handrails slope and turn with them. |
| `CellOverlook` | A Bezier wall around the cell, and low walls along the deck edge. |
| `HillRoad` | An Arc Line rail that climbs around the bend, and a wall that leans because its points have tilt. The wall has one height; its path sinks into the road, so it gets lower towards the rail. |
| `CoverYard` | Low cover, straight and bent. |

Colours show the type: orange for `ProtoRamp`, near white for solid walls, blue-green for rails, grey-brown for plain CSG blocks.

## Controls

- Move: <kbd>WASD</kbd>, arrow keys, D-pad, or left stick.
- Jump: <kbd>Space</kbd> or controller A.
- Interact: <kbd>E</kbd> or controller X.
- Restart or recover from a fall: <kbd>R</kbd> or controller Start.
- Release the mouse: <kbd>Esc</kbd> or controller Back.
- Capture the mouse again: left-click (`proto_shape_demo_capture_cursor`, remappable).

## Editing

The following player camera is the default gameplay view. `ThumbnailCamera` is retained for explicit screenshot capture and is not active by default.

The map is fully authored in [power_cell_delivery.tscn](power_cell_delivery.tscn). You can move, reshape, rename or delete its `ProtoRamp`, `ProtoWall` and CSG nodes; no script rebuilds the scene. The script finds `Player`, `PowerCell`, `GoalBeam`, the sockets and the HUD labels by their unique names, so keep those names or update the script.

Things to try, then play the route again:

- Change `steps` on `Seats/Aisle` or `Skyline/Flight12`.
- Widen `Plaza/PlazaRamp`.
- Move the curve points of `CellOverlook/CellWall`.
- Change the rail count or thickness of `Skyline/TerraceFence`.

The road is a `CSGPolygon3D` that follows `HillRoad/RoadPath`. If you change that path, change the curves of `InnerRail`, `OuterRail` and `LeaningWall` too.

The sky, sun, floor, signs and materials come from the [shared example folder](../shared).

Controls use named `proto_shape_demo_*` InputMap actions. Remap them in Project Settings → Input Map. When installed into another project, the shared [control helper](../proto_example_controls.gd) supplies only missing actions and preserves any mappings already defined by that project.

The controls line at the bottom of the screen disappears once you walk away from the start.

The character steps up to 0.4 m, so it walks all stairs in this map. The hill road reaches the top deck without stairs.

![Power Cell Delivery](assets/power_cell_delivery_thumbnail.png)
