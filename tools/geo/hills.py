"""Blend a constrained road cut into the broad GLO-30 relief.

The road, its collision surface and the bridge do not use this visual mesh.
The envelope under the road is checked at closely spaced cross sections.
Houses and forest are seeded inventions, not inferred points of interest.
"""
import hashlib
import json
from pathlib import Path
import struct
import zlib

import numpy as np
from scipy.ndimage import map_coordinates, gaussian_filter1d
from scipy.spatial import cKDTree, Delaunay
from scipy.interpolate import LinearNDInterpolator

DATA=Path(__file__).resolve().parents[2]/"data"/"roads"
route=json.loads((DATA/"jibhi.json").read_text())
rows=np.asarray(route["rows"])
station=rows[:,0]
centre=rows[:,[1,3]]
heights=rows[:,2]
tangent=np.gradient(centre,axis=0)
tangent/=np.linalg.norm(tangent,axis=1)[:,None]
normal=np.c_[-tangent[:,1],tangent[:,0]]
grid=route["terrain"]
elevation=np.asarray(grid["y"],float).reshape(grid["nz"],grid["nx"])
tree=cKDTree(centre)
rng=np.random.default_rng(15777)
bridgelo,bridgehi=route['bridge']

def ramp(x,low,high):
    t=np.clip((x-low)/(high-low),0,1)
    return t*t*(3-2*t)

def terrain(q):
    xy=(q-[grid['x'],grid['z']])/grid['step']
    return map_coordinates(elevation,xy.T[::-1],order=1,mode='nearest')

def project(q):
    _,idx=tree.query(q)
    best=np.full(len(q),1e10)
    chainage=best.copy()
    dist=best.copy()
    footprint=np.zeros_like(q)
    for n in [-1,0]:
        j=np.clip(idx+n,0,len(centre)-2)
        v=centre[j+1]-centre[j]
        f=np.clip(np.sum((q-centre[j])*v,axis=1)/np.sum(v*v,axis=1),0,1)
        p=centre[j]+v*f[:,None]
        xz=q-p
        norm=np.linalg.norm(xz,axis=1)
        replace=norm<best
        best[replace]=norm[replace]
        chainage[replace]=(station[j]+f*(station[j+1]-station[j]))[replace]
        dist[replace]=np.sum(xz*normal[j],axis=1)[replace]
        footprint[replace]=p[replace]
    return best,chainage,dist,footprint

def foundations():
    """Scattered timber houses on small terraces. Ensure other bends stay clear."""
    places=[]
    s=12.
    while s<station[-1]-8:
        town=s<416 or s>station[-1]-595.
        i=int(np.searchsorted(station,s))
        sides=rng.permutation([-1,1])
        for side in sides:
            if not town and rng.random()>.56: continue
            distance=rng.uniform(11.7,17.4)
            if s<125 and side==sides[0]: distance=12.28
            if 95<s<197: continue
            p=centre[i]+normal[i]*side*distance
            if tree.query(p)[0]<distance-.51: continue
            if any(np.linalg.norm(p-saved[:2])<15.4 for saved in places): continue
            w,d=rng.uniform(6.7,10.3),rng.uniform(6.1,8.15)
            difference=terrain(p[None,:])[0]-terrain(centre[i:i+1])[0]
            y=heights[i]+np.clip(difference*.485,-4.,2.1)
            places.append([*p,y,s,int(side),w,d,int(rng.integers(5))])
        s+=rng.uniform(14.8,32.) if town else rng.uniform(64.,174.)
    return np.asarray(places)

