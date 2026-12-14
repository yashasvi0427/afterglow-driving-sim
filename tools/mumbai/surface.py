"""Bake continuous junction surfaces and tile-local collision faces.

Coordinates use OSM-derived centre lines. Continuous profiles and widths
are estimates. The game does not need GIS packages or a network connection.
"""
from roads import *
from guardrails import Openings
from cartography import shores
from shapely.geometry import box, Polygon, LineString, Point
from shapely import STRtree
import random

# The codec is a small sequence of plain xyz triangles followed by JSON
# records for instanced scenery. Shared edges snap to a 1 mm metric grid.
LAND=1
GREEN=2
SAND=3
ROAD=4
CONCRETE=5
STONE=6
DIRT=7
SIDE=8
CURB=9
DECK=10
WALL=11
STRIPE=12
OCHRE=13
SOFFIT=14
GRATE=15
CAVITY=16
DARK=17
RIM=18
DIP=19
WATER_EDGE=20
HIDDEN=21
EMPTY=Polygon()
STEP=.127
CELL_MARGIN=5.
MESH_ID=b'AX05'
MAX_FILE=28*1024*1024


def clean(s):
    if s.is_empty:return EMPTY
    if not s.is_valid:s=geo.make_valid(s)
    if s.geom_type not in ('MultiPolygon','Polygon'):
        parts=list(polygons(s))
        if not parts:return EMPTY
        s=geo.union_all(parts)
    return s


def polygons(geometry):
    if geometry.is_empty:return
    if geometry.geom_type=='Polygon':
        if geometry.area>.0004:yield geometry
    elif hasattr(geometry,'geoms'):
        for g in geometry.geoms:yield from polygons(g)


def lines(s):
    if s.is_empty:return
    if s.geom_type in ('LinearRing','LineString'):
        if s.length>.008:yield s
    elif hasattr(s,'geoms'):
        for t in s.geoms:yield from lines(t)


def merge(shapes):
    if not len(shapes):return EMPTY
    if len(shapes)==1:return clean(shapes[0])
    return clean(geo.union_all(shapes,grid_size=.001))


def chop(a,b,minus=False):
    if a.is_empty or (not minus and b.is_empty):return EMPTY
    if minus and b.is_empty:return a
    try:
        return clean((geo.difference if minus else geo.intersection)(a,b,grid_size=.001))
    except geo.errors.GEOSException:
        return clean((geo.difference if minus else geo.intersection)(clean(a),clean(b),grid_size=.01))


def clip(s,bounds):
    if s.is_empty:return EMPTY
    return clean(geo.clip_by_rect(s,*bounds))


def area(points):
    if len(points)<3:return EMPTY
    return clean(Polygon(points))


def film(s,w):
    return geo.buffer(s,w,quad_segs=2,join_style='round')


def loop(s):
    for p in polygons(s):
        yield p.exterior
        for island in p.interiors:yield island


def insert_y(q,y):
    p=np.empty((*q.shape[:-1],3),dtype='<f4')
    p[...,0]=q[...,0]; p[...,1]=y; p[...,2]=q[...,1]
    return p


def xz(p):return p[...,[0,2]]


def triangle_coords(s,y):
    if s.is_empty:return None
    # GEOS triangulates disconnected polygons independently. Use the
    # constrained operator to retain holes for dividers, wells and parks.
    parts=list(polygons(s))
    if not parts:return None
    try:
        tri=geo.constrained_delaunay_triangles(parts)
    except geo.errors.GEOSException:
        tri=[geo.constrained_delaunay_triangles(geo.buffer(p,.0001)) for p in parts]
    data=geo.get_coordinates(tri)
    if not len(data):return None
    pts=data.reshape(-1,4,2)[:,:3]
    return insert_y(pts,y)


def panels(a,b,c,d):
    return np.stack([a,b,c,a,c,d],axis=-2).reshape(-1,3,3)


def edge_faces(s,lo,hi,bounds):
    if s.is_empty:return None
    segments=[]
    for part in lines(geo.clip_by_rect(s.boundary,*bounds)):
        p=geo.get_coordinates(part)
        if len(p)>1:segments.append(np.stack([p[:-1],p[1:]],axis=1))
    if not segments:return None
    vertices=np.concatenate(segments)
    a=insert_y(vertices[:,0],lo);b=insert_y(vertices[:,1],lo)
    c=insert_y(vertices[:,1],hi);d=insert_y(vertices[:,0],hi)
    return panels(a,b,c,d)


