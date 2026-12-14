#!/usr/bin/env bash
# 1280 × 720 design canvas. Window resolution changes only the render surface.
set -euo pipefail
cd "$(dirname "$0")/.."
dest="${1:?Pass a separate output directory}"
clip="${2:-launch}"
size="${3:-960x540}"
fps="${4:-30}"
engine="${GODOT_BIN:-godot}"
mkdir -p "$dest"
dest="$(cd "$dest" && pwd)"
case "$size" in 1280x720|1920x1080|960x540|1600x900) ;; *) exit 2;; esac
[[ "$clip" =~ ^[A-Za-z0-9_-]+$ ]]
[[ "$fps" == 30 || "$fps" == 24 ]]
bash cloud/import.sh "$dest/import.log"
log="$dest/$clip.log"
# Godot writes at the project size. Keep UI artwork at a constant logical
# size, rescale the encoded file only when the caller chooses a smaller size.
if [[ "$clip" == stills* ]]; then
  bash cloud/display.sh "$engine" --path . --fixed-fps "$fps" --resolution "$size" --audio-driver Dummy --script res://tests/v1_camera.gd --quit-after 1600 -- "$clip" "$dest" >"$log" 2>&1 || { head -40 "$log";exit 1; }
else
  bash cloud/display.sh "$engine" --path . --fixed-fps "$fps" --resolution 1280x720 --write-movie "$dest/$clip.avi" --script res://tests/v1_camera.gd --quit-after 2400 -- "$clip" "$dest" >"$log" 2>&1 || { head -40 "$log";exit 1; }
fi
if grep -E '(^ERROR:|SCRIPT ERROR|SHADER ERROR|^FAIL )' "$log"; then exit 3; fi
grep -E '^(V1_DONE|SHOT |LAUNCH |TAKE |Movie Maker)' "$log"
grep -q "^V1_DONE .*flags=0" "$log"
if [[ "$clip" == stills* ]]; then exit 0; fi
frames=$(awk '/^V1_DONE /{print $3}' "$log")
read -r start duration fade < <(python3 - "$frames" "$fps" <<'PY'
import sys
frames,fps=map(int,sys.argv[1:])
print(3/fps,(frames-4)/fps,(frames-10)/fps)
PY
)
ffmpeg -hide_banner -loglevel error -y -i "$dest/$clip.avi" -ss "$start" -t "$duration" -map 0:v:0 -map 0:a:0 \
  -vf "scale=${size/x/:}:flags=lanczos" -c:v libx264 -threads 4 -crf 17 -preset fast -pix_fmt yuv420p \
  -c:a aac -b:a 192k -ar 48000 -af "afade=t=in:d=0.08,afade=t=out:st=$fade:d=0.18" \
  -movflags +faststart "$dest/$clip.mp4"
ffprobe -v error -show_entries stream=codec_name,avg_frame_rate,width,height,duration,nb_frames -of compact "$dest/$clip.mp4"
ffmpeg -hide_banner -i "$dest/$clip.mp4" -af volumedetect -f null - 2>&1 | grep -E '(mean_volume|max_volume)'
ffmpeg -loglevel error -xerror -i "$dest/$clip.mp4" -map 0 -f null -
echo "V1_MOVIE_OK $clip"
