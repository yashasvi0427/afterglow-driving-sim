extends RefCounted
## Short-horizon path conflicts for nearby ambient vehicles. Compare
## oriented rectangles along the actual turning path, before another
## body reaches the same lane. Collision shapes remain enabled.
const Actor=preload("res://src/v1/road_actor.gd")
const COUNT:=13
const DT:=.189
const RADIUS:=48.
const Y:=Vector3.UP

static func predict(a:Actor) -> Array[Transform3D]:
	var frames:Array[Transform3D]=[]
	var speed:=clampf(a.speed,.8,19.)
	for n in range(COUNT):
		var d:=minf(a.trip.length,a.progress+speed*(n+1)*DT)
		var t:=a.trip.pose(d)
		t.origin+=t.basis.y*a.height
		frames.append(t)
	return frames

static func overlaps(a:Transform3D,b:Transform3D,ax:float,az:float,bx:float,bz:float) -> bool:
	var d:=b.origin-a.origin
	if absf(d.y)>2.52:return false
	var c:=absf(a.basis.z.dot(b.basis.z))
	var s:=absf(a.basis.x.dot(b.basis.z))
	# A small allowance for steering and the discrete prediction interval.
	if absf(d.dot(a.basis.x))>ax+bx*c+bz*s+.124:return false
	if absf(d.dot(a.basis.z))>az+bz*c+bx*s+.633:return false
	if absf(d.dot(b.basis.x))>bx+ax*c+az*s+.124:return false
	if absf(d.dot(b.basis.z))>bz+az*c+ax*s+.633:return false
	return true

static func along(a:Actor,b:Actor) -> float:
	var delta:=b.guide.origin-a.guide.origin
	var ds:=delta.length_squared()
	if ds>RADIUS*RADIUS or absf(delta.y)>3.26:return INF
	if ds>pow((a.speed+b.speed)*COUNT*DT+12.5,2.):return INF
	var f:=-a.guide.basis.z
	var g:=-b.guide.basis.z
	var forward:=f.dot(delta)
	var ahead:=g.dot(delta)
	var alignment:=f.dot(g)
	# Reserve the through path of the leading vehicle where two routes
	# merge. Treat an opposing movement symmetrically. Existing control
	# logic handles steady following on an already shared lane.
	if forward< -1.37:return INF
	if alignment>.47:
		if forward+ahead<.0:return INF
		if alignment>.999 and absf(delta.dot(a.guide.basis.x))<.73:return INF
	if alignment>-.55 and alignment<=.47 and b.speed>1.27:
		var ours:=maxf(.0,forward-a.half_length)/maxf(.8,a.speed)
		var theirs:=maxf(.0,-ahead-b.half_length)/b.speed
		if forward>1.62 and ahead< -1.62:
			if ours<theirs-.32 or (absf(ours-theirs)<.32 and a.ident<b.ident):return INF
	if a.intent.is_empty():a.intent=predict(a)
	if b.intent.is_empty():b.intent=predict(b)
	for n in range(COUNT):
		var p:=a.intent[n]
		var q:=b.intent[n]
		var disp:=q.origin-p.origin
		if disp.length_squared()>148.:continue
		if not overlaps(p,q,a.half_width,a.half_length,b.half_width,b.half_length):continue
		return maxf(.0,(n+1)*DT*maxf(a.speed,.8)-1.41)
	return INF

static func avoid_cab(car:Actor,tr:Transform3D,velocity:Vector3) -> float:
	var d:=tr.origin-car.guide.origin
	if d.length_squared()>RADIUS*RADIUS or absf(d.y)>2.32:return INF
	if -d.dot(car.guide.basis.z)< -1.93:return INF
	if car.intent.is_empty():car.intent=predict(car)
	for n in range(COUNT):
		var p:=tr.translated(velocity*((n+1)*DT))
		if not overlaps(car.intent[n],p,car.half_width,car.half_length,.904,2.126):continue
		return maxf(.0,(n+1)*DT*maxf(car.speed,.8)-1.748)
	return INF

static func cab_needs_brakes(cab,actors:Array[Actor]) -> bool:
	var here:Transform3D=cab.global_transform
	var speed:float=cab.speed
	var f:=-here.basis.z
	var look:=clampf(4.92+speed*.68+speed*speed/9.27,5.8,39.)
	for actor:Actor in actors:
		var delta:=actor.global_position-here.origin
		if delta.length_squared()>pow(look+9.,2.) or absf(delta.y)>2.46:continue
		if delta.dot(f)<.57:continue
		var lead:=here
		for j in range(6):
			var sec:=(j+1)*.271
			lead.origin=here.origin+f*minf(look-2.115,sec*maxf(3.05,speed))
			var next:=actor.global_transform
			next.origin+=actor.linear_velocity*sec
			if overlaps(lead,next,1.,2.314,actor.half_width,actor.half_length):return true
	return false