homes=foundations()
houses=cKDTree(homes[:,:2])
def surface(q):
    distance,s,off,base=project(q)
    height=np.interp(s,station,heights)
    slope=np.interp(s,station,natural_slope)*np.sign(off)
    cut=np.maximum(distance-4.31,0.)
    baseline=terrain(q)
    raw=baseline-terrain(base)
    # Forest canopy and adjacent structures bias a surface model. Inside the
    # first 55 m use relative relief, then approach the raw heights gradually.
    relative=np.clip(raw,-.93*distance,1.27*distance)
    gravel=height-.378-.062*np.minimum(cut,4.)
    retaining=ramp(slope,-.08,.38)
    bank=np.clip(np.abs(slope)*1.431,.26,1.23)*cut*(retaining*2.-1.)
    bank+=ramp(cut,.35,1.3)*retaining*1.54
    bank-=ramp(cut,.25,2.3)*(1-retaining)*1.485
    bank*=.48+.52*ramp(s,235.,415.)
    bank*=1.-.41*ramp(s,6880.,7460.)
    short=gravel+bank
    nearby=height+relative-1.7
    y=short+(nearby-short)*ramp(distance,11.,35.)
    y+=(baseline-y)*ramp(distance,33.,131.)
    y+=rng.normal(0.,1.,len(q))*ramp(distance,4.63,16.4)*(.227+.413*ramp(distance,18.,50.))
    # Keep visible rock and foundations outside the running surface.
    dh,ix=houses.query(q)
    y+=(homes[ix,2]-y)*(1.-ramp(dh,4.53,9.23))*ramp(distance,5.,7.127)
    watercourse=1.-ramp(np.abs(s-(bridgelo+bridgehi)*.5),6.16,11.667)
    y-=watercourse*(1.-ramp(distance,8.2,41.3))*6.28
    y=np.where(distance<4.49,np.minimum(y,height-.246),y)
    return y,distance,s,off

natural_slope=gaussian_filter1d((terrain(centre+normal*36.)-terrain(centre-normal*36.))/72.,6)
points=[]
for spacing,inner,outer in [(60.,948.,10000.),(32.,319.,954.),(15.5,97.,322.),(7.2,17.2,99.),(4.5,7.61,18.)]:
    lo=np.array([grid['x'],grid['z']])
    hi=lo+np.array([grid["nx"]-1,grid["nz"]-1])*grid["step"]
    a,b=np.meshgrid(*[np.arange(lo[k],hi[k],spacing) for k in [0,1]])
    q=np.c_[a.ravel(),b.ravel()]
    q+=rng.uniform(-.324,.324,q.shape)*spacing
    d=tree.query(q)[0]
    points.append(q[(d>=inner)&(d<outer)])
for offset in [-6.71,-5.367,-4.273,-2.128,0.,2.128,4.273,5.367,6.71]:
    p=centre+normal*offset
    if abs(offset)>4.3:
        p=p[tree.query(p)[0]>abs(offset)-.38]
    points.append(p)
for p in homes[:,:2]:
    phi=np.arange(8)*np.pi*.25
    points.append(p+np.c_[np.cos(phi),np.sin(phi)]*4.7)
q=np.unique(np.round(np.concatenate(points),3),axis=0)
y,dist,s,side=surface(q)
tri=Delaunay(q)
lookup=LinearNDInterpolator(tri,y)
# Correct local triangles at kinks, then probe the entire paved width.
stations=np.linspace(0.,station[-1],round(station[-1]/.5)+1)
sampleaxis=np.column_stack([np.interp(stations,station,v) for v in centre.T])
sampledir=np.column_stack([np.interp(stations,station,v) for v in normal.T])
samples=np.vstack([sampleaxis+sampledir*u for u in np.linspace(-4.33,4.33,19)])
ref=np.tile(np.interp(stations,station,heights),19)
for _ in range(8):
    delta=lookup(samples)-ref
    print("Road probes",len(samples),"largest terrain relative to road",delta.max())
    if delta.max()<-.121: break
    affected=tri.find_simplex(samples[delta>-.13])
    corners=np.unique(tri.simplices[affected])
    y[corners]-=.41
    lookup=LinearNDInterpolator(tri,y)
