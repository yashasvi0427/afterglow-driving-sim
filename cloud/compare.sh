#!/usr/bin/env bash
# Four actual 120 Hz drives. Keep each soundtrack in sync with its own
# frames and take the same number of 30 fps frames from every run.
set -euo pipefail
cd "$(dirname "$0")/.."
out="${1:?Supply a results directory outside the project}"
mkdir -p "$out"
out="$(cd "$out" && pwd)"
[[ "$out" != "$PWD" && "$out" != "$PWD/"* ]] || exit 2
engine="${GODOT_BIN:-godot}"
work="$(mktemp -d "$out"/quartet.XXXXXX)"
trap 'rm -rf "$work"' EXIT
bash cloud/import.sh "$out/import.log"
source_clip="$work/raw.avi"
log="$out/compare.log"
bash cloud/display.sh "$engine" --path . --fixed-fps 30 --resolution 1280x720 --write-movie "$source_clip" \
  --script res://tests/v1_launch.gd --quit-after 1100 -- "$out" compare > "$log" 2>&1 || { tail -22 "$log"; exit 3; }
grep -q '^LAUNCH_OK 4 drives' "$log"
if grep -E '(^ERROR:|SCRIPT ERROR|SHADER ERROR|^FAIL )' "$log"; then exit 4; fi
grep -E '^(LAUNCH_|Movie Maker)' "$log"
python3 - "$out" "$source_clip" <<'PY'
import json,subprocess,sys
from pathlib import Path
out=Path(sys.argv[1])
clip=sys.argv[2]
m=json.loads((out/'comparison.json').read_text())
runs=m['drives']
if [r['vehicle'] for r in runs]!=['meher','agni','ghat','kaze']:raise ValueError('Check panel ordering')
if m['fps']!=30 or m['frames']!=210 or m['failures']:raise ValueError('Unexpected capture cadence or failed run')
pre_roll=12
duration=(pre_roll+m['frames'])/m['fps']
cmd=['ffmpeg','-nostdin','-hide_banner','-loglevel','error','-y']
filters=[]
for i,run in enumerate(runs):
    offset=(run['frame']-pre_roll)/m['fps']
    cmd+=['-ss',str(offset),'-t',str(duration),'-i',clip]
    filters.append(f'[{i}:v]scale=960:540:flags=lanczos,setsar=1,setpts=PTS-STARTPTS[v{i}]')
    filters.append(f'[{i}:a]asetpts=PTS-STARTPTS[a{i}]')
filters+=['[v0][v1]hstack=inputs=2[top]','[v2][v3]hstack=inputs=2[bottom]',
          '[top][bottom]vstack=inputs=2,drawbox=x=959:y=0:w=2:h=ih:c=0x080f18:t=fill,drawbox=x=0:y=539:w=iw:h=2:c=0x080f18:t=fill[v]',
          '[a0][a1][a2][a3]amix=inputs=4:duration=shortest,afade=t=in:d=0.14,afade=t=out:st=7.2:d=0.18[a]']
cmd+=['-filter_complex_threads','3','-filter_complex',';'.join(filters),'-map','[v]','-map','[a]',
      '-c:v','libx264','-crf','17','-preset','fast','-threads','4','-pix_fmt','yuv420p','-r','30',
      '-c:a','aac','-b:a','192k','-ar','48000','-movflags','+faststart',
      '-metadata','title=Afterglow | Seven seconds on Marine Drive',str(out/'comparison.mp4')]
subprocess.run(cmd,check=True)
PY
ffprobe -v error -show_entries stream=codec_name,avg_frame_rate,width,height,duration,nb_frames -of compact "$out/comparison.mp4"
ffmpeg -hide_banner -i "$out/comparison.mp4" -af volumedetect -f null - 2>&1 | grep -E '(mean_volume|max_volume)'
ffmpeg -loglevel error -xerror -i "$out/comparison.mp4" -map 0 -f null -
echo "COMPARISON_OK"
