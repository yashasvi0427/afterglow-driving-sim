"""Distant city ground and decorative lakeside foliage, absent from collision.

The same pinned coastline, water rings and tunnel mouths feed the streamed
terrain. Trees are artistic estimates with an exclusion around mapped roads.
"""
import math, random, struct, zlib
import numpy as np
import shapely as geo
from shapely.geometry import Point

def cover(surface,dest,cave):
    from surface import merge,chop,triangle_coords,film,polygons
    from inland import lakes
    inland=merge(surface.parks["water"].items)
    land=chop(surface.sea,inland,True)
    shore=geo.simplify(land,1.05,preserve_topology=True)
    if not cave.is_empty:shore=chop(shore,cave,True)
    ground=triangle_coords(shore,-.346).astype('<f4').reshape(-1,3)
    assert len(ground)%3==0 and np.isfinite(ground).all()
    # Keep broadleaf clusters only on the landward side of Powai and
    # Vihar. Use irregular spacing and skip built-up approaches.
    rng=random.Random(64073)
    land=chop(land,merge(surface.parks["excluded"].items),True)
    geo.prepare(land)
    trees=[]
    for shape in lakes(surface.g.raw,surface.g.xz):
        for water in polygons(shape):
            if not any(water.contains(Point(*p)) for p in [(8821,-22077),(9467,-25058)]):continue
            perimeter=water.exterior
            for d in np.arange(0.,perimeter.length,6.2):
                if rng.random()<.23:continue
                q=perimeter.interpolate(d)
                for j in range(2):
                    t=rng.uniform(0.,math.tau)
                    reach=rng.uniform(6.8,17.3) if j==0 else rng.uniform(18.,44.)
                    x=q.x+math.cos(t)*reach
                    z=q.y+math.sin(t)*reach
                    p=Point(x,z)
                    if not land.contains(p):continue
                    scale=rng.uniform(.74,1.53)
                    pad=film(p,5.6*scale+3.15)
                    if surface.street.query(pad,"intersects").size:continue
                    if surface.nonzero.query(pad,"intersects").size:continue
                    trees.append((x,z,scale,rng.uniform(0.,math.tau)))
    data=ground.tobytes()+np.asarray(trees,dtype='<f4').tobytes()
    payload=b'BG06'+struct.pack('<II',len(ground),len(trees))+zlib.compress(data,7)
    (dest/'horizon.bin').write_bytes(payload)
    print('HORIZON',len(ground)//3,'faces',len(trees),'trees',len(payload),'bytes',flush=True)
