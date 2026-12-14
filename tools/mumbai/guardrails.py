"""Find guard-rail openings by comparing each edge with other travel lanes.

Sampling is only for the decorative and solid parapets. The deck, its
grade, centreline and the legal lanes are independent. A real crossing at
a different height must not punch a gap in an overhead bridge barrier.
"""
import numpy as np
import shapely as geo


class Openings:
    def __init__(self,g,p,width):
        self.gids=np.array(list(p))
        self.paths=p
        self.widths=np.array([width(g,g.parts[k][0])[0] for k in p])
        self.axes=geo.STRtree([geo.LineString(v[:,[0,2]]) for v in p.values()])
        self.profile={}
        for k,path in p.items():
            if np.max(np.abs(path[:,1]))<.001:continue
            self.profile[k]=np.r_[0.,np.cumsum(np.linalg.norm(np.diff(path[:,[0,2]],axis=0),axis=1))]
        self.blocked=0
        self.total=0

    def links(self,points,own,reach=0.):
        probes=geo.points(points[:,[0,2]])
        i,j=self.axes.query(probes,predicate='dwithin',distance=12.+reach)
        skip=self.gids[j]!=own
        i,j=i[skip],j[skip]
        if not len(i):return i,i,[]
        gap=geo.distance(probes[i],self.axes.geometries[j])
        mask=gap<self.widths[j]+reach
        i,j=i[mask],j[mask]
        heights=np.zeros(len(i))
        if len(i):
            positions=geo.line_locate_point(self.axes.geometries[j],probes[i])
            for n,k in enumerate(self.gids[j].tolist()):
                if k in self.profile:
                    heights[n]=np.interp(positions[n],self.profile[k],self.paths[k][:,1])
        return i,j,heights

    def runs(self,path,own,negative):
        # Sample each segment at least once per metre, retain the exact
        # vertex chain and join adjacent valid railing samples into spans.
        lengths=np.linalg.norm(np.diff(path,axis=0),axis=1)
        counts=np.maximum(1,np.ceil(lengths/.97).astype(int))
        starts=np.r_[0,np.cumsum(counts)]
        idx=np.repeat(np.arange(len(lengths)),counts)
        distance=(np.arange(len(idx))-starts[idx]+.5)/counts[idx]
        p=path[idx]+(path[idx+1]-path[idx])*distance[:,None]
        i,j,y=self.links(p,own,.09)
        visible=np.ones(len(p),dtype=bool)
        if len(i):
            dy=p[i,1]-y
            conflicts=(dy<2.72)&(dy> -1.29)
            if negative:conflicts|=(y>-.91)&(p[i,1]> -5.39)
            visible[i[conflicts]]=False
            # Provide a little fore/aft clearance for a body overhanging
            # its axle at an oblique junction.
            visible=visible & np.r_[True,visible[:-1]] & np.r_[visible[1:],True]
        self.total+=len(p)
        self.blocked+=int(np.sum(~visible))
        for k,n in enumerate(counts):
            ok=visible[starts[k]:starts[k+1]]
            changes=np.flatnonzero(np.diff(np.r_[False,ok,False]))
            if len(changes):
                for a,b in changes.reshape((-1,2)):
                    yield k,float(a/n),float(b/n)

    def supports(self,centres,own):
        # A column may only stand in space free of other road envelopes,
        # including an elevated access lane passing under a higher deck.
        ok=np.ones(len(centres),dtype=bool)
        i,j,y=self.links(centres,own,1.86)
        if len(i):ok[i[(y> -1.1)&(y<centres[i,1]+.58)]]=False
        return ok
