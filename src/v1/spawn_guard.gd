extends RefCounted
## Validate the entire vehicle in the same collision world as the tyres.
## A flat ground contact by itself does not imply a driveable road.
const Y:=Vector3.UP
const Network=preload("res://src/v1/network.gd")
const Course=preload("res://src/world/course.gd")
const Car=preload("res://src/vehicle/car.gd")
var course:Course
var game
var blocked:=""
var hints:=0
var tested:=0
var space_checks:=0
var solution:Dictionary={}
var city
var streets:Network
var recent_tiles:Array[Vector2i]=[]
var last_radius:=.0
var blocker:=PhysicsShapeQueryParameters3D.new()
var box:=BoxShape3D.new()
var ray:=PhysicsRayQueryParameters3D.new()
var ignored:Array[RID]=[]

func setup(session) -> void:
	game=session
	course=game.course
	if course.network_active:
		city=game.urban
		streets=city.streets
	blocker.shape=box
	blocker.collision_mask=1|2|4
	blocker.collide_with_areas=false
	blocker.margin=.012
	ray.collide_with_areas=false
	ray.collision_mask=1
	ray.hit_from_inside=true

static func xz(p:Vector3) -> Vector2:
	return Vector2(p.x,p.z)

static func heading(t:Transform3D) -> String:
	var a:=atan2(-t.basis.z.x,t.basis.z.z)
	return ["North","North-east","East","South-east","South","South-west","West","North-west"][posmod(roundi(a*4./PI),8)]

func footprint(car:Car,tr:Transform3D) -> bool:
	var space:=car.get_world_3d().direct_space_state
	var d:=car.spec.dimensions
	var base:=tr.origin-tr.basis.y*car.spec.cg_height
	ignored.clear()
	ignored.append(car.get_rid())
	blocker.exclude=ignored
	# Reserve shoulder room and the rider's head even on the small commuter.
	var roof:=maxf(1.94,d.y+.15)
	var thick:=roof-.065
	box.size=Vector3(d.x+.34,thick,d.z+d.w+.664)
	blocker.transform=Transform3D(tr.basis,base+tr.basis*Vector3(0,.065+thick*.5,(d.w-d.z)*.5))
	space_checks+=1
	if not space.intersect_shape(blocker,1).is_empty():
		blocked="Occupied or obstructed"
		return false
	for side in [-1.,1.]:
		for reach:float in [-d.z-.12,0.,d.w+.12]:
			var probe:=base+tr.basis*Vector3((d.x*.5+.07)*side,0,reach)
			ray.from=probe+Y*.311
			ray.to=probe-Y*.235
			var hit:=space.intersect_ray(ray)
			if hit.is_empty() or absf(hit.position.y-probe.y)>.057 or hit.normal.dot(tr.basis.y)<.977:
				blocked="Unlevel surface"
				return false
	return true

func coastal(d:float,back:bool,car:Car) -> Dictionary:
	tested+=1
	if d<13. or d>course.length-13.:
		blocked="End of road"
		return {}
	if course.in_gap(d,5.3):
		blocked="Junction"
		return {}
	var tr:=course.spawn(d,back,0.,car.spec.cg_height)
	var dim:=car.spec.dimensions
	for z:float in [-dim.z,0.,dim.w]:
		var at:=course.nearest(tr.origin+tr.basis.z*z,d)
		var centre:=course.value(course.other,at.x) if back else .0
		var limit:=course.value(course.right if back else course.left,at.x)
		if absf(at.y-centre)+dim.x*.5+.336>limit:
			blocked="Outside carriageway"
			return {}
	if city:city.probe(tr.origin)
	if not footprint(car,tr):return {}
	return {"kind":"marine","metre":d,"back":back,"transform":tr,"street":"Marine Drive",
		"area":course.place_name(d),"point":xz(tr.origin),"heading":heading(tr),"can_flip":true}

func station(d:float,back:bool,car:Car) -> Dictionary:
	var at:=clampf(d,13.,course.length-13.)
	for n in range(45):
		for s:float in [1.,-1.]:
			if n==0 and s<0.:continue
			var candidate:=coastal(at+s*n*1.72,back,car)
			if not candidate.is_empty():
				candidate.moved=absf(d-candidate.metre)
				blocked=""
				return candidate
	blocked="No clear road nearby"
	return {}

func nearest(p:Vector2,back:bool,car:Car,travel:=Vector3.ZERO,height:=INF) -> Dictionary:
	var best:Dictionary={}
	if not city or (p.x<427. and p.x> -978. and p.y> -3220. and p.y<322.):
		var at:=course.nearest(Vector3(p.x,0.,p.y))
		if not city or xz(course.at(at.x)).distance_to(p)<36.:
			best=station(at.x,back,car)
			if not best.is_empty():
				best.moved=p.distance_to(best.point)
				if xz(course.at(at.x)).distance_to(p)<5.73 or p.distance_to(xz(course.at(at.x,course.value(course.other,at.x))))<5.43:
					return best
	if not city:return best
	var alt:=search(p,car,travel,height)
	if alt.is_empty() or not best.is_empty() and best.moved<alt.moved+.15:return best
	return alt

func recheck(item:Dictionary,car:Car) -> bool:
	if item.is_empty():return false
	var now:Dictionary={}
	if item.kind=="marine":
		now=coastal(item.metre,item.back,car)
	elif item.kind=="street" and streets:
		now=street(item.edge,item.distance,car)
	else:return false
	if now.is_empty():return false
	var present:Transform3D=item.transform
	return present.is_equal_approx(now.transform)