class Store:
    def __init__(self,items):
        self.items=items
        self.tree=STRtree(items)
    def query(self,bounds,predicate=None):
        return self.tree.query(bounds,predicate=predicate)
    def get(self,shape,intersects=False):
        return [self.items[i] for i in self.tree.query(shape,predicate="intersects" if intersects else None)]
    def masks(self,bounds):
        return merge([clip(x,bounds) for x in self.get(box(*bounds))])


class Tile:
    def __init__(self,key):
        self.key=key
        self.surface=defaultdict(list)
        self.details=defaultdict(list)
        i,j=key
        self.bound=(i*TILE,j*TILE,(i+1)*TILE,(j+1)*TILE)
        self.frame=box(*self.bound)
        self.halo=(i*TILE-5.,j*TILE-5.,(i+1)*TILE+5.,(j+1)*TILE+5.)
    def add(self,kind,v):
        if v is not None and len(v):self.surface[kind].append(np.asarray(v,dtype='<f4').reshape(-1,3,3))
    def fill(self,kind,s,y,clamp=False):
        if clamp:s=chop(s,self.frame)
        self.add(kind,triangle_coords(s,y))
    def info(self,label,val):
        self.details[label].append(val)
    def data(self,statistics):
        layers=[]
        for style,arrays in sorted(self.surface.items()):
            if not arrays:continue
            tri=np.concatenate(arrays).reshape(-1,3,3)
            # Preserve small surface offsets. Coordinates in the source
            # frame stay in metres so adjacent tile borders remain exact.
            a,b,c=tri[:,0],tri[:,1],tri[:,2]
            area=np.sum(np.cross(b-a,c-a)**2,axis=1)
            good=area>1.e-11
            if not np.all(good):tri=tri[good]
            if not len(tri):continue
            assert np.isfinite(tri).all()
            statistics[str(style)]+=len(tri)
            layers.append(struct.pack('<III',style,0,len(tri)*3)+tri.astype('<f4',copy=False).tobytes())
        records=json.dumps(self.details,ensure_ascii=False,separators=(',',':')).encode() if self.details else b''
        if not layers and not records:return b''
        return struct.pack('<II',len(layers),len(records))+b''.join(layers)+records


class Archive:
    def __init__(self,dest,tag):
        self.dest=dest
        self.tag=tag
        self.names=[]
        self.map=[]
        self.totals=Counter()
        self.records=Counter()
        self.total=0
        self.file=None
        self.largest=0
    def write(self,tile):
        data=tile.data(self.totals)
        if not data:return
        blob=zlib.compress(data,6)
        if not self.file or self.file.tell()+len(blob)>MAX_FILE:
            if self.file:self.file.close()
            self.names.append(f'{self.tag}-{len(self.names):02}.bin')
            self.file=(self.dest/self.names[-1]).open("wb")
            self.file.write(MESH_ID)
        addr=self.file.tell()
        self.map.append([*tile.key,len(self.names)-1,addr,len(blob),len(data)])
        self.file.write(blob)
        self.total+=len(blob)
        self.largest=max(self.largest,len(data))
        for key,array in tile.details.items():self.records[key]+=len(array)
    def export(self,info):
        if self.file:self.file.close()
        hashes={name:hashlib.sha256((self.dest/name).read_bytes()).hexdigest() for name in self.names}
        summary=dict(files=self.names,sha256=hashes,bytes=self.total,max_raw=self.largest,
            triangles=dict(self.totals),counts=dict(self.records),cell_width=TILE,**info)
        print(self.tag+'_BAKED',len(self.map),self.total,sum(self.totals.values()),self.largest,dict(self.records),flush=True)
        (self.dest/(self.tag+'.json')).write_text(json.dumps(dict(summary,tiles=self.map),ensure_ascii=False,separators=(',',':'))+'\n')
        return summary


def marine_areas(g):
    rows=np.array(g.marine['rows'])
    line=rows[:,[1,3]]
    f=np.gradient(line,axis=0)
    f/=np.linalg.norm(f,axis=1)[:,None]
    right=np.stack([-f[:,1],f[:,0]],axis=1)
    edge_a=line-right*rows[:,5,None]
    edge_b=line+right*(rows[:,4,None]+rows[:,6,None])
    footprint=area(np.vstack([edge_a,edge_b[::-1]]))
    walk=area(np.vstack([edge_a-right*9.02,edge_a[::-1]]))
    return footprint,walk


