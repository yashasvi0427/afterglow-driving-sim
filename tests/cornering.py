"""Post-process 120 Hz flat-pad observations. No Godot or NumPy needed.

Distances between three sampled centre-of-mass positions determine an
independent radius. Tyre force limits and weight transfer use the game
specification in hatch_spec.gd. These checks are for this particular model.
"""
import csv, json, math, sys, statistics
from pathlib import Path
from collections import defaultdict

HZ=120
MASS, GRAVITY, HEIGHT, TRACK, RADIUS = 1200., 9.81, .535, 1.482, .307
TIRES=('fl','fr','rl','rr')

def require(test, detail):
    if not test:
        raise ValueError(detail)

def speed(row):
    return math.hypot(row['vx_mps'],row['vz_mps'])

def mean(rows,fn):
    return statistics.fmean(fn(s) for s in rows)

def radius(a,b,c):
    # R = abc/(4A) for the triangle through three non-collinear points.
    x,y,z=[(p['x_m'],p['z_m']) for p in (a,b,c)]
    twice_area=abs((y[0]-x[0])*(z[1]-x[1])-(y[1]-x[1])*(z[0]-x[0]))
    require(twice_area>.01,"insufficient curvature")
    return math.dist(x,y)*math.dist(y,z)*math.dist(x,z)/(2*twice_area)

def run(folder):
    cases=defaultdict(list)
    worst=0.
    with (folder/'cornering.csv').open(newline='') as f:
        for row in csv.DictReader(f):
            case=row.pop("case")
            v={k:float(x) for k,x in row.items()}
            require(v['tick']==len(cases[case])+1 and all(map(math.isfinite,v.values())),case+" row")
            require(v['up_y']>.7 and v['y_m']>.32,case+" balance")
            for tire in TIRES:
                n=v[tire+'_load_N']
                mu=.99*v['mu_factor']*max(.8,min(1.12,1.-.075*(n/3000.-1.)))
                demand=v[tire+'_force_N']/max(.001,n*mu)
                require(0.<=demand<1.0001 and n>=0,case+" traction envelope")
                worst=max(worst,demand)
            cases[case].append(v)
    require(len(cases)==9 and all(len(rows)==1200 for rows in cases.values()),"case lengths")
    out={"physics_hz":HZ,"rows":sum(map(len,cases.values())),"largest_friction_ratio":worst}
    tests=out["experiments"]={}
    for case,rows in cases.items():
        if case.endswith("_launch"):
            split=next(r for r in rows if speed(r)*3.6>=60.)['tick']/HZ
            restricted=sum(any(r[t+'_limited'] for t in ('fl','fr')) for r in rows)/HZ
            tests[case]={"to60_s":split,"limited_s":restricted,"kmh_at_10s":speed(rows[-1])*3.6,
                         "max_abs_offset_m":max(abs(r['x_m']) for r in rows),"highest_gear":int(max(r['gear'] for r in rows))}
            require(tests[case]["max_abs_offset_m"]<.15,case+" lateral drift")
        elif case.startswith('lift'):
            pulse=rows[841:906]
            tail=rows[841:]
            locked=sum(max(abs(r[t+'_rad_s']*RADIUS) for t in ('rl','rr'))<.25 and speed(r)>2. for r in pulse)
            tests[case]={"rear_lock_samples":locked,"speed_at_lift_kmh":speed(rows[839])*3.6,
                         "yaw_peak_rad_s":max(abs(r["yaw_rate_rad_s"]) for r in tail),
                         "final_kmh":speed(rows[-1])*3.6,"peak_side_slip_rad":max(abs(r[t+"_slip_angle_rad"]) for t in ("rl","rr") for r in tail)}
        else:
            last=rows[720:]
            direction=1 if case.endswith('left') else -1
            yaw=direction*mean(last,lambda r:r["yaw_rate_rad_s"])
            v=mean(last,speed)
            outer=('fr','rr') if direction>0 else ('fl','rl')
            inner=('fl','rl') if direction>0 else ('fr','rr')
            f=lambda row,pair:sum(row[t+'_load_N'] for t in pair)
            outside=mean(last,lambda r:f(r,outer))
            inside=mean(last,lambda r:f(r,inner))
            shift=(outside-inside)*.5
            a=mean(last,lambda r:direction*r["yaw_rate_rad_s"]*speed(r))
            measured=radius(rows[719],rows[959],rows[-1])
            require(yaw>.05 and outside>inside>200,case+" turn and load transfer")
            require(abs(outside+inside-MASS*GRAVITY)<.025*MASS*GRAVITY,case+" vertical balance")
            tests[case]={"mean_kmh":3.6*v,"yaw_rad_s":yaw,"radius_xz_m":measured,
                         "radius_yaw_m":v/yaw,"corner_mps2":a,"outer_N":outside,"inner_N":inside,
                         "load_shift_N":shift,"moment_estimate_N":MASS*HEIGHT*a/TRACK,
                         "roll_deg":mean(last,lambda r:math.degrees(math.asin(abs(r["right_y"])))),
                         "mean_rack_rad":abs(mean(last,lambda r:r['steer_rad']))}
            if not case.endswith("tight"):
                require(abs(measured/(v/yaw)-1)<.035,case+" yaw versus positions")
                require(abs(shift/(MASS*HEIGHT*a/TRACK)-1.)<.2,case+" lateral moment")
    require(tests["wet_launch"]["limited_s"]>tests["dry_launch"]["limited_s"],"front torque limiting")
    require(tests["wet_launch"]["to60_s"]>tests["dry_launch"]["to60_s"],"wet 0–60")
    for key in ['yaw_rad_s','radius_xz_m','load_shift_N']:
        require(abs(tests['dry_left'][key]/tests['dry_right'][key]-1.)<.02,key+' symmetry')
    require(tests["wet_tight"]["corner_mps2"]<tests["dry_tight"]["corner_mps2"],"wet saturation")
    require(tests["lift_park"]["rear_lock_samples"]>tests["lift_only"]["rear_lock_samples"],"rear brake action")
    require(tests["lift_park"]["yaw_peak_rad_s"]>tests["lift_only"]["yaw_peak_rad_s"],"lift comparison")
    return out

if __name__=="__main__":
    path=Path(sys.argv[1])
    result=run(path)
    (path/'cornering.json').write_text(json.dumps(result,indent=2)+"\n")
    for key,values in result['experiments'].items():
        print("PAD",key,' '.join(f"{k}={x:.4f}" for k,x in values.items()))
    print("CORNERING_OK",result['rows'],"ticks, peak F/(mu N)",result['largest_friction_ratio'])
