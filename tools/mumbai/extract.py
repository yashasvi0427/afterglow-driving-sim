"""Build the offline street database. Full western PBF stays outside the repo.
    python tools/mumbai/extract.py western-zone-latest.osm.pbf outside-directory
No geocoding, network calls, private addresses, authors or identifiers of people.
"""
from pathlib import Path
import sys,json,hashlib,osmium,gzip,collections,time
BBOX=(72.768,18.885,73.000,19.300)
SOUTH=(72.786,18.889,72.862,18.997)
ROAD=set("motorway motorway_link trunk trunk_link primary primary_link secondary secondary_link tertiary tertiary_link unclassified residential service living_street road".split())
KEEP=set("""name name:en name:hi name:mr old_name highway ref layer bridge tunnel covered junction oneway oneway:motor_vehicle lanes lanes:backward lanes:forward turn:lanes turn:lanes:forward turn:lanes:backward width maxspeed sidewalk surface smoothness service access vehicle motor_vehicle motorcar motorcycle hgv bus taxi barrier toll crossing traffic_signals crossing:markings traffic_calming direction lit divider kerb amenity type restriction restriction:motorcar restriction:motor_vehicle restriction:motorcycle restriction:conditional except natural water landuse leisure building building:levels height historic tourism railway place man_made""".split())
def attrs(obj):return {a:b for a,b in obj.tags if a in KEEP}
def inside(x,y,bb):return bb[0]<=x<=bb[2] and bb[1]<=y<=bb[3]
def compact(v):return json.dumps(v,ensure_ascii=False,separators=(',',':'))
def main(src,out):
    budget=time.monotonic()
    out.mkdir(parents=True,exist_ok=True)
    marine=json.loads((Path(__file__).resolve().parents[2]/'data/roads/marine.json').read_text())
    sha=hashlib.sha256()
    with src.open("rb") as f:
        for b in iter(lambda:f.read(2**20),b''):sha.update(b)
    if sha.hexdigest()!=marine['sha256']:raise SystemExit("Verify new source independently before changing this snapshot")
    data=dict(bbox=BBOX,detail_bbox=SOUTH,source=src.name,sha256=sha.hexdigest(),
        license="© OpenStreetMap contributors. ODbL 1.0. Geofabrik Western Zone. See https://www.openstreetmap.org/copyright")
    ways={};nodes={};faces={};tagged={};turns={};places={}
    osm=osmium.FileProcessor(str(src)).with_locations('flex_mem')
    data['timestamp']=osm.header.get("osmosis_replication_timestamp")
    print(data,flush=True)
    osm.with_filter(osmium.filter.EntityFilter(osmium.osm.WAY | osmium.osm.RELATION))
    osm.with_filter(osmium.filter.KeyFilter('highway','restriction','restriction:motor_vehicle','restriction:motorcar','restriction:motorcycle','building','natural','amenity','landuse','leisure','historic','tourism','railway'))
    for obj in osm:
        if obj.is_relation():
            if obj.tags.get('type')!='restriction':continue
            ms=[[x.type,x.ref,x.role] for x in obj.members]
            if any(m[0]=='w' and m[1] in ways for m in ms):
                turns[obj.id]=[attrs(obj),ms]
            continue
        seq=obj.nodes
        if len(seq)<2 or not seq[0].location.valid():continue
        x,y=seq[0].lon,seq[0].lat
        road=obj.tags.get('highway','') in ROAD and obj.tags.get('area')!='yes'
        osm_nature=obj.tags.get('natural','')
        sea=osm_nature in ('coastline','water','bay','beach')
        detail=inside(x,y,SOUTH)
        if not (road or sea or detail or obj.tags.get('amenity')=='fuel'):continue
        if not inside(x,y,BBOX) and not any(q.location.valid() and inside(q.lon,q.lat,BBOX) for q in seq): continue
        if not all(q.location.valid() for q in seq):continue
        if road:
            ways[obj.id]=[attrs(obj),[p.ref for p in seq]]
            for p in seq:nodes[p.ref]=[p.location.x,p.location.y]
        elif sea or obj.tags.get('amenity')=='fuel' or detail and any(k in obj.tags for k in ('building','historic','landuse','leisure','tourism','railway','amenity')):
            faces[obj.id]=[attrs(obj),[[p.location.x,p.location.y] for p in seq]]
    print("streets",len(ways),"points",len(nodes),"other",len(faces),flush=True)
    pts=osmium.FileProcessor(str(src),osmium.osm.NODE)
    pts.with_filter(osmium.filter.KeyFilter('highway','barrier','crossing','traffic_calming','amenity','place','historic','tourism','railway'))
    for p in pts:
        if not p.location.valid():continue
        if p.id in nodes:tagged[p.id]=attrs(p)
        if not inside(p.lon,p.lat,BBOX):continue
        if p.tags.get('amenity') in ('fuel','bus_station','ferry_terminal') or p.tags.get('place') or p.tags.get('railway')=='station' or p.tags.get('tourism') in ('attraction','museum','viewpoint') or p.tags.get('historic') in ('memorial','monument'):
            places[p.id]=[p.location.x,p.location.y,attrs(p)]
    report=dict(meta=data,ways=len(ways),nodes=len(nodes),surfaces=len(faces),turns=len(turns),tags=len(tagged),poi=len(places),
        traffic_signals=sum(t.get("highway")=="traffic_signals" for t in tagged.values()),crossings=sum(t.get("highway")=="crossing" for t in tagged.values()),classes=collections.Counter(t['highway'] for t,_ in ways.values()))
    print(compact(report),flush=True)
    obj=dict(meta=data,ways=ways,nodes=nodes,features=faces,relations=turns,controls=tagged,places=places)
    with (out/"western-mumbai.json.gz").open("wb") as f:
        with gzip.GzipFile(filename='',fileobj=f,mtime=0,mode="wb",compresslevel=7) as w:w.write(compact(obj).encode())
    report['bytes']=(out/'western-mumbai.json.gz').stat().st_size
    (out/'extract.json').write_text(json.dumps(report,ensure_ascii=False,indent=2)+'\n')
    print("STREETS_EXTRACTED",report['bytes'],"bytes",round(time.monotonic()-budget,2),"s")
if __name__=="__main__":main(Path(sys.argv[1]),Path(sys.argv[2]))
