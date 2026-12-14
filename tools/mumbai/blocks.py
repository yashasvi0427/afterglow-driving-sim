"""Buildings, greenery and roadside objects. All facade details are authored.

Footprints, named districts, fuel points and landmark axes reference the
local database. Unmapped surroundings are filled with clearance-tested
fictional frontage. Individual data classes stay separate in the archive.
"""
from surface import *
from shapely import affinity
from shapely.ops import nearest_points
from urban import supplement
from railside import Railside

CUSTOM={28845634:"Gateway of India",28846517:"Taj Mahal Palace",107441516:"CSMT",
        1466720480:"Rajabai Clock Tower",54224946:"Flora Fountain",402022935:"Wankhede Stadium",
        54224655:"Regal Cinema",206808213:"High Court"}
METRO_ART={48741850:"Haji Ali courtyard",384553865:"Haji Ali prayer hall",970357483:"Haji Ali island",
           38992576:"Nehru Planetarium",40568400:"Doordarshan TV Tower",42441497:"Nehru Centre",39490158:"Bandra Fort"}
# Named game art taking the place of the massing on one real lot. A venue
# boundary surrounding several buildings must not become a solid collision.
DO_NOT_BUILD={48919838,647133461,647133466,207318948,434893333}
DISALLOWED={'no','ruins','demolished','bridge','tent','construction','roof','shed','greenhouse'}
OUTLINES=60
ROOF=64
BORDER=65
ARCH=66
SLOPE=67
RENDER=68
IMPLIED=80
SHADOW=99
SOFT_RADIUS=1.05
LIMIT=83.


def rectangle(a,b,w,h):
    # b is a unit vector along the facade. Index 0 and 1 are the front
    # corners. Its outward normal is the positive local Z axis.
    tangent=b*w*.5
    inward=np.array([b[1],-b[0]])*h
    return Polygon([a-tangent,a+tangent,a+tangent+inward,a-tangent+inward])


def xy2(p):return [round(float(x),2) for x in p]


def district_tags(g):
    catalogue=[]
    snap={}
    for rid,(lo,la,t) in g.raw["places"].items():
        v=t.get("place","")
        label=short_name(t)
        if v not in ('suburb','quarter','neighbourhood','town','village') or not label:continue
        p=g.xz([[lo,la],[lo,la]])[0]
        if not limit(p,g.box):continue
        if any(ord(c)>255 for c in label) and not t.get('name:en'):continue
        if label in ("Mumbai","Mumbai Suburban"):continue
        snap[label]=p
        catalogue.append([*xy2(p),label,.97 if v in ('suburb','quarter') else 1.,int(rid)])
    for centre in g.centres:
        label=centre['label']
        if label not in ('Churchgate','Marine Lines','Bandra','Borivali','Dadar','BKC','Andheri','Girgaon Chowpatty','Chembur','Mulund','Nariman Point','Powai'):continue
        if label in snap or not limit([centre['x'],centre['z']],g.box):continue
        catalogue.append([centre['x'],centre['z'],label,1.034,centre['source']])
    return catalogue


def districts(g,out):
    index=out/'network.json'
    data=json.loads(index.read_bytes())
    data['districts']=district_tags(g)
    index.write_text(json.dumps(data,ensure_ascii=False,separators=(',',':'))+'\n')
    print("DISTRICTS",len(data['districts']),flush=True)


def store_building(tile,geom,height,kind,paint=True,known=True):
    for p in polygons(geom):
        if p.area<7:continue
        walls=[]
        rings=[p.exterior]+list(p.interiors)
        for ring in rings:
            v=geo.get_coordinates(ring)
            bottom=insert_y(v,-.144)
            top=insert_y(v,height)
            walls.append(ribbon(bottom,top))
        if not paint:
            tile.add(SHADOW,np.concatenate(walls))
            continue
        # Separate ranges mark adapted and inferred walls. Both receive
        # the same hand-authored building system and are solid to vehicles.
        tile.add((OUTLINES if known else IMPLIED)+kind,np.concatenate(walls))
        tile.fill(ROOF,p,height)
        if height>7. and p.area>64:
            v=geo.get_coordinates(p.exterior)
            tile.add(BORDER,ribbon(insert_y(v,height-.26),insert_y(v,height+.39)))


