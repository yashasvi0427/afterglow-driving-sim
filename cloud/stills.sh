#!/usr/bin/env bash
# The views are all produced by Godot. Only the development harness exposes
# the stationary comparison cameras. Use a clean external destination.
set -euo pipefail
cd "$(dirname "$0")/.."
out="${1:?Choose a separate screenshot directory}"
mkdir -p "$out"
out="$(cd "$out" && pwd)"
if [[ "$out" == "$PWD" || "$out" == "$PWD/"* ]]; then
  echo "Choose a destination outside the project." >&2
  exit 2
fi
engine="${GODOT_BIN:-godot}"
shots=(launch hotel deco soona nose rim rear water bay shore bonnet pickupclose book telemetry study
       hill hillroad hillhigh hillhood ridgeview hillpair hillcafe hillalm)
if [[ ! -d .godot/imported ]]; then
  "$engine" --headless --import >"$out/stills-import.log" 2>&1
fi
log="$out/shots.log"
bash cloud/display.sh "$engine" --audio-driver Dummy --path . --resolution 1920x1080 \
  --fixed-fps 30 --script res://tests/shots.gd --quit-after 260 -- "$out" "${shots[@]}" >"$log" 2>&1 || { tail -14 "$log"; exit 1; }
if grep -E 'SCRIPT ERROR|SHADER ERROR|^ERROR:|^FAIL ' "$log"; then exit 3; fi
grep "^SHOTS_READY ${#shots[@]}$" "$log"
for key in "${shots[@]}"; do
  grep -q "^SHOT $key (1920, 1080) 0 " "$log"
  test -s "$out/$key.jpg"
done
python3 - "$out" "${shots[@]}" <<'PY'
from pathlib import Path
import hashlib, sys
out=Path(sys.argv[1])
digest={name:hashlib.sha256((out/(name+'.jpg')).read_bytes()).hexdigest() for name in sys.argv[2:]}
assert len(set(digest.values()))==len(digest),"duplicate captures"
(out/"SHA256SUMS").write_text(''.join(f"{h}  {key}.jpg\n" for key,h in digest.items()))
print('STILLS_OK',len(digest),'distinct screenshots')
PY
