#!/usr/bin/env bash
# Builds the addon ZIP and the store thumbnail into dist/ from a commit (default: HEAD).
# Uncommitted changes are not included.
set -euo pipefail

root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../../.." && pwd)
cd "$root"
commit=$(git rev-parse --verify "${1:-HEAD}^{commit}")
version=$(git show "$commit:addons/proto_shape/plugin.cfg" | sed -n 's/^version="\(.*\)"$/\1/p')
[[ -n "$version" ]] || { echo "No version in plugin.cfg" >&2; exit 1; }
if ! git diff --quiet HEAD -- addons || [[ -n $(git ls-files --others --exclude-standard addons) ]]; then
	echo "Note: uncommitted changes in addons/ are not in this ZIP." >&2
fi

mkdir -p dist
zip="dist/proto-shape-$version.zip"
# git archive follows .gitattributes; a fixed time zone keeps the digest the same everywhere.
TZ=UTC git archive --format=zip -o "$zip" "$commit"

license=$(mktemp)
trap 'rm -f "$license"' EXIT
git show "$commit:LICENSE" >"$license"
python3 -I - "$zip" "$license" <<'PY'
import re, sys, zipfile

archive = zipfile.ZipFile(sys.argv[1])
names = archive.namelist()
root = "addons/proto_shape/"
errors = [f"outside {root}: {n}" for n in names if n != "addons/" and not n.startswith(root)]
unwanted = re.compile(r"(^|/)(tests?|\.git[^/]*|\.godot|\.vscode|\.DS_Store|Thumbs\.db|__MACOSX)(/|$)|\.import$")
errors += [f"must not ship: {n}" for n in names if unwanted.search(n)]
for name in ("plugin.cfg", "README.md", "LICENSE"):
    if root + name not in names:
        errors.append(f"missing: {root}{name}")
errors += [f"missing: {n}.uid" for n in names if n.endswith(".gd") and n + ".uid" not in names]
if root + "LICENSE" in names and archive.read(root + "LICENSE") != open(sys.argv[2], "rb").read():
    errors.append("the addon LICENSE differs from the root LICENSE")
if errors:
    sys.exit("Bad ZIP:\n" + "\n".join(errors))
print(f"{sum(not n.endswith('/') for n in names)} files, all in {root}")
PY

printf 'Commit:  %s\nZIP:     %s\nBytes:   %s\nSHA-256: %s\n' \
	"$commit" "$zip" "$(wc -c <"$zip")" "$(sha256sum "$zip" | cut -d' ' -f1)"

# The store takes 16:9 images of at least 1280x720. The supplied picture is 2:1,
# so its sides are cropped; the original stays as it is.
image=addons/proto_shape/examples/power_cell_delivery/assets/power_cell_delivery_thumbnail.png
if command -v magick >/dev/null; then
	git show "$commit:$image" | magick png:- -crop 3392x1908+196+2 +repage \
		-resize 1920x1080 -alpha off -strip dist/store-thumbnail.png
	printf 'Picture: dist/store-thumbnail.png (%s)\n' "$(magick identify -format '%wx%h' dist/store-thumbnail.png)"
else
	echo "ImageMagick is not installed; no store thumbnail made." >&2
fi
