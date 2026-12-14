"""Project the street graph to the binary Godot street index.

The index contains directed edges, not stitched street names. Every road
segment keeps the source way ID for diagnosis. Width, lane offsets and
vertical profiles fill missing information and are deliberately estimates.
"""
from graph import *
from cartography import groups, add_path, binary, DATA_SHA
from scipy.spatial import cKDTree
from heapq import heappush,heappop
import hashlib

TILE=192
STRIDE=56
GRADE=.077
LIP=.96
HEIGHT=6.18+LIP
UP=1
DOWN=2
COAST=4
SPLIT=8
SIGNAL=16
CROSSING=32
JUNCTION=64
MARKED=128


def cell(p):return (math.floor(p[0]/TILE),math.floor(p[-1]/TILE))
def pair(i,j):return (i+512)*1024+j+512
def join(array):return b''.join(array)


def signal(node):
    if node.get('highway')=='traffic_signals' or node.get('crossing')=='traffic_signals':return SIGNAL
    if node.get('highway')=='crossing' or 'crossing' in node:return CROSSING
    return 0


def material(t):
    if t.get('surface') in ('unpaved','gravel','dirt','compacted','ground','sand','earth'):return 3
    if t.get('surface') in ('cobblestone','paving_stones','sett','brick','interlocking_paving_stones'):return 2
    if t.get('surface','').startswith('concrete'):return 1
    return 0


def road_name(t):
    title=short_name(t)
    if title:return title
    kind=t.get('highway','')
    if kind=='service':return "Service lane"
    if kind.endswith('_link'):return "Connecting road"
    if kind in ('unclassified','residential','living_street'):return "Local street"
    return "Unnamed road"


def delta(pts):return np.linalg.norm(np.diff(pts,axis=0),axis=1)


def deglitch(points):
    length=delta(points)
    return points[np.r_[True,length>.01]]


def profile(g):
    # Use level sets at shared vertices to pin the ends of ramps. The lower
    # envelope of cones on the street metric limits the rise even when OSM
    # splits one bridge into very short ways. Unconnected crossings never
    # share a height constraint. These are game profiles, not elevations.
    levels=defaultdict(set)
    adj=defaultdict(list)
    for group in g.part_edges:
        w,path,_=g.parts[group]
        t=g.ways[w][0]
        rank=zlayer(t)
        if w in g.marine_ids:rank=0
        for u in path:levels[u].add(rank)
        if not rank:continue
        for a,b in zip(path,path[1:]):
            length=math.dist(g.p[a],g.p[b])
            adj[a].append((b,length))
            adj[b].append((a,length))
    height={}
    sign={}
    heap=[]
    for u,pairs in adj.items():
        ranks=levels[u]
        base=0 if min(ranks)*max(ranks)<=0 else min(ranks,key=abs)
        sign[u]=0 if not base else (1 if base>0 else -1)
        # The deepest tunnels are still sufficiently below the street
        # with two levels. Do not require a 250 m approach for each layer.
        want=HEIGHT*min(2,abs(base))
        height[u]=want
        heappush(heap,(want,u))
    while heap:
        value,u=heappop(heap)
        if value!=height[u]:continue
        for v,d in adj[u]:
            bound=value+d*GRADE
            if height[v]>bound:
                height[v]=bound
                heappush(heap,(bound,v))
    for u in sorted(height):height[u]*=sign[u]
    return height


def path3(g,group,alt):
    w,nodes,_=g.parts[group]
    t=g.ways[w][0]
    rank=zlayer(t) if w not in g.marine_ids else 0
    points=np.asarray([(g.p[u][0],alt.get(u,0.),g.p[u][1]) for u in nodes],dtype=float)
    if rank:
        # Sample long grade-separated spans at the top and ramp boundaries
        # even if the OSM segment only gave us endpoints.
        raised=[points[0]]
        ceiling=HEIGHT*min(2,abs(rank))
        for a,b in zip(points,points[1:]):
            length=math.dist(a[[0,2]],b[[0,2]])
            h0,h1=abs(a[1]),abs(b[1])
            if length>.1:
                p=min((ceiling-h0)/GRADE,(h1-h0+length*GRADE)/2/GRADE)
                q=length-min((ceiling-h1)/GRADE,(h0-h1+length*GRADE)/2/GRADE)
                for f in sorted({round(p,3),round(q,3)}):
                    if f<.8 or f>length-.8:continue
                    h=min(h0+GRADE*f,h1+GRADE*(length-f),ceiling)
                    v=a+(b-a)*f/length
                    v[1]=math.copysign(h,rank)
                    raised.append(v)
            raised.append(b)
        # Preserve a short flat mouth before the ramp. Shared junctions
        # must not expose an overlapping ground cap halfway down a slope.
        samples=[raised[0]]
        for a,b in zip(raised,raised[1:]):
            if abs(a[1]-b[1])>.0001:
                for h in ([LIP,HEIGHT] if abs(b[1])>abs(a[1]) else [HEIGHT,LIP]):
                    if min(abs(a[1]),abs(b[1]))+.005<h<max(abs(a[1]),abs(b[1]))-.005:
                        k=(h-abs(a[1]))/(abs(b[1])-abs(a[1]))
                        samples.append(a+(b-a)*k)
            samples.append(b)
        points=np.array(samples)
        points[:,1]=np.sign(points[:,1])*np.maximum(np.abs(points[:,1])-LIP,.0)
        if abs(points[0,1])+abs(points[-1,1])<.001 and np.max(np.abs(points[:,1]))<1.4:
            # A small bridge over a drain can keep road level. Raising the
            # deck on a short span creates a hump at an adjacent junction.
            points[:,1]=0.
            points=np.asarray([(g.p[u][0],.0,g.p[u][1]) for u in nodes],dtype=float)
    return deglitch(np.round(points,3))


