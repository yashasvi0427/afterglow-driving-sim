#!/usr/bin/env bash
# Drive the same rigid body used in free play. A real graphics display (or
# Xvfb with software OpenGL), Godot 4.7.2 and FFmpeg are required.
set -euo pipefail
cd "$(dirname "$0")/.."
dest="${1:?Choose an external media directory}"
clip="${2:-sample}"
size="${3:-1280x720}"
case "$clip" in city|hill|trials|sample|cuts) ;; *) echo "Choose city, hill, trials, cuts or sample" >&2; exit 2;; esac
mkdir -p "$dest"
dest="$(cd "$dest" && pwd)"
engine="${GODOT_BIN:-godot}"
log="$dest/$clip.log"
bash cloud/display.sh "$engine" --path . --fixed-fps 30 --resolution "$size" \
  --write-movie "$dest/$clip.avi" --script res://tests/capture.gd --quit-after 2450 -- "$clip" "$dest" >"$log" 2>&1
if grep -E '(^ERROR:|SCRIPT ERROR|SHADER ERROR|^FAIL )' "$log"; then exit 3; fi
grep -E '^(CAPTURE|TAKE|END_TAKE|Movie Maker)' "$log"
grep -q "^CAPTURE_DONE .*flags=0" "$log"
frames=$(awk '/^CAPTURE_DONE /{print $3}' "$log")
read -r start duration fade < <(python3 - "$frames" <<'PY'
import sys
length=int(sys.argv[1])/30.
print('0.066667',round(length-.1,6),round(length-.25,6))
PY
)
ffmpeg -hide_banner -loglevel error -y -i "$dest/$clip.avi" \
  -ss "$start" -t "$duration" -map 0:v:0 -map 0:a:0 \
  -c:v libx264 -threads 4 -crf "${VIDEO_CRF:-17}" -preset fast -pix_fmt yuv420p \
  -c:a aac -b:a 192k -ar 48000 -af "afade=t=in:d=0.08,afade=t=out:st=$fade:d=0.18" \
  -movflags +faststart "$dest/$clip.mp4"
ffprobe -v error -show_entries stream=codec_name,avg_frame_rate,width,height,duration,nb_frames -of compact "$dest/$clip.mp4"
ffmpeg -hide_banner -i "$dest/$clip.mp4" -map 0:a -af volumedetect -f null - 2>&1 | grep -E '(mean_volume|max_volume)'
echo "MOVIE_OK $clip"
