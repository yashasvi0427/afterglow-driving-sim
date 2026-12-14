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
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
log="$tmp/check.log"
measurements="${1:-$tmp}"
mkdir -p "$measurements"
measurements="$(cd "$measurements" && pwd)"
if [[ "$measurements" == "$PWD" || "$measurements" == "$PWD/"* ]]; then
  echo "Choose a results folder outside the game project." >&2
  exit 2
fi
python3 tests/check_map.py "$measurements"
python3 tests/check_overlap.py tools/geo/way_ledger.json
GODOT_BIN="$engine" bash cloud/import.sh "$measurements/import.log"
"$engine" --headless --path . res://src/game/drive.tscn --quit-after 8 2>&1 | tee "$log"
"$engine" --headless --path . --script res://tests/cloud_check.gd --quit-after 600 2>&1 | tee -a "$log"
if grep -Eq 'SCRIPT ERROR|^ERROR:|^FAIL ' "$log"; then exit 1; fi
grep -q '^AFTERGLOW_CHECK_OK' "$log"

grep -q '^AFTERGLOW_DRIVE_READY' "$log"
run_suite(){
  local suite="$1" limit="$2" marker="$3"
  "$engine" --headless --path . --fixed-fps 120 --script "res://tests/$suite.gd" --quit-after "$limit" -- "$measurements" art 2>&1 | tee -a "$log"
  grep -q "^$marker" "$log"
  if grep -Eq 'SCRIPT ERROR|^ERROR:|^FAIL |SHADER ERROR' "$log"; then exit 1; fi
}
run_suite dynamics 31000 DYNAMICS_OK
run_suite roadcheck 18000 ROAD_CHECK_OK
# A distant restart in the middle of the scripted drive produced a one-tick
# collision without a reported manifold impulse on Godot 4.7.2 Linux.
sample_log="$measurements/restart.log"
"$engine" --headless --path . --fixed-fps 30 --script res://tests/capture.gd --quit-after 240 -- sample "$measurements" 2>&1 | tee "$sample_log"
grep -q '^PAIR ' "$sample_log"
grep -q '^CAPTURE_DONE sample .*flags=0' "$sample_log"
if grep -Eq 'SCRIPT ERROR|^ERROR:|^FAIL |SHADER ERROR' "$sample_log"; then exit 1; fi
if [[ "${CHECK_HANDLING:-0}" == 1 ]]; then
  for fps in 30 60 120; do
    session_log="$measurements/session$fps.log"
    "$engine" --headless --path . --fixed-fps "$fps" --script res://tests/session.gd --quit-after 5600 -- "$measurements" "$fps" 2>&1 | tee "$session_log"
    grep -q '^SESSION_OK' "$session_log"
    if grep -Eq 'SCRIPT ERROR|^ERROR:|^FAIL |SHADER ERROR' "$session_log"; then exit 1; fi
  done
  python3 tests/cadence.py "$measurements"
fi
if [[ "${CHECK_CORNERING:-0}" == 1 ]]; then
  run_suite cornering 12800 CORNERING_CAPTURE_OK
  python3 tests/cornering.py "$measurements"
fi
if [[ "${FULL_ROUTE:-0}" == 1 ]]; then
  run_suite routes 600000 ROUTES_OK
fi
echo "ALL_REQUESTED_CHECKS_OK"

if [[ -f tests/v1_flow.gd ]]; then
  "$engine" --headless --path . --fixed-fps 30 --script res://tests/v1_flow.gd --quit-after 1400 -- "$measurements" 2>&1 | tee -a "$log"
  grep -q '^V1_FLOW_OK' "$log"
  if grep -Eq 'SCRIPT ERROR|^ERROR:|^FAIL |SHADER ERROR' "$log"; then exit 1; fi
fi
if [[ -f tests/v1_map.gd ]]; then
  "$engine" --headless --path . --fixed-fps 30 --script res://tests/v1_map.gd --quit-after 1600 -- "$measurements" 2>&1 | tee -a "$log"
  grep -q '^START_MAP_OK' "$log"
  if grep -Eq 'SCRIPT ERROR|^ERROR:|^FAIL |SHADER ERROR' "$log"; then exit 1; fi
fi
if [[ -f tests/v1_cars.gd ]]; then
  run_suite v1_cars 28000 CARS_OK
fi
if [[ -f tests/v1_bikes.gd ]]; then
  run_suite v1_bikes 76000 BIKES_OK
fi
if [[ "${FLEET_SPEEDS:-0}" == 1 ]]; then
  "$engine" --headless --path . --fixed-fps 120 --script res://tests/v1_bench.gd --quit-after 28000 -- "$measurements" strict 2>&1 | tee -a "$log"
  grep -q '^BENCH_OK' "$log"
  "$engine" --headless --path . --fixed-fps 30 --script res://tests/v1_launch.gd --quit-after 3300 -- "$measurements" 2>&1 | tee "$measurements/v1_launch.log" | tee -a "$log"
  grep -q '^LAUNCH_OK' "$measurements/v1_launch.log"
  python3 tests/compare_launch.py "$measurements"
  if grep -Eq 'SCRIPT ERROR|^ERROR:|^FAIL |SHADER ERROR' "$log"; then exit 1; fi
fi
if [[ -f tests/v1_district.gd ]]; then
  for pair in v1_network:NETWORK_OK v1_surface:SURFACE_OK v1_district:DISTRICT_OK v1_traffic:TRAFFIC_OK v1_loop:STREET_LOOP_OK \
      v1_guide:GUIDE_OK v1_deck:DECK_OK v1_crossing:CROSSING_OK \
      v1_traffic_starts:WAIT_OK v1_clearance:LANE_SCAN_DONE v1_tour:TOUR_OK; do
    suite="${pair%:*}"
    marker="${pair#*:}"
    params=()
    limit=98000
    if [[ "$suite" == v1_loop ]]; then
      params=(0,1,2,3,4,5,6,7,8,9,10,11 50)
    elif [[ "$suite" == v1_crossing ]]; then
      params=(fleet)
    elif [[ "$suite" == v1_traffic_starts ]]; then
      params=(all)
    elif [[ "$suite" == v1_tour ]]; then
      params=(0,1,2,3,4,5)
      limit=395000
    fi
    # Lower display cadence reduces overhead. Physics remains 120 Hz.
    "$engine" --headless --path . --fixed-fps 15 --script "res://tests/$suite.gd" --quit-after "$limit" -- "$measurements" "${params[@]}" 2>&1 | tee "$measurements/$suite.log" | tee -a "$log"
    grep -q "^$marker" "$measurements/$suite.log"
    if grep -Eq 'SCRIPT ERROR|^ERROR:|^FAIL |SHADER ERROR' "$log"; then exit 1; fi
  done
fi
if [[ "${FRAME_SAMPLES:-0}" == 1 ]]; then
  GODOT_BIN="$engine" bash cloud/frames.sh "$measurements" 60
fi
echo "V1_REQUESTED_CHECKS_OK"
