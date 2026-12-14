"""Extend the same OSM snapshot to citywide urban scenery.

Usage: python tools/mumbai/urban.py western-zone-latest.osm.pbf output
Only closed outlines, bridges and selected railway or pedestrian axes
are carried across. No uploader metadata, addresses or contact data.
"""
import json, gzip, sys, hashlib, time
from collections import Counter
from pathlib import Path
from cartography import read_database

BBOX=(72.768,18.885,73.000,19.300)
TAG_KEYS=("building","building:levels","height","leisure","landuse","natural",
    "railway","aeroway","historic","man_made","tourism","bridge","bridge:structure",
    "building:part","name:en","name","amenity","location","layer","tunnel","highway")
OPEN=("garden","pitch","park","playground","recreation_ground","golf_course","nature_reserve")
ZONE=("grass","forest","meadow","garden","recreation_ground","railway","harbour","industrial","cemetery","construction")


def extract(src,out):
    import osmium
    start=time.monotonic()
    raw,marine=read_database()
    sha=hashlib.sha256()
    with open(src,"rb") as f:
        for block in iter(lambda:f.read(1<<20),b""):sha.update(block)
    if sha.hexdigest()!=marine['sha256']:raise SystemExit("Wrong input snapshot")
    source=osmium.FileProcessor(str(src)).with_locations("flex_mem")
    source.with_filter(osmium.filter.EntityFilter(osmium.osm.WAY))
    source.with_filter(osmium.filter.KeyFilter('building','building:part','leisure','landuse','natural','railway',
        'aeroway','historic','man_made','bridge:structure','tourism','highway'))
    meta=raw['meta']
    structures={}
    classes=Counter()
    for w in source:
        if str(w.id) in raw['features']:continue
        if len(w.nodes)<2 or not w.nodes[0].location.valid():continue
        x,y=w.nodes[0].lon,w.nodes[0].lat
        if not BBOX[0]<=x<=BBOX[2] or not BBOX[1]<=y<=BBOX[3]:continue
        t={k:v for k,v in w.tags if k in TAG_KEYS}
        kind=''
        if w.is_closed() and len(w.nodes)>3:
            if t.get("building"):kind="building"
            elif t.get("landuse") in ZONE:kind="zone"
            elif t.get("natural") in ("wood","wetland","grassland","scrub"):kind="woods"
            elif t.get("leisure") in OPEN:kind="park"
            elif t.get("aeroway") in ("aerodrome","apron","terminal","taxiway","runway"):kind="airport"
            elif t.get("railway") in ("platform","station"):kind="station"
            elif 'historic' in t or 'tourism' in t or t.get('building:part') and 'height' in t:kind="feature"
        if not kind:
            if t.get("railway") in ("rail","subway","monorail","light_rail"):kind="track"
            elif t.get("aeroway") in ("runway","taxiway"):kind="runway"
            elif t.get("bridge:structure") or t.get("man_made") in ("bridge","pier","tower","chimney","breakwater"):kind="landmark"
            elif t.get("highway") in ("path","footway","pedestrian") and 72.804<x<72.815 and 18.975<y<18.988:kind="foot"
            else:continue
        if not all(a.location.valid() for a in w.nodes):continue
        if kind=="building" and t['building'] in ('hut','shed','roof','garage','garages','greenhouse','toilets','parking','carport','construction','no'):continue
        if kind=="building" and t['building'] in ('yes','apartments','house','residential','detached','terrace','dormitory','bungalow','semidetached_house','semidetached'):
            t.pop('name',None)
            t.pop('name:en',None)
        structures[str(w.id)]=[t,[[a.location.x,a.location.y] for a in w.nodes]]
        classes[kind]+=1
    out.mkdir(parents=True,exist_ok=True)
    report=dict(source=meta['sha256'],timestamp=meta["timestamp"],license=meta["license"],
                groups=classes,objects=len(structures))
    payload=json.dumps(dict(meta=report,features=structures),ensure_ascii=False,separators=(',',':')).encode()
    path=out/"harbour-districts.json.gz"
    path.write_bytes(gzip.compress(payload,compresslevel=8,mtime=0))
    report['file_sha256']=hashlib.sha256(path.read_bytes()).hexdigest()
    report['bytes']=path.stat().st_size
    (out/'district-input.json').write_text(json.dumps(report,indent=2,ensure_ascii=False)+'\n')
    print("DISTRICT_DATA",report,"seconds",round(time.monotonic()-start,3),flush=True)


def supplement(g):
    here=Path(__file__).resolve().parent/"source"
    path=here/"harbour-districts.json.gz"
    if g.region!="mumbai":return
    report=json.loads((here/"district-input.json").read_text())
    data=path.read_bytes()
    if hashlib.sha256(data).hexdigest()!=report['file_sha256']:raise ValueError("Invalid scenery supplement")
    raw=json.loads(gzip.decompress(data))
    if raw['meta']['source']!=g.raw['meta']['sha256']:raise ValueError("Different OSM snapshots")
    feature=raw['features']
    if not g.raw['features'].keys().isdisjoint(feature):raise ValueError("Repeated ways in supplement")
    g.raw['features'].update(feature)
    print("DISTRICT_DATA",report["objects"],report["file_sha256"],flush=True)


if __name__=="__main__":extract(Path(sys.argv[1]),Path(sys.argv[2]))
