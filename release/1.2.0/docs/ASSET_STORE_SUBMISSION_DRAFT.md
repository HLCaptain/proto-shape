# Godot Asset Store submission: ProtoShape 1.2.0

Everything the store asks for, in the order of its pages. Copy each block as it is.

The owner cancelled the upload on 2026-09-13 and asked to prepare it again on 2026-12-23. Nothing has been uploaded. Signing in, accepting the terms, uploading and submitting are the owner's steps.

## Which store

Use the new [Asset Store](https://store.godotengine.org/). It is what the Godot 4.7 editor shows ([announcement](https://godotengine.org/article/introducing-the-godot-asset-store/)), and assets did not move there by themselves ([docs](https://docs.godotengine.org/en/latest/community/asset_store/what_is_asset_store.html)).

The old Asset Library still takes submissions, but Godot calls it deprecated and plans to make it read-only. ProtoShape 1.1.6 is listed there for Godot 4.5 as [asset 2237](https://godotengine.org/asset-library/asset/2237). Leave that entry at 1.1.6: older editors read it, and 1.2.0 needs Godot 4.7.

## Rules checked on 2026-12-23

| Rule | Source | ProtoShape |
| --- | --- | --- |
| Works in the stated Godot version | [Guidelines](https://store.godotengine.org/guidelines/) | Tested on 4.8; **4.7.2 still to run** on the final commit |
| Files in `addons/asset_name/` | Guidelines | `addons/proto_shape/` only |
| License text with year and holder in the download, same as in the listing | Guidelines | MIT, in the ZIP |
| English name, summary and description; not only a link | Guidelines | Below |
| 16:9 thumbnail | Guidelines | `dist/store-thumbnail.png` |
| Images at least 1280x720 | [Store team, issue 341](https://github.com/godotengine/godot-asset-store-tracker/issues/341#issuecomment-7160883814) | 1920x1080 |
| 1 to 10 tags, none of them the asset's name | Guidelines, [changelog](https://store.godotengine.org/changelog/) of 2026-09-23 and 2026-10-19 | 6 tags, all in use on the store |
| Summary of at most 500 characters | [Docs](https://docs.godotengine.org/en/latest/community/asset_store/submitting_to_asset_store.html), picture of the Settings page | Below |
| AI use must be disclosed | Docs, [help page](https://store.godotengine.org/help/) | Below |
| At most 1 GB per version | Docs, help page | About 4.5 MB |
| No `.git*`, `.github` or system files in the ZIP (recommended) | Guidelines | `release/build_zip.sh` checks it |
| Documentation pictures not imported by Godot (recommended) | Docs | `.gdignore` in the two `assets/` folders |

The pages behind the sign-in could not be opened. If a field differs there, the store is right and this sheet is not.

## Files to upload

```sh
bash release/build_zip.sh             # makes both files in dist/, from HEAD
bash release/check_zip.sh dist/proto-shape-1.2.0.zip
```

Build them from the merged commit that gets the `1.2.0` tag. `build_zip.sh` prints the commit, size and SHA-256.

- `dist/proto-shape-1.2.0.zip`
- `dist/store-thumbnail.png`: the owner's Power Cell Delivery picture with its sides cropped to 16:9. The original in the addon is unchanged.

## 1. Upload Asset page

- **Publisher:** the existing one, [`illyan`](https://store.godotengine.org/publisher/illyan/), shown as "Balázs Püspök-Kiss"
- **Asset Name:**

```text
ProtoShape - Ramps, Shapes and Gizmos
```

- **Asset URL** (can't be changed later):

```text
proto-shape
```

## 2. Settings tab

**Asset Summary**

```text
Block out 3D levels quickly with ramps, staircases, walls and rails that you reshape by dragging handles in the viewport. Includes grid snapping, collision, undo and redo, reusable gizmos for your own nodes, and a playable example map.
```

**Detailed Description** (Markdown)

```markdown
ProtoShape is an editor plugin for building and reshaping 3D blockouts. Add a shape from the Add Child Node menu, then drag its handles in the viewport.

## Shapes

- **ProtoRamp** makes ramps and staircases. Change the width, height, depth, step count and fill. It works with collision and navigation meshes.
- **ProtoWall** makes walls and rails along a path. Edit the path with Godot's own Path3D tools: straight, curved, sloped or changing in height. Rail posts follow slopes and corners.

Dragging supports undo and redo. Hold Ctrl to snap to the grid.

## Gizmos for your own nodes

- **ProtoGizmo** adds point handles and draggable arrows to your own Node3D scripts.
- **ProtoGizmoWrapper** does the same for child nodes through signals.

Three small example shapes show how to use them.

## Playable example

Power Cell Delivery is a small map built from ProtoRamp and ProtoWall. Take the power cell to the relay terminal, then open the scene and change it. It is an example, not a full game.

## Installation

1. Install the addon and wait until Godot has imported it.
2. Enable ProtoShape under **Project > Project Settings > Plugins**.

Upgrading from 1.1? Delete the old `addons/proto_shape` folder first and read the [upgrade notes](https://github.com/HLCaptain/proto-shape/blob/master/addons/proto_shape/README.md#upgrading-to-120).

## Current limits

- ProtoWall meshes have no UVs or tangents. Plain colors work, and triplanar materials may work; textures that need UVs do not.
- The ProtoRamp navigation example ships without a baked navigation mesh. Bake it in the editor to try it.
```

**Tags**

```text
3D, Level Design, Prototyping, Blockout, Editor, GDScript
```

- **Asset type:** Addon
- **License:** MIT
- **Source code:** `https://github.com/HLCaptain/proto-shape`
- **Documentation URL:** `https://github.com/HLCaptain/proto-shape/blob/master/addons/proto_shape/README.md`
- **Uses AI:** yes. The owner confirms that this text is true and complete:

```text
Generative AI coding assistants were used for version 1.2.0 to write, refactor and review code, tests, example scenes and documentation, including this store text.
```

## 3. Media tab

- **Thumbnail:** `dist/store-thumbnail.png`
- **Screenshots, featured image, video:** optional, none prepared

## 4. Versions tab

- **File:** `dist/proto-shape-1.2.0.zip`
- **Version name:** `1.2.0`
- **Minimum Godot version:** `4.7`
- **Maximum Godot version:** leave empty
- **Stable:** yes, once the tests pass on Godot 4.7.2
- **Changelog:**

```markdown
Needs Godot 4.7 or later.

**New**

- ProtoWall: walls and rails along a path, with posts that follow slopes and corners.
- Arrows you can drag directly in the viewport, with snapping, cancel, undo and redo.
- Power Cell Delivery, a playable example map, and three example shapes with their own gizmos.

**Better**

- ProtoRamp keeps its step and staircase settings when you change type, undo, duplicate or reload.
- Editor snapping no longer changes your project's input map.

**Upgrading from 1.1**

- Delete the old `addons/proto_shape` folder before you install 1.2.0. Files moved, and the old copies would stay in your project.
- A ProtoRamp saved with a height or depth of zero or less now loads at the minimum size, with a warning. Give such ramps a positive size in 1.1.6 first, and rotate them or change their anchor instead.
- Custom gizmos: ProtoGizmoWrapper signals now pass `plugin` as the second argument, and projections can return `null`.
- Icons moved from `addons/proto_shape/icon/` to `icons/` folders. Update scenes or scripts that use them directly.
```

The store removed the "additional information" field on 2026-12-16.

## 5. Pricing tab

- **Donation link** (owner's choice; both are in `.github/FUNDING.yml`): `https://ko-fi.com/illyan` or `https://github.com/sponsors/HLCaptain`
- **Reviews:** on, unless the owner prefers otherwise

## 6. Overview tab

Press **Submit**. The store reviews the asset and reports the result; a rejection comes with the reason, and the asset can be submitted again.
