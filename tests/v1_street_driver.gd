extends RefCounted
## Repeatable hands on the controls. This helper never writes a transform,
## velocity, tyre load or angular rate to the vehicle.
const Router=preload("res://src/v1/router.gd")
const Game=preload("res://src/v1/app.gd")
const Car=preload("res://src/vehicle/car.gd")
var route:Router
var game:Game
var car:Car
var cursor:=.0
var error:=.0
var peak:=.0
var limits:=PackedFloat32Array()
var target:=0.
var turns:=0.
var tip:=0.
var finished:=false
var distance:=.0
var began_at:=699.
var back_at:=923.
var peak_speed:=0.
var marker:=PackedFloat32Array()
var coast_out:=0.
var coast_in:=0.
var peak_bank:=0.
var wait_time:=.0
var speed_cap:=14.
var bike:=false

func prepare(session:Game,cap_kmh:=50.) -> bool:
	game=session
	car=session.player
	bike=car.wheels.size()==2
	var net:=game.urban.streets
	route=Router.new(net)
	speed_cap=cap_kmh/3.6
	var ids:=route.leg(245654001,486400792,2 if bike else 1,1422597185,true)
	if ids.is_empty():return false
	var trace:=PackedVector3Array()
	for s in range(int(began_at),801,2):trace.append(game.course.at(s))
	trace.append(game.course.at(800.65))
	coast_out=800.65-began_at
	trace.append_array(route.controls(ids))
	for s in range(1028,int(back_at)-1,-2):
		trace.append(game.course.at(s,game.course.value(game.course.other,s)))
	route.build(trace,5)
	coast_in=route.length-(1028.-back_at)
	return calibrate()

func calibrate() -> bool:
	var count:=route.points.size()
	if count<10:return false
	limits.resize(count)
	var cruise:=speed_cap
	for i in range(count):
		var a:=route.points[maxi(i-5,0)]
		var b:=route.points[i]
		var c:=route.points[mini(i+5,count-1)]
		var bend:=(b-a).normalized().distance_to((c-b).normalized())/2.915
		var cap:=sqrt((2.84 if not bike else 2.086)/maxf(.0001,bend))
		limits[i]=minf(cruise,maxf(2.77,cap))
	limits[count-1]=0.
	for i in range(count-2,-1,-1):
		var span:=route.travelled[i+1]-route.travelled[i]
		limits[i]=minf(limits[i],sqrt(limits[i+1]*limits[i+1]+2.*2.5*span))
	return true

func update(dt:float) -> void:
	var tr:=car.global_transform
	var pos:=tr.origin-tr.basis.y*car.spec.cg_height
	var near:=route.nearest(pos,cursor)
	cursor=near.x
	error=near.y
	peak=maxf(peak,error)
	var v:=car.speed
	peak_speed=maxf(peak_speed,v)
	var preview:=clampf(1.92+v*.544,3.34,14.17)
	if bike:preview+=.61+v*.222
	var aim:=tr.affine_inverse()*route.point_at(cursor+preview)-Vector3.BACK*car.spec.rear_arm
	var curvature:=2.*aim.x/maxf(.001,aim.x*aim.x+aim.z*aim.z)
	var wheel_angle:=atan(car.spec.wheel_base()*curvature)
	var full_lock:=car.spec.steer_limit/(1.+car.spec.steering_speed*v*v)
	var steer:=clampf(wheel_angle*(1.+.0008*v*v)/full_lock,-1.,1.)
	if bike:
		var low:=car.spec.steer_limit/(1.+.027*v*v)
		var direct:=clampf(wheel_angle/low,-1.,1.)
		var lean:=atan(curvature*v*v/9.81)
		var span:=maxf(.14,minf(.719,atan(v*v*tan(low)/(car.spec.wheel_base()*9.81))))
		steer=lerpf(direct,clampf(lean/span,-1.,1.),smoothstep(2.,6.,v))
		peak_bank=maxf(peak_bank,absf(float(car.get("bank"))))
	var j:=route.part_at(cursor+clampf(v*.242,.46,4.91))
	target=limits[j]
	var following:=INF
	if game.density>0:
		following=spacing(pos,v)
		target=minf(target,following)
	var push:=(target-v)*(.353 if bike else .568)+.068+.00028*v*v
	if bike:push*=.84
	var gas:=clampf(push,0.,1.)
	var slow:=clampf(-push*(.76 if bike else .49),0.,1.)
	if route.length-cursor<1.:
		gas=.0
		slow=.94
		if v<.28:finished=true
	var park:=.0
	if following<=.05:
		gas=.0
		slow=.67 if v>.45 else .0
		park=.44 if v<=.45 else .0
	game.driver.manual(gas,slow,steer,park)
	distance+=v*dt

