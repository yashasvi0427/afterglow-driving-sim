#!/usr/bin/env bash
# Sample real frame times, one fresh desktop process per rendering preset.
# Run separately from the film capture and long simulations.
set -euo pipefail
cd "$(dirname "$0")/.."
dest="${1:?Pass a directory for results}"
count="${2:-60}"
engine="${GODOT_BIN:-godot}"
[[ "$count" =~ ^[0-9]+$ ]] && (( count>=24 && count<=1800 )) || exit 3
mkdir -p "$dest"
bash cloud/import.sh "$dest/import.log"
for p in 0 1 2; do
  log="$dest/performance-$p.log"
  args=("$engine" --path . --resolution 1280x720 --disable-vsync --audio-driver Dummy
    --script res://tests/v1_timing.gd --quit-after "$((count+80))" -- "$dest" "$p" "$count")
  if [[ "$(uname -s)" == Darwin ]]; then
    "${args[@]}" > "$log" 2>&1
  else
    bash cloud/display.sh "${args[@]}" > "$log" 2>&1
  fi
  grep '^TIMING_OK ' "$log"
  if grep -Eq '^ERROR:|SCRIPT ERROR|SHADER ERROR|^FAIL ' "$log"; then exit 4; fi
done
echo FRAME_SAMPLES_OK