assert (delta<-.11).all()
# Clockwise winding in x,z gives outward faces in Godot. Smooth vertex normals
# are accumulated with triangle areas as weights.
vertices=np.c_[q[:,0],y,q[:,1]]
faces=tri.simplices
a,b,c=vertices[faces].transpose(1,0,2)
cross=np.cross(c-a,b-a)
normals=np.zeros_like(vertices)
for idx in faces.T: np.add.at(normals,idx,cross)
normals/=np.maximum(np.linalg.norm(normals,axis=1)[:,None],1e-9)
normals[normals[:,1]<0]*=-1
# Encode meadow / exposed rock / wooded earth as material control channels.
rock=np.clip((.857-normals[:,1])*3.74,0.,1.)
rock=np.maximum(rock,(dist<5.4)*.72)
meadow=(.5+.5*np.cos(q[:,0]*.031+np.sin(q[:,1]*.018)))*.73+rng.uniform(.03,.27,len(q))
edge=1.-ramp(dist,4.1,9.3)
colours=np.c_[meadow,rock,edge,np.ones(len(q))]
# A regular batch grid keeps distant forest and the road cut out of the same
# draw call. All binary buffers are little-endian. There is no executable data.
def bucket(points,span):
    cells=np.floor(points/span).astype(int)
    key=cells[:,0]+cells[:,1]*1999
    order=np.argsort(key)
    return np.split(order,np.flatnonzero(np.diff(key[order]))+1)
chunks=bucket((q[faces[:,0]]+q[faces[:,1]]+q[faces[:,2]])/3.,515.)
out=bytearray(b'AGH1'+struct.pack('<I',len(chunks)))
for pick in chunks:
    verts,index=np.unique(faces[pick].ravel(),return_inverse=True)
    out.extend(struct.pack('<II',len(verts),len(index)))
    for layer in [vertices,normals,colours]:
        out.extend(layer[verts].astype('<f4').tobytes())
    out.extend(index.astype('<i4').tobytes())
# Instanced conifers and orchard trees, constrained to touch the actual mesh.
planting=[]
for step,inner,outer in [(5.6,6.58,37.),(10.6,37.,113.),(22.,113.,295.),(49.,295.,820.)]:
    lo=centre.min(0)-outer
    hi=centre.max(0)+outer
    x,z=np.meshgrid(*(np.arange(lo[k],hi[k],step) for k in [0,1]))
    p=np.c_[x.ravel(),z.ravel()]
    p+=rng.uniform(-.42,.42,p.shape)*step
    ds,ix=tree.query(p)
    meadow=np.cos(p[:,0]*.054+np.sin(p[:,1]*.037))
    active=(ds>inner)&(ds<=outer)&(houses.query(p)[0]>7.94)
    active&=rng.random(len(ds))<(.69-.17*meadow)
    active&=(np.abs(station[ix]-156.)>12.)
    active&=(station[ix]>166.) | (ds>19.) | (rng.random(len(ds))<.28)
    p=p[active]
    ys=lookup(p)
    size=rng.uniform(.697,1.316,len(ys))
    planting.append(np.c_[p[:,0],ys-.21,p[:,1],size,ds[active]])
trees=np.concatenate(planting)
assert np.isfinite(trees).all()
out.extend(struct.pack('<I',len(trees)))
out.extend(trees.astype('<f4').tobytes())
packed=zlib.compress(out,9)
(DATA/'hills.bin').write_bytes(packed)
summary={"origin":route["origin"],"from":route['dem'],"license":route["license"],
    "note":"Visual cut only. Broad relief from GLO-30. Slice, ground cover, buildings, retaining features and bridge surroundings are artistic estimates.",
    "chunks":len(chunks),"vertices":len(vertices),"triangles":len(faces),"trees":len(trees),"probes":len(samples),
    "clearance_min_m":round(float(-delta.max()),4),"sha256":hashlib.sha256(packed).hexdigest(),
    "buildings":np.round(homes,3).tolist(),"slope":np.round(natural_slope,4).tolist()}
(DATA/'hills.json').write_text(json.dumps(summary,ensure_ascii=False,separators=(',',':'))+'\n')
print("HILL_MESH",len(chunks),"tiles",len(vertices),"vertices",len(faces),"triangles",len(trees),"trees",len(homes),"homes",len(out),"raw",len(packed),"compressed")