def flags(g,group,idx):
    e=g.edges[idx]
    w,seq,mask=g.parts[group]
    t=g.ways[w][0]
    rank=zlayer(t)
    bits=0
    if w in g.marine_ids:bits|=COAST
    elif g.region=='mumbai' and w==1308981121:bits|=UP
    elif rank:bits|=UP if rank>0 else DOWN
    if len(g.part_edges[group])==1:bits|=SPLIT
    if short_name(t):bits|=MARKED
    if len(set(g.edges[j].group for j in g.nto[e.v]+g.nfrom[e.v]))>=3:bits|=JUNCTION
    bits|=signal(g.control.get(e.v,{}))
    return bits


def lanes(g,w):
    t=g.ways[w][0]
    half,n=dimensions(t)
    # The projected width of the southbound coastal underpass mouth
    # overlaps the narrow surface link. Keep safe inferred lane envelopes
    # in this merge. The original surveyed axis is never shifted.
    if w==22852916:half,n=1.937,1
    if w==1078682564:half,n=3.55,2
    # Estimated usable pavement excluding the shoulder next to the
    # parallel service roads at Marine Lines and the Godrej approach.
    if g.region=='mumbai' and w==1308981121:half,n=2.36,1
    if g.region=='mumbai' and w==1251973960:half,n=3.25,2
    # Exclude painted lane estimates that would make each lane implausibly
    # narrow. A single narrow two-way road uses a shared centre with a small
    # bias to the left when there is room.
    n=max(1,min(n,int(half*2/2.62)))
    one=direction(t)!=0
    left=min(half-1.42,half-half/n) if not one else (half-half/n if n>1 else 0.)
    return half,n,max(.0,left)


def blocks(g):
    height=profile(g)
    traces={}
    for group in g.part_edges:
        points=path3(g,group,height)
        if len(points)<2:raise RuntimeError(f"Zero points {group} {g.parts[group]}")
        traces[group]=points
    if g.region=="mumbai":
        from deck_fit import fit,sea_link_transitions,marine_lines_east,vertical_curves
        locks={}
        fit(g,traces,lanes,locks)
        sea_link_transitions(g,traces)
        marine_lines_east(g,traces)
        vertical_curves(g,traces,locks)
    return traces


def walkway_crossings(g,geometry):
    # The Marine Lines approach runs briefly *beside* the waterfront
    # axis in the strip formerly occupied by the promenade. Include those
    # parallel overlaps even though neither end is a coastal junction.
    rows=np.asarray(g.marine['rows'])
    path=rows[:,[1,3]]
    v=np.gradient(path,axis=0)
    side=np.stack([-v[:,1],v[:,0]],axis=1)/np.linalg.norm(v,axis=1)[:,None]
    corridors=[]
    for group,p in geometry.items():
        w=g.parts[group][0]
        if w in g.marine_ids:continue
        if np.max(p[:,1])>2. and np.min(p[:,1])>1.1:continue
        if p[:,0].min()>380. or p[:,0].max()<-1050. or p[:,2].min()>300. or p[:,2].max()<-3280.:continue
        half=lanes(g,w)[0]
        corridors.append(geo.buffer(geo.LineString(p[:,[0,2]]),half+.32,quad_segs=2))
    tree=geo.STRtree(corridors)
    gaps=[]
    for i,(d,x,y,z,width,left,*_) in enumerate(rows):
        sweep=geo.LineString([path[i]-side[i]*(left+.05),path[i]-side[i]*(left+9.)])
        if not len(tree.query(sweep,predicate="intersects")):continue
        if gaps and d-gaps[-1][1]<6.:gaps[-1][1]=round(float(d+2.8),2)
        else:gaps.append([round(float(d-2.8),2),round(float(d+2.8),2)])
    return gaps