def street_face(p,streets,widths,ids):
    # Pick a relatively long edge facing a public carriageway. A sign that
    # faces the neighbouring tower is worse than a blank frontage.
    outline=geo.get_coordinates(p.exterior)
    d=np.diff(outline,axis=0)
    length=np.linalg.norm(d,axis=1)
    area2=np.sum(outline[:-1,0]*outline[1:,1]-outline[:-1,1]*outline[1:,0])
    choices=[]
    for j in np.argsort(-length)[:9]:
        w=length[j]
        if w<5.6:break
        mid=(outline[j]+outline[j+1])*.5
        u=d[j]/w
        # Exterior normal agrees with rectangle() for clockwise rings.
        normal=np.array([u[1],-u[0]])*np.sign(area2)
        q=Point(mid+normal*6.)
        i=int(streets.nearest(q))
        road=streets.geometries[i]
        hit=geo.get_coordinates(road.interpolate(road.project(Point(mid))))[0]
        gap=np.linalg.norm(hit-mid)
        clear=gap-widths[i]
        if clear<1.62 or clear>33:continue
        direction=(hit-mid)/max(gap,.1)
        if direction@normal<.72:continue
        score=min(34.,w)-clear*.71+5.2*(direction@normal)
        choices.append((score,[*xy2(mid),round(float(normal[0]),4),round(float(normal[1]),4),round(min(w-.54,46.),2),ids[i]]))
    return max(choices,key=lambda v:v[0])[1] if choices else None


def demographic(g):
    # Retain plaza and campus footprints for matching landmark art.
    result={}
    art=CUSTOM|METRO_ART if g.region=="mumbai" else CUSTOM
    for w,name in art.items():
        t,c=g.raw['features'][str(w)]
        p=area(g.xz(c))
        ring=geo.get_coordinates(p.minimum_rotated_rectangle)[:4]
        result[str(w)]=dict(name=name,centre=xy2(p.centroid.coords[0]),bounds=[xy2(x) for x in ring],
                            levels=t.get("building:levels"),height=t.get('height'))
    return result


def major_kind(point,seed,h,old):
    if h>55.:return 3
    if h>30. and not seed%3:return 3
    if old and (point[0]>850 or point[1]>-300.) and seed%6!=3:return 1
    if seed%7 in (2,3):return 2
    return 0


def height_at(t,seed,rng,area_m2):
    h=number(t.get('height'),0.)
    levels=number(t.get('building:levels'),0.)
    # Keep raw attributes in the source. Reject extreme poles, centimetre
    # values and impossible combinations of level count and total height.
    if 2.2<h<=315. and (not levels or 1.88<h/levels<8.1):return h,2
    if 1<=levels<=95:return 3.24*levels+.9,1
    if area_m2<86.:floors=rng.randint(1,4)
    elif area_m2<230.:floors=rng.randint(2,6)
    elif 'historic' in t or t.get('building') in ('church','temple','mosque','college'):floors=rng.randint(2,5)
    elif seed%31==3:floors=rng.randint(10,19)
    else:floors=rng.randint(3,8)
    return 3.24*floors+.91,0


