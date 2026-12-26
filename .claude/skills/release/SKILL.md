---
name: release
description: Prepare, check and publish a ProtoShape release - version, changelog, tests, addon ZIP, tag, and the listings on the Godot Asset Store and the old Asset Library. Use when a release, a store or library update, the addon ZIP or the store texts are asked for.
---

# Release ProtoShape

This folder is the only place for release files. It keeps no record per version: results go in the pull request, changes in [Changelog.md](../../../Changelog.md).

Merging, tagging, publishing a GitHub release, uploading, accepting terms and submitting each need the owner's yes.

## 1. Prepare

- Set `version` in `addons/proto_shape/plugin.cfg` and write that version's section in `Changelog.md`: what is new, how to upgrade, known limits. The store and the GitHub release reuse this text.
- Update the READMEs and [listings.md](listings.md) where behavior, pictures or store rules changed. Read the current rules on Godot's pages; the ones in the file carry the date they were checked.
- When the look of Power Cell Delivery changed, render its thumbnail again and look at it. The README, the old Asset Library and the featured image of the new Asset Store use it. Run this in a copy of the repository on a machine with a display, because Godot writes files into the project:

```sh
godot --path <copy> --import
godot --path <copy> --script .claude/skills/release/thumbnail.gd -- "$PWD/addons/proto_shape/examples/power_cell_delivery/assets/power_cell_delivery_thumbnail.png"
```

- When the logo or the look of ramps and walls changed, render the Asset Store thumbnail in the same copy:

```sh
godot --path <copy> --script .claude/skills/release/store_thumbnail.gd -- "$PWD/dist/store-thumbnail.png"
```

- The same script renders the README animations of ProtoRamp, ProtoWall and the gizmos: add `ramp`, `wall` or `gizmo` after the target. A folder as target gets the frames of the loop, a `.png` gets one still without cursor and labels. They are not in the repository. Look at the motion, then attach the GIFs to the pull request with `gh pr edit <n> --body-file <body> --attach <file>` and put the links it returns in the root README. `small_gif.sh` keeps them under 600 KB; its two numbers are colors and loss. The Asset Store refuses GIFs, so the last command makes the same loop as an animated WebP under its limit of 600 KB:

```sh
godot --path <copy> --fixed-fps 25 --script .claude/skills/release/store_thumbnail.gd -- <frames folder> ramp
bash .claude/skills/release/small_gif.sh <frames folder> dist/proto-ramp.gif 64 16    # wall: 64 15, gizmo: 96 11
ffmpeg -framerate 25 -i <frames folder>/%04d.png -vf fps=12.5 -c:v libwebp_anim -q:v 75 -compression_level 6 -loop 0 dist/proto-ramp.webp    # wall: 67, gizmo: 82
```

## 2. Test

Use the oldest supported Godot version (4.7.2 now) as `godot`.

```sh
bash tests/run.sh
bash .claude/skills/release/build_zip.sh        # ZIP and store picture in dist/, from HEAD
bash .claude/skills/release/check_zip.sh dist/proto-shape-<version>.zip
```

`build_zip.sh` packs a commit, not the working tree, and prints its size and SHA-256. `check_zip.sh` installs the ZIP in an empty project and starts the plugin, both shapes and every example.

Not covered by these scripts, so ask the owner or say that it is unchecked:

- dragging handles, arrows and the Steps slider in the editor by hand
- cursor capture on a real display ([how](../../../tests/README.md))
- an exported game that uses the addon

Any later change in `addons/` makes these results and the ZIP outdated.

## 3. Publish, in this order

1. Merge to `master`.
2. Tag the merged commit with the plain version number, such as `1.2.0`, and publish the GitHub release with the changelog section.
3. Build and check the ZIP again from the tag: `build_zip.sh <version>`.
4. Update both listings from [listings.md](listings.md).
5. Open both public pages and check version, pictures and links.
