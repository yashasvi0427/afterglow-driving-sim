"""Optional detailed source-to-built alignment review. All input is offline.
Run with the same numpy / pyproj / shapely dependencies as the compiler.
The distances here do not quantify survey error or legal vehicle access.
"""
from pathlib import Path
import json,sys
from collections import defaultdict, Counter
import numpy as np
from shapely.geometry import LineString, Point
from compile import DATA, geo, chain


def compare(raw,built):
    line=LineString(built)
    original=LineString(raw)
    dist=[line.distance(Point(p)) for p in raw]
    # Densify the reverse comparison at metre intervals to catch cuts
    # across a bend even if neither endpoint deviates from the raw way.
    reverse=[original.distance(line.interpolate(s)) for s in np.linspace(0,line.length,1+int(line.length))]
    return {"raw_vertices":len(raw),"raw_plan_length_m":round(original.length,3),
            "built_plan_length_m":round(line.length,3),
            "raw_to_built_max_m":round(max(dist),3),"raw_to_built_p95_m":round(float(np.percentile(dist,95)),3),
            "built_to_raw_max_m":round(max(reverse),3),"built_to_raw_p95_m":round(float(np.percentile(reverse,95)),3)}


def inspect(name,markers):
    doc=json.loads((DATA/(name+'.json')).read_text())
    src=json.loads((DATA/(name+'.osm.json')).read_text())
    project,inverse,definition=geo(name)
    assert definition==doc['projection']
    rows=np.asarray(doc['rows'])
    xy=rows[:,[1,3]]
    hill=name=='jibhi'
    alignments=[xy]
    if not hill:
        # Same centred chord that determines lateral offsets in Course.gd.
        tangents=np.gradient(xy,axis=0)
        normals=np.c_[-tangents[:,1],tangents[:,0]]
        normals/=np.linalg.norm(normals,axis=1)[:,None]
        alignments.append(xy+normals*rows[:,4:5])
    keys=['ways'] if hill else ['northbound','southbound']
    station=LineString(xy)
    results={}
    seen=set()
    for i,(key,road) in enumerate(zip(keys,alignments)):
        ids=doc[key]
        seen.update(ids)
        start,end=doc['node_limits'][i*2:i*2+2]
        offset0=src['ways'][str(ids[0])]['nodes'].index(start)
        offset1=src['ways'][str(ids[-1])]['nodes'].index(end)
        ll,lanes,way,nodes=chain(src,ids,first=offset0,last=offset1,oneway=not hill)
        pr=project(ll)
        assert np.max(np.abs(inverse(pr)-ll))<1e-8
        if key=='southbound':
            fraction=doc['south_start_fraction']
            assert 0.0<=fraction<=1.0
            pr[0]+=fraction*(pr[1]-pr[0])
        assert np.max(np.abs(inverse(pr[[0,-1]])-doc['limits_ll'][2*i:2*i+2]))<6e-8
        road_label='climb' if hill else key
        results[road_label]=compare(pr,road)
        # Compute the distribution by traversing consecutive node IDs.
        labels=defaultdict(float)
        for j,pair in enumerate(zip(pr,pr[1:])):
            label=src['ways'][str(way[j])]['tags'].get('name','NH 305')
            labels[label]+=float(np.linalg.norm(pair[0]-pair[1]))
        results[road_label]['names_m']={k:round(v,2) for k,v in labels.items()}
        print("DEVIATION",road_label,results[road_label],flush=True)
        assert max(results[road_label]['raw_to_built_max_m'],results[road_label]['built_to_raw_max_m'])<(6.0 if hill else 1.25)
    ways=[src['ways'][str(way)]['tags'] for way in seen]
    results['tag_counts']={tag:dict(Counter(i.get(tag,'unknown') for i in ways))
                           for tag in ['name','oneway','highway','lanes','width','surface','bridge','maxspeed','turn:lanes']}
    results['turn_rules']={rid:r for rid,r in src['restrictions'].items() if any(m[0]=='w' and m[1] in seen for m in r['members'])}
    results['points']={}
    for marker in markers:
        if marker['id'][0]!=('H' if hill else 'M'): continue
        p=Point(project(np.array([marker['geometry']['coordinates']]))[0])
        nearest=[LineString(road).distance(p) for road in alignments]
        results['points'][marker['id']]={"name":marker['properties']['name'],
            "station_m":round(station.project(p),1),"offset_to_axis_m":[round(v,1) for v in nearest],
            "verified_access":marker['properties']['verified_ground_access']}
        assert not marker['properties']['usable_as_vehicle_stop']
    results['station_length_m']=doc["rows"][-1][0]
    print("AUDIT",name,{k:results[k] for k in keys if k in results} if not hill else results["climb"])
    print("POINTS",name,json.dumps(results['points'],ensure_ascii=False))
    return results

if __name__=="__main__":
    points=json.loads((DATA.parent/'Afterglow-Locations.geojson').read_text())['features']
    result={name:inspect(name,points) for name in ['marine','jibhi']}
    Path(sys.argv[1]).write_text(json.dumps(result,indent=2,ensure_ascii=False)+"\n")
    print("ALIGNMENT_AUDIT_OK")
