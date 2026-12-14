"""Fit a continuous game surface to ambiguous approaches.

A bridge tag does not contain an elevation profile. Two estimated ramps
can occupy the same space, especially where a carriageway fans out. Work
on the undirected surface strips, matching their heights only within the
overlap. The output never introduces a legal turn or moves an OSM node.
"""
from collections import defaultdict
from heapq import heappush,heappop,heapify
import numpy as np
import shapely as geo


def stations(path,pitch):
    distance=np.r_[0.,np.cumsum(np.linalg.norm(np.diff(path[:,[0,2]],axis=0),axis=1))]
    marks=np.arange(pitch,distance[-1],pitch)
    # Keep original corners and avoid sub-centimetre slopes.
    ends=np.searchsorted(distance,marks)
    marks=marks[np.minimum(marks-distance[ends-1],distance[ends]-marks)>.22]
    knots=np.sort(np.r_[distance,marks])
    xyz=np.stack([np.interp(knots,distance,v) for v in path.T],axis=1)
    return knots,xyz,np.searchsorted(knots,distance)


def compact(d,xyz,corners):
    # Remove only temporary stations that still have a constant slope.
    slope=np.diff(xyz[:,1])/np.maximum(.0001,np.diff(d))
    keep=np.r_[True,np.abs(np.diff(slope))>.00002,True]
    keep[corners]=True
    return xyz[keep]


def cap(values,pipes):
    queue=[(v,i) for i,v in enumerate(values)]
    heapify(queue)
    while queue:
        u,i=heappop(queue)
        if u>values[i]:continue
        for j,cost in pipes[i]:
            t=u+cost
            if t<values[j]-1.e-9:
                values[j]=t
                heappush(queue,(t,j))


