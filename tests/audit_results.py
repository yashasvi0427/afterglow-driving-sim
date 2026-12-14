"""Recompute selected simulator metrics directly from logged samples.
Works with Python 3.10+ and the extracted measurement directory alone.
"""
import csv, hashlib, json, math, statistics, sys
from pathlib import Path
from collections import defaultdict

def load(p): return json.loads(p.read_text())
def require(ok,message):
    if not ok: raise ValueError(message)

def near(a,b,tolerance,label):
    require(abs(a-b)<=tolerance,f"{label}: {a} versus {b} (limit {tolerance})")

def rows(p):
    with p.open(newline='') as f:
        yield from csv.DictReader(f)

def audit(folder):
    geo=load(folder/'map.json')
    dynamics=load(folder/'dynamics.json')
    road=load(folder/'road.json')
    rate=dynamics["physics_hz"]
    require(rate==120 and road['physics_hz']==rate,"physics rate")
    require(not dynamics['failures'] and not road["failures"],"failed checks")
    require(dynamics["version"]==road["version"],"mixed versions")
    observed=dynamics["observations"]
    by_case=defaultdict(list)
    for row in rows(folder/'telemetry.csv'):
        by_case[(row['case'],row['body'])].append(row)
    report={"checks":dynamics["checks"]+road["checks"],"hz":rate,"cases":len(observed),
            "fixture_rows":sum(len(v) for v in by_case.values()),"recomputed":{}}
    require(sum(len(v) for (_,body),v in by_case.items() if body=='A')==dynamics['simulated_ticks'],"fixture row count")
    for (name,body),data in by_case.items():
        require(all(int(r['tick'])==i+1 for i,r in enumerate(data)),f'non-consecutive tick in {name}')
        for row in data:
            require(all(math.isfinite(float(v)) for k,v in row.items() if k not in ['case','body']),"nonfinite trace")
    for name in ('dry_brake_30','dry_brake_60','wet_brake_30','wet_brake_60'):
        case=observed[name]
        data=by_case[name,'A']
        stopped=next(i for i,r in enumerate(data) if abs(float(r['vz']))<.140005)
        near((stopped+1)/rate,case['s'],1.01/rate,name+" stop time")
        # The first trace point follows one physics step. Allow up to one
        # step to the initial longitudinal coordinate. Record the residual.
        span=float(data[0]['z'])-float(data[stopped]['z'])
        start_step=case['speed_kmh']/3.6/rate
        near(span,case['m'],start_step+.007,name+" brake distance")
        max_axle=max(float(r['fl_load_N'])+float(r['fr_load_N']) for r in data)
        near(max_axle,case['front_peak_N'],.01,name+" front load")
        report['recomputed'][name]={'trace_span_m':round(span,5),'unlogged_start_m':round(case['m']-span,5),
          'stop_tick':stopped+1,'front_peak_N':round(max_axle,3),'control_6mps2_m':round((case['speed_kmh']/3.6)**2/12,4)}
    static=1200*9.81*(1.355/2.43)/2/34200
    for name in [key for key in observed if key.startswith('edge_')]:
        data=by_case[name,'A']
        case=observed[name]
        approach=data[case['hit_tick']-1:]
        bump=1000*(max(float(r['fl_compression_m']) for r in approach)-static)
        roll=max(abs(math.degrees(float(r['roll']))) for r in data)
        near(bump,case['bump_mm'],.011,name+" max FL")
        near(roll,case['roll_deg'],.002,name+" body roll")
        report['recomputed'][name]={'bump_mm':round(bump,3),'roll_deg':round(roll,4)}
    for name in ['impact_40_30_000','impact_40_10_000','impact_40_10_108','glance_friction_37','glance_friction_00']:
        case=observed[name]
        a,b=by_case[name,'A'],by_case[name,'B']
        hit=case['hit_tick']
        entry,exit_=[[float(data[j]['vz']) for data in [a,b]] for j in [hit-2,hit+2]]
        loss=.6*sum(v*v-w*w for v,w in zip(entry,exit_))
        if name.startswith("impact"):
            near(loss,case['longitudinal_loss_kJ'],.001,name+' axial energy')
            near(-exit_[0]*3.6,case['a_after_kmh'],.001,name+' outgoing speed A')
            near(-exit_[1]*3.6,case['b_after_kmh'],.001,name+' outgoing speed B')
        near(math.dist(case["a_impulse_Ns_xyz"],[-x for x in case["b_impulse_Ns_xyz"]]),0,1.,name+" impulse pair")
        near(max(float(r["peak_ns"]) for r in a),case['peak_contact_Ns'],.01,name+" magnitude")
        report["recomputed"][name]={'longitudinal_loss_kJ':round(loss,5),'event_tick':hit}
    require(sum(1 for _ in rows(folder/'road.csv'))+round(road['results']['pickup']['seconds']*rate)==road['ticks'],"operator rows")
    if (folder/'routes.json').exists():
        trips=load(folder/'routes.json')
        require(trips['failures']==0 and len(trips['routes'])==4,"incomplete trips")
        counts=defaultdict(int)
        errors=defaultdict(list)
        for row in rows(folder/'routes.csv'):
            key=row['trip']
            counts[key]+=1
            require(int(row['tick'])==counts[key]*12,"trip intervals")
            errors[key].append(float(row['error_m']))
        report["drives"]={}
        for name,entry in trips['routes'].items():
            require(entry['pass'] and entry['goal_reached'] and not entry['recoveries'] and not entry['wrong_side_ticks'] and not entry['impacts'],name)
            near(abs(entry['station_start']-entry['station_goal']),geo[name.split('_')[0]]['horizontal_m']-24.,.005,name+" gates")
            require(abs(entry['station_final']-entry['station_goal'])<1.1,name+" finish")
            require(counts[name]==round(entry['simulated_s']*rate)//12,"trip row count")
            rms=math.sqrt(statistics.mean(x*x for x in errors[name]))
            near(rms,entry['rms_error_m'],.003,name+" decimated RMS")
            report['drives'][name]={'samples':counts[name],'rms_m':round(rms,5)}
    if (folder/'performance.json').exists():
        perf=load(folder/'performance.json')
        timings=defaultdict(list)
        for r in rows(folder/'frames.csv'): timings[r['profile']].append(float(r['real_ms']))
        require(len(timings)==len(perf['runs'])==4,"profiles")
        for key,t in timings.items():
            info=perf['runs'][key]
            require(len(t)==info['frames'] and min(t)>0,key)
            near(1000/statistics.mean(t),info['fps'],.001,key+' throughput')
            near(sorted(t)[math.ceil(len(t)*.95)-1],info['frame_ms_p95'],.002,key+" p95")
        report["frame_count"]=sum(map(len,timings.values()))
    return report

if __name__=='__main__':
    base=Path(sys.argv[1])
    findings=audit(base)
    if len(sys.argv)>2:
        repeat=Path(sys.argv[2])
        matches={}
        for key in ('telemetry.csv','road.csv'):
            checksum=lambda p: hashlib.sha256((p/key).read_bytes()).hexdigest()
            matches[key]=checksum(base)==checksum(repeat)
        findings["bitwise_repeat"]=matches
    (base/'audit.json').write_text(json.dumps(findings,indent=2)+"\n")
    print("LOG_AUDIT_OK",findings["checks"],"assertions",findings['fixture_rows'],"sensor rows",findings.get('bitwise_repeat',''))
