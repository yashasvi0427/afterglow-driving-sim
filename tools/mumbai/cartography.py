"""Offline cartography. Convert the archived OSM crop into screen layers.

Only projected coordinates go into the game. World-space positive Z points
south. Clipping to a tile affects visibility, never road topology or access.
Generated at build time using the same metric projection as Marine Drive.
"""
from collections import defaultdict
from pathlib import Path
import hashlib, json, gzip, struct, sys, zlib
import numpy as np
import shapely as geo
import pyproj
from landmarks import LANDMARKS

ROOT = Path(__file__).resolve().parents[2]
SEA_BOX = (-5450, -41150, 18650, 4640)
CELL = 1060.
DATA_SHA = '4be792c42e730c218c22d6bd338694a34d7f974df4d12666c37126a7bc84efce'


def read_database():
    src = Path(__file__).resolve().parent / 'source/western-mumbai.json.gz'
    assert hashlib.sha256(src.read_bytes()).hexdigest() == DATA_SHA
    with gzip.open(src) as f:
        raw = json.load(f)
    marine = json.loads((ROOT/'data/roads/marine.json').read_text())
    assert raw['meta']['sha256'] == marine['sha256']
    return raw, marine


def projector(marine):
    crs = pyproj.Proj(marine['projection'])
    def xz(array):
        ll = np.asarray(array, dtype=np.float64).T * 1.e-7
        x, y = crs(ll[0].copy(), ll[1].copy())
        return np.stack((x,-y),axis=1)
    return xz


def project_nodes(raw, xz):
    key = list(map(int,raw['nodes']))
    coords = xz(list(raw['nodes'].values()))
    return dict(zip(key,coords))


def groups():
    return defaultdict(lambda: defaultdict(list))


def road_class(s):
    kind = s['highway']
    if kind.startswith(('motorway','trunk')):return 11
    if kind.startswith('primary'):return 10
    if kind.startswith('secondary'):return 9
    if kind.startswith('tertiary'):return 8
    if kind in ('residential','unclassified'):return 7
    return 6


