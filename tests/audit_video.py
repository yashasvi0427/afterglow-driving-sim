"""Review chapter timing and motion recorded alongside Godot Movie Maker.
Run with a folder containing *_drive.csv, *-run.log, takes.json and video.json.
Only the Python standard library is required. Individual capture sections may
also be checked before assembly with optional names on the command line.
"""
from pathlib import Path
import itertools, sys, json, math, csv

EXPECTED = {
    "city": ["Waterfront", "Sunset", "Nariman", "Churchgate", "Bay sweep", "Homeward", "Pick-up"],
    "hill": ["Jibhi", "Bridge", "Switchback", "Valley"],
    "trials": ["Contact", "Edge", "Stop"],
}
FPS = 30


def check(valid, message):
    if not valid:
        raise ValueError(message)


def review_take(name, rows):
    check(len(rows) > FPS, f"Short take {name}")
    for i, r in enumerate(rows):
        check(r["take_frame"] == i and all(map(math.isfinite, r.values())), f"{name} row {i}")
        check(0 <= r["throttle"] <= 1 and 0 <= r["brake"] <= 1 and abs(r["steer_rad"]) <= .65, name+" controls")
        check(min(r[k] for k in ("fl_mm","fr_mm","rl_mm","rr_mm")) >= 0, name+" compression")
    # The HUD reports planar speed. Compare a trapezoid integral of that
    # quantity with the recorded XZ path, not 3D distance on the climb.
    steps = [math.hypot(a["x"]-b["x"],a["z"]-b["z"]) for a,b in zip(rows,rows[1:])]
    predicted = [(a["kmh"]+b["kmh"])/(7.2*FPS) for a,b in zip(rows,rows[1:])]
    residual = sum(steps)-sum(predicted)
    largest = max(abs(a-b) for a,b in zip(steps,predicted))
    check(largest < .23 and abs(residual) < .46, f"Motion mismatch {name} {residual} {largest}")
    impulse = max(row["impulse_Ns"] for row in rows)
    check(impulse>1000 if name=="Contact" else impulse==0, name+" impact")
    a,b=rows[0],rows[-1]
    if name in ["Pick-up","Stop","Edge"]:
        check(b["kmh"]<.75, name+" end speed")
    if name=="Pick-up":
        check(abs(b["station_m"]-988.6)<1.1, "position in practice box")
    if name=="Stop":
        check(14 < sum(steps) < 17, "60 km/h road brake")
    if name=="Edge":
        check(max(r["fl_mm"] for r in rows)>180, "wheel travel")
    if name in ("Bridge","Bay sweep"):
        check(all(row["cam"]==2 for row in rows), "bonnet view")
    detail = {"recorded_samples":len(rows),"start_m":a["station_m"],"end_m":b["station_m"],
              "distance_xz_m":round(sum(steps),4),"speed_integral_m":round(sum(predicted),4),
              "path_minus_integral_m":round(residual,5),"max_step_residual_m":round(largest,5),
              "peak_kmh":max(r["kmh"] for r in rows),"last_kmh":b["kmh"],"peak_contact_Ns":impulse,
              "max_front_left_mm":max(r["fl_mm"] for r in rows),"camera_mode":int(a["cam"])}
    print("TAKE_OK",name,detail["recorded_samples"],detail["distance_xz_m"],detail["path_minus_integral_m"])
    return detail


def audit(folder, parts):
    chapters=[]
    report={}
    offset=0
    for s in parts:
        with (folder/(s+"_drive.csv")).open(newline="") as f:
            rows=list(csv.DictReader(f))
        check(all(int(r["frame"])==i for i,r in enumerate(rows)), s+" frame sequence")
        log=(folder/(s+"-run.log")).read_text()
        check(f"CAPTURE_DONE {s} {len(rows)} frames   flags=0" in log and f"MOVIE_OK {s}" in log, s+" log")
        names=[]
        for name, group in itertools.groupby(rows,key=lambda r:r["clip"]):
            names.append(name)
            frames=[{k:float(v) for k,v in r.items() if k!="clip"} for r in group]
            chapters.append((name,offset+max(0,int(frames[0]["frame"])-2)))
            report[name]=review_take(name,frames)
        check(names==EXPECTED[s],s+" take order")
        offset+=len(rows)-3
    if parts==list(EXPECTED):
        takes=json.loads((folder/"takes.json").read_text())
        probe=json.loads((folder/"video.json").read_text())
        check([(r["take"],r["start_frame"])for r in takes["cuts"]]==chapters, "index")
        video=next(s for s in probe["streams"] if s["codec_type"]=="video")
        audio=next(s for s in probe["streams"] if s["codec_type"]=="audio")
        check(int(video["nb_frames"])==offset==takes["frames"], "frame count")
        check(video["avg_frame_rate"]=="30/1" and video["codec_name"]=="h264", "video format")
        check(audio["codec_name"]=="aac" and int(audio["sample_rate"])==48000, "audio format")
        for stream in (video,audio):
            check(abs(float(stream["start_time"]))<.0005, "start time")
            check(abs(float(stream["duration"])-offset/FPS)<.0335,"duration")
        check(len(probe["chapters"])==len(chapters),"chapter count")
        for idx,((name,frame),chapter) in enumerate(zip(chapters,probe["chapters"])):
            check(abs(frame/FPS-float(chapter["start_time"]))<.003,name+" chapter start")
            check(abs(takes["cuts"][idx]["end_exclusive"]/FPS-float(chapter["end_time"]))<.003,name+" chapter end")
            check(chapter["tags"]["title"]==takes["cuts"][idx]["title"],name+" chapter title")
        result={"fps":FPS,"frames":offset,"width":video["width"],"height":video["height"],
                "seconds":offset/FPS,"chapters":len(chapters),"traces":report}
        (folder/"motion_audit.json").write_text(json.dumps(result,indent=2)+"\n")
        print("VIDEO_AUDIT_OK",len(chapters),"takes",offset,"frames")


if __name__=="__main__":
    audit(Path(sys.argv[1]),sys.argv[2:] or list(EXPECTED))
