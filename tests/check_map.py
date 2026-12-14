"""Offline integrity and geometry checks, Python standard library only."""
import json
import math
import hashlib
import sys
from pathlib import Path
import struct
import zlib

DATA = Path(__file__).resolve().parents[1]/'data'
ROADS = DATA / "roads"
def load(p): return json.loads(p.read_text())
def sha(p): return hashlib.sha256(p.read_bytes()).hexdigest()
def require(value, reason):
    if not value: raise ValueError(reason)

def road(key):
    src=load(ROADS/(key+'.osm.json'))
    layer=load(ROADS/(key+'.json'))
    require(src["sha256"]==layer["sha256"],"stale extract")
    require(src["osm_timestamp"]==layer["timestamp"],"stale date")
    mountain=key=="jibhi"
    routes=[layer["ways"]] if mountain else [layer["northbound"],layer["southbound"]]
    for index,seq in enumerate(routes):
        previous=None
        for way in seq:
            info=src['ways'][str(way)]
            t=info["tags"]
            require(t.get("motor_vehicle") not in ("no","private"),"access")
            require(t.get('oneway','no')==('no' if mountain else 'yes'),"one way")
            if mountain: require(t.get("ref")=="NH305","road number")
            require(all(str(n) in src["nodes"] for n in info["nodes"]),"unresolved node")
            if previous is not None: require(info["nodes"][0]==previous,"disconnected")
            previous=info["nodes"][-1]
        lo,hi=layer["node_limits"][index*2:index*2+2]
        require(lo in src['ways'][str(seq[0])]["nodes"],"entry not on way")
        require(hi in src['ways'][str(seq[-1])]["nodes"],"exit not on way")
        for restriction in src["restrictions"].values():
            parts=[m[1] for m in restriction["members"] if m[0]=='w']
            if restriction["tags"].get("restriction","").startswith("no_") and len(parts)>=2:
                require(all(seq[i:i+len(parts)]!=parts for i in range(len(seq))),"forbidden way sequence")
    rows=layer["rows"]
    if not mountain:
        fraction=layer["south_start_fraction"]
        require(0<=fraction<=1,"return extends beyond source")
        # Independent endpoint regression in the small neighbourhood of
        # the north cap. Convert the offset between the two WGS84 limits
        # to local metres here without requiring projection libraries.
        a,b=layer['limits_ll'][1:3]
        delta=complex((b[0]-a[0])*111320*math.cos(math.radians(a[1])),(a[1]-b[1])*110694)
        tangent=complex(rows[-1][1]-rows[-2][1],rows[-1][3]-rows[-2][3])
        require(abs(delta-1j*tangent*rows[-1][4]/abs(tangent))<.65,"return cap off axis")
        way=src['ways'][str(layer['southbound'][0])]
        p,q=[src['nodes'][str(n)] for n in way['nodes'][:2]]
        require(max(abs((x+fraction*(y-x))*1e-7-z) for x,y,z in zip(p,q,b))<7e-8,"return disconnected")
    grades=[]
    length_3d=0.
    worst=0.
    shortest=math.inf
    bends=[]
    last_chord=None
    for previous,p in zip(rows,rows[1:]):
        require(all(math.isfinite(v) for v in p),"non-finite")
        ds=p[0]-previous[0]
        dx,dy,dz=[p[i]-previous[i] for i in [1,2,3]]
        ds_ground=math.hypot(dx,dz)
        require(.45<ds<3.2 and abs(ds-ds_ground)<.003,"station distance")
        shortest=min(shortest,ds)
        grades.append(100*dy/ds)
        # Nonuniform sampling at the hairpins. Use the circumcircle through
        # three consecutive points, not a one-sided length/angle estimate.
        chord=complex(dx,dz)
        if last_chord is not None:
            cross=abs((last_chord*chord.conjugate()).imag)
            if cross>1e-9:
                radius=abs(last_chord)*abs(chord)*abs(last_chord+chord)/(2*cross)
                bends.append((radius,previous[0]))
        last_chord=chord
        length_3d+=math.hypot(ds_ground,dy)
        require(min(p[5:7])>3.25,"carriageway")
        if not mountain: require(p[4]>=p[5]+p[6]+1.14,"insufficient median")
        worst=max(worst,abs(ds-ds_ground))
    require(min(bends)[0]>5.95,"hairpin radius")
    require(max(map(abs,grades))<17.9,"grade envelope")
    return {"source_date":layer["timestamp"],"sha256_extract":src["sha256"],"ways_in_clip":len(src["ways"]),
        "restrictions":len(src["restrictions"]),"unique_ways_used":len(set(sum(routes,[]))),
        "stations":len(rows),"horizontal_m":rows[-1][0],"length_3d_m":round(length_3d,3),
        "min_station_step_m":round(shortest,3),"min_radius_m":round(min(bends)[0],3),"tightest_station_m":min(bends)[1],"grade_pct":[round(min(grades),3),round(max(grades),3)],
        "rise_m":rows[-1][2]-rows[0][2],"rounding_error_m":round(worst,5),
        "route_limits_lonlat":layer["limits_ll"],"max_smoothing_error_m":layer["smoothing_offset_m"]}

def main():
    original=DATA/'Afterglow-Locations.geojson'
    require(sha(original)=="b42e953b02a2543ed9944a99863e019d5451e2ae475044d3b5fdf4d8e4cb8a81","nine-point file changed")
    mountains=load(ROADS/'hills.json')
    require(sha(ROADS/'hills.bin')==mountains["sha256"],"terrain package changed")
    mesh=zlib.decompress((ROADS/'hills.bin').read_bytes())
    require(mesh[:4]==b'AGH1' and struct.unpack_from('<I',mesh,4)[0]==mountains["chunks"],"unknown terrain format")
    require(mountains["clearance_min_m"]>.11 and mountains["probes"]>=285000,"unverified road cut")
    report={k:road(k) for k in ['marine','jibhi']}
    bay=load(ROADS/'bay.json')
    require(bay['sha256']==report["marine"]["sha256_extract"],"coastline vintage")
    report["original_points_sha256"]=sha(original)
    report["terrain"]={k:mountains[k] for k in ["sha256","probes","clearance_min_m","vertices","triangles","trees"]}
    report["additional_footprints"]=len(bay["lots"])
    report["coastline_segments"]=len(bay["coast"])
    if len(sys.argv)>1:
        out=Path(sys.argv[1])
        out.mkdir(parents=True,exist_ok=True)
        (out/"map.json").write_text(json.dumps(report,indent=2)+"\n")
    print("MAP_OK",json.dumps({key:{k:report[key][k] for k in ("horizontal_m","length_3d_m","min_radius_m","grade_pct")} for key in ['marine','jibhi']}))

if __name__=="__main__": main()
