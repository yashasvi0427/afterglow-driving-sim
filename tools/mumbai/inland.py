"""Recover joined rings for inland water from the pinned extract.

The primary way crop already contains simple closed lakes. Collect only
relation areas here. Carry the islands along to the map and the shoreline.
Run: python tools/mumbai/inland.py western-zone-latest.osm.pbf DIR
"""
import gzip, hashlib, json, sys
from pathlib import Path
from cartography import read_database, projector, SEA_BOX
import shapely as geo

def extract(src,out):
    import osmium
    raw,marine=read_database()
    xz=projector(marine)
    digest=hashlib.sha256()
    with src.open("rb") as f:
        for b in iter(lambda:f.read(1<<20),b""):digest.update(b)
    if digest.hexdigest()!=marine["sha256"]:raise ValueError("snapshot mismatch")
    frame=geo.box(*SEA_BOX)
    areas=osmium.FileProcessor(str(src)).with_locations("flex_mem")
    areas.with_areas(osmium.filter.TagFilter(("natural","water")))
    areas.with_filter(osmium.filter.EntityFilter(osmium.osm.AREA))
    areas.with_filter(osmium.filter.TagFilter(("natural","water")))
    shoreline={}
    summary=[]
    for a in areas:
        if a.from_way():continue
        for i,outer in enumerate(a.outer_rings()):
            nodes=[[q.location.x,q.location.y] for q in outer]
            if len(nodes)<4 or not any(727550000<lon<730250000 and 188700000<lat<193300000 for lon,lat in nodes):continue
            inside=[[[q.location.x,q.location.y] for q in ring] for ring in a.inner_rings(outer)]
            shape=geo.Polygon(xz(nodes),[xz(r) for r in inside])
            if not frame.intersects(shape) or shape.area<80:continue
            name=a.tags.get('name:en',a.tags.get('name',''))
            ident='r%d.%d'%(a.orig_id(),i)
            shoreline[ident]=[name,nodes,inside]
            summary.append([int(shape.area),ident,name,len(inside),[int(j) for j in shape.centroid.coords[0]]])
    out.mkdir(parents=True,exist_ok=True)
    path=out/'inland.json.gz'
    payload=json.dumps(shoreline,separators=(',',':'),ensure_ascii=False).encode()
    path.write_bytes(gzip.compress(payload,compresslevel=8,mtime=0))
    report=dict(source=marine['sha256'],license=raw['meta']['license'],file_sha256=hashlib.sha256(path.read_bytes()).hexdigest(),
                timestamp=raw['meta']['timestamp'],rings=len(summary),fields=['area_m2','source','label','islands','centre'],features=sorted(summary,reverse=True))
    (out/'water-input.json').write_text(json.dumps(report,indent=2,ensure_ascii=False)+'\n')
    print('MULTIPOLYGON_WATER',len(summary),report['file_sha256'],flush=True)
    for item in report["features"][:12]:print(*item)

def lakes(raw,xz):
    root=Path(__file__).resolve().parent/'source'
    info=json.loads((root/'water-input.json').read_text())
    data=(root/'inland.json.gz').read_bytes()
    if raw["meta"]["sha256"]!=info["source"] or hashlib.sha256(data).hexdigest()!=info["file_sha256"]:
        raise ValueError("Water crop mismatched")
    clip=geo.box(*SEA_BOX)
    items=json.loads(gzip.decompress(data))
    for name,coast,holes in items.values():
        body=geo.Polygon(xz(coast),[xz(r) for r in holes])
        if not body.is_valid:body=geo.make_valid(body)
        yield body.intersection(clip)

if __name__=="__main__":extract(Path(sys.argv[1]),Path(sys.argv[2]))
