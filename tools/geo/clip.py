"""Read Geofabrik regional PBF extracts once into small, queryable study clips.
Usage: python tools/geo/clip.py DIR_WITH_PBFS [marine|jibhi]
Outputs retain WGS84 coordinates (1e-7 degrees), way order and OSM identifiers.
"""
import sys, hashlib, json, datetime
from pathlib import Path
from collections import Counter
import osmium as osm

AREAS = {
    "marine": ("western", (72.8106,18.9239,72.8280,18.9573)),
    "jibhi": ("northern", (77.3400,31.5520,77.3850,31.6005)),
}
ROOT = Path(__file__).resolve().parents[2]
KEEP = {'name','name:en','ref','highway','motor_vehicle','motorcar','vehicle','access','building','building:levels','height','oneway','surface','lanes','lanes:forward','lanes:backward','width','turn:lanes','maxspeed','bridge','tunnel','junction','layer','footway','sidewalk','kerb','crossing','natural','waterway','barrier','type','restriction','restriction:motor_vehicle','except','incline','traffic_signals','lit','divider','smoothness','shoulder','alt_name','old_name','service','sidewalk:left','sidewalk:right'}
def tags(obj):
    return {k:v for k,v in obj.tags if k in KEEP}

def clip(folder, region):
    side,(w,s,e,n) = AREAS[region]
    src = folder/(side+"-zone-latest.osm.pbf")
    digest = hashlib.sha256()
    with src.open('rb') as f:
        for block in iter(lambda:f.read(1024**2),b''): digest.update(block)
    handler = osm.FileProcessor(str(src)).with_locations("flex_mem")
    stamp = handler.header.get('osmosis_replication_timestamp')
    ds = dict(source=src.name,osm_timestamp=stamp,sha256=digest.hexdigest(),
              license='© OpenStreetMap contributors · ODbL 1.0 · https://www.openstreetmap.org/copyright',
              bbox=[w,s,e,n],nodes={},ways={},restrictions={},tagged={})
    ways = ds['ways']
    nodes = ds['nodes']
    handler.with_filter(osm.filter.EntityFilter(osm.osm.WAY | osm.osm.RELATION))
    handler.with_filter(osm.filter.KeyFilter('highway','building','barrier','natural','waterway','restriction','restriction:motor_vehicle'))
    print('Reading',src,stamp,flush=True)
    for obj in handler:
        if obj.is_relation():
            if obj.tags.get("type")!="restriction": continue
            mem=[[m.type,m.ref,m.role] for m in obj.members]
            if any(k=="w" and v in ways for k,v,_ in mem):
                ds['restrictions'][obj.id]=dict(tags=tags(obj),members=mem)
            continue
        pts=obj.nodes
        if len(pts)<2: continue
        # Keep whole ways touching the area. Skip tiny remote polygons cheaply.
        first=pts[0].location
        if not first.valid(): continue
        x,y=first.lon,first.lat
        if 'building' in obj.tags and not (w-.001 < x < e+.001 and s-.001 < y < n+.001): continue
        if not (w<=x<=e and s<=y<=n):
            if not any(q.location.valid() and w<=q.lon<=e and s<=q.lat<=n for q in pts): continue
        if not all(q.location.valid() for q in pts): continue
        ids=[]
        for q in pts:
            ids.append(q.ref)
            nodes[q.ref]=[q.location.x,q.location.y]
        ways[obj.id]=dict(tags=tags(obj),nodes=ids)
    # Filter in libosmium on the selected IDs to retain traffic control node tags.
    for obj in osm.FileProcessor(str(src),osm.osm.NODE).with_filter(osm.filter.IdFilter(list(nodes))):
        if len(obj.tags)>0:
            t=tags(obj)
            if t: ds['tagged'][obj.id]=t
    out=ROOT/'data'/'roads'/(region+'.osm.json')
    out.parent.mkdir(exist_ok=True)
    out.write_text(json.dumps(ds,ensure_ascii=False,separators=(',',':'))+'\n')
    print(region,{k:len(ds[k]) for k in ('nodes','ways','restrictions','tagged')},out.stat().st_size)
    print(Counter(i["tags"].get("highway") for i in ways.values()))
    print(Counter(i["tags"].get("name") for i in ways.values() if i["tags"].get("highway") in ('trunk','primary','secondary','tertiary','unclassified')).most_common(18))
if __name__=='__main__':
    for area in (sys.argv[2:] or AREAS): clip(Path(sys.argv[1]),area)
