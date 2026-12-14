"""Build the offline driving alignments from the clipped OSM graphs.
No routing from the landmark file. Requires numpy, scipy, pyproj, rasterio.
"""
import hashlib, json, math, sys
from pathlib import Path

import numpy as np
from scipy.ndimage import gaussian_filter1d
from scipy.spatial import cKDTree
from pyproj import Transformer
import rasterio
from rasterio.enums import Resampling
from rasterio.windows import from_bounds

DATA = Path(__file__).resolve().parents[2] / 'data' / 'roads'
NORTH = [1452271231,1444852908,1452271233,1452271235,1240765606,1444852907,1190354053,22846055,1444852909,1422597186,1444852910,1136639104,1136639105,1444852911,1453296553,1136629034,1444852906,1444852905,1558097379,1558097378,1136622918]
SOUTH = [40444798,1138675561,1558097377,1430000529,1136629033,1444853967,1136622916,1308550070,1081145870,1444853966,1136639106,1136639107,1444853965,1444853964,1422597184,1241557704,1136654435,1444853963,1178037696,1178037700,1240765607,1452271236,775900063,1452271231]
HILL = [526945823,526945822,45748784,45748779]
ORIGIN = {'marine':(72.82103,18.92764),'jibhi':(77.35262,31.59228)}

def chain(graph,ids,first=None,last=None,oneway=True):
    coords=[]
    lanes=[]
    way_ids=[]
    nodes=[]
    for index,way_id in enumerate(ids):
        way=graph["ways"][str(way_id)]
        t=way["tags"]
        if oneway: assert t.get('oneway')=='yes',(way_id,t)
        else: assert t.get("oneway","no")=="no" and t['ref']=='NH305'
        assert t.get("motor_vehicle") not in ("no","private")
        nds=way['nodes']
        if index==0 and first is not None: nds=nds[first:]
        if index==len(ids)-1 and last is not None: nds=nds[:last+1]
        if nodes:
            assert nodes[-1]==nds[0],(way_id,nodes[-1],nds[0])
            way_ids.pop()
            lanes.pop()
            nodes.pop()
            coords.pop()
        for nd in nds:
            coords.append(graph["nodes"][str(nd)])
            way_ids.append(way_id)
            lanes.append(int(t.get('lanes','2')))
            nodes.append(nd)
    for rel in graph['restrictions'].values():
        triplet=[m[1] for m in rel["members"] if m[0]=="w"]
        if rel["tags"].get("restriction","").startswith("no_"):
            assert not any(ids[i:i+len(triplet)]==triplet for i in range(len(ids))), rel
    return np.array(coords)*1e-7,np.array(lanes),np.array(way_ids),nodes

def geo(region):
    lon,lat=ORIGIN[region]
    p=f'+proj=aeqd +lon_0={lon} +lat_0={lat} +ellps=WGS84 +units=m +no_defs'
    forward=Transformer.from_crs("EPSG:4326",p,always_xy=True)
    backward=Transformer.from_crs(p,"EPSG:4326",always_xy=True)
    def transform(q):
        x,y=forward.transform(q[:,0],q[:,1])
        return np.array([x,-y]).T
    def inverse(q):
        lon,lat=backward.transform(q[:,0],-q[:,1])
        return np.array([lon,lat]).T
    return transform,inverse,p

def distances(xy):
    return np.r_[0,np.cumsum(np.linalg.norm(np.diff(xy,axis=0),axis=1))]

def resample(xy,interval,sigma):
    d=distances(xy)
    assert np.all(np.diff(d)>.001)
    u=np.linspace(0,d[-1],1+math.ceil(d[-1]/interval))
    pos=np.array([np.interp(u,d,a) for a in xy.T]).T
    if sigma:
        pad=math.ceil(4*sigma/interval)+2
        tmp=np.pad(pos,((pad,pad),(0,0)),mode='reflect',reflect_type='odd')
        pos=gaussian_filter1d(tmp,sigma/(u[1]-u[0]),axis=0)[pad:-pad]
    if interval < 2.5:
        # Diffuse only curvature in excess of the tyre/rail envelope. No
        # coordinate correction on straights. Preserve both route endpoints.
        for _ in range(320):
            seg=np.diff(pos,axis=0)
            lengths=np.linalg.norm(seg,axis=1)
            direction=seg/lengths[:,None]
            change=np.diff(direction,axis=0)
            bend=np.linalg.norm(change,axis=1)
            separation=(lengths[:-1]+lengths[1:])*.5
            ratio=np.maximum(0,1.-separation/np.maximum(1e-10,bend)/6.55)
            if ratio.max()<.0005: break
            pos[1:-1]+=change*(.36*separation*ratio)[:,None]
        print('Peak curvature',float((bend/separation).max()))
    rel=pos[1:]-pos[:-1]
    def error(v):
        w=v-pos[:-1]
        t=np.clip((rel*w).sum(1)/(rel*rel).sum(1),0,1)
        return np.min(np.linalg.norm(w-rel*t[:,None],axis=1))
    gap=max(error(p) for p in xy)
    return pos,u,np.searchsorted(d,u,side='right')-1,gap

