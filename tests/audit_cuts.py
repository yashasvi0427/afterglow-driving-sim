"""Decode a 30 Hz film with FFmpeg and locate the 13 gameplay cuts.

The reference film has moving cameras and hard cuts. A different edit,
crossfades or an occluded camera may yield different peaks. This is an
additional check of the pixels in this film, independent of chapter tags.
"""
from pathlib import Path
import hashlib, json, subprocess, sys


def decode(folder):
    cuts=json.loads((folder/"takes.json").read_text())
    movie=folder/"Afterglow-Gameplay.mp4"
    checksum=hashlib.sha256()
    with movie.open("rb") as f:
        for block in iter(lambda:f.read(1024*1024),b""):
            checksum.update(block)
    cmd=["ffmpeg","-v","error","-xerror","-i",str(movie),"-map","0:v:0","-vf","scale=160:90",
         "-fps_mode","passthrough","-pix_fmt","gray","-f","rawvideo","-"]
    size=160*90
    frames=0
    change=[]
    last=None
    with subprocess.Popen(cmd,stdout=subprocess.PIPE) as p:
        for arr in iter(lambda:p.stdout.read(size),b""):
            if len(arr)!=size:
                raise ValueError("Partial decoded image")
            if last is not None:
                change.append((sum(abs(a-b) for a,b in zip(last,arr))/size,frames))
            last=arr
            frames+=1
    if p.returncode!=0 or frames!=cuts['frames']:
        raise ValueError("Movie decode failed or count changed")
    planned=[v['start_frame'] for v in cuts['cuts'][1:]]
    ranked=sorted(change,reverse=True)
    actual=sorted(idx for _,idx in ranked[:len(planned)])
    if actual!=planned:
        raise ValueError(f"Review visual cuts {actual} versus {planned}")
    result={"movie_sha256":checksum.hexdigest(),"decoded_frames":frames,
            "comparison":"Mean absolute luma change, 160x90","observed_cuts":actual,
            "min_cut_change":ranked[len(planned)-1][0],"max_other_change":ranked[len(planned)][0]}
    (folder/"cuts_audit.json").write_text(json.dumps(result,indent=2)+"\n")
    print("VISUAL_CUTS_OK",frames,"decoded frames",len(actual),"edits",checksum.hexdigest())


if __name__=="__main__":
    decode(Path(sys.argv[1]))
