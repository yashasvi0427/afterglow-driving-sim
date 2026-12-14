#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
engine="${GODOT_BIN:-}"
if [[ -z "$engine" ]]; then
  engine="$(command -v godot4 || command -v godot || true)"
fi
if [[ -z "$engine" ]]; then
  echo 'Godot 4 is missing. Set GODOT_BIN to the executable and run again.' >&2
  exit 2
fi
version="$("$engine" --version)"
echo "Godot $version"
[[ "$version" == 4.* ]] || { echo 'Godot 4 required' >&2; exit 2; }
log="$(mktemp)"
trap 'rm -f "$log"' EXIT
"$engine" --headless --path . --quit-after 8 2>&1 | tee "$log"
"$engine" --headless --path . --script res://tests/cloud_check.gd --quit-after 600 2>&1 | tee -a "$log"
if grep -Eq 'SCRIPT ERROR|^ERROR:|^FAIL ' "$log"; then exit 1; fi
grep -q '^AFTERGLOW_CHECK_OK' "$log"
