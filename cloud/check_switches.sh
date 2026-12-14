#!/usr/bin/env bash
# Exercise unloading and reloading in the actual app resource pack.
set -euo pipefail
cd "$(dirname "$0")/.."
root="$PWD"
pack="${1:?Supply the mac.pck path from cloud/export.sh}"
pack="$(cd "$(dirname "$pack")" && pwd)/$(basename "$pack")"
out="${2:?Choose a directory outside the source project}"
mkdir -p "$out"
out="$(cd "$out" && pwd)"
cycles="${3:-6}"
[[ "$cycles" =~ ^[0-9]+$ ]] && ((cycles >= 4 && cycles <= 40)) || exit 2
if [[ "$out" == "$PWD" || "$out" == "$PWD/"* ]]; then exit 2;fi
cp tests/switches.gd "$out/switches.gd"
cd "$out"
bash "$root/cloud/display.sh" "${GODOT_BIN:-godot}" --main-pack "$pack" --audio-driver Dummy \
  --fixed-fps 30 --resolution 1280x720 --script "$out/switches.gd" --quit-after "$((cycles*16+52))" \
  -- "$out" "$cycles" >switches.log 2>&1 || { tail -17 switches.log; exit 1; }
grep '^SWITCHES_OK ' switches.log
if grep -E '^(ERROR:|SHADER ERROR|SCRIPT ERROR|FAIL )' switches.log; then exit 3;fi
