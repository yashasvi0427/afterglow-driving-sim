extends RefCounted
## Pure pursuit for the oncoming cab and route replay. Targets are converted to the same normalized pedals
## and steering as a gamepad. No velocity, transform or wheel force overrides.
const Car=preload("res://src/vehicle/car.gd")
const Driver=preload("res://src/game/driver.gd")
const Course=preload("res://src/world/course.gd")
var car:Car
var inputs:Driver
var road:Course
var returning:=false
var sign_d:=1.
var cruise:=15.
var expected_speed:=0.
var steer:=0.
var error:=0.
var throttle:=0.
var brake:=0.
var outside_lane:=true
var lane_bias:=0.
var curve_limits:=PackedFloat32Array()
var ending:=-1.
var finished:=false

func assign(chassis:Car,controller:Driver,route:Course,back:bool,kmh:float) -> void:
	car=chassis
	inputs=controller
	road=route
	returning=back
	sign_d=-1. if back else 1.
	cruise=kmh/3.6
	inputs.override_inputs=true
	finished=false
	ending=-1.
	# Sample a short arc about each station, then propagate the safe speed
	# backwards along the route using available braking distance.
	var n:=road.points.size()
	curve_limits.resize(n)
	for i in range(n):
		var prev:=maxi(0,i-1)
		var next:=mini(n-1,i+1)
		var ray:=road.rights[next]-road.rights[prev]
		var span:=road.metre[next]-road.metre[prev]
		var curve:=ray.length()/span
		var limit:=cruise
		if curve>.0012:
			var r:=maxf(2.,1./curve-(1.68 if road.mountain else 0.))
			limit=minf(limit,sqrt(r*3.18))
			if road.mountain and r<10.: limit=minf(limit,maxf(2.42,r*.683))
		curve_limits[i]=limit
	for k in range(1,n):
		var i:=k if returning else n-1-k
		var ahead:=i+int(sign_d)
		var dist:=absf(road.metre[i]-road.metre[ahead])
		var v:=curve_limits[ahead]
		curve_limits[i]=minf(curve_limits[i],sqrt(v*v+2.*dist*3.16))

func centre(d:float) -> float:
	if road.mountain: return (1.397 if returning else -1.397)+lane_bias
	# Interpolate between the two-lane and three-lane sections without
	# keying off a discrete lane-count change.
	if returning:
		return road.value(road.other,d)+lane_bias+(road.value(road.right,d)-1.816 if outside_lane else 0.)
	return lane_bias-(road.value(road.left,d)-1.816 if outside_lane else 0.)

func chase(d:float,lateral:float) -> void:
	var speed:=car.speed
	error=lateral-centre(d)
	var lead:=clampf(1.76+speed*.601,2.636,15.83)
	var dir:=sign_d*lead
	var p:=road.at(d+dir,centre(d+dir))
	var t:=car.global_transform
	var aim:=t.affine_inverse()*p-Vector3.BACK*car.spec.rear_arm
	var turn:=atan2(2.*car.spec.wheel_base()*aim.x,aim.x*aim.x+aim.z*aim.z)
	var gain:=1.0+.00081*speed*speed
	var rack:=car.spec.steer_limit/(1.+.0102*speed*speed)
	steer=clampf(turn*gain/rack,-1.,1.)
	var slope:=-road.basis_at(d).z.y*sign_d
	var trim:=clampf(.111+slope*2.64-.015*car.gear+.000321*speed*speed,-.41,.591)
	var goal:=minf(cruise,road.value(curve_limits,d+sign_d*clampf(.188*speed,.4,4.36)))
	if ending>=0:
		var remain:=(ending-d)*sign_d
		goal=minf(goal,sqrt(maxf(0.,(remain-.35)*5.21)))
		if remain<.72:
			inputs.manual(0,1.,steer)
			if speed<.135: finished=true
			return
	expected_speed=goal
	var push:=trim+(goal-speed)*.486
	throttle=clampf(push,0.,1.)
	brake=clampf(-push*.49,0.,1.)
	inputs.manual(throttle,brake,steer)