def strips(pts,low,high):
    p=xz(pts)
    d=np.diff(p,axis=0)
    tangent=d/np.maximum(np.linalg.norm(d,axis=1,keepdims=True),.001)
    direction=np.stack([-tangent[:,1],tangent[:,0]],axis=1)
    normals=np.vstack([direction[0],direction[1:]+direction[:-1],direction[-1]])
    normals/=np.maximum(np.linalg.norm(normals,axis=1,keepdims=True),.001)
    scale=np.maximum(.69,np.sum(normals[1:]*direction,axis=1))
    normals[1:]/=scale[:,None]
    r=insert_y(normals,0.)
    return pts+r*low,pts+r*high


def ribbon(a,b):return panels(a[:-1],b[:-1],b[1:],a[1:])


def deck_joins(surface):
    # An OSM node may split a bend into multiple ways. Two cross-sections
    # perpendicular to their own axes leave a pie-shaped crack on the outer
    # shoulder. Give degree-two spans one shared section at every such joint.
    blocks=defaultdict(list)
    for group in surface.grade:
        line=surface.p[group]
        w,seq,_=surface.g.parts[group]
        half=lanes(surface.g,w)[0]+.06
        for k,n in [(0,1),(-1,-2)]:
            if abs(line[k,1])<.011:continue
            vec=xz(line[n]-line[k])
            blocks[seq[k]].append((group,k,vec/max(.001,np.linalg.norm(vec)),half))
    ends={}
    for u,arms in blocks.items():
        if len(arms)!=2:continue
        a,b=arms
        if a[2]@b[2]>-.33:continue
        # A lane gain on an otherwise straight deck needs a taper, too.
        # The wider section owns the common end. Never fan out at forks
        # or where an entirely different cross-section meets the road.
        gap=abs(a[3]-b[3])
        if gap>.025 and (a[2]@b[2]>-.997 or gap>1.76):continue
        tangent=a[2]-b[2]
        tangent/=np.linalg.norm(tangent)
        side=np.array([-tangent[1],0.,tangent[0]])*max(a[3],b[3])/(a[2]@tangent)
        for mark,z in ((a,1.),(b,-1.)):
            owner,k=mark[:2]
            ends[owner,k]=side*(z if k==0 else -z)
    print("MITRED_RIBBONS",len(ends)//2,flush=True)
    return ends


def raised(tile,points,half,negative,rail_a,rail_b,clearance,group,starts=None,ends=None):
    pts=points.copy()
    # At a lane change limit the taper to the last 18 metres. Centreline,
    # height and direction stay on the original mapped 3-D segment.
    for k,n,edge in [(0,1,starts),(-1,-2,ends)]:
        if edge is None or np.linalg.norm(edge)<half+.86:continue
        diff=pts[n]-pts[k]
        dist=np.linalg.norm(diff)
        if dist>19.:
            pts=np.insert(pts,1 if k==0 else -1,pts[k]+diff*(18./dist),axis=0)
    a,b=strips(pts,-half-.06,half+.06)
    for k,edge in [(0,starts),(-1,ends)]:
        if edge is None:continue
        a[k]=pts[k]-edge
        b[k]=pts[k]+edge
    tile.add(DECK,ribbon(a,b))
    plinth=np.array([0.,-.57,0.])
    tile.add(SOFFIT,ribbon(a+plinth,b+plinth))
    for i,(edge,inside) in enumerate(((a,b),(b,a))):
        tile.add(SOFFIT,ribbon(edge,edge+plinth))
        back=edge+(edge-inside)*(.164/half)
        # No concrete barrier across a merge. Stop the cap short of any
        # intersection with a connected street or another approach.
        where=clearance.runs(edge,group,negative) if clearance else ((k,.0,1.) for k in range(len(edge)-1))
        for k,from_,to_ in where:
            start=4.6 if k==0 and not rail_a else .0
            end=4.6 if k==len(edge)-2 and not rail_b else .0
            span=math.dist(edge[k],edge[k+1])
            if span<start+end+.05:continue
            u=max(from_,start/span);v=min(to_,1.-end/span)
            if (v-u)*span<.29:continue
            c=edge[k]+(edge[k+1]-edge[k])*u
            d=edge[k]+(edge[k+1]-edge[k])*v
            j=back[k]+(back[k+1]-back[k])*u
            h=back[k]+(back[k+1]-back[k])*v
            # Keep the wall crest at street level as the ramp sinks.
            # Full-height concrete begins only at the enclosed portal.
            high=np.array([0.,min(5.23,.754-c[1]) if negative else .915,0.])
            top=np.array([0.,min(5.23,.754-d[1]) if negative else .915,0.])
            tone=WALL if not negative else DARK
            tile.add(tone,panels(c,d,d+top,c+high))
            tile.add(tone,panels(h,j,j+high,h+top))
            tile.add(RIM,panels(c+high,d+top,h+top,j+high))
            if not negative:
                tile.add(RIM,panels(c+high*.65,d+high*.65,d+high*.79,c+high*.79))
    if negative:
        for k in range(len(pts)-1):
            y0=pts[k,1];y1=pts[k+1,1]
            if min(y0,y1)>-4.6:continue
            f0=0. if y0<=-4.6 else (-4.6-y0)/(y1-y0)
            f1=1. if y1<=-4.6 else (-4.6-y0)/(y1-y0)
            y=np.array([0.,4.61,0.])
            tile.add(DARK,panels(a[k]+(a[k+1]-a[k])*f0+y,b[k]+(b[k+1]-b[k])*f0+y,
                b[k]+(b[k+1]-b[k])*f1+y,a[k]+(a[k+1]-a[k])*f1+y))

def stretch(points,low,high):
    lengths=np.r_[0.,np.cumsum(delta(points))]
    if high-low<=0 or high<0 or low>lengths[-1]:return None
    a=np.clip(low,0.,lengths[-1])
    b=np.clip(high,0.,lengths[-1])
    if b-a<.07:return None
    sample=np.r_[a,lengths[(lengths>a)&(lengths<b)],b]
    return np.stack([np.interp(sample,lengths,v) for v in points.T],axis=1)


def stencil(tile,pts,width,n,sign,kind,trim_a,trim_b):
    d=np.r_[0.,np.cumsum(delta(pts))]
    span=d[-1]
    if span<trim_a+trim_b+.3:return
    source=stretch(pts,trim_a,span-trim_b)
    if source is None:return
    p=source+np.array([0.,.018,0.])
    if kind>=8:
        for side in (-1.,1.):
            r=side*(width-.356)
            tile.add(STRIPE,ribbon(*strips(p,r-.052,r+.052)))
    if n<=1:return
    def paint(offset,style,bold):
        if bold:
            tile.add(style,ribbon(*strips(p,offset-.068,offset+.068)))
        else:
            # Clip dashes to actual street curvature. Small lane marks use
            # one vectorized interpolation per strip.
            q=two_sides[offset]
            tile.add(style,panels(q[0][::2],q[1][::2],q[1][1::2],q[0][1::2]))
    two_sides={}
    length=np.r_[0.,np.cumsum(delta(p))]
    begins=np.arange(.22,length[-1]-.45,7.35)
    if not len(begins):return
    times=np.stack([begins,np.minimum(begins+2.657,length[-1])],axis=1).reshape(-1)
    for k in range(1,n):
        off=width*(k/n*2.-1.)
        centre=sign==0 and k*2==n
        bold=centre and kind>=9
        if not bold:
            q=strips(p,off-.064,off+.064)
            ends=[np.stack([np.interp(times,length,v) for v in side.T],axis=1) for side in q]
            two_sides[off]=ends
        paint(off,OCHRE if centre else STRIPE,bold)


def zebra(tile,points,half,one,has_lights,has_cross):
    off=5.25 if has_lights else .55
    dist=np.sum(delta(points))
    if dist<off+2.7:return
    seg=stretch(points,dist-off-2.4,dist-off)
    if seg is None:return
    div=max(2,int((half-.09)*2/.865))
    seg=seg+np.array([0.,.026,0.])
    for h in np.linspace(-half+.39,half-.39,div):
        tile.add(STRIPE,ribbon(*strips(seg,h-.185,h+.185)))
    stop=stretch(points,dist-off-3.22,dist-off-2.91)
    if stop is not None and has_lights:
        stop+=np.array([0.,.027,0.])
        tile.add(STRIPE,ribbon(*strips(stop,-half+.34,half-.34 if one else -.24)))


def pothole(tile,centre,seed):
    # Authored shallow patch, discrete repair shape. The cutting polygon
    # removes the matching faces from the flat road collider before baking.
    rng=random.Random(seed)
    ring=[]
    for k in range(10):
        angle=math.tau*k/10
        ring.append([round(centre[0]+math.cos(angle)*rng.uniform(.424,.69),3),round(centre[2]+math.sin(angle)*rng.uniform(.514,.661),3)])
    ring.append(ring[0])
    outline=np.asarray(ring)
    inside=np.mean(outline[:-1],axis=0)
    depth=rng.uniform(.032,.056)
    tile.add(DIP,ribbon(insert_y(outline,0.),insert_y(inside+(outline-inside)*.58,-depth)))
    tile.fill(CAVITY,Polygon(inside+(outline-inside)*.58),-depth)
    tile.info("dip",[round(centre[0],3),round(centre[2],3),round(depth,3)])
    return Polygon(outline)


def tiles_for(s,pad=0.):
    a,b,c,d=s.bounds
    for i in range(math.floor((a-pad)/TILE),math.floor((c+pad)/TILE)+1):
        for j in range(math.floor((b-pad)/TILE),math.floor((d+pad)/TILE)+1):
            yield i,j


def polygon_features(g):
    items=defaultdict(list)
    if g.region=='mumbai':
        from inland import lakes
        for q in lakes(g.raw,g.xz):
            items['water'].extend(polygons(clean(q)))
    for key,(t,pts) in g.raw['features'].items():
        if len(pts)<4 or pts[0]!=pts[-1]:continue
        if t.get('natural')=='water':kind="water"
        elif t.get('natural')=='beach':kind="beach"
        elif t.get('natural') in ('wood','scrub','grassland','wetland') or t.get('leisure') in ('garden','pitch','park','playground','recreation_ground','golf_course','nature_reserve') or t.get('landuse') in ('grass','forest','meadow','garden','recreation_ground'):kind="park"
        elif 'aeroway' in t or t.get('landuse') in ('railway','military','harbour','industrial','cemetery','construction'):kind='excluded'
        else:continue
        p=area(g.xz(pts))
        if p.area>28:items[kind].append(p)
    return {k:Store(items[k]) for k in ['water','park','beach','excluded']}


class Surface:
    def __init__(self,g,p):
        self.g=g
        self.p=p
        self.sea,_=shores(g.raw,g.xz)
        self.parks=polygon_features(g)
        self.coast,self.walk=marine_areas(g)
        self.zone=box(*g.box)
        self.decks=[]
        self.running=[]
        self.parts=[]
        self.meta=defaultdict(list)
        self.all_tiles=set()
        self.owners=defaultdict(list)
        self.trench=[]
        self.channels=[]
        self.segments={}
        self.raised=[]
        self.pads=[]
        self.disabled=0
        self.cut_dips=0
        self.signals=set()
        self.beacons=[]
        self.trees=[]
        self.built=[]
        self.grade={}
        self.clearance=Openings(g,p,lanes) if g.region=='mumbai' else None
        self.prepare()

    def prepare(self):
        g=self.g
        # Use the geometry under the waterfront itself as the uninterrupted
        # tyre support. Its detailed paint and promenade remain handmade.
        self.running.append(self.coast)
        self.parts.append(-1)
        for group,geometry in self.p.items():
            w,seq,mask=g.parts[group]
            t=g.ways[w][0]
            loc=xz(geometry)
            centreline=LineString(loc)
            self.all_tiles.update(tiles_for(centreline,16.))
            # A straight segment can span several tiles. Split only its
            # generated faces and keep the graph link and restriction intact.
            dist=float(np.sum(delta(geometry)))
            count=max(1,math.ceil(dist/146.))
            pieces=[geometry] if count==1 else [stretch(geometry,dist*k/count-.052,dist*(k+1)/count+.052) for k in range(count)]
            for index,part in enumerate(pieces):
                if part is None:continue
                owner=cell((part[0]+part[-1])*.5)
                self.owners[owner].append((group,index))
                self.segments[group,index]=(part,count)
            half,n,left=lanes(g,w)
            if w in g.marine_ids:continue
            raised_height=np.max(np.abs(geometry[:,1]))
            shape=film(centreline,half)
            if raised_height>.035:
                self.grade[group]=1 if np.max(geometry[:,1])>.035 else -1
                self.raised.append(shape)
                if self.grade[group]<0:
                    self.trench.append(film(centreline,half+.23))
                    # Only the ramp mouths need an open cut through land.
                    for a,b in zip(geometry,geometry[1:]):
                        if max(a[1],b[1])<=-4.82:continue
                        f0=0 if a[1]>-4.82 else (-4.82-a[1])/(b[1]-a[1])
                        f1=1 if b[1]>-4.82 else (-4.82-a[1])/(b[1]-a[1])
                        if f1>f0:
                            self.pads.append(film(LineString(xz(np.stack([a+(b-a)*f0,a+(b-a)*f1]))),half+.32))
                else:
                    # Leave a gap in the raised pavement where a deck begins.
                    for a,b in zip(geometry,geometry[1:]):
                        if min(a[1],b[1])<=.34:
                            self.pads.append(film(LineString(xz(np.stack([a,b]))),half+.14))
                # Keep the transition lip inside the paved area at zero
                # height. An exact strip plus round approach caps avoids a
                # hidden seam where divided bridge decks begin.
                for p in [geometry[0],geometry[-1]]:
                    if abs(p[1])<.021:
                        self.running.append(film(Point(xz(p)),half+.02))
                        self.parts.append(-2)
                continue
            self.running.append(shape)
            self.parts.append(group)
        self.weld=deck_joins(self) if g.region=="mumbai" else {}
        self.street=Store(self.running)
        self.nonzero=Store(self.raised)
        self.trenches=Store(self.trench)
        self.mouth=Store(self.pads)
        self.profiles={k:[] for k in range(4)}
        for group,shape in zip(self.parts,self.running):
            if group<0:continue
            t=self.g.ways[g.parts[group][0]][0]
            if material(t):self.profiles[material(t)].append(shape)
        self.profiles={k:Store(v) for k,v in self.profiles.items() if k and v}
        # A one-cell apron lets visible junctions extend into empty ground.
        self.terrain_keys={(i+a,j+b) for i,j in self.all_tiles for a in [-1,0,1] for b in [-1,0,1]}
        self.coastal=LineString(np.array(g.marine['rows'])[:,[1,3]])
        print("SURFACES",len(self.running),"keys",len(self.all_tiles),"terrain",len(self.terrain_keys),
              "decks",len(self.raised),"cuts",len(self.pads),flush=True)

    def ground(self,tile):
        terrain=clip(self.sea,tile.halo)
        if terrain.is_empty:return
        waters=self.parks['water'].masks(tile.halo)
        terrain=chop(terrain,waters,True)
        tile.add(WATER_EDGE,edge_faces(terrain,-3.17,-.123,tile.bound))
        holes=self.mouth.masks(tile.halo)
        if not holes.is_empty:terrain=chop(terrain,holes,True)
        base=chop(terrain,tile.frame)
        tile.fill(LAND,base,-.105)
        for cat,layer in (('park',GREEN),('beach',SAND)):
            tile.fill(layer,chop(base,self.parks[cat].masks(tile.bound)),-.083)

    def pavement(self,tile):
        s=self.street.masks(tile.halo)
        if s.is_empty:return EMPTY
        # All touching roads are unioned before inward faces are generated.
        # Thus there is no artificial kerb across an actual side opening.
        rim=film(s,2.27)
        walk=chop(rim,s,True)
        clear=self.mouth.masks(tile.halo)
        if self.walk.intersects(tile.frame):
            clear=merge([clear,clip(self.walk,tile.halo)])
        walk=chop(walk,clear,True)
        tile.fill(SIDE,walk,STEP,True)
        tile.add(CURB,edge_faces(walk,-.112,STEP,tile.bound))
        return chop(s,tile.frame)

    def paved(self,tile,s,dips):
        if s.is_empty:return
        if dips:s=chop(s,merge(dips),True)
        # Visual split at the edge of the hand-detailed coastal surface.
        # Hidden pieces are imported as collision only to avoid z-fighting.
        if self.coast.intersects(tile.frame):
            strip=clip(self.coast,tile.bound)
            tile.fill(HIDDEN,strip,0.)
            s=chop(s,strip,True)
        for mat,patches in self.profiles.items():
            zone=patches.masks(tile.bound)
            if zone.is_empty:continue
            tile.fill(ROAD+mat,chop(s,zone),.0)
            s=chop(s,zone,True)
        tile.fill(ROAD,s,0.)

    def junction(self,u):
        return len({self.g.edges[i].group for i in self.g.nfrom[u]+self.g.nto[u]})>=3

    def render_group(self,tile,token):
        group,index=token
        path,pieces=self.segments[token]
        first=index==0
        last=index==pieces-1
        g=self.g
        w,seq,mask=g.parts[group]
        ids=g.part_edges[group]
        t=g.ways[w][0]
        node0,node1=seq[0],seq[-1]
        grade=self.grade.get(group,0)
        half,n,left=lanes(g,w)
        start,end=first and self.junction(node0),last and self.junction(node1)
        if grade:raised(tile,path,half,grade<0,not start,not end,self.clearance,group,
            self.weld.get((group,0)) if first else None,self.weld.get((group,-1)) if last else None)
        kind=road_class(t)
        if w not in g.marine_ids:
            stencil(tile,path,half,n,direction(t),kind,4.9 if start else .11,4.9 if end else .11)
        for idx in ids:
            e=g.edges[idx]
            if not (first if e.rev else last):continue
            sig=signal(g.control.get(e.v,{}))
            if not sig:continue
            points=path[::-1] if e.rev else path
            if e.span>6.8 and (sig&SIGNAL or e.v not in self.signals):
                zebra(tile,points,half,len(ids)==1,sig&SIGNAL,sig&CROSSING)
            self.signals.add(e.v)
            if sig&SIGNAL:
                tile.info("signal",idx)
                self.beacons.append(idx)
        # Small, deterministic rough patches on selected minor streets.
        # Avoid junctions, central pavement, bridge ramps and tile borders.
        if pieces>1:return
        length=g.edges[ids[0]].span
        if (w in g.marine_ids or grade or kind>8 or length<43. or (w+17*group)%22 or half<2.19):return
        p=stretch(path,length*.451,length*.491)
        if p is None:return
        direction3=p[-1]-p[0]
        direction3/=np.linalg.norm(direction3)
        r=np.cross(direction3,np.array([0.,1.,0.]))
        q=p[0]-r*min(half-1.057,.79+left)
        thiscell=cell(q)
        bounds=tile.bound
        if thiscell!=tile.key or min(q[0]-bounds[0],bounds[2]-q[0],q[2]-bounds[1],bounds[3]-q[2])<1.2:return
        if len(self.nonzero.tree.query(Point(xz(q)),predicate="dwithin",distance=1.27)):return
        self.cut_dips+=1
        return pothole(tile,q,w+129)

    def tile(self,key):
        tile=Tile(key)
        self.ground(tile)
        if key in self.all_tiles:
            road=self.pavement(tile)
            holes=[]
            for group in self.owners.get(key,[]):
                hole=self.render_group(tile,group)
                if hole is not None:holes.append(hole)
            self.paved(tile,road,holes)
        return tile

    def export(self,dest,scope=None):
        start=time.monotonic()
        archive=Archive(dest,'roads')
        keys=sorted(self.terrain_keys)
        if scope:
            keys=[k for k in keys if scope.intersects(Tile(k).frame)]
        for n,key in enumerate(keys):
            try:
                tile=self.tile(key)
                archive.write(tile)
            except Exception:
                print("Bake failure",key,flush=True)
                raise
            if n%500==499:print("Terrain",n+1,len(keys),round(time.monotonic()-start,2),"s",flush=True)
        # Use the same water level as the original shoreline, and
        # remove the tunnel bores so the sea cannot flood a tunnel.
        cave=film(merge(self.trench),.45) if self.trench else EMPTY
        if self.g.region=="mumbai":
            from horizon import cover
            cover(self,dest,cave)
        ocean=chop(box(-26500.,-65000.,54500.,22500.),cave,True)
        waves=triangle_coords(ocean,-2.55).astype('<f4').reshape(-1,3)
        (dest/'ocean.bin').write_bytes(struct.pack('<II',36,len(waves))+waves.tobytes())
        print('WATER',len(waves)//3,'faces',len(self.trench),'trench parts',flush=True)
        info=dict(source=DATA_SHA,region=self.g.region,tagged_controls=len(self.signals),
            signal_approaches=len(self.beacons),estimated_grade_sections=len(self.raised),
            pits=self.cut_dips)
        if self.clearance:print('PARAPETS',self.clearance.total,self.clearance.blocked,flush=True)
        print('SURFACE_DETAILS',info,flush=True)
        return archive.export(info)


if __name__=='__main__':
    out=Path(sys.argv[1])
    g,p,data=prepare(out,sys.argv[2])
    city=Surface(g,p)
    city.export(out,box(*map(float,sys.argv[3:7])) if len(sys.argv)>3 else None)