def save_graph(g,geometry,out):
    # Header, fixed-size directed records, xyz floats and contiguous
    # adjacency IDs. Tile references live beside the graph in the index.
    table=bytearray()
    cells=defaultdict(set)
    points=bytearray()
    successors=bytearray()
    nameid={}
    surface_count=Counter()
    titles={}
    flavour={}
    special=defaultdict(list)
    sheet=groups()
    signal_count=0
    for idx,e in enumerate(g.edges):
        grp=e.group
        w=e.way
        t=g.ways[w][0]
        span=geometry[grp]
        seq=span[::-1] if e.rev else span
        begin=len(points)//12
        points.extend(seq.astype('<f4').tobytes())
        offset=len(successors)//4
        out_edges=g.nfrom[e.v]
        successors.extend(np.array(out_edges,dtype='<u4').tobytes())
        width,n,left=lanes(g,w)
        ref=road_name(t)
        if w in g.marine_ids:ref='Marine Drive'
        nameidx=nameid.setdefault(ref,len(nameid))
        bits=flags(g,grp,idx)
        if bits&MARKED:
            locality=t.get("name:mr") or t.get("name:hi") or t.get("name","")
            if locality and locality!=ref:flavour[nameidx]=locality
            if e.span>10. and (nameidx not in titles or titles[nameidx][0]<e.span):
                titles[nameidx]=(e.span,idx)
        rank=road_class(t)
        both=g.part_edges[grp]
        reverse=-1 if len(both)==1 else (both[1] if both[0]==idx else both[0])
        material_id=material(t)
        surface_count[material_id]+=1
        length=float(np.sum(delta(seq)))
        if (bits&SIGNAL):signal_count+=1
        if (bits&(UP|DOWN)) and rank>=8:special["raised" if (bits&UP) else "tunnel"].append(idx)
        data=struct.pack('<IIiIIIHBBBBBBffQQ',
            begin,offset,reverse,w,nameidx,grp,len(seq),len(out_edges),bits,e.allowed,n,rank,material_id,
            width,length,e.u,e.v)
        assert len(data)==STRIDE and 0<=w<2**32
        table.extend(data)
        lo=np.floor(np.min(seq[:,[0,2]],axis=0)/TILE).astype(int)
        hi=np.floor(np.max(seq[:,[0,2]],axis=0)/TILE).astype(int)
        for i in range(lo[0],hi[0]+1):
            for j in range(lo[1],hi[1]+1):cells[pair(i,j)].add(idx)
        if idx==both[0] and not bits&COAST:
            add_path(sheet,seq[:,[0,2]],rank+(12 if e.allowed==CAR else (24 if e.allowed==BIKE else 0)),.44)
    index=bytearray()
    for k,values in sorted(cells.items()):
        index+=struct.pack('<II',k,len(values))
        index+=np.asarray(sorted(values),dtype='<i4').tobytes()
    plain=struct.pack('<IIIIII',len(g.edges),len(points)//12,len(successors)//4,len(cells),TILE,STRIDE)
    plain+=table+points+successors+index
    data=b'AG05'+struct.pack('<I',len(plain))+zlib.compress(plain,7)
    (out/'network.bin').write_bytes(data)
    strokes=binary(sheet,out/'legal.bin')
    names=list(nameid)
    info={'source':g.raw['meta'],'region':g.region,'crop_sha':DATA_SHA,'bounds':g.box,
        'counts':g.counts,'names':names,'native':flavour,
        'bookmarks':[[n,b] for n,(_,b) in sorted(titles.items(),key=lambda it:names[it[0]].lower())],
        'blocked':g.forbid,'portals':g.coast,'sea_cuts':walkway_crossings(g,geometry),'signals':signal_count,'surface_classes':dict(surface_count),
        'examples':{k:sorted(v,key=lambda i:-g.edges[i].span)[:7] for k,v in special.items()},
        'strokes':strokes,'sha':hashlib.sha256(data).hexdigest(),'bytes':len(data),'segments':len(points)//12,
        'cells':len(cells),'bytes_unpacked':len(plain)}
    (out/'network.json').write_text(json.dumps(info,ensure_ascii=False,separators=(',',':'))+'\n')
    print('INDEX_OK',len(g.edges),len(points)//12,len(cells),len(nameid),len(titles),len(data),strokes['bytes'])
    return info


def prepare(out,region):
    out.mkdir(parents=True,exist_ok=True)
    raw,marine=read_database()
    g=StreetGraph(raw,marine,region).build()
    audit=g.audit()
    (out/'audit.json').write_text(json.dumps(audit,ensure_ascii=False,indent=1)+'\n')
    p=blocks(g)
    data=save_graph(g,p,out)
    return g,p,data

if __name__=='__main__':
    prepare(Path(sys.argv[1]),sys.argv[2])
