"""Independently re-read every timed draw and compare frame quantiles."""
import csv, json, math, statistics, sys
from collections import defaultdict
from pathlib import Path


def check(ok, why):
    if not ok:
        raise ValueError(why)


def verify(root, size, count):
    raw=json.loads((root/'performance.json').read_text())
    check(f"{raw['width']}x{raw['height']}"==size,"window size")
    check(raw['physics_hz']==120 and raw['physics_cap_per_frame']==16 and raw['warmup_frames']==14,"settings")
    check(raw['display']!="headless","graphical display")
    keys=["marine_quality","marine_economy","jibhi_quality","jibhi_economy"]
    frames=defaultdict(list)
    with (root/'frames.csv').open(newline="") as f:
        for row in csv.DictReader(f):
            k=row.pop('profile')
            v={key:float(value) for key,value in row.items()}
            check(v['frame']==len(frames[k]) and all(map(math.isfinite,v.values())),k+" sequence")
            check(v["primitives"]>0 and v["draw_calls"]>0 and v["real_ms"]>0,k+" render")
            frames[k].append(v)
    check(list(frames)==keys and sorted(keys)==sorted(raw["runs"]),"run order and profile names")
    result={"resolution":size,"frames_per_profile":count,"profiles":{}}
    for key in keys:
        rows=frames[key]
        info=raw['runs'][key]
        check(len(rows)==info['frames']==count,key+" frame count")
        check(info['hits']==0,key+" car made contact")
        t=sorted(row['real_ms'] for row in rows)
        fps=1000./statistics.mean(t)
        check(abs(fps-info['fps'])<.002,key+" fps")
        for p in (50,95,99):
            observed=t[math.ceil(len(t)*p/100)-1]
            check(abs(observed-info[f'frame_ms_p{p}'])<.002,key+" quantile")
        ticks=[r['sim_ticks_elapsed'] for r in rows]
        steps=[b-a for a,b in zip([0.,*ticks],ticks)]
        check(all(0<=x<=16 for x in steps) and ticks[-1]==info['cpu_ticks'],key+" tick increments")
        check(rows[-1]['station_m']-rows[0]['station_m']>0,key+" no progress")
        for name,field in [('draw_calls','calls_p50'),('primitives','primitives_p50')]:
            check(sorted(r[name] for r in rows)[math.ceil(len(rows)/2)-1]==info[field],key+" median "+name)
        result['profiles'][key]={"fps":round(fps,3),"wall_s":round(sum(t)*.001,5),
            "p95_ms":round(t[math.ceil(len(t)*.95)-1],3),"frames_at_tick_cap":steps.count(16),
            "simulated_s":round(ticks[-1]/120.,5),"ticks_per_wall_s":round(ticks[-1]*fps/count,3)}
    return result


if __name__=="__main__":
    base=Path(sys.argv[1])
    summary=verify(base,sys.argv[2],int(sys.argv[3]))
    (base/"display_audit.json").write_text(json.dumps(summary,indent=2)+"\n")
    print('DISPLAY_AUDIT_OK',summary['resolution'],summary["frames_per_profile"]*4,'draw intervals')