func spacing(pos:Vector3,v:float) -> float:
	var target_speed:=INF
	var look:=minf(25.,maxf(13.,v*2.8))
	var here:=route.point_at(cursor)
	for actor in game.urban.traffic_flow.residents:
		var t:Transform3D=actor.global_transform
		if t.origin.distance_squared_to(pos)>(look+4.)**2:continue
		var ground:=t.origin-t.basis.y*actor.height
		var path_pos:=route.nearest(ground,cursor)
		if path_pos.x<=cursor+.247 or path_pos.x-cursor>look:continue
		var direction:=(route.point_at(path_pos.x+1.54)-route.point_at(path_pos.x-1.54)).normalized()
		var dot:=-direction.dot(t.basis.z)
		var cos_a:=absf(dot)
		var sin_a:=sqrt(maxf(.0,1.-cos_a*cos_a))
		var width:float=actor.half_width*cos_a+actor.half_length*sin_a
		if path_pos.y>width+car.spec.dimensions.x*.5+.424:continue
		if dot<-.42 and path_pos.y>width+car.spec.dimensions.x*.51:continue
		var available:float=path_pos.x-cursor-car.spec.dimensions.z-actor.half_length*cos_a-actor.half_width*sin_a
		var headroom:=maxf(0.,actor.linear_velocity.dot(direction))
		var reserve:=maxf(.0,available-2.142-v*.26)
		var speed_allowed:=sqrt(5.26*reserve+headroom*headroom)
		if ground.distance_to(here)<2.54:speed_allowed=.0
		target_speed=minf(target_speed,speed_allowed)
	return target_speed

func bridge(session:Game,start:Dictionary,cap_kmh:=80.) -> bool:
	game=session
	car=session.player
	bike=car.wheels.size()==2
	if bike or start.get("kind","")!="street":return false
	var net:=game.urban.streets
	var first:=int(start.edge)
	var way:=net.way(first)
	if not way in [56683663,289540742] or net.permits(first)!=net.AUTO:return false
	var prior:=PackedInt32Array([first])
	var last:=first
	while prior.size()<90:
		var next:=-1
		for k in net.choices(prior,net.AUTO):
			if net.way(k)==way and not prior.has(k):
				next=k
				break
		if next<0:break
		prior.append(next)
		last=next
	route=Router.new(net)
	var links:=route.join_edges(first,last,net.AUTO)
	if links!=prior:return false
	var distance:=.0
	var trace:=PackedVector3Array()
	for edge in links:
		var a:=float(start.distance) if edge==first else .0
		var b:=net.length_of(edge)-(19. if edge==last else .0)
		var count:=maxi(1,ceili((b-a)/2.01))
		for j in range(count+1):
			var m:=lerpf(a,b,float(j)/count)
			var f:=smoothstep(1.71,65.,distance+m-a)
			var offset:=-lerpf(net.lane_offset(edge),net.half_width(edge)*.25,f)
			var p:=net.sample(edge,m,offset).origin
			if not trace.is_empty() and trace[-1].distance_to(p)<.15:continue
			trace.append(p)
		distance+=b-a
	route.build(trace,6)
	speed_cap=cap_kmh/3.6
	return calibrate()