class District:
    def __init__(self,surface):
        self.s=surface
        self.g=g=surface.g
        self.art={int(k) for k in g.marine["marks"]}|set(CUSTOM)
        if g.region=="mumbai":self.art.update(METRO_ART)
        self.cache={}
        self.known=[]
        self.sources=[]
        self.survey=[]
        self.fuels=[]
        self.report=Counter()
        self.built=set()
        self.fronts={}
        self.samples=[]
        self.towers=[]
        self.skyline=defaultdict(list)
        self.trees={}
        self.signals={}
        self.segments=defaultdict(list)
        lines=[]
        widths=[]
        ids=[]
        groups=[]
        for group,points in surface.p.items():
            w,seq,_=g.parts[group]
            if group in surface.grade and surface.grade[group]<0:continue
            lines.append(LineString(xz(points)))
            widths.append(lanes(g,w)[0])
            ids.append(g.part_edges[group][0])
            groups.append(group)
            for i,(a,b) in enumerate(zip(points,points[1:])):
                length=math.dist(a,b)
                middle=(a+b)*.5
                if length<3.:continue
                self.segments[cell(middle)].append((group,i))
        self.street=STRtree(lines)
        self.widths=widths
        self.ids=ids
        self.groups=groups
        self.surface=Store(surface.running+[p for p in surface.raised])
        self.no_build=Store(surface.parks['park'].items+surface.parks['water'].items+surface.parks['beach'].items+surface.parks['excluded'].items)
        self.official=[]
        self.real_fuel=[]
        self.hand=[]
        for wid,(t,pts) in g.raw["features"].items():
            wid=int(wid)
            if len(pts)<4 or pts[0]!=pts[-1]:continue
            if not ('building' in t or wid in self.art or t.get('amenity')=='fuel' or t.get('railway')):continue
            p=area(g.xz(pts))
            if p.is_empty or not p.intersects(surface.zone):continue
            if t.get('amenity')=='fuel':self.real_fuel.append(('w'+str(wid),p.centroid))
            if wid in self.art:
                self.official.append(p)
                self.hand.append((wid,p))
                continue
            if wid in DO_NOT_BUILD:continue
            if 'building' not in t or t['building'] in DISALLOWED:continue
            if p.area<20. or p.area>49000:continue
            self.known.append((wid,t,p))
        self.official.append(Polygon([(1200,539),(1402,525),(1483,656),(1258,735),(1198,691)]))
        self.official.append(Point(1102.9,-537.).buffer(21.))
        self.official.append(Point(948.55,-224.).buffer(12.))
        self.reserved=Store(self.official)
        self.structures=Store([q[2] for q in self.known]+self.official)
        self.opening=defaultdict(list)
        for entry in self.known:self.opening[cell(entry[2].centroid.coords[0])].append(entry)
        for uid,(lon,lat,t) in g.raw["places"].items():
            if t.get("amenity")!='fuel':continue
            pt=Point(g.xz([[lon,lat],[lon,lat]])[0])
            if self.s.zone.contains(pt):self.real_fuel.append(('n'+str(uid),pt))
        self.rail=Railside(self) if g.region=="mumbai" else None
        edge_clearance=self.rail.avoid if self.rail else []
        self.prohibited=Store(self.no_build.items+self.structures.items+edge_clearance)
        self.petrol()
        self.expected=sorted(self.s.terrain_keys)
        print("LOT_SOURCES",len(self.known),len(self.official),len(self.fuels),len(self.expected),flush=True)

    def petrol(self):
        placed=[]
        for key,pt in self.real_fuel:
            if any(p.distance(pt)<31. for p in placed):continue
            idx=int(self.street.nearest(pt))
            lane=self.street.geometries[idx]
            anchor=lane.interpolate(lane.project(pt))
            forward=geo.get_coordinates(anchor)[0]-geo.get_coordinates(pt)[0]
            size=np.linalg.norm(forward)
            if size>90 or size<.1:continue
            forward/=size
            exact=geo.get_coordinates(pt)[0]
            centre=exact-forward*max(.0,self.widths[idx]+6.2-size)
            normal=np.array([-forward[1],forward[0]])
            space=rectangle(centre+forward*4.5,normal,13.4,9.)
            if self.surface.tree.query(space,predicate='intersects').size or not self.s.sea.contains(space):continue
            placed.append(pt)
            self.fuels.append((key,Point(centre),space,*xy2(forward),self.ids[idx]))
        self.fuel_store=Store([q[2] for q in self.fuels])
        geo.prepare(self.s.sea)

    def safe(self,s,shell,blocked,occupied):
        if s.is_empty or not self.s.sea.contains(s):return False
        if s.intersects(shell):return False
        if not blocked.is_empty and s.intersects(blocked):return False
        if any(s.intersects(t) for t in occupied):return False
        return True

    def skyline_box(self,p,h,tone):
        rect=geo.get_coordinates(p.minimum_rotated_rectangle)
        if len(rect)<4:return
        a,b,c=rect[:3]
        w=math.dist(a,b)
        l=math.dist(b,c)
        if w<2. or l<2.:return
        x,z=xy2((a+c)*.5)
        angle=round(math.atan2(b[1]-a[1],b[0]-a[0]),3)
        self.skyline[cell((x,z))].append([round(h,1),x,z,round(w,1),round(l,1),angle,tone])

    def add(self,tile,p,h,wid,known,rt,sign=True):
        rng=random.Random(wid)
        mid=p.centroid.coords[0]
        old=mid[1]>-1840. and mid[0]<1810. and mid[0]>876.
        style=major_kind(mid,wid,h,old)
        store_building(tile,p,h,style,True,known)
        if known:
            self.report['adapted_footprints']+=1
            if rt==1:self.report['level_tags']+=1
            if rt==2:self.report['height_tags']+=1
        else:self.report['procedural_buildings']+=1
        if h>14.:self.skyline_box(p,h,style)
        if sign:
            face=street_face(p,self.street,self.widths,self.ids)
            if face:
                row=face+[round(h,2),style,wid%497,1 if known else 0]
                tile.info("front",row)
        if p.area>174. and h>10.:
            centre=geo.get_coordinates(p.representative_point())[0]
            tile.info("roof",[*xy2(centre),round(h,2),wid%31])

    def custom(self,tile,key,clear):
        for w,p in self.hand:
            if cell(p.centroid.coords[0])!=key:continue
            if w in (402022935,54224946,39490158):continue
            osm=chop(p,clear,True)
            if osm.is_empty:continue
            # The Gateway is in a pedestrian court. Its arch has a custom
            # collider. Preserve a buffer for all other decorated landmarks.
            if w==28845634:continue
            store_building(tile,osm,9.,0,False)
            self.report['modelled_lots']+=1
        for fid,pt,p,nx,nz,edge in self.fuels:
            if cell(pt.coords[0])!=key:continue
            tile.info("pump",[*xy2(pt.coords[0]),nx,nz,edge,fid])
            self.report['fuel_sites']+=1

    def backdrop(self,tile,key):
        # Roads are kept open even when a coarse footprint covers an
        # undercroft. The removal is recorded in the compiler report.
        frame=tile.frame.buffer(80.,quad_segs=1)
        original=merge(self.surface.get(frame))
        if not original.is_empty:original=film(original,1.26)
        fuel=self.fuel_store.masks(frame.bounds)
        clear=merge([original,fuel]) if not fuel.is_empty else original
        self.custom(tile,key,clear)
        for wid,t,p in self.opening.get(key,[]):
            q=chop(p,clear,True) if clear.intersects(p) else p
            if q.area+1.<p.area:self.report['clearance_edits']+=1
            if q.area<21.:continue
            if self.reserved.tree.query(q.centroid,predicate='intersects').size:continue
            h,rt=height_at(t,wid,random.Random(wid),p.area)
            for visible in polygons(q):
                if visible.area<14:continue
                simple=geo.simplify(visible,.27)
                if simple.is_empty or not simple.is_valid:continue
                self.add(tile,simple,h,wid,True,rt)
                self.sources.append([wid,key[0],key[1],round(h,1),rt,round(visible.area,1)])

    def reserved(self,p):
        return self.prohibited.tree.query(p,predicate="intersects").size>0 or self.fuel_store.tree.query(p,predicate="intersects").size>0

    def details(self,tile,key):
        near=tile.frame.buffer(68.,quad_segs=1)
        local=self.surface.get(near)
        if not local:return
        clear=film(merge(local),.897)
        geo.prepare(clear)
        block=merge([self.prohibited.masks(near.bounds),self.fuel_store.masks(near.bounds)])
        geo.prepare(block)
        assigned=[]
        # Seed by geographic coordinates to keep scenery consistent across
        # releases and chunks. Restrict inferred lots to their home tile.
        rng=random.Random(2842047+pair(*key))
        features=defaultdict(list)
        for group,k in self.segments.get(key,[]):
            w,seq,_=self.g.parts[group]
            if group in self.s.grade:continue
            t=self.g.ways[w][0]
            kind=road_class(t)
            a,b=xz(self.s.p[group][k:k+2])
            length=np.linalg.norm(b-a)
            if length<5.:continue
            side=(b-a)/length
            right=np.array([-side[1],side[0]])
            half=lanes(self.g,w)[0]
            if w in self.g.marine_ids:continue
            for sign in [-1,1]:
                unit=right*sign
                count=max(1,round(length/25.))
                for j in range(count):
                    fraction=(j+rng.uniform(.28,.72))/count
                    point=a+(b-a)*fraction
                    mid=point+unit*(half+rng.uniform(3.37,6.89))
                    feature=point+unit*(half+1.48)
                    spot=Point(feature)
                    # The owner is the midpoint of the segment. A long
                    # segment can place its far-end trees hundreds of
                    # metres beyond this tile's local clearance polygon.
                    # Always consult the city index at the actual site.
                    if not tile.frame.contains(spot) and self.surface.tree.query(spot,predicate='dwithin',distance=.94).size:continue
                    if kind>=7 and self.s.sea.contains(spot) and not clear.intersects(spot) and not self.structures.tree.query(spot,predicate='intersects').size:
                        # Trees and poles share the pavement, with a quiet
                        # interval at each turn. The nearest building gets
                        # its own detailed shop front at a separate LOD.
                        roll=rng.random()
                        if roll<.32 and length>=13.:
                            tile.info('lamp',xy2(feature)+xy2(-unit)+[w%4])
                        elif roll<.869:
                            tile.info('tree',xy2(feature)+[rng.randint(0,4),round(rng.uniform(.75,1.27),2)])
                        if kind>=8 and j==0 and sign==-1 and length>28 and short_name(t) and (group%5==0 or length>100.):
                            tile.info('sign',xy2(feature)+xy2(-side)+[self.g.part_edges[group][0]])
                    if kind<=6 or length<9.:continue
                    if self.s.coastal.distance(Point(mid))<34.:continue
                    if mid[0]>1191. and mid[0]<1526. and 525.<mid[1]<754.:continue
                    if kind>=10 and rng.random()<.32:continue
                    broad=rng.uniform(12.5,28.6)
                    deep=rng.uniform(11.8,22.)
                    road_face=np.array([-unit[1],unit[0]])
                    # Orient by outward normal -unit, positive y in the map
                    # is south. The segment can face either direction.
                    for factor in [1.,.77,.536]:
                        shape=rectangle(mid,road_face,broad*factor,deep*factor)
                        if not tile.frame.contains(shape):continue
                        if not self.safe(shape,clear,block,assigned):continue
                        seed=rng.randint(1000000,1999999999)
                        central=bool(-14600.<mid[1]<-4275. and -1920.<mid[0]<5580.)
                        height=1.06+3.24*rng.randint(3,9 if kind>=8 else 7)
                        if central and seed%8<=1:height=3.29*rng.randint(14,49)
                        elif seed%31==8:height=3.25*rng.randint(11,27)
                        self.add(tile,shape,height,seed,False,0)
                        assigned.append(film(shape,.94))
                        break
        # Small groups of broadleaf shade in mapped green space, with a
        # break down the middle of cricket grounds and other open fields.
        for park in self.s.parks['park'].get(tile.frame):
            patch=chop(park,tile.frame)
            if patch.area<82.:continue
            lo,lt,hi,ht=patch.bounds
            for j in range(min(36,1+int(patch.area/158.))):
                point=Point(rng.uniform(lo,hi),rng.uniform(lt,ht))
                if not park.contains(point) or clear.intersects(point):continue
                if park.area>12000 and point.distance(park.boundary)>19:continue
                tile.info('tree',xy2(point.coords[0])+[rng.randint(1,4),round(rng.uniform(.84,1.39),2)])
        # OSM fuel locations get their own forecourt and canopy. Bridge
        # piers are aesthetic approximations entirely outside open roads.
        for group in self.s.owners.get(key,[]):
            index=group[0]
            if self.s.grade.get(index,0)!=1:continue
            if self.g.parts[index][0] in (56683663,289540742):continue
            q,_=self.s.segments[group]
            length=np.sum(delta(q))
            for d in np.arange(12.,length-4.,31.):
                sub=stretch(q,d-.1,d+.1)
                if sub is None or sub[0,1]<4.36:continue
                f=xz(sub[-1]-sub[0])
                f=f/np.linalg.norm(f)
                centre=xz(sub[0])
                if len(self.s.street.tree.query(Point(centre),predicate='dwithin',distance=2.26)):continue
                if self.s.clearance and not self.s.clearance.supports(sub[:1],index)[0]:continue
                tile.info("pier",xy2(centre)+xy2(f)+[round(sub[0,1],2)])
    def tile(self,key):
        tile=Tile(key)
        if key in self.opening or key in self.s.all_tiles:self.backdrop(tile,key)
        if key in self.s.all_tiles or key in self.segments:self.details(tile,key)
        if self.rail:self.rail.emit(tile,key)
        return tile

    def export(self,path,scope=None):
        archive=Archive(path,'blocks')
        keys=sorted(set(self.expected)|set(self.opening))
        if scope:keys=[k for k in keys if scope.intersects(Tile(k).frame)]
        start=time.monotonic()
        for i,key in enumerate(keys):
            tile=self.tile(key)
            archive.write(tile)
            if i%300==299:print("Architecture",i+1,len(keys),round(time.monotonic()-start,2),"s",flush=True)
        print("PLACEMENT",dict(self.report),flush=True)
        summary=archive.export({'source':DATA_SHA,'region':self.g.region,'coverage':dict(self.report),'landmarks':demographic(self.g)})
        # Reduced city outlines outside the high-detail ring. Keep a subset
        # of the highest roofs per cell. This is an independent visual LOD.
        sky=[]
        index=bytearray()
        for k,rows in sorted(self.skyline.items()):
            retained=sorted(rows,reverse=True)[:9]
            index.extend(struct.pack('<hhII',*k,len(sky),len(retained)))
            sky.extend(retained)
        # Shallow distant building proxies. Parse the directory once,
        # unpack floats on demand for the visible 768 metre clusters.
        records=np.asarray(sky,dtype='<f4').tobytes()
        payload=bytes(index)+records
        packed=b'SK06'+struct.pack('<III',len(index)//12,len(sky),len(payload))+zlib.compress(payload,7)
        (path/'skyline.bin').write_bytes(packed)
        (path/'skyline.json').write_text(json.dumps(dict(format="SK06",cells=len(index)//12,proxies=len(sky),
            bytes=len(packed),sha256=hashlib.sha256(packed).hexdigest()),indent=2)+'\n')
        print('SKYLINE',len(sky),len(packed),flush=True)
        # Source trace is a developer artefact, excluded from the PCK.
        audit={"observations":dict(self.report),"fields":["OSM way","tile x","tile z","height m","0 estimated 1 levels 2 height tag","adapted m2"],
            "sources":self.sources,"fuel":[[s,*xy2(pt.coords[0])] for s,pt,*_ in self.fuels]}
        (path/'footprints.json').write_text(json.dumps(audit,ensure_ascii=False,separators=(',',':'))+'\n')
        return summary


if __name__=='__main__':
    out=Path(sys.argv[1])
    scope=box(*map(float,sys.argv[3:7])) if len(sys.argv)>3 else None
    g,p,meta=prepare(out,sys.argv[2])
    districts(g,out)
    supplement(g)
    s=Surface(g,p)
    s.export(out,scope)
    District(s).export(out,scope)
