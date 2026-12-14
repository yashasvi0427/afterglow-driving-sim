"""Compile legal directions directly from shared OSM node identities.

All choices in this module are offline. The runtime gets geometry, directed
adjacency, a compact list of forbidden sequences, and source IDs. A line that
only crosses another in projection never introduces a turn.
"""
from collections import defaultdict, Counter, deque
from dataclasses import dataclass, field
from pathlib import Path
from cartography import projector, read_database, project_nodes, road_class, names
import numpy as np
from scipy.sparse import csr_matrix
from scipy.sparse.csgraph import connected_components,dijkstra
import shapely as geo
import gzip, json, math, re, struct, sys, time, zlib

CAR, BIKE = 1,2
MODES=((CAR,"motorcar"),(BIKE,"motorcycle"))
DENY=set("no private customers permit military delivery emergency agricultural forestry bus destination".split())
BLOCK=set("bollard block jersey_barrier kerb planter wall fence cycle_barrier full-height_turnstile debris gate lift_gate chain log".split())
SOUTH=(-4050,-4910,4450,3360)
MUMBAI=(-5270,-38190,16425,3690)
COAST_ANCHOR=245654001


def access(t,mode):
    key="motorcycle" if mode==BIKE else "motorcar"
    a=next((t[k] for k in (key,"motor_vehicle","vehicle","access") if k in t),'')
    if a in DENY:return False
    if t.get("barrier","") in BLOCK and a not in ("yes","designated","permissive"):return False
    if mode==BIKE and t.get('highway') in ('motorway','motorway_link') and a not in ('yes','designated') and key not in t:return False
    return True


def direction(t):
    value=t.get("oneway:motor_vehicle",t.get("oneway",""))
    if value in ('yes','1','true'):return 1
    if value=='-1':return -1
    if not value and (t.get('junction','') in ('roundabout','circular') or t.get('highway') in ('motorway','motorway_link')):return 1
    return 0


def number(s,default):
    p=re.match(r'^\s*(\d+(?:\.\d+)?)',str(s or ''))
    return float(p.group(1)) if p else default


def dimensions(t):
    category=road_class(t)
    signed=direction(t)
    lanes=number(t.get("lanes"),0)
    w=number(t.get("width"),0)
    # Width tags sometimes describe an entire divided alignment. Respect
    # narrow service streets and avoid widening parallel branches together.
    guessed={11:3,10:2,9:2,8:1,7:1,6:1}[category] if signed else {11:4,10:3,9:2,8:2,7:2,6:1}[category]
    count=max(1,min(6,int(lanes or guessed)))
    if not w or w>3.95*count+1.8 or w<2.7:
        if lanes:w=count*(3.29 if category>=9 else 3.08)+.43
        elif signed:w={11:10.4,10:7.4,9:6.7,8:5.04,7:4.85,6:4.26}[category]
        else:w={11:13.8,10:10.47,9:8.4,8:7.83,7:6.54,6:4.87}[category]
    return min(max(w*.5,1.76),10.82), count


def posted(t):
    return int(min(110,max(12,number(t.get('maxspeed'),{11:70,10:50,9:46,8:39,7:31,6:21}[road_class(t)]))))


def limit(xz,bounds):
    return bounds[0]<=xz[0]<=bounds[2] and bounds[1]<=xz[1]<=bounds[3]


def zlayer(t):
    level=int(t.get('layer',0))
    if t.get('bridge','') in ('yes','viaduct'):return max(1,min(3,level))
    if t.get('tunnel','')=='yes':return min(-1,max(-3,level))
    # layer alone describes draw order (some local streets even use -4).
    # It gives no evidence of a physical tunnel or a raised carriageway.
    return 0


def short_name(t):
    return t.get('name:en') or t.get('name') or t.get('ref') or ''


@dataclass(slots=True)
class Edge:
    u:int
    v:int
    way:int
    allowed:int
    span:float
    rev:bool
    group:int=-1
    next_ids:list=field(default_factory=list)


