#!/usr/bin/env bash
# Installs an addon ZIP into an empty Godot project and checks that the plugin works.
# Usage: release/check_zip.sh dist/proto-shape-<version>.zip
set -euo pipefail

zip=$(realpath -- "$1")
run=$(mktemp -d "${TMPDIR:-/tmp}/proto-shape-zip.XXXXXX")
mkdir -p "$run/project" "$run/config" "$run/cache" "$run/data" "$run/logs"
export XDG_CONFIG_HOME="$run/config" XDG_CACHE_HOME="$run/cache" XDG_DATA_HOME="$run/data"

python3 -I -m zipfile -e "$zip" "$run/project"
cat >"$run/project/project.godot" <<'CFG'
config_version=5

[application]

config/name="Empty project"
CFG

cat >"$run/project/runtime_probe.gd" <<'GD'
extends SceneTree

const ProtoRamp = preload("res://addons/proto_shape/proto_ramp/proto_ramp.gd")
const ProtoWall = preload("res://addons/proto_shape/proto_wall/proto_wall.gd")

func _process(_delta: float) -> bool:
	var ramp := ProtoRamp.new()
	var wall := ProtoWall.new()
	wall.curve = Curve3D.new()
	wall.curve.add_point(Vector3.ZERO)
	wall.curve.add_point(Vector3(4, 0, 0))
	root.add_child(ramp)
	root.add_child(wall)
	if ramp.get_child_count(true) > 0 and wall.get_child_count(true) > 0:
		print("PASS: shapes build outside the editor")
	return true
GD

cat >"$run/project/editor_probe.gd" <<'GD'
@tool
extends Node

func _ready() -> void:
	if not Engine.is_editor_hint():
		return
	for i in 30:
		await get_tree().process_frame
	# Named through the singleton, because this script also compiles for games.
	if Engine.get_singleton("EditorInterface").is_plugin_enabled("proto_shape"):
		print("PASS: plugin is enabled")
GD
cat >"$run/project/editor_probe.tscn" <<'TSCN'
[gd_scene load_steps=2 format=3]

[ext_resource type="Script" path="res://editor_probe.gd" id="1"]

[node name="EditorProbe" type="Node"]
script = ExtResource("1")
TSCN

check() {
	local name=$1 marker=$2 status=0
	shift 2
	local log="$run/logs/$name.log"
	godot --headless --path "$run/project" "$@" >"$log" 2>&1 || status=$?
	if (( status != 0 )) || grep -Eq 'SCRIPT ERROR|ERROR:|WARNING:' "$log" ||
		{ [[ "$marker" != - ]] && ! grep -Fq "$marker" "$log"; }; then
		printf 'FAIL: %s (exit %s), log: %s\n' "$name" "$status" "$log"
		tail -40 "$log"
		exit 1
	fi
	printf 'PASS: %s\n' "$name"
}

printf 'Godot %s\n' "$(godot --version)"
check import - --import
check shapes 'PASS:' --script res://runtime_probe.gd
printf '\n[editor_plugins]\n\nenabled=PackedStringArray("res://addons/proto_shape/plugin.cfg")\n' >>"$run/project/project.godot"
check plugin 'PASS:' --editor --quit-after 300 res://editor_probe.tscn
# The example scenes don't depend on each other: run four at a time.
export run
export -f check
(cd "$run/project" && find addons -name '*.tscn' -path '*/example*' | sort) |
	xargs -P 4 -I{} bash -c 'check "$(basename "$1" .tscn)" - --fixed-fps 60 --quit-after 120 "res://$1"' _ {}
printf 'The ZIP works in an empty project: %s\n' "$run"
