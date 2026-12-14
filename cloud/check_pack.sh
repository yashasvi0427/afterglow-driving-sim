#!/usr/bin/env bash
# Validate the actual release resources on Linux, including data extracted from
# the macOS bundle. The macOS Mach-O executable still needs a native play test.
set -euo pipefail
cd "$(dirname "$0")/.."
build="$(cd "${1:?Supply an exported build directory}" && pwd)"
dest="${2:?Supply an external proof directory}"
mkdir -p "$dest"
dest="$(cd "$dest" && pwd)"
here="$PWD"
mkdir -p "$dest/outside"
cp tests/release_check.gd "$dest/outside/check.gd"
cd "$dest/outside"
export XDG_DATA_HOME="$dest/outside/data"
export XDG_CONFIG_HOME="$dest/outside/config"
export XDG_CACHE_HOME="$dest/outside/cache"
for label in linux mac; do
  pack="$build/Afterglow.pck"
  if [[ "$label" == "mac" ]]; then pack="$build/mac.pck"; fi
  log="$dest/$label.log"
  if [[ "${RENDER:-0}" = 1 ]]; then
    wrapper=(bash "$here/cloud/display.sh")
    flags=(--audio-driver Dummy --resolution 1280x720)
  else
    wrapper=()
    flags=(--headless)
  fi
  # Official release templates deliberately disable path overrides. Install
  # the pack alongside an unmodified copy of the binary under its own name.
  cp "$build/Afterglow.x86_64" "$dest/outside/Drive.x86_64"
  cp "$pack" "$dest/outside/Drive.pck"
  "$dest/outside/Drive.x86_64" --headless --fixed-fps 120 --quit-after 30 >"$dest/$label-boot.log" 2>&1
  grep -q '^AFTERGLOW_DRIVE_READY' "$dest/$label-boot.log"
  if grep -E 'SCRIPT ERROR|^ERROR:|SHADER ERROR' "$dest/$label-boot.log"; then exit 2; fi
  # The matching full Godot runner accepts the external test harness.
  "${wrapper[@]}" "${GODOT_BIN:-godot}" --main-pack "$pack" "${flags[@]}" --fixed-fps 30 \
    --script "$dest/outside/check.gd" --quit-after 112 -- "$dest" "$label" >"$log" 2>&1 || { tail -34 "$log"; exit 1; }
  if grep -E 'SCRIPT ERROR|^ERROR:|SHADER ERROR|^FAIL ' "$log"; then exit 2; fi
  grep '^PACK_TEST_OK ' "$log"
done
