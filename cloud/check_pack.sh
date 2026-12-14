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
  "${wrapper[@]}" "$build/Afterglow.x86_64" --main-pack "$pack" "${flags[@]}" --fixed-fps 30 \
    --script "$dest/outside/check.gd" --quit-after 112 -- "$dest" "$label" >"$log" 2>&1 || { tail -34 "$log"; exit 1; }
  if grep -E 'SCRIPT ERROR|^ERROR:|SHADER ERROR|^FAIL ' "$log"; then exit 2; fi
  grep '^PACK_TEST_OK ' "$log"
done
