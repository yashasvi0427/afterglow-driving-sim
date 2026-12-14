#!/usr/bin/env bash
# Join the three recordings with sample-accurate audio trims. Copy the original
# video packets. Add seekable chapters without obscuring any game frames.
set -euo pipefail
cd "${1:?Supply the directory containing city, hill and trials}"
python3 - <<'PY'
import json,csv,subprocess,pathlib
def inspect(p):
    return json.loads(subprocess.check_output(['ffprobe','-v','error','-show_streams','-of','json',p]))['streams']
width=None
offset=0
files=[]
durations=[]
takes=[]
chapter=[]
for key in ['city','hill','trials']:
    name=key+'.mp4'
    streams=inspect(name)
    video=next(v for v in streams if v['codec_type']=='video')
    sound=next(v for v in streams if v['codec_type']=='audio')
    if width is None: width=video['width']
    assert video['codec_name']=='h264' and video['width']==width and video['avg_frame_rate']=='30/1'
    assert sound['codec_name']=='aac' and sound['sample_rate']=='48000'
    n=int(video['nb_frames'])
    durations.append(f"{n/30:.9f}")
    files.extend(["file '"+name+"'",f'duration {n/30:.9f}'])
    rows=list(csv.DictReader(open(key+'_drive.csv')))
    assert len(rows)==n+3
    for i,row in enumerate(rows):
        if i==0 or rows[i-1]['clip']!=row['clip']:
            takes.append(dict(section=key,take=row['clip'],start_frame=offset+max(0,i-2),source_row=i))
    offset+=n
header=[';FFMETADATA1','title=Afterglow | Milestone 1','artist=Afterglow',
        'comment=Godot 4.7.2 gameplay in Mumbai and Himachal Pradesh. Scripted controls. © OpenStreetMap contributors. Terrain derived from Copernicus DEM GLO-30.']
titles={'Waterfront':'Back Bay','Sunset':'Marine Drive','Nariman':'Nariman Point','Churchgate':'Soona Mahal','Bay sweep':'Bonnet view','Homeward':'Kiran 1.3 S','Pick-up':'Pickup practice','Jibhi':'NH 305','Bridge':'Bridge crossing','Switchback':'Uphill hairpin','Valley':'Shoja descent','Contact':'Two-car impact','Edge':'Left kerb','Stop':'60 km/h stop'}
for i,take in enumerate(takes):
    start=take['start_frame']
    end=takes[i+1]['start_frame'] if i+1<len(takes) else offset
    take.update(end_exclusive=end,start_s=round(start/30,6),title=titles[take['take']])
    chapter+=['[CHAPTER]','TIMEBASE=1/30',f'START={start}',f'END={end}',"title="+take['title']]
pathlib.Path("lengths.txt").write_text(" ".join(durations)+"\n")
pathlib.Path('clips.ffconcat').write_text('ffconcat version 1.0\n'+'\n'.join(files)+'\n')
pathlib.Path('chapters.ffmeta').write_text('\n'.join(header+chapter)+'\n')
pathlib.Path('takes.json').write_text(json.dumps(dict(frames=offset,fps=30,cuts=takes),indent=2)+'\n')
PY
read -r city hill trials <lengths.txt
# The concat demuxer may shift H.264 timestamps by the first clip's
# AAC encoder delay. Anchor both time stamps to the first picture while
# preserving B-frame reordering and each original compressed picture.
ffmpeg -hide_banner -loglevel error -y -f concat -safe 0 -i clips.ffconcat -f ffmetadata -i chapters.ffmeta \
  -i city.mp4 -i hill.mp4 -i trials.mp4 \
  -filter_complex "[2:a]atrim=duration=$city,asetpts=PTS-STARTPTS[a];[3:a]atrim=duration=$hill,asetpts=PTS-STARTPTS[b];[4:a]atrim=duration=$trials,asetpts=PTS-STARTPTS[c];[a][b][c]concat=n=3:v=0:a=1[sound]" \
  -map 0:v:0 -map "[sound]" -map_metadata 1 -map_chapters 1 -c:v copy -bsf:v 'setts=pts=PTS-STARTPTS:dts=DTS-STARTPTS' -c:a aac -b:a 192k -movflags +faststart Afterglow-Gameplay.mp4
ffmpeg -v error -xerror -i Afterglow-Gameplay.mp4 -map 0:v:0 -map 0:a:0 -f null -
ffmpeg -hide_banner -i Afterglow-Gameplay.mp4 -map 0:a:0 -af volumedetect -f null - 2>&1 | grep -E 'mean_volume|max_volume'
ffprobe -v error -show_chapters -show_format -show_streams -of json Afterglow-Gameplay.mp4 >video.json
python3 - <<'PY'
import json
movie=json.load(open('video.json'))
takes=json.load(open('takes.json'))
video,sound=movie['streams'][:2]
assert int(video['nb_frames'])==takes['frames']
assert abs(float(sound['start_time']))<.0005 and abs(float(video['start_time']))<.0005
assert abs(float(sound['duration'])-takes['frames']/30.)<.0335
assert abs(float(video['duration'])-takes['frames']/30.)<.0335
assert len(movie['chapters'])==len(takes['cuts'])
print("PLAYBACK_OK",video['width'],video['height'],video['nb_frames'],video['duration'],sound['duration'],len(movie['chapters']))
PY