func margin(i:int,car:Car) -> float:
	var size:=car.spec.dimensions
	var clearance:=maxf(size.z,size.w)+1.0
	if streets.rank_of(i)>=9:clearance+=1.15
	if streets.flags(i)&(Network.SIGNAL|Network.JUNCTION|Network.CROSSING):clearance+=3.63
	return clearance

func vehicle_mode(car:Car) -> int:
	return Network.MOTO if car.wheels.size()==2 else Network.AUTO

func street(i:int,along:float,car:Car) -> Dictionary:
	if i<0 or i>=streets.count or not is_finite(along):return {}
	tested+=1
	var kind:=vehicle_mode(car)
	if not streets.permits(i)&kind or streets.flags(i)&Network.COAST:
		blocked="Road unavailable"
		return {}
	var length:=streets.length_of(i)
	var gap:=margin(i,car)
	if along<gap-.002 or along>length-gap+.002:
		blocked="Junction"
		return {}
	var offset:=-streets.lane_offset(i)
	var half:=streets.half_width(i)
	var dimensions:=car.spec.dimensions
	var tr:=streets.sample(i,along,offset)
	if tr.basis.y.y<.995:return {}
	for z:float in [-dimensions.z,0.,dimensions.w]:
		var q:=streets.projection(i,tr.origin+tr.basis.z*z)
		if sqrt(q.x)+dimensions.x*.5+.222>half:
			blocked="Insufficient road width"
			return {}
	tr.origin+=tr.basis.y*(car.spec.cg_height+.008)
	city.probe(tr.origin)
	if not footprint(car,tr):return {}
	var other:=streets.opposite(i)
	var can_turn:=other>=0 and bool(streets.permits(other)&kind)
	var p:=xz(tr.origin)
	return {"kind":"street","point":p,"transform":tr,"edge":i,"distance":along,
		"area":streets.area_at(p),"street":streets.title(i),"can_flip":can_turn,"heading":heading(tr),
		"back":other>=0 and other<i,"metre":.0,"moved":.0}

func nearest_on(i:int,at:float,car:Car) -> Dictionary:
	if i<0 or i>=streets.count:return {}
	var gap:=margin(i,car)
	var max_d:=streets.length_of(i)-gap
	if max_d<gap:return {}
	var d:=clampf(at,gap,max_d)
	for delta:float in [0.,2.4,-2.4,5.,-5.,8.2,-8.2,12.7,-12.7,19.,-19.]:
		if d+delta<gap or d+delta>max_d:continue
		var candidate:=street(i,d+delta,car)
		if not candidate.is_empty():return candidate
	return {}

func reverse(item:Dictionary,car:Car) -> Dictionary:
	if item.kind=="marine":return station(item.metre,not item.back,car)
	var i:=int(item.edge)
	var j:=streets.opposite(i)
	if j<0:return {}
	return nearest_on(j,streets.length_of(i)-float(item.distance),car)

func search(p:Vector2,car:Car,forward:=Vector3.ZERO,altitude:=INF) -> Dictionary:
	var origin:=Network.xyz(p,0. if is_inf(altitude) else altitude)
	var kind:=vehicle_mode(car)
	var selected:Dictionary={}
	var best_cost:=INF
	var seen:={}
	var limit:=55.
	for step in range(11):
		var shortlist:Array[Vector3]=[]
		var nearby:=PackedInt32Array()
		if limit>820.:
			# For a distant ocean or map-only pin, only visit cells with
			# a chance of containing the closest public carriageway.
			var lower:=INF
			var from:=p/Network.CELL
			var groups:Array[Vector2]=[]
			for id:int in streets.tiles:
				var k:=Vector2(float((id>>10)-512),float((id&1023)-512))+Vector2(.5,.5)
				var d:=k.distance_to(from)
				lower=minf(lower,d)
				groups.append(Vector2(id,d))
			for row in groups:
				if row.y<=lower+2.25:nearby.append_array(streets.tiles[int(row.x)])
			limit=INF
		else:nearby=streets.candidates(p,limit)
		for i in nearby:
			if seen.has(i):continue
			if streets.flags(i)&Network.COAST or not streets.permits(i)&kind:continue
			var gap:=margin(i,car)
			var end:=streets.length_of(i)-gap
			if end<gap:continue
			var a:=streets.projection(i,origin,not is_inf(altitude))
			if a.x>(limit+12.)*(limit+12.):continue
			seen[i]=true
			var d:=clampf(a.y,gap,end)
			var tr:=streets.sample(i,d,-streets.lane_offset(i))
			var cost:=p.distance_to(xz(tr.origin))
			if is_finite(altitude):cost+=absf(tr.origin.y-altitude)*1.61
			if forward.length_squared()>.2:cost+=(1.+forward.dot(tr.basis.z))*7.
			if cost<best_cost+18.:shortlist.append(Vector3(cost,i,d))
		shortlist.sort()
		for candidate:Vector3 in shortlist:
			if candidate.x>=best_cost+.03:break
			var i:=int(candidate.y)
			var found:=nearest_on(i,candidate.z,car)
			if found.is_empty():continue
			var pose:Transform3D=found.transform
			var cost:=candidate.x+absf(float(found.distance)-candidate.z)
			if cost<best_cost:
				selected=found
				best_cost=cost
				selected.moved=p.distance_to(xz(pose.origin))
		if (not selected.is_empty() and best_cost<limit-3.) or is_inf(limit):break
		limit*=2.72
	last_radius=limit
	blocked="" if not selected.is_empty() else "No clear road nearby"
	return selected