class StreetGraph:
    def __init__(self,raw,marine,region='south'):
        self.region=region
        self.raw=raw
        self.marine=marine
        self.box=SOUTH if region=='south' else MUMBAI
        self.xz=projector(marine)
        self.p=project_nodes(raw,self.xz)
        self.marine_ids=set(marine['northbound']+marine['southbound'])
        self.control={int(k):v for k,v in raw['controls'].items()}
        self.ways={int(k):v for k,v in raw['ways'].items()}
        self.centres=names(raw,self.p,self.xz)
        self.filtered=Counter()
        self.edges=[]
        self.ranges={}
        self.counts={}
        self.allowed={}
        self.nfrom=defaultdict(list)
        self.nto=defaultdict(list)
        self.forbid=[]
        self.restrictions=[]
        self.estimates={}

    def build(self):
        self.candidates()
        self.connect()
        self.turns()
        return self

    def retain(self,t):
        if t.get('service') in ('driveway','parking_aisle','drive-through','society','emergency_access'):return False
        if t.get('highway')=='living_street' and t.get('access')!='yes' and not short_name(t):return False
        if t.get('smoothness') in ('impassable','very_horrible'):return False
        return True

    def candidates(self):
        # Classify each public link by motor mode before building topology.
        ways={}
        touches=Counter()
        stops=set(self.control)
        for way,(t,seq) in self.ways.items():
            if not any(limit(self.p[u],self.box) for u in seq):continue
            if not self.retain(t):
                self.filtered["minor or managed"]+=1
                continue
            permit=sum(mask for mask,_ in MODES if access(t,mask))
            if not permit:
                self.filtered["access"]+=1
                continue
            # A way can re-enter the crop. Split at actual nodes instead of
            # joining geographically close street ends or extrapolating.
            ways[way]=(t,seq,permit)
            touches.update(seq)
            stops.update((seq[0],seq[-1]))
        for _,members in self.raw['relations'].values():
            stops.update(ref for typ,ref,role in members if typ=='n' and role=='via')
        self.parts=[]
        for way,(t,nodes,mask) in ways.items():
            sign=direction(t)
            path=[]
            distance=0.
            for u in nodes:
                if not limit(self.p[u],self.box):
                    path=[]; distance=0.
                    continue
                if not path:
                    path=[u]; continue
                if path[-1]==u:continue
                v=path[-1]
                distance+=math.dist(self.p[v],self.p[u])
                path.append(u)
                if touches[u]<2 and u not in stops and distance<122.:continue
                can=mask
                for p in [path[0],u]:
                    if p in self.control:
                        for mode,_ in MODES:
                            if not access(self.control[p],mode):can &= ~mode
                if distance<.015 or u==path[0] or not can:
                    self.filtered["zero or blocked"]+=1
                else:
                    block=len(self.parts)
                    self.parts.append((way,path,can))
                    if sign!=-1:self.edges.append(Edge(path[0],u,way,can,distance,False,block))
                    if sign!=1:self.edges.append(Edge(u,path[0],way,can,distance,True,block))
                path=[u]; distance=0.
        self.counts['before_scc']=len(self.edges)

    def connect(self):
        for mode,name in MODES:
            number={}
            src=[]; dst=[]
            for e in self.edges:
                if e.allowed & mode:
                    src.append(number.setdefault(e.u,len(number)))
                    dst.append(number.setdefault(e.v,len(number)))
            if COAST_ANCHOR not in number:raise ValueError('Missing coast anchor')
            matrix=csr_matrix((np.ones(len(src),np.int8),(src,dst)),shape=(len(number),len(number)))
            components,labels=connected_components(matrix,directed=True,connection='strong')
            region=labels[number[COAST_ANCHOR]]
            for e in self.edges:
                if e.allowed & mode and (labels[number[e.u]]!=region or labels[number[e.v]]!=region):
                    e.allowed &= ~mode
            self.counts[name+'_components']=int(components)
            self.counts[name+'_core_vertices']=int(np.sum(labels==region))
        self.edges=[e for e in self.edges if e.allowed]
        self.way_edges=defaultdict(list)
        self.part_edges=defaultdict(list)
        for eid,e in enumerate(self.edges):
            self.nfrom[e.u].append(eid)
            self.nto[e.v].append(eid)
            self.way_edges[e.way].append(eid)
            self.part_edges[e.group].append(eid)
            self.allowed[e.group]=self.allowed.get(e.group,0)|e.allowed
        for eid,e in enumerate(self.edges):
            out=[idx for idx in self.nfrom[e.v] if self.edges[idx].allowed&e.allowed]
            # Avoid turning straight back on a road unless this is a dead end.
            step=[idx for idx in out if self.edges[idx].group!=e.group]
            e.next_ids=step if step else out
        self.counts.update(ways=len(self.way_edges),parts=len(self.part_edges),directed=len(self.edges),
            junctions=sum(len(set(self.edges[i].group for i in self.nto[u]+out))>=3 for u,out in self.nfrom.items()),
            one_way=sum(len(es)==1 for es in self.part_edges.values()),
            km=round(sum(self.edges[es[0]].span for es in self.part_edges.values())*.001,2))

    def nodes(self,eid):
        e=self.edges[eid]
        seq=self.parts[e.group][1]
        return seq[::-1] if e.rev else seq

    def explicit(self,start,end,restriction):
        a=self.edges[start]; b=self.edges[end]
        if a.v!=b.u or not a.allowed & b.allowed:return False
        if a.way!=b.way:return True
        if restriction=='no_u_turn':return b.group==a.group
        if restriction.endswith('straight_on'):return b.group!=a.group
        return True

    def forbidden_way_sequences(self,first,last,via,restriction):
        # Ordered via ways may each comprise several graph edges. Retain all
        # traversable prefixes until the final restricted transition.
        found=[]
        for a in self.way_edges.get(first,()):
            queue=[([a],0)]
            while queue:
                path,pos=queue.pop()
                if len(path)>36:continue
                e=self.edges[path[-1]]
                for b in self.nfrom[e.v]:
                    if b in path or self.edges[b].group==e.group:continue
                    t=self.edges[b]
                    if pos==len(via) and t.way==last:
                        found.append(path+[b])
                    if pos and t.way==via[pos-1]:queue.append((path+[b],pos))
                    if pos<len(via) and t.way==via[pos]:queue.append((path+[b],pos+1))
        return found

    def turns(self):
        banned=defaultdict(int)
        only=defaultdict(set)
        misses=Counter()
        for rid,(tags,members) in self.raw["relations"].items():
            before=[ref for typ,ref,role in members if role=='from' and typ=='w']
            after=[ref for typ,ref,role in members if role=='to' and typ=='w']
            via=[ref for typ,ref,role in members if role=='via' and typ=='w']
            vertex=[ref for typ,ref,role in members if role=='via' and typ=='n']
            if not any(w in self.way_edges for w in before):continue
            if not before or not after or (not via and not vertex):
                misses["missing members"]+=1
                continue
            match=0
            for mode,key in MODES:
                if key in re.split('[;, ]+',tags.get('except','')):continue
                rule=tags.get("restriction:"+key,tags.get('restriction:motor_vehicle',tags.get('restriction','')))
                if not rule.startswith(('only_','no_')):continue
                for first in before:
                    for last in after:
                        if via:
                            paths=self.forbidden_way_sequences(first,last,via,rule)
                        else:
                            paths=[[a,b] for n in vertex for a in self.nto.get(n,()) for b in self.nfrom.get(n,())
                                if self.edges[a].way==first and self.edges[b].way==last and self.explicit(a,b,rule)]
                        for path in paths:
                            if not all(self.edges[i].allowed & mode for i in path):continue
                            if rule.startswith("only_"):
                                # Entering and continuing along the via way
                                # also has to honour an only-turn constraint.
                                for stop in range(1,len(path)):
                                    only[mode,tuple(path[:stop])].add(path[stop])
                            else:banned[tuple(path)]|=mode
                            match|=mode
            if match:self.restrictions.append([int(rid),match])
            else:misses['filtered, unresolved or conditional']+=1
        for (mode,prefix),ends in only.items():
            for idx in self.nfrom[self.edges[prefix[-1]].v]:
                if idx not in ends and self.edges[idx].allowed & mode:
                    banned[prefix+(idx,)]|=mode
        self.banned=dict(banned)
        self.forbid=[[val,*key] for key,val in sorted(banned.items())]
        self.counts.update(resolved_relations=len(self.restrictions),skipped_reasons=dict(misses),
            forbidden_turns=len(banned),multi_candidates=sum(len(x)>2 for x in banned))
        # Prefixes are the only part of the path history necessary to
        # distinguish two arrivals at the same directed edge.
        self.prefix={p[:i] for p in banned for i in range(1,len(p))}
        self.maxprefix=max(map(len,self.prefix),default=0)

    def step(self,prefix,i,mode):
        if not self.edges[i].allowed & mode:return None
        path=prefix+(i,)
        if self.banned.get(path,0)&mode:return None
        nxt=None
        for j in range(len(path)):
            sub=path[j:]
            if self.banned.get(sub,0)&mode:return None
            if nxt is None and sub in self.prefix:nxt=sub
        return nxt or ()

    def tree(self,mode,start,reverse=False):
        from heapq import heappush,heappop
        # Reverse the rules as well as edges when finding valid return
        # routes. Only run from an unrestricted navigation anchor.
        if reverse:
            self.banned={k[::-1]:v for k,v in self.banned.items()}
            self.prefix={p[:i] for p in self.banned for i in range(1,len(p))}
        paths={}
        best={}
        todo=[]
        for i in (self.nto if reverse else self.nfrom)[start]:
            suffix=self.step((),i,mode)
            if suffix is None:continue
            k=(i,suffix)
            paths[k]=(self.edges[i].span,None)
            heappush(todo,(self.edges[i].span,k))
        while todo:
            dist,state=heappop(todo)
            if paths[state][0]!=dist:continue
            i,pre=state
            e=self.edges[i]
            goal=e.u if reverse else e.v
            if goal not in best:best[goal]=state
            for idx in (self.nto[goal] if reverse else self.nfrom[goal]):
                t=self.edges[idx]
                if e.group==t.group and len(self.nfrom[goal])>1:continue
                end=self.step(pre,idx,mode)
                if end is None:continue
                n=(idx,end)
                cost=dist+t.span
                if n not in paths or paths[n][0]>cost:
                    paths[n]=(cost,state)
                    heappush(todo,(cost,n))
        if reverse:
            self.banned={k[::-1]:v for k,v in self.banned.items()}
            self.prefix={p[:i] for p in self.banned for i in range(1,len(p))}
        return best,paths

    def validate(self):
        from scipy.spatial import cKDTree
        routes={}
        for mode,key in MODES:
            go,gopath=self.tree(mode,COAST_ANCHOR)
            back,backpath=self.tree(mode,COAST_ANCHOR,True)
            both=sorted(set(go)&set(back))
            tree=cKDTree([self.p[u] for u in both])
            rows=[]
            for site in self.centres:
                loc=site["x"],site["z"]
                if not limit(loc,self.box) or ("Sea Link" in site['label'] and mode==BIKE):continue
                snap,index=tree.query(loc)
                u=both[index]
                row=dict(place=site["label"],snap=round(float(snap),2),node=u)
                for dest,states,paths in (('out',go,gopath),('back',back,backpath)):
                    path=[]
                    state=states[u]
                    dist=paths[state][0]
                    while state:
                        path.append(state[0])
                        state=paths[state][1]
                    if dest=='out':path.reverse()
                    pre=()
                    for j,idx in enumerate(path):
                        assert j==0 or self.edges[path[j-1]].v==self.edges[idx].u
                        pre=self.step(pre,idx,mode)
                        assert pre is not None
                    row[dest]=round(dist,1)
                    row[dest+'_edges']=len(path)
                    row[dest+'_ways']=list(dict.fromkeys(self.edges[i].way for i in path))
                rows.append(row)
            routes[key]=rows
            self.counts[key+'_roundtrip_vertices']=len(both)
            self.counts[key+'_roundtrip_places']=len(rows)
            self.counts[key+'_furthest_marker_m']=round(max(r['snap'] for r in rows),1)
        self.routes=routes
        if self.region!='south':
            assert self.way_edges[56683663] and all(self.edges[i].allowed==CAR for i in self.way_edges[56683663])
        return routes

    def openings(self):
        rows=np.array(self.marine['rows'])
        base=geo.LineString(rows[:,[1,3]])
        self.coast={}
        for name in ('northbound','southbound'):
            ns={u for way in self.marine[name] for u in self.ways[way][1]}
            portals=[]
            for u in ns:
                ids=self.nto.get(u,[])+self.nfrom.get(u,[])
                cross={self.edges[i].way for i in ids}-self.marine_ids
                if not cross:continue
                station=base.project(geo.Point(self.p[u]))
                # Calculate signed offset of the first few metres of each
                # intersecting approach to distinguish a central opening
                # from a side road or service lane on the city side.
                branches=[]
                d=geo.get_coordinates(base.interpolate(min(base.length,station+.5)))[0]-geo.get_coordinates(base.interpolate(max(0,station-.5)))[0]
                normal=np.array([-d[1],d[0]])/np.linalg.norm(d)
                for idx in ids:
                    e=self.edges[idx]
                    if e.way not in cross:continue
                    pts=self.nodes(idx)
                    line=geo.LineString([self.p[k] for k in (pts if e.u==u else pts[::-1])])
                    dx=geo.get_coordinates(line.interpolate(min(14.,line.length)))[0]-self.p[u]
                    width,_=dimensions(self.ways[e.way][0])
                    row=[e.way,round(float(dx@normal),2),round(float(dx@d/max(np.linalg.norm(d),.01)),2),round(width,2)]
                    if row not in branches:branches.append(row)
                portals.append([round(float(station),2),u,branches])
            self.coast[name]=sorted(portals)
        return self.coast

    def audit(self):
        self.validate()
        self.openings()
        layer_counts=Counter(zlayer(self.ways[k][0]) for k in self.way_edges)
        self.counts['layer_counts']=dict(layer_counts)
        self.counts['public_signals']=sum(self.control.get(u,{}).get('highway')=='traffic_signals' for u in self.nfrom)
        self.counts['public_crossings']=sum(self.control.get(u,{}).get('highway')=='crossing' for u in self.nfrom)
        self.counts['filtered']=dict(self.filtered)
        return {'source':self.raw['meta'],'region':self.region,'counts':self.counts,'portals':self.coast,'bounds':self.box,'routes':self.routes,'resolved':self.restrictions,'forbidden':self.forbid}


if __name__=='__main__':
    raw,marine=read_database()
    out=Path(sys.argv[1])
    out.mkdir(parents=True,exist_ok=True)
    for region in sys.argv[2:] or ['south','mumbai']:
        start=time.monotonic()
        graph=StreetGraph(raw,marine,region).build()
        info=graph.audit()
        (out/(region+'-audit.json')).write_text(json.dumps(info,ensure_ascii=False,indent=1)+'\n')
        print('GRAPH_OK',region,json.dumps(graph.counts),round(time.monotonic()-start,3))
        if region=='south':
            print('Anchors',graph.nfrom[COAST_ANCHOR])
            for row in graph.routes['motorcar']:print(row['place'],row['snap'],row['out'],row['back'])
