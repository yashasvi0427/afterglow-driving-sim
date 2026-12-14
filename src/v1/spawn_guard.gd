extends RefCounted
## Validate the entire vehicle in the same collision world as the tyres.
## A flat ground contact by itself does not imply a driveable road.
const Y:=Vector3.UP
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
var blocker:=PhysicsShapeQueryParameters3D.new()
var box:=BoxShape3D.new()
var ray:=PhysicsRayQueryParameters3D.new()
var ignored:Array[RID]=[]

func setup(session) -> void:
	game=session
	course=game.course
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

func nearest(p:Vector2,back:bool,car:Car) -> Dictionary:
	var at:=course.nearest(Vector3(p.x,0.,p.y))
	var best:=station(at.x,back,car)
	if not best.is_empty():best.moved=p.distance_to(best.point)
	return best

func recheck(item:Dictionary,car:Car) -> bool:
	if item.is_empty():return false
	if item.kind!="marine":return false
	var now:=coastal(item.metre,item.back,car)
	if now.is_empty():return false
	var present:Transform3D=item.transform
	return present.is_equal_approx(now.transform)
