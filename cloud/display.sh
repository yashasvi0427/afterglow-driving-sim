#!/usr/bin/env bash
# Run a graphical test in the attached X display, or in an ephemeral private one.
# Set XVFB_ROOT to the directory containing unpacked Debian usr/bin/Xvfb if needed.
set -euo pipefail
if [[ -n "${DISPLAY:-}" ]] && xdpyinfo -display "$DISPLAY" >/dev/null 2>&1; then exec "$@"; fi
if [[ -n "${XVFB_ROOT:-}" ]]; then
  export LD_LIBRARY_PATH="$XVFB_ROOT/usr/lib/x86_64-linux-gnu:${LD_LIBRARY_PATH:-}"
  export PATH="$XVFB_ROOT/usr/bin:$PATH"
fi
tmp="$(mktemp -d)"
cleanup(){
  if [[ -n "${xp:-}" ]]; then kill "$xp" 2>/dev/null || :; wait "$xp" 2>/dev/null || :; fi
  rm -f "$tmp"/{display,output}
  rmdir "$tmp"
}
trap cleanup EXIT
export LIBGL_ALWAYS_SOFTWARE=1
Xvfb -displayfd 3 -screen 0 1920x1080x24 -nolisten tcp -noreset +extension GLX 3>"$tmp/display" 2>"$tmp/output" &
xp=$!
for i in $(seq 1 100); do
  if [[ -s "$tmp/display" ]]; then break; fi
  if ! kill -0 "$xp" 2>/dev/null; then cat "$tmp/output"; exit 1; fi
  sleep 0.04
done
if [[ ! -s "$tmp/display" ]]; then cat "$tmp/output"; exit 1; fi
export DISPLAY=":$(cat "$tmp/display")"
"$@"