def cross_sections(a,b):
    # Cross the opposite carriageway along the exact lateral normal of a.
    # Restrict each selection to a local neighbourhood of the selected station.
    f=np.gradient(a,axis=0); f/=np.linalg.norm(f,axis=1)[:,None]
    right=np.column_stack((-f[:,1],f[:,0]))
    delta=[]
    source=[]
    nearest=cKDTree(b).query(a)[1]
    for pos,n,t,closest in zip(a,right,f,nearest):
        i=max(0,closest-30)
        segment=b[i:closest+31]-pos
        dots=segment@t
        crossings=np.flatnonzero((dots[:-1]<=0)&(dots[1:]>0))
        if not len(crossings):
            delta.append(float((b[closest]-pos)@n));source.append(closest)
            continue
        k=crossings[0]
        q=segment[k] - dots[k]/(dots[k+1]-dots[k])*(segment[k+1]-segment[k])
        delta.append(float(q@n));source.append(k+i)
    return np.array(delta),np.array(source),right

def summary(region,g,projection):
    return dict(region=region,origin=ORIGIN[region],axis='+X east, +Y up, -Z north',projection=projection,
                source=g['source'],timestamp=g['osm_timestamp'],license=g['license'],sha256=g['sha256'])

def save(region,data):
    f=DATA/(region+'.json')
    f.write_text(json.dumps(data,ensure_ascii=False,separators=(',',':'))+'\n')
    print(region,'metres',data['rows'][-1][0],'stations',len(data['rows']), 'bytes',f.stat().st_size, 'source',data['timestamp'])

def marine():
    g=json.loads((DATA/'marine.osm.json').read_text())
    project,inverse,proj=geo('marine')
    ll,ln,wn,nds=chain(g,NORTH,first=3)
    sl,ls,ws,south_nodes=chain(g,SOUTH,last=2)
    assert np.max(abs(ll-inverse(project(ll))))<1e-8
    a,u,ia,err_a=resample(project(ll),3.0,6.0)
    # Cut both carriageways on one cross-section through the
    # northernmost outbound node. Way 40444798 carries the other three
    # lanes into 1138675561. Interpolate *on* that way, never extrapolate
    # a transverse offset past the other road's last supported point.
    connector=project(sl[:2])
    tangent=a[-1]-a[-2]
    ends=(connector-a[-1])@tangent
    assert ends[0]>=0 and ends[1]<0, ("incomplete southbound approach",ends)
    fraction=float(ends[0]/(ends[0]-ends[1]))
    trimmed=connector[0]+(connector[1]-connector[0])*fraction
    sl[0]=inverse(trimmed[None,:])[0]
    # Keep independently sampled mainline stations stable on a boundary
    # extension. This straight approach contains just two mapped nodes.
    assert len(g['ways'][str(SOUTH[0])]['nodes'])==2
    b,v,ib,err_b=resample(project(sl[:0:-1]),2.0,6.0)
    extension=math.ceil(np.linalg.norm(trimmed-b[-1])/2.0)
    b=np.vstack([b,np.linspace(b[-1],trimmed,1+extension)[1:]])
    ib=np.r_[ib,np.full(extension,len(sl)-2,dtype=int)]
    dist,index,right=cross_sections(a,b)
    print('Raw spacing',dist.min(),dist.max(),'max filtered offsets',err_a,err_b)
    # End stations retain the transverse spacing of the two mapped centrelines.
    assert dist.min()>6 and dist.max()<36
    dist=gaussian_filter1d(dist,1.6)
    n1=ln[ia]; n2=ls[::-1][np.minimum(len(ls)-1,ib[index]+1)]
    w1=gaussian_filter1d(np.select([n1==2,n1==4],[4.28,6.35],default=5.25),3)
    w2=gaussian_filter1d(np.select([n2==2,n2==4],[4.28,6.35],default=5.25),3)
    allowance=np.minimum(1.0,(dist-1.15)/(w1+w2))
    w1*=allowance
    w2*=allowance
    d=distances(a)
    data=summary('marine',g,proj)
    data['northbound']=NORTH
    data['southbound']=SOUTH
    data['south_start_fraction']=fraction
    data['node_limits']=[nds[0],nds[-1],south_nodes[0],south_nodes[-1]]
    data['smoothing_offset_m']=[round(err_a,3),round(err_b,3)]
    data['columns']='m,east,up,south,opposite_offset,north_half_width,south_half_width,north_lanes,south_lanes'
    data['rows']=np.round(np.c_[d,a[:,0],np.zeros_like(u),a[:,1],dist,w1,w2,n1,n2],3).tolist()
    tree=cKDTree(a)
    def reference(i):
        point=project(np.array([g["nodes"][str(i)]])*1e-7)[0]
        j=tree.query(point)[1]
        return [round(d[j],2),round((point-a[j])@right[j],2)]
    data['junctions']={str(n):reference(n) for n in [11052576142,245653928,245654001,10595675493,10595675492,13167820405,13257254184,14173086877]}
    data['marks']={}
    for vid in (753875938,753875937,137188112,358470268,40309557,137188114,137188115,207413336,207413362,207413365,353351936,358470315,54929165,402022935):
        if str(vid) not in g["ways"]: continue
        src=g["ways"][str(vid)]
        pts=project(np.array([g["nodes"][str(i)] for i in src['nodes'][:-1]])*1e-7)
        midpoint=pts.mean(axis=0)
        j=tree.query(midpoint)[1]
        local=(pts-a[j])@np.array([[right[j,1],right[j,0]],[-right[j,0],right[j,1]]])
        data['marks'][str(vid)]=[round(d[j]+(local[:,0].max()+local[:,0].min())/2,1),round(local[:,1].min(),1),
                                  round(np.ptp(local[:,0]),1),round(np.ptp(local[:,1]),1),int(src['tags'].get('building:levels','0'))]
    data["limits_ll"]=np.array([ll[0],ll[-1],sl[0],sl[-1]]).round(7).tolist()
    data["asphalt_breaks"]=[]
    for k in np.unique(wn):
        pick=np.where(wn[ia]==k)[0]
        if pick.size and g['ways'][str(k)]['tags'].get('surface')=='concrete':
            data["asphalt_breaks"].append([round(d[pick[0]],2),round(d[pick[-1]],2)])
    print('Marks',data['marks'],'junctions',data['junctions'])
    print('Limits',data["limits_ll"])
    save('marine',data)

