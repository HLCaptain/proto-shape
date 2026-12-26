# Store listings

ProtoShape is listed in two places. Update both for every release, after the version tag exists. Signing in, accepting terms and every Submit need the owner's yes.

- [Asset Store](https://store.godotengine.org/): what Godot 4.7 and later show in the editor ([announcement](https://godotengine.org/article/introducing-the-godot-asset-store/)). The entry is [illyan/protoshape](https://store.godotengine.org/asset/illyan/protoshape/), submitted for its first review on 2026-12-25.
- [Asset Library, asset 2237](https://godotengine.org/asset-library/asset/2237): what older editors show. Deprecated, no closing date announced.

## Asset Store

### Rules checked on 2026-12-23

| Rule | Source | ProtoShape |
| --- | --- | --- |
| Works in the stated Godot version | [Guidelines](https://store.godotengine.org/guidelines/) | Tests and ZIP check pass on 4.7.2 and 4.8 |
| Files in `addons/asset_name/` | Guidelines | `addons/proto_shape/` only |
| License text with year and holder in the download, same as in the listing | Guidelines | MIT, in the ZIP |
| English name, summary and description; not only a link | Guidelines | Below |
| 16:9 thumbnail | Guidelines | `dist/store-thumbnail.png`, rendered by `store_thumbnail.gd` |
| Images at least 1280x720 and at most 600 KB, WebP recommended | [Store team, issue 341](https://github.com/godotengine/godot-asset-store-tracker/issues/341#issuecomment-7160883814) | 1920x1080; convert the PNG first, see the Media tab |
| 1 to 10 tags, none of them the asset's name | Guidelines, [changelog](https://store.godotengine.org/changelog/) of 2026-09-23 and 2026-10-19 | 6 tags, all in use on the store |
| Summary of at most 500 characters | [Docs](https://docs.godotengine.org/en/latest/community/asset_store/submitting_to_asset_store.html), picture of the Settings page | Below |
| AI use must be disclosed | Docs, [help page](https://store.godotengine.org/help/) | Below |
| At most 1 GB per version | Docs, help page | 2.8 MB |
| No `.git*`, `.github` or system files in the ZIP (recommended) | Guidelines | `build_zip.sh` checks it |
| Documentation pictures not imported by Godot (recommended) | Docs | `.gdignore` in the two `assets/` folders |

The texts below are proposals. The live entry has the owner's own name, summary, description, tags and AI note; keep those unless the owner asks for a change.

### 1. Upload Asset page

Done: the entry exists. For a new version, open its [management dashboard](https://store.godotengine.org/asset/illyan/protoshape/manage/) and go to the Versions tab.

- **Publisher:** the existing one, [`illyan`](https://store.godotengine.org/publisher/illyan/), shown as "Balázs Püspök-Kiss"
- **Asset Name:**

```text
ProtoShape - Ramps, Shapes and Gizmos
```

- **Asset URL** (can't be changed later):

```text
protoshape
```

### 2. Settings tab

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

Power Cell Delivery is a small map built from ProtoRamp and ProtoWall: wide steps, stairs with a landing, a curved wall and a road with a climbing rail. Take the power cell to the relay terminal, then open the scene and change it. It is an example, not a full game. Smaller scenes show the wall, rail and step options one by one.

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

### 3. Media tab

- **Thumbnail:** the logo beside a staircase and a wall, with the plugin's handles and arrows on both. [SKILL.md](SKILL.md) says how to render `dist/store-thumbnail.png`.
- **Featured image:** the picture of Power Cell Delivery, `dist/store-featured.png` from `build_zip.sh`.
- Upload both as WebP, at most 600 KB each: `magick dist/store-thumbnail.png -quality 94 dist/store-thumbnail.webp`, and the same for `store-featured`. Give a replaced picture a new file name; otherwise browsers keep showing the old one.
- **Video:** the ProtoRamp video, already set. Screenshots are optional: WebP, JPG or PNG with the limits above, GIFs are refused (tried on 2026-12-26). The three README scenes fit, as animated WebP or as stills (`SKILL.md`).

### 4. Versions tab

- **File:** `dist/proto-shape-1.2.0.zip`
- **Version name:** `1.2.0`
- **Minimum Godot version:** `4.7`
- **Maximum Godot version:** leave empty
- **Stable:** yes
- **Changelog:** the section of this version in [Changelog.md](../../../Changelog.md)

Reload the page before you upload. Two files can't share a version name and Godot version: to replace one, delete the old file first, which needs the owner's yes.

The store removed the "additional information" field on 2026-12-16.

### 5. Pricing tab

- **Donation link:** `https://ko-fi.com/hlcaptain`. There is room for one link only.
- **Reviews:** on, unless the owner prefers otherwise

### 6. Overview tab

Press **Submit**. The store reviews the asset and reports the result; a rejection comes with the reason, and the asset can be submitted again.

## Asset Library

Sign in, open [asset 2237](https://godotengine.org/asset-library/asset/2237) and choose Edit. Moderators review each edit, which can take a few days ([docs](https://docs.godotengine.org/en/stable/community/asset_library/submitting_to_assetlib.html)). The entry on 2026-12-24 was version 1.1.6 for Godot 4.5.

| Field | Value for 1.2.0 |
| --- | --- |
| Asset Name | `ProtoShape - Ramps, Shapes and Gizmos` |
| Category | 3D Tools |
| License | MIT |
| Repository host | GitHub |
| Repository URL | `https://github.com/HLCaptain/proto-shape` |
| Issues URL | `https://github.com/HLCaptain/proto-shape/issues` |
| Minimum Godot version | 4.7 |
| Asset Version | `1.2.0` |
| Download Commit | the full hash of the tag: `git rev-parse 1.2.0^{commit}` |
| Icon URL | `https://raw.githubusercontent.com/HLCaptain/proto-shape/1.2.0/addons/proto_shape/icons/proto-shape-icon.png` |

- **Description** is plain text: use the Asset Store summary, then a line with the link to the README.
- **Previews:** keep the [video](https://youtu.be/g3gGrQDIoCk). Replace both pictures with links that name the tag.
- One entry holds one version. An editor asks only for entries up to its own version ([source](https://github.com/godotengine/godot-asset-library/blob/master/src/routes/asset.php)), so with 4.7 here, Godot 4.5 and 4.6 no longer list ProtoShape. Version 1.1.6 stays available as a [GitHub release](https://github.com/HLCaptain/proto-shape/releases).
- The live entry loads its icon and pictures from `master/addons/proto_shape/icon/`. That folder moves in 1.2.0, so they break as soon as it is merged to `master`. Submit the edit soon after the merge.
