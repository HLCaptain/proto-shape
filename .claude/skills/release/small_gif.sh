#!/usr/bin/env bash
# Turns the frames of store_thumbnail.gd into a looping GIF of at most 600 KB for the README.
# Needs ffmpeg and a C compiler.
#
# small_gif.sh <frames folder> <out.gif> <colors> <loss>
# More colors and less loss look better and make the file bigger.
set -euo pipefail

[ $# -eq 4 ] || { sed -n '2,7s/^# \?//p' "$0"; exit 2; }
here=$(cd "$(dirname "$0")" && pwd)
frames=$1 gif=$2 colors=$3 loss=$4
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

cc -O3 -o "$work/small_gif" "$here/small_gif.c"
size=$(ffprobe -v error -show_entries stream=width,height -of csv=p=0 "$frames/0000.png")
input=(-v error -framerate 25 -i "$frames/%04d.png")
ffmpeg "${input[@]}" -vf "fps=12.5,palettegen=max_colors=$colors:reserve_transparent=0" -f rawvideo -pix_fmt rgb24 "$work/palette.rgb"
# shellcheck disable=SC2086 # the size is two arguments
ffmpeg "${input[@]}" -vf fps=12.5 -f rawvideo -pix_fmt rgb24 - |
	"$work/small_gif" ${size/,/ } 8 "$work/palette.rgb" "$colors" "$loss" "$gif"

bytes=$(stat -c %s "$gif")
echo "$gif: $bytes bytes"
[ "$bytes" -le 600000 ] || { echo "Over 600 KB: use fewer colors or more loss." >&2; exit 1; }
