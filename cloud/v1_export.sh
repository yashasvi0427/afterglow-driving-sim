#!/usr/bin/env bash
# Build, load and inventory both packs. The macOS executable still needs a Mac.
set -euo pipefail
cd "$(dirname "$0")/.."
eng="${GODOT_BIN:-godot}"
tpz="${1:?Pass a verified Godot 4.7.2 official template path}"
out="${2:?Use a fresh directory outside the repo}"
mkdir -p "$out"
out="$(cd "$out" && pwd)"
tpz="$(python3 -c 'import sys,os; print(os.path.abspath(sys.argv[1]))' "$tpz")"
python3 cloud/v1_stage.py "$out/staged"
bash "$out/staged/cloud/export.sh" "$tpz" "$out/export"
"$eng" --headless --main-pack "$out/export/mac.pck" --fixed-fps 60 --quit-after 35 >"$out/pack.log" 2>&1
grep 'AFTERGLOW_V1_READY' "$out/pack.log"
if grep -iE 'jibhi|himachal|jalori|shoja|/hills\.|/forest\.|/cottages\.|/locations\.|study_hud|/drive\.gd|reference_data|[/]tests[/]|[/]tools[/]' "$out/export"/{mac,linux}.log; then exit 4; fi
if grep -E 'ERROR:|SHADER ERROR|SCRIPT ERROR' "$out/pack.log"; then exit 5; fi
python3 "$out/staged/cloud/package.py" "$out/export" "$out/packages"
echo "V1_EXPORT_OK"
