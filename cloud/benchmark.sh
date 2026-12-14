#!/usr/bin/env bash
# Time a real display from frame_post_draw. Do not add --fixed-fps here.
set -euo pipefail
cd "$(dirname "$0")/.."
out="${1:?Use a results directory outside the project}"
n="${2:-120}"
resolution="${3:-1280x720}"
case "$resolution" in
  640x360|960x540|1280x720|1600x900|1920x1080) ;;
  *) echo "Choose 640x360, 960x540, 1280x720, 1600x900 or 1920x1080."; exit 2;;
esac
[[ "$n" =~ ^[0-9]+$ ]] && (( n>=5 && n<=12000 )) || { echo "Use 5 to 12000 frames per sample."; exit 2; }
mkdir -p "$out"
out="$(cd "$out" && pwd)"
if [[ "$out" == "$PWD" || "$out" == "$PWD/"* ]]; then echo "Keep results outside the checkout."; exit 2; fi
engine="${GODOT_BIN:-godot}"
GODOT_BIN="$engine" bash cloud/import.sh "$out/import.log"
{
  "$engine" --version
  uname -srm
  if [[ "$(uname -s)" == Linux ]]; then
    grep -m1 '^model name' /proc/cpuinfo || :
    for field in cpu.max memory.max; do
      if [[ -r /sys/fs/cgroup/$field ]]; then printf '%s ' "$field"; cat "/sys/fs/cgroup/$field"; fi
    done
    nproc
    df -kP . | tail -1 | awk '{print "volume_kib",$2,"available_kib",$4}'
  fi
} >"$out/platform.txt"
log="$out/performance.log"
bash cloud/display.sh "$engine" --audio-driver Dummy --path . --disable-vsync --resolution "$resolution" \
  --script res://tests/perf.gd --quit-after "$((4*n+180))" -- "$out" "$n" >"$log" 2>&1 || { tail "$log"; exit 1; }
grep -E 'Godot Engine|Using Device|^PROFILE |PERFORMANCE_OK' "$log"
if grep -Eq 'SCRIPT ERROR|^ERROR:|SHADER ERROR|^FAIL |ObjectDB.*leaked|Leaked instance' "$log" || ! grep -q PERFORMANCE_OK "$log"; then exit 3; fi
python3 tests/display_audit.py "$out" "$resolution" "$n"