def fit(g,traces,width,locks=None):
    """Upper envelope for physically reachable grades, in metres.

    An extra zero-height constraint flattens a low shared approach. Decks
    far enough apart to clear a vehicle are left separate. There is no
    survey of individual ramps and some short spans stay level.
    """
    original=list(traces)
    gids=np.array(original)
    widths=np.array([width(g,g.parts[k][0])[0] for k in original])
    axes=geo.STRtree([geo.LineString(traces[k][:,[0,2]]) for k in original])
    # The existing waterfront tunnel bores and the bespoke waterfront
    # kerbs already fit one another. Do not raise a bore to ground level
    # because a road runs along the top of it. Freeze the complete
    # connected deck where it meets the hand-built Marine Drive section.
    coast=geo.LineString(np.asarray(g.marine["rows"])[:,[1,3]])
    reserved=set()
    at_node=defaultdict(set)
    for idx,k in enumerate(original):
        line=traces[k]
        if np.max(np.abs(line[:,1]))<.00001:continue
        a,b=g.parts[k][1][0],g.parts[k][1][-1]
        if abs(line[0,1])>.001:at_node[a].add(k)
        if abs(line[-1,1])>.001:at_node[b].add(k)
        if axes.geometries[idx].distance(coast)<38.:
            reserved.add(k)
    todo=list(reserved)
    while todo:
        seq=g.parts[todo.pop()][1]
        for k in (at_node[seq[0]]|at_node[seq[-1]])-reserved:
            todo.append(k)
            reserved.add(k)
    paths={}
    groups=[]
    knots={}
    ceiling=[]
    pipes=defaultdict(list)
    starts={}
    joins=defaultdict(list)
    ends={}
    def pair(i,j,cost=0.):
        pipes[i].append((j,cost));pipes[j].append((i,cost))
    for idx,k in enumerate(original):
        if k in reserved:continue
        line=traces[k]
        if np.max(np.abs(line[:,1]))<=.00001:continue
        d,p,corners=stations(line,2.23)
        paths[k]=p
        knots[k]=d,corners
        begin=len(ceiling)
        end=begin+len(d)-1
        starts[k]=begin
        ceiling.extend(np.abs(p[:,1]))
        groups.extend([idx]*len(d))
        for j,length in enumerate(np.diff(d)):
            pair(begin+j,begin+j+1,length*.07685)
        a,b=g.parts[k][1][0],g.parts[k][1][-1]
        ends[k]=(a,b)
        joins[a].append((k,begin))
        joins[b].append((k,end))
    if not paths:return traces
    for u,arms in joins.items():
        hub=arms[0][1]
        for k,i in arms[1:]:pair(hub,i)
        degree=len({g.edges[j].group for j in g.nfrom[u]+g.nto[u]})
        if degree<3:continue
        for k,i in arms:
            d=knots[k][0]
            r=widths[groups[i]]+1.7
            steps=np.flatnonzero((d if starts[k]==i else d[-1]-d)<r)
            for step in steps:pair(hub,starts[k]+int(step))
    # Query only near strips. A through connection to the preceding
    # segment is not a crossing. Keep its slope on the other side.
    points=np.concatenate(list(paths.values()),axis=0)
    samples=geo.points(points[:,[0,2]])
    owners=np.array(groups)
    i,j=axes.query(samples,predicate='dwithin',distance=widths[owners]+widths.max())
    mask=owners[i]!=j
    i,j=i[mask],j[mask]
    distance=geo.distance(samples[i],axes.geometries[j])
    mask=distance<widths[owners[i]]+widths[j]-.96
    i,j=i[mask],j[mask]
    near=geo.line_locate_point(axes.geometries[j],samples[i])
    ground=set()
    overlap=set()
    for a,b,station in zip(i.tolist(),gids[j].tolist(),near.tolist()):
        ka=original[groups[a]]
        if b in reserved:continue
        if b not in paths:
            ground.add(a)
            continue
        d=knots[b][0]
        m=int(np.searchsorted(d,station))
        if m>=len(d) or (m>0 and station-d[m-1]<d[m]-station):m-=1
        z=starts[b]+m
        if m==0 or m==len(d)-1:
            u=ends[b][0 if m==0 else 1]
            if u in ends[ka] and len(joins[u])==2:continue
        if z==a:continue
        # Consecutive samples must agree across an oblique overlap too.
        if m>0:overlap.add(tuple(sorted((a,z-1))))
        overlap.add(tuple(sorted((a,z))))
        if m+1<len(d):overlap.add(tuple(sorted((a,z+1))))
    y=list(ceiling)
    before=np.sum(np.abs(points[:,1])>4.)
    sgn=np.sign(points[:,1])
    remaining=sorted(overlap)
    total=0
    for round_id in range(240):
        cap(y,pipes)
        change=0
        for i in ground:
            if 1.e-6<y[i]<2.75:
                y[i]=0.
                change+=1
        keep=[]
        for i,j in remaining:
            if abs(y[i]*sgn[i]-y[j]*sgn[j])>=2.75:
                keep.append((i,j))
                continue
            if sgn[i]!=sgn[j]:y[i]=y[j]=0.
            pair(i,j)
            change+=1
        total+=change
        remaining=keep
        if not change:break
    else:raise ValueError("Approach constraints did not converge")
    # Expose every station where two ramp profiles were explicitly
    # made equal. A later curve cannot move one of them on its own.
    if locks is not None:
        # Two halves of Gokhale share the same plateau and the same
        # transition to street level. Their modelled edges overlap by
        # about a metre. Round both ramps together around the common
        # crest. Keep every lock to a third way, including an approach
        # joining just one of the two carriageways.
        paired={183286146,384525129}
        for pair0 in overlap.difference(remaining):
            if {g.parts[original[groups[q]]][0] for q in pair0}==paired:continue
            for loc in pair0:
                owner=original[groups[loc]]
                locks.setdefault(owner,set()).add(knots[owner][0][loc-starts[owner]])
        for k,points1 in list(locks.items()):locks[k]=np.asarray(sorted(points1))
    for k,p in paths.items():
        i=starts[k]
        win=slice(i,i+len(p))
        p[:,1]=sgn[win]*y[win]
        d,corners=knots[k]
        traces[k]=np.round(compact(d,p,corners),5)
    print("APPROACHES","groups",len(paths),"stations",len(y),"constraints",total,
          "iterations",round_id,"above 4m",before,"retained",int(np.sum(np.asarray(y)>4.)),flush=True)
    return traces

def sea_link_transitions(g,traces):
    """Replace the tangent break at the long Bandra abutments.

    Ease from deck height to the level end with zero gradient on both
    sides. Keep the surveyed plan view and the flat section at the end.
    At a 6.18 m rise, a 155 m half-cosine limits grade to 6.3 percent.
    """
    for k,line in traces.items():
        if g.parts[k][0] not in (56683663,289540742):continue
        if abs(line[0,1]-line[-1,1])<5.98:continue
        flip=line[0,1]<line[-1,1]
        p=line[::-1] if flip else line
        d=np.r_[0.,np.cumsum(np.linalg.norm(np.diff(p[:,[0,2]],axis=0),axis=1))]
        end=np.flatnonzero(p[:,1]<.001)
        if not len(end):continue
        last=d[end[0]]
        if last<163 or len(p)<2:continue
        span=155.
        first=last-span
        cosine=np.linspace(first,last,57)
        # The OSM corner positions are retained. Only remove points
        # introduced by the previous vertical solver on a straight run.
        corners=[d[0],d[-1]]
        for j in range(1,len(d)-1):
            a=p[j,::2]-p[j-1,::2]
            b=p[j+1,::2]-p[j,::2]
            if abs(a[0]*b[1]-a[1]*b[0])>.008*max(np.linalg.norm(a),np.linalg.norm(b)):corners.append(d[j])
        run=np.unique(np.r_[corners,cosine])
        xyz=np.stack([np.interp(run,d,v) for v in p.T],axis=1)
        xyz[:,1]=p[0,1]*.5*(1.+np.cos(np.clip((run-first)/span,0.,1.)*np.pi))
        traces[k]=np.round(xyz[::-1] if flip else xyz,5)
        print('BANDRA_CURVE',g.parts[k][0],round(first,1),round(last,1),flush=True)