def add_path(group, points, style, detail=.38):
    if len(points)<2:return
    if len(points)>2:
        points = geo.get_coordinates(geo.simplify(geo.LineString(points),detail,preserve_topology=False))
    # A midpoint bucket also retains a bound enclosing the actual end points.
    # Thus long bridges cannot disappear on the far side of a tile boundary.
    for a,b in zip(points,points[1:]):
        if abs(a[0]-b[0])+abs(a[1]-b[1]) < .02:continue
        key = (int((a[0]+b[0])//(CELL*2)),int((a[1]+b[1])//(CELL*2)))
        group[style][key].extend((a,b))


def fill(group, polygon, style, tol=.35):
    if polygon.is_empty or polygon.area < .4:return
    if not polygon.is_valid:polygon=geo.make_valid(polygon)
    for g in geo.get_parts(geo.simplify(polygon,tol)):
        if g.geom_type != 'Polygon' or g.area < .4:continue
        triangles = geo.get_parts(geo.constrained_delaunay_triangles(g))
        coords = geo.get_coordinates(triangles)
        if len(coords)==0:continue
        assert len(coords)==4*len(triangles)
        for a,b,c,_ in coords.reshape(-1,4,2):
            key = int(a[0]//CELL),int(a[1]//CELL)
            group[style][key].extend((a,b,c))


def binary(table,path):
    layers=[]
    counts={}
    for style,buckets in sorted(table.items()):
        for cell,points in sorted(buckets.items()):
            if not points:continue
            arr=np.asarray(points,dtype='<f4')
            assert np.isfinite(arr).all()
            counts[str(style)]=counts.get(str(style),0)+len(arr)
            layers.append(struct.pack('<4f3I',*arr.min(axis=0),*arr.max(axis=0),
                                      style,0,len(arr))+arr.tobytes())
    raw=struct.pack('<I',len(layers))+b''.join(layers)
    path.write_bytes(b'AG01'+struct.pack('<I',len(raw))+zlib.compress(raw,8))
    return dict(cells=len(layers),vertices=counts,bytes=path.stat().st_size,decoded_bytes=len(raw),
                sha256=hashlib.sha256(path.read_bytes()).hexdigest())

def shores(raw,xz):
    # Intersect individual lines before union. A nested geometry collection
    # passed to GEOSNode can crash affected GEOS releases on this clipping box.
    frame=geo.box(*SEA_BOX)
    coast=[geo.LineString(xz(points)).intersection(frame) for t,points in raw['features'].values() if t.get('natural')=='coastline']
    network=geo.union_all(coast+[frame.boundary])
    faces=list(geo.get_parts(geo.polygonize(geo.get_parts(network))))
    off=geo.Point(-4020,1800)
    ocean=next(g for g in faces if g.contains(off))
    assert 280e6 < ocean.area < 510e6
    land=frame.difference(ocean)
    assert 580e6 < land.area < 890e6 and land.contains(geo.Point(810,0))
    return land,coast


def names(raw,nodes,xz):
    result=[]
    for code,name,zone,words in LANDMARKS:
        ref=code[1:]
        if code[0]=='n':
            lon,lat,t=raw['places'][ref]
            pt=xz([[lon,lat],[lon,lat]])[0]
        else:
            t,points=raw['features'][ref]
            pt=geo.LineString(xz(points)).centroid.coords[0]
        result.append(dict(source=code,label=name,zone=zone,aliases=words,
                           x=round(float(pt[0]),2),z=round(float(pt[1]),2),
                           osm=t.get('name:en',t.get('name',''))))
    t,pts=raw['ways']['56683663']
    assert t['motorcycle']=='no' and 'Sea Link' in t['name']
    p=nodes[457459010]
    result.append(dict(source='w56683663@n457459010',label='Bandra–Worli Sea Link',zone='Central',
        x=round(float(p[0]),2),z=round(float(p[1]),2),osm=t['name'],aliases='Bandra Worli Sea Link Rajiv Gandhi BWSL'))
    return result


def atlas(raw,marine,path):
    projected=projector(marine)
    data=project_nodes(raw,projected)
    shore,coast=shores(raw,projected)
    sheet=groups()
    fill(sheet,shore,0,1.2)
    from inland import lakes
    for lake in lakes(raw,projected):
        fill(sheet,lake,1,.7)
    for g in coast:
        for line in geo.get_parts(g):
            add_path(sheet,geo.get_coordinates(line),5,.87)
    for k,(tags,xyz) in raw['features'].items():
        if len(xyz)<4 or xyz[0]!=xyz[-1]:continue
        if tags.get('natural')=='water':style=1
        elif tags.get('natural')=='beach':style=2
        elif tags.get('leisure') in ('park','playground','garden','pitch','stadium','recreation_ground') or tags.get('landuse') in ('grass','forest','village_green','recreation_ground'):style=3
        elif 'building' in tags:style=4
        else:continue
        try:
            p=geo.Polygon(projected(xyz))
            if p.area<(28 if style==4 else 152):continue
            fill(sheet,p,style,.76 if style==4 else 1.2)
        except geo.errors.GEOSException as e:
            raise RuntimeError('Failed to process '+k) from e
    for t,seq in raw['ways'].values():
        kind=road_class(t)
        if t.get('access') in ('private','military','permit','no','customers') or t.get('motor_vehicle')=='no':
            kind=6
        add_path(sheet,np.asarray([data[u] for u in seq]),kind,1.04 if kind>=9 else .68)
    directory=binary(sheet,path/'chart.bin')
    keys=names(raw,data,projected)
    info=dict(meta=raw['meta'],projection=marine['projection'],bounds=SEA_BOX,
              ids_sha256=DATA_SHA,places=keys,cartography=directory)
    (path/'chart.json').write_text(json.dumps(info,ensure_ascii=False,indent=2)+'\n')
    print('CHART_OK',directory)
    print('Labels',len(keys),'land km2',round(shore.area/1e6,2))
    for item in keys:print(item['label'],item['x'],item['z'])


if __name__=='__main__':
    dest=Path(sys.argv[1])
    dest.mkdir(exist_ok=True,parents=True)
    atlas(*read_database(),dest)