def jibhi(dem):
    g=json.loads((DATA/'jibhi.osm.json').read_text())
    project,inverse,proj=geo('jibhi')
    ll,ln,wn,nds=chain(g,HILL,first=32,last=72,oneway=False)
    assert np.max(abs(ll-inverse(project(ll))))<1e-8
    # Keep hairpins, with a short steering transition either side of a mapped bend.
    a,u,idx,err=resample(project(ll),2.25,4.1)
    d=distances(a)
    with rasterio.open(dem) as src:
        earth=np.array([z[0] for z in src.sample(inverse(a))],dtype=float)
        print('GLO-30 sample range',earth.min(),earth.max())
        assert np.all((earth>1400)&(earth<3100))
        # A 30 m surface model captures canopy and adjacent cliffs. Use it
        # only for the broad rise, with a continuously eased, limited grade.
        filtered=gaussian_filter1d(earth,33.0,mode='nearest')
        raw=np.gradient(filtered,d)
        grade=gaussian_filter1d(np.clip(raw,-.06,.163),14.0,mode='nearest')
        target=filtered[-1]-filtered[0]
        for _ in range(12):
            correction=(target-np.trapezoid(grade,d))/d[-1]
            grade=np.clip(grade+correction,-.057,.174)
        heights=np.r_[0,np.cumsum(np.diff(d)*(grade[:-1]+grade[1:])*.5)]
        # Independent terrain field in projected space, with the roads cut
        # locally at runtime. Never use terrain vertices for tyre collisions.
        grid_x=np.arange(-3150,5071,45)
        grid_z=np.arange(-3240,6751,45)
        gx,gz=np.meshgrid(grid_x,grid_z)
        samples=np.c_[gx.ravel(),gz.ravel()]
        from scipy.ndimage import map_coordinates
        rc=inverse(samples)
        col,row=(~src.transform)*(rc[:,0],rc[:,1])
        terrain=map_coordinates(src.read(1),[row-.5,col-.5],order=1,mode="nearest")
        terrain=terrain.reshape(gx.shape)-filtered[0]
    data=summary("jibhi",g,proj)
    data["ways"]=HILL
    data["node_limits"]=[nds[0],nds[-1]]
    data["limits_ll"]=np.array([ll[0],ll[-1]]).round(7).tolist()
    data["smoothing_offset_m"]=round(err,3)
    data["columns"]="m,east,up,south,opposite_offset,left_half_width,right_half_width,left_lanes,right_lanes"
    data['dem']={"name":"Copernicus DEM GLO-30 N31 E077","sha256":hashlib.sha256(dem.read_bytes()).hexdigest(),
                 "base_m":round(filtered[0],1),"estimated":True}
    data["sampled_height_m"]=np.round(earth[::20],1).tolist()
    data["bridge"]=[float(d[idx==k][0]) for k in (len(g['ways'][str(HILL[0])]['nodes'][32:])-1,len(g['ways'][str(HILL[0])]['nodes'][32:])) if np.any(idx==k)]
    data["rows"]=np.round(np.c_[d,a[:,0],heights,a[:,1],np.zeros_like(u),np.full_like(u,3.34),np.full_like(u,3.34),np.ones_like(u),np.ones_like(u)],3).tolist()
    data["terrain"]={"x":int(grid_x[0]),"z":int(grid_z[0]),"step":45,"nx":len(grid_x),"nz":len(grid_z),"y":np.rint(terrain).astype(int).ravel().tolist()}
    print('Height',heights[-1],'grade',grade.min(),grade.max(),'offset',err,'bridge',data['bridge'],'limits',data["limits_ll"])
    save('jibhi',data)

if __name__=='__main__':
    marine()
    jibhi(Path(sys.argv[1]))
