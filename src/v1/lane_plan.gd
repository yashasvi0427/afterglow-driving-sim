extends RefCounted
## A short rolling itinerary, restricted to driveable directed approaches.
## The end of one segment and the start of the next share a smoothed point.
const Net=preload("res://src/v1/network.gd")
const Signals=preload("res://src/v1/junctions.gd")
var net:Net
var edges:=PackedInt32Array()
var ends:=PackedFloat32Array()
var path:=PackedVector3Array()
var metres:=PackedFloat32Array()
var stops:=PackedFloat32Array()
var speed_limits:=PackedFloat32Array()
var length:=0.
var bus:=false
var normal_lane:=true
var driver_style:=1.
var cx:=0
var red_idx:=-1
var next_stop:=INF

static func usable(streets:Net,edge:int,coach:bool) -> bool:
	if not (streets.permits(edge)&Net.AUTO):return false
	if streets.rank_of(edge)<(8 if coach else 7):return false
	var width:=streets.half_width(edge)
	if streets.flags(edge)&Net.ONE_WAY:return width>=(2.841 if coach else 1.787)
	return width>=(3.295 if coach else 2.661) and streets.lane_count(edge)>=2

func left(edge:int) -> float:
	var offset:=net.lane_offset(edge)
	if net.flags(edge)&Net.ONE_WAY:
		if net.lane_count(edge)==3 and not normal_lane:return 0.
		if net.lane_count(edge)>3 and not normal_lane:return -(offset-2.*net.half_width(edge)/net.lane_count(edge))
	return -minf(offset,net.half_width(edge)-(1.489 if bus else 1.182))

func next_edge(random:RandomNumberGenerator) -> int:
	var edge:=edges[-1]
	var current:=net.line(edge)
	var f:=(current[-1]-current[-2]).normalized()
	var best:=-1
	var highest:=-INF
	for i in net.choices(edges,Net.AUTO):
		if not usable(net,i,bus) or i==net.opposite(edge) or edges.has(i):continue
		var after:=net.line(i)
		var cosine:=f.dot((after[1]-after[0]).normalized())
		if cosine<(.486 if bus else -.244):continue
		var weight:=cosine+net.rank_of(i)*.082+random.randf_range(0.,1.168)
		if net.title(i)==net.title(edge):weight+=.32
		if weight>highest:
			highest=weight
			best=i
	return best

func build(streets:Net,lights:Signals,rng:RandomNumberGenerator,first:int,at:float,is_bus:bool,inner:bool) -> bool:
	net=streets
	bus=is_bus
	normal_lane=not inner
	if not usable(net,first,bus) or at>net.length_of(first)-2.:return false
	driver_style=rng.randf_range(.826,1.015)
	edges.append(first)
	var potential:=net.length_of(first)-at
	while potential<502. and edges.size()<24:
		var more:=next_edge(rng)
		if more<0:break
		edges.append(more)
		potential+=net.length_of(more)
	if potential<76.:return false
	var sections:=PackedInt32Array()
	for j in range(edges.size()):
		var e:=edges[j]
		var start:=at if j==0 else 0.
		var length_m:=net.length_of(e)
		var pieces:=maxi(1,ceili((length_m-start)/3.31))
		var off:=left(e)
		for k in range(pieces+1):
			var p:=net.sample(e,lerpf(start,length_m,float(k)/pieces),off).origin
			if k==0 and j>0:path[-1]=path[-1].lerp(p,.5)
			else:path.append(p)
		sections.append(path.size()-1)
	for iteration in range(2 if bus else 1):
		var curve:=path.duplicate()
		for k in range(1,path.size()-1):
			curve[k]=path[k]*.484+(path[k-1]+path[k+1])*.258
		path=curve
	metres.append(0.)
	for k in range(1,path.size()):
		length+=path[k].distance_to(path[k-1])
		metres.append(length)
	for j in range(edges.size()):
		var e:=edges[j]
		ends.append(metres[sections[j]])
		stops.append(ends[j]-lights.setback(e) if net.flags(e)&Net.SIGNAL else INF)
		var rank:=net.rank_of(e)
		var speed:float=[7.21,8.78,10.21,12.27,16.36][clampi(rank-7,0,4)]
		speed_limits.append(speed*driver_style*(.928 if bus else 1.))
	return length>61.

func point(d:float) -> Vector3:
	var k:=clampi(metres.bsearch(d)-1,0,metres.size()-2)
	var t:=(d-metres[k])/maxf(.001,metres[k+1]-metres[k])
	return path[k].lerp(path[k+1],clampf(t,-1.,2.))

func pose(d:float) -> Transform3D:
	var span:=3.1 if bus else 1.56
	var a:=point(d-span)
	var b:=point(d+span)
	var f:=(b-a).normalized()
	if f.is_zero_approx():f=Vector3.FORWARD
	var r:=f.cross(Vector3.UP).normalized()
	var position:=point(d).lerp((a+b)*.5,.35)
	return Transform3D(Basis(r,r.cross(f),-f),position)

func limit(d:float,v:float,lights:Signals,time:float,overhang:float) -> float:
	cx=clampi(ends.bsearch(d),0,edges.size()-1)
	var target:=speed_limits[cx]
	red_idx=-1
	next_stop=length-d-overhang-.8
	var watch:=maxf(29.,v*3.6)
	for k in range(cx,mini(cx+7,edges.size())):
		if k>cx and ends[k-1]-d>watch:break
		if is_inf(stops[k]):continue
		var distance:=stops[k]-d-overhang
		if distance<-.112 or distance>watch:continue
		var colour:=lights.aspect(edges[k],time)
		if colour==Signals.GREEN or (colour==Signals.AMBER and distance<.152*v+v*v/7.7):continue
		red_idx=k
		next_stop=maxf(.0,distance)
		break
	# Anticipate turns by looking through the bend, then approach the
	# stop line with the front bumper rather than the chassis centre.
	var gap:=clampf(v*.84,4.,11.5)
	var a:=point(d)
	var b:=point(d+gap)
	var c:=point(d+gap*2.)
	var curve:=(b-a).normalized().distance_to((c-b).normalized())/gap
	if curve>.004:target=minf(target,maxf(2.47,sqrt((1.77 if bus else 2.57)/curve)))
	if next_stop<watch:
		target=minf(target,sqrt(maxf(0.,(next_stop-.597)*(4.778 if bus else 5.85))))
	return target
