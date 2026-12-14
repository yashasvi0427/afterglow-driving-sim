"""Collect a small set of actual blocks and the far shore for the bay view.
Not required at run time. Requires the same western extract used by clip.py.
Units are metres in the Marine Drive local frame. Unspecified heights stay null.
"""
from pathlib import Path
import json, sys, re, hashlib
import numpy as np
import osmium as osm
from scipy.spatial import cKDTree
from shapely.geometry import Polygon, LineString
from compile import DATA, geo

def attr(v):
    if v is None: return None
    match = re.fullmatch(r'(\d+([.]\d+)?)\s*m?', v)
    return round(float(match[1]), 2) if match else None

def main(src):
    street=json.loads((DATA/"marine.json").read_text())
    assert hashlib.sha256(src.read_bytes()).hexdigest()==street["sha256"]
    pos=np.asarray(street['rows'])
    tree=cKDTree(pos[:,[1,3]])
    convert,_,_ = geo("marine")
    target={k:street[k] for k in ("projection","license","timestamp","sha256")}
    target["lots"]=[]
    target["coast"]=[]
    target["guide"]="Lot records are [OSM way, station, lateral offset, length along street, depth, tagged levels, tagged height in m, simplified footprint xz]. Heights are nullable."
    fp=osm.FileProcessor(str(src)).with_locations('flex_mem')
    fp.with_filter(osm.filter.EntityFilter(osm.osm.WAY))
    fp.with_filter(osm.filter.KeyFilter('building','natural'))
    for way in fp:
        coastal=way.tags.get('natural')=='coastline'
        if not (coastal or 'building' in way.tags): continue
        if len(way.nodes)<2: continue
        p=way.nodes[0].location
        if not p.valid(): continue
        box=(72.766,18.91,72.843,18.984) if coastal else (72.806,18.921,72.833,18.96)
        if not (box[0] <= p.lon <= box[2] and box[1]<=p.lat<=box[3]): continue
        coords=convert(np.array([[pt.lon,pt.lat] for pt in way.nodes if pt.location.valid()]))
        if coastal:
            xyz=LineString(coords).simplify(13.)
            if xyz.length>8:
                target["coast"].append([way.id,np.round(np.array(xyz.coords),1).tolist()])
            continue
        if len(coords)<4 or way.id in [int(k) for k in street["marks"]]: continue
        pg=Polygon(coords)
        if not pg.is_valid or pg.area<91.: continue
        center=np.array(pg.centroid.coords[0])
        dist,i=tree.query(center)
        if dist>332 or i==0 or i>=len(pos)-1: continue
        lateral=(pos[i+1,[1,3]]-pos[i-1,[1,3]])
        lateral/=np.linalg.norm(lateral)
        normal=np.array([-lateral[1],lateral[0]])
        offset=pos[i,[1,3]]
        u,v=(coords-offset)@lateral,(coords-offset)@normal
        if min(v)<pos[i,4]+pos[i,6]+3.5 or np.ptp(u)>168. or np.ptp(v)>172.: continue
        levels=attr(way.tags.get('building:levels'))
        height=attr(way.tags.get('height'))
        points=np.round(np.array(pg.simplify(1.55).exterior.coords)[:-1],1)
        target["lots"].append([way.id,round(float(pos[i,0]+(min(u)+max(u))*.5),1),
            round(float(min(v)),1),round(float(np.ptp(u)),1),round(float(np.ptp(v)),1),levels,height,points.tolist()])
    target["lots"].sort(key=lambda a:a[1])
    out=DATA/"bay.json"
    out.write_text(json.dumps(target,ensure_ascii=False,separators=(',',':'))+'\n')
    print(len(target["lots"]), "footprints", len(target["coast"]), "coast sections", out.stat().st_size, "bytes")
    print("Near frontages by km",np.histogram([v[1] for v in target['lots'] if v[2]<49.],bins=[0,1000,2000,3000,4000])[0])
    print("Shore",[(a[1][0],a[1][-1]) for a in target["coast"] if len(a[1])>5][:15])
if __name__=="__main__": main(Path(sys.argv[1]))