def marine_lines_east(g,traces):
    """Model the western turn above the Coastal Road slip lane.

    OSM 107607550 begins just 38 m from the under-crossing. Its preceding
    one-way approach 1308981121 is part of the flyover by name but carries
    no height. Continue the gradient along that approach. If a snapshot
    splits it again, require a fresh review. No axis or permission changes.
    """
    ids=(1308981121,107607550)
    groups=[k for k in traces if g.parts[k][0] in ids]
    if not groups:return
    assert len(groups)==2
    for k in groups:
        way,seq,_=g.parts[k]
        axis=traces[k]
        inbound=way==ids[0]
        flip=(seq[-1] if inbound else seq[0])!=486320481
        if flip:axis=axis[::-1]
        assert (seq[0 if flip else -1] if inbound else seq[-1 if flip else 0])==486320481
        d,xyz,corner=stations(axis,2.4)
        # East rise has an 18 m flat lead-in. The western descent joins
        # at the original elevation after a pair of parabolic transitions.
        h=4.68
        if inbound:
            xyz[:,1]=h*.5*(1.-np.cos(np.pi*np.clip((d-18.)/(d[-1]-18.),0.,1.)))
        else:
            r=16.
            span=80.
            z=np.clip(d[-1]-d-7.,0.,span)
            linear=np.where(z<r,z*z/(2.*r),z-.5*r)
            distance=np.where(z>span-r,span-r-(span-z)**2/(2.*r),linear)
            xyz[:,1]=h*distance/(span-r)
        fitted=compact(d,xyz,corner)
        traces[k]=np.round(fitted[::-1] if flip else fitted,5)
    print("MARINE_LINES",ids,h,flush=True)

def vertical_curves(g,traces,locks):
    """Round tangent breaks with parabolic vertical curves.

    The envelope solver caps grades but can instantaneously change from
    7.7 percent to level. A light bike will leave that sharp crest. Blend
    the old slopes over bounded intervals inside each elevated way. No
    plan-view bend, endpoint, connected node or ground-level lip moves.
    """
    sections=0
    displacement=0.
    # Short overpasses on Swami Vivekanand Road reach only ~1.8 m
    # after the grade envelope. They too can have two 7.7% slopes.
    floor=1.04
    for key,source in traces.items():
        if len(source)<3 or np.max(np.abs(source[:,1]))<floor:continue
        if g.parts[key][0] in (56683663,289540742):continue
        d=np.r_[0.,np.cumsum(np.linalg.norm(np.diff(source[:,[0,2]],axis=0),axis=1))]
        if d[-1]<8.:continue
        grade=np.diff(source[:,1])/np.maximum(np.diff(d),1.e-5)
        changes=np.diff(grade)
        bends=np.flatnonzero(np.abs(changes)>.005)+1
        if not len(bends):continue
        knots,p,initial=stations(source,1.32)
        adjusted=False
        # Several close breakpoints can form a single crest where the
        # slope first approaches zero, then flattens completely. Filter
        # those together with one constant width. The derivative becomes
        # a moving average of the original slopes inside the window.
        clusters=np.split(bends,np.flatnonzero(np.diff(d[bends])>6.)+1)
        guard=locks.get(key)
        for i,cluster in enumerate(clusters):
            a,b=d[cluster[0]],d[cluster[-1]]
            low=min(abs(source[cluster,1]))
            if low<floor:continue
            reach=min(13.25,a-.1,d[-1]-b-.1,(low-.53)/.083)
            if i:reach=min(reach,.493*(a-d[clusters[i-1][-1]]))
            if i+1<len(clusters):reach=min(reach,.493*(d[clusters[i+1][0]]-b))
            if guard is not None:
                reach=min(reach,np.min(np.maximum(a-guard,guard-b))-2.5)
            if reach<2.65:continue
            dy=np.zeros(len(knots))
            for k in cluster:
                dy+=changes[k-1]*np.maximum(0.,reach-np.abs(knots-d[k]))**2/(4.*reach)
            displacement=max(displacement,np.max(np.abs(dy)))
            p[:,1]+=dy
            sections+=1
            adjusted=True
        if not adjusted:continue
        fitted=np.round(compact(knots,p,initial),5)
        assert np.allclose(source[[0,-1]],fitted[[0,-1]],atol=.0001)
        traces[key]=fitted
    print('VERTICAL_CURVES',sections,'maximum height adjustment',round(displacement,4),flush=True)
