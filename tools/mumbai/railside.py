"""Scenic details along surface railway corridors and construction sites.

Align to the source ways and platform polygons. Spacing, station roofs,
rolling stock, fencing, cranes and materials are visual estimates. All
objects are decorative apart from the trackside boundary and site fences.
"""
from surface import *
from collections import defaultdict

def spans(line,size=18.):
    vertices=np.asarray(geo.simplify(line,.19).coords)
    for a,b in zip(vertices,vertices[1:]):
        length=float(np.linalg.norm(b-a))
        if length<.42:continue
        pieces=max(1,math.ceil(length/size))
        for j in range(pieces):
            p=a+(b-a)*(j/pieces)
            q=a+(b-a)*((j+1)/pieces)
            yield p,q


def pose(a,b,extra=()):
    delta=b-a
    l=float(np.linalg.norm(delta))
    mid=(a+b)*.5
    return [*np.round(mid,2).tolist(),*np.round(delta/l,5).tolist(),round(l,2),*extra]


class Railside:
    def __init__(self,district):
        self.queue=defaultdict(lambda:defaultdict(list))
        self.avoid=[]
        self.open=district.surface.tree
        self.g=district.g
        self.allowed=district.s.zone.buffer(128.)
        self.total=Counter()
        self.clear=district.structures.tree
        self.s=district.s
        paths=[]
        stations=[]
        self.trunks=[]
        sites=[]
        boundaries=[]
        platforms=[]
        for wid,(t,pts) in self.g.raw["features"].items():
            if len(pts)<2:continue
            rail=t.get("railway")
            if rail=='rail':
                if t.get("tunnel") in ('yes','building_passage') or t.get("bridge") in ('yes','viaduct') or t.get('location')=='underground':continue
                route=geo.LineString(self.g.xz(pts))
                if not route.intersects(self.allowed):continue
                path=geo.simplify(route,.16)
                paths.append(path)
                self.avoid.append(film(path,2.52))
                self.trunks.append((int(wid),path))
            if len(pts)<4 or pts[0]!=pts[-1]:continue
            land=t.get("landuse")
            if rail!='platform' and land not in ("construction","railway"):continue
            q=area(self.g.xz(pts))
            if q.is_empty or not q.intersects(self.allowed):continue
            if rail=='platform' and q.area>140.:
                platforms.append(q)
                stations.append((int(wid),q))
                self.avoid.append(film(q,1.05))
            if land=="construction" and q.area>2950.:
                sites.append((int(wid),q))
                boundaries.append((q,"site"))
            elif land=="railway" and q.area>1660.:
                boundaries.append((q,"fence"))
        self.platforms=Store(platforms)
        self.paths=Store(paths)
        self.marks=defaultdict(int)
        self.stock=[]
        self.origins=[]
        for wid,p in stations:self.station(wid,p)
        for wid,r in self.trunks:self.track(wid,r)
        for area1,label in boundaries:self.perimeter(area1,label)
        for wid,site in sites:self.gantry(wid,site)
        print("RAILSIDE",len(self.trunks),len(stations),len(sites),dict(self.total),flush=True)

    def add(self,tag,a,b,extra=()):
        k=cell((a+b)*.5)
        if k not in self.s.terrain_keys:return
        self.queue[k][tag].append(pose(a,b,extra))
        self.total[tag]+=1

    def station(self,wid,p):
        # Canopy bays follow the long axis. Omit spans that protrude
        # beyond a curved platform, or over a local access road.
        pts=geo.get_coordinates(p.minimum_rotated_rectangle)[:4]
        line=np.roll(pts,-1,axis=0)-pts
        length=np.linalg.norm(line,axis=1)
        if min(length)<2.26 or max(length)<15.:return
        axis=line[np.argmax(length)]/max(length)
        mid=pts.mean(axis=0)
        start=mid-axis*(max(length)*.5-1.)
        end=mid+axis*(max(length)*.5-1.)
        n=max(1,round(np.linalg.norm(end-start)/16.))
        for j in range(n):
            a=start+(end-start)*j/n
            b=start+(end-start)*(j+1)/n
            line=geo.LineString([a,b])
            if self.open.query(line,predicate='dwithin',distance=4.6).size:continue
            centre=geo.Point((a+b)*.5)
            if not p.contains(centre):continue
            w=min(10.,max(2.87,centre.distance(p.boundary)*1.96))
            self.add("platform",a,b,(round(w,2),int((j+wid)%8 not in (0,1))))

    def track(self,wid,r):
        # Short straight batches carry ballast, flashing, rails and ties.
        # Their tiny vertical offsets stay below any intersecting asphalt.
        for i,(a,b) in enumerate(spans(r,17.5)):
            mid=(a+b)*.5
            if cell(mid) not in self.s.terrain_keys:continue
            if not self.s.sea.contains(geo.Point(mid)):continue
            self.add("rail",a,b)
            if i%3==1:
                step=b-a
                step/=np.linalg.norm(step)
                marker=mid+np.array([-step[1],step[0]])*2.237
                if not self.open.query(geo.Point(marker),predicate='dwithin',distance=2.6).size:
                    self.add('mast',marker,marker+step)
        # A stationary local only alongside a mapped platform. Space
        # neighbouring groups widely enough to keep the yard legible.
        if r.length<91.:return
        for d in np.arange(31.,r.length-28.,47.):
            at=r.interpolate(d)
            if cell(at.coords[0]) not in self.s.terrain_keys:continue
            if not self.platforms.tree.query(at,predicate='dwithin',distance=5.15).size:continue
            if any(q.distance(at)<219. for q in self.origins):continue
            wagons=[]
            for m in [-18.72,0.,18.72]:
                a=r.interpolate(d+m-9.19)
                b=r.interpolate(d+m+9.19)
                p=geo.LineString([a,b])
                if a.distance(b)<18.29 or self.open.query(p,predicate='dwithin',distance=3.1).size:break
                wagons.append((np.array(a.coords[0]),np.array(b.coords[0])))
            if len(wagons)<3:continue
            self.origins.append(at)
            for a,b in wagons:self.add('local',a,b)

    def perimeter(self,place,label):
        for ring in loop(place):
            for a,b in spans(ring,13.):
                if cell((a+b)*.5) not in self.s.terrain_keys:continue
                line=geo.LineString([a,b])
                if self.open.query(line,predicate="dwithin",distance=1.54).size:continue
                if self.clear.query(line,predicate="dwithin",distance=.42).size:continue
                if self.paths.tree.query(line,predicate="dwithin",distance=2.23).size:continue
                if self.open.query(line,predicate="dwithin",distance=123.).size:self.add(label,a,b)

    def gantry(self,seed,site):
        if site.area<9500.:return
        p=site.representative_point()
        if p.distance(site.boundary)<9. or self.open.query(p,predicate="dwithin",distance=7.9).size:return
        if self.clear.query(p,predicate="dwithin",distance=6.).size:return
        q=np.asarray(p.coords[0])
        f=np.array([math.sin(seed),math.cos(seed)])
        self.add("crane",q-f*.5,q+f*.5,(round(1.+(seed%17)*.037,2),))
        self.avoid.append(film(p,6.8))
        for i in (-1.,1.):
            u=q+f*i*12.4
            if not site.contains(geo.Point(u)):continue
            if self.open.query(geo.Point(u),predicate="dwithin",distance=11.75).size:continue
            self.add("shed",u-f*4.,u+f*4.)

    def emit(self,tile,key):
        for item,rows in self.queue.get(key,{}).items():
            tile.details[item].extend(rows)
