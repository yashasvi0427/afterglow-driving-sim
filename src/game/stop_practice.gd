extends Node3D
## A fictional, landward practice box outside the M03 block, separate from
## the mapped building and any real entrance. A proximity check alone can
## incorrectly accept a car across the divided road.
const Course=preload("res://src/world/course.gd")
const Kit=preload("res://src/presentation/mesh_kit.gd")
const Car=preload("res://src/vehicle/car.gd")
const M03:=137188112
const DWELL:=1.25
const REACH:=3.82
const MARGIN:=.724
const OFFSET:=1.79
var route:Course
var station:=0.
var linger:=0.
var done:=false
var fade:=0.
var prompt:=""
var colour:=Color("#ffb757")
var marker:=Kit.solid(.85,.0,true,true)
var anchor:=Vector3.ZERO

func lane(d:float) -> float:
	return route.value(route.other,d)+route.value(route.right,d)-OFFSET

func configure(road:Course,graphics:bool) -> void:
	name="Pickup practice"
	route=road
	station=route.mark(M03)-8.0
	anchor=route.at(station,lane(station),.04)
	if not graphics: return
	var strokes:=Kit.new()
	var ref:=route.basis_at(station)
	strokes.frame(Transform3D(ref,anchor))
	var white:=Color.WHITE
	for side:float in [-1.,1.]:
		strokes.box(Vector3(side*1.56,0,0),Vector3(.122,.013,11.86),white)
		strokes.box(Vector3(0,0,side*5.88),Vector3(3.21,.013,.112),white)
		for j in range(4):
			var dx:=side*1.36
			var z:=-4.53+j*3.
			strokes.box(Vector3(dx,0,z),Vector3(.31,.014,.15),white)
			var tip:=Vector3(0,0,z+.34)
			strokes.beam(tip,Vector3(side*.73,0,z-.16),.112,.016,white)
	for j in range(3):
		var q:=Vector3(1.935,1.64+j*.346,0)
		strokes.beam(q,q+Vector3(.346,.198,0),.091,.096,white)
		strokes.beam(q,q+Vector3(-.346,.198,0),.091,.096,white)
	marker.albedo_color=colour
	strokes.bake(self,"Practice markings",marker,false).visibility_range_end=180.

func classify(d:float,x:float,along:float,velocity:float,level:bool) -> String:
	var error:=d-station
	if x<route.value(route.other,d)-route.value(route.right,d) or along>-.26:
		return "Use the southbound lanes"
	if error>REACH:
		return "Left kerb   ·   %d m ahead"%ceili(error)
	if error< -REACH: return "Past the box   ·   7 to retry"
	if absf(x-lane(d))>MARGIN: return "Centre the car in the box"
	if along>-.964 or not level: return "Straighten up beside the kerb"
	if velocity>.19: return "Stop   ·   hold SPACE"
	return "Holding"

func step(dt:float,d:float,x:float,car:Car) -> bool:
	if done:
		fade+=dt
		return fade>3.5
	var along:=route.basis_at(d).z.dot(car.global_basis.z)
	var level:=car.global_basis.y.y>.94 and absf(car.global_position.y-anchor.y)<.85
	var status:=classify(d,x,along,car.speed,level)
	linger=linger+dt if status=="Holding" else 0.
	done=linger+.00001>=DWELL
	if done: prompt="Ready for pickup   ·   clean stop"
	elif linger>0.: prompt="Hold   ·   %.1f s"%(DWELL-linger)
	else: prompt=status
	colour=Color("#73efcf") if linger>0 else Color("#ffb757")
	marker.albedo_color=colour
	return false
