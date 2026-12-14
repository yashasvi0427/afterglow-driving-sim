extends "res://src/vehicle/car.gd"
## A single sprung motorcycle and rider mass carried by two rounded tyres.
## Handlebar angle and rider torque are control inputs to Godot Physics.
## There are no outrigger probes and no scripted yaw or transform corrections.
const Tyre=preload("res://src/vehicle/cycle_wheel.gd")
const Y:=Vector3.UP
var record:Dictionary
var assist:=true:
	set(value):
		assist=value
		spec.electronics=value
var max_bank:=.72
var fork_rake:=.41
var rider_kg:=72.
var front_only:=0.
var rear_only:=0.
var front_pressure:=0.
var rear_pressure:=0.
var bank:=0.
var bank_request:=0.
var bar_angle:=0.
var bar_request:=0.
var counter:=0.
var roll_speed:=0.
var balance_moment:=0.
var rider_forward:=0.
var rider_side:=0.
var extra_wheel_load:=0.
var danger:=0.
var fallen:=false
var fall_time:=0.
var fall_reason:=""
var pitch:=0.
var attempt:=0.
var commanded:=0.
var control_lean:=0.
var balance_gain:=1.
var fork_peak:=0.
var steer_trim:=0.
var slip_peak:=0.
var launch_cap:=1.
var travel_front:=0.
var travel_rear:=0.
var side_grip:=0.

func configure(row:Dictionary) -> void:
	super.configure(row)
	record=row
	max_bank=deg_to_rad(row.cycle.lean)
	fork_rake=deg_to_rad(row.cycle.rake)
	rider_kg=row.rider_kg
	wheels.append(Tyre.new(spec,0))
	wheels.append(Tyre.new(spec,2))
	var dim:=spec.dimensions
	var bottom:=spec.clearance-spec.cg_height
	# Cast sump narrows below the crankcase. A square lower corner would
	# become a third contact at normal sports-bike lean and unload both tyres.
	var cases:=PackedVector3Array()
	for side:float in [-1.,1.]:
		for z:float in [-spec.front_arm+.20,spec.rear_arm-.171]:
			cases.append(Vector3(.067*side,bottom,z))
			cases.append(Vector3(.163*side,bottom+.138,z))
			cases.append(Vector3(.163*side,bottom+.451,z))
	var engine:=CollisionShape3D.new()
	var casting:=ConvexPolygonShape3D.new()
	casting.points=cases
	engine.shape=casting
	engine.name="Engine cradle"
	add_child(engine)
	_box("Tank",Vector3(0,.841-spec.cg_height,-.175),Vector3(.376,.248,.51))
	_box("Front wheel core",Vector3(0,spec.wheel_radius+.093-spec.cg_height,-spec.front_arm),Vector3(.116,spec.wheel_radius*.82,2.*(dim.z-spec.front_arm-.009)))
	_box("Rear wheel core",Vector3(0,spec.wheel_radius+.098-spec.cg_height,spec.rear_arm),Vector3(spec.tyre_half_width*1.72,spec.wheel_radius*.86,2.*(dim.w-spec.rear_arm-.014)))
	_box("Seat",Vector3(0,record.cycle.seat-spec.cg_height,.329),Vector3(.291,.143,.745))
	_box("Handlebars",Vector3(0,record.cycle.bar-spec.cg_height,-.395),Vector3(dim.x*.937,.091,.112))
	_box("Rider",Vector3(0,record.cycle.seat+.28-spec.cg_height,.059),Vector3(.408,.573,.248))
	angular_damp=.237
	physics_material_override.friction=.407
	physics_material_override.bounce=.042

func place(tr:Transform3D,velocity_mps:float=0.) -> void:
	super.place(tr,velocity_mps)
	front_only=0.
	rear_only=0.
	front_pressure=0.
	rear_pressure=0.
	bank=0.
	bank_request=0.
	control_lean=0.
	steer_trim=0.
	bar_angle=0.
	bar_request=0.
	counter=0.
	rider_forward=0.
	rider_side=0.
	roll_speed=0.
	danger=0.
	fallen=false
	fall_reason=""
	fall_time=0.
	attempt=0.
	commanded=0.
	pitch=0.
	fork_peak=0.
	launch_cap=1.
	travel_front=0.
	travel_rear=0.
	slip_peak=0.
	for w in wheels:w.arm=spec.arm(w.index)

func levers(front:float,rear:float) -> void:
	front_only=clampf(front,0.,1.)
	rear_only=clampf(rear,0.,1.)

func lose_balance(reason:String) -> void:
	if fallen:return
	fallen=true
	fall_reason=reason
	fall_time=0.

func _steering(dt:float) -> void:
	if fallen:
		bar_angle=move_toward(bar_angle,signf(bank)*.44,dt*2.1)
		bank_request=0.
		counter=0.
		steer=bar_angle
		return
	var v:=absf(forward_speed)
	var running:=smoothstep(2.1,6.2,v) if direction>0 else .0
	var ground_limit:=max_bank
	if assist:
		var safe:=atan(spec.friction*mu_factor*.802)
		ground_limit=minf(ground_limit*.952,safe)
		ground_limit*=1.-.385*maxf(brake,front_only)
	var low_angle:=spec.steer_limit/(1.+.027*v*v)
	var rate:float=spec.steering_gain*lerpf(3.42,1.66,smoothstep(5.,30.,v))
	commanded=move_toward(commanded,steer_target,dt*rate*(1.23 if absf(steer_target)<absf(commanded) else 1.))
	var direct:=low_angle*commanded
	var available:=atan(v*v*tan(absf(low_angle))/(spec.wheel_base()*9.81))
	var bank_cap:=minf(ground_limit,lerpf(available,ground_limit,running))
	bank_request=bank_cap*commanded if direction>0 else .0
	var approach:float=(1.092+spec.steering_gain*.273) if assist else (2.15+spec.steering_gain*.69)
	control_lean=move_toward(control_lean,bank_request,dt*approach)
	var lean_error:=control_lean-bank
	var balance_steer:=atan(spec.wheel_base()*9.81*tan(clampf(bank,-.975,.975))/maxf(5.,v*v))
	# Push the bar opposite the initial turn. Steer into a developed bank to
	# balance it. Feedback from roll rate damps the subsequent correction.
	counter=clampf((-.214*lean_error+.046*roll_speed)*running,-.148,.148)
	if assist:
		counter=clampf((-.153*lean_error+.038*roll_speed)*running,-.099,.099)
	var angle_limit:=lerpf(spec.steer_limit,.124,smoothstep(5.,30.,v))
	bar_request=clampf(lerpf(direct,balance_steer,running)+counter,-angle_limit,angle_limit)
	bar_angle=move_toward(bar_angle,bar_request,dt*lerpf(2.92,1.62,running))
	steer=bar_angle

func _forces(state:PhysicsDirectBodyState3D,tr:Transform3D,dt:float) -> void:
	var front:=wheels[0]
	var rear:=wheels[1]
	var footprint:=state.get_space_state()
	var old_shift:=travel_front
	front.arm.z=-spec.front_arm+clampf(old_shift,-.057,.129)*tan(fork_rake)
	rear.arm.z=spec.rear_arm+travel_rear*.125
	front.probe(footprint,tr,-bar_angle,dt,detailed)
	rear.probe(footprint,tr,0.,dt,detailed)
	travel_front=front.compression-spec.droop(true)
	travel_rear=rear.compression-spec.droop(false)
	fork_peak=maxf(fork_peak,travel_front)
	var speed_factor:=smoothstep(.7,4.8,speed)
	var brake_balance:float=spec.front_brake_bias
	# S operates both brakes. The separate front lever and rear pedal
	# can override either axle independently.
	var front_target:=maxf(brake*brake_balance,front_only*.87)
	var rear_target:=maxf(brake*(1.-brake_balance),maxf(handbrake,rear_only)*.391)
	if fallen:
		front_target=.083
		rear_target=.08
		pedal=.0
	front_pressure=move_toward(front_pressure,front_target,dt*(5.7 if front_target>front_pressure else 8.87))
	rear_pressure=move_toward(rear_pressure,rear_target,dt*6.5)
	var torque:=_production_engine(dt)
	if front_only>.05:torque*=1.-front_only
	var grip_room:=clampf(1.-absf(bank)*.221,.75,1.)
	launch_cap=1.
	if assist and not fallen:
		var pitch_rate:=state.angular_velocity.dot(tr.basis.x)
		launch_cap=1.-smoothstep(.058,.182,pitch+pitch_rate*.109)
		if torque>0.:torque*=launch_cap*grip_room
		front_pressure*=1.-.867*smoothstep(.091,.216,-pitch-pitch_rate*.106)
	if direction<0:torque*=.39*(1.-smoothstep(1.34,2.28,speed))
	var friction:=mu_factor
	if fallen:friction*=.65
	if fallen and tr.basis.y.y<.38:
		front.touching=false
		rear.touching=false
	front.resolve(state,dt,0.,0.,spec.brake_torque*front_pressure,friction,assist)
	rear.resolve(state,dt,0.,torque,spec.brake_torque*rear_pressure,friction,assist)
	load_front=front.load
	load_rear=rear.load
	grip=maxf(front.grip_use,rear.grip_use)
	abs_active=front.abs_active or rear.abs_active
	var scrub:=maxf(absf(front.side_slip),absf(rear.side_slip))
	var lock:=maxf(absf(front.slip),absf(rear.slip))
	slip_peak=maxf(slip_peak,scrub)
	side_grip=lerpf(side_grip,scrub,.106)
	rider_forward=lerpf(rider_forward,clampf(-forward_accel*.009,-.064,.098),1.-exp(-dt*6.44))
	rider_side=lerpf(rider_side,clampf(control_lean*.181,-.123,.123),1.-exp(-dt*5.52))
	var impulse:=impact_peak/mass
	if not fallen and impact_count>0 and (impulse>3.36 or (impulse>1.41 and absf(bank)>.254)):
		lose_balance("impact")
	if not fallen:
		var locked:=lock>.67 and speed>3.7
		var bad:=scrub>.276 or (locked and absf(bank)>.191) or absf(bank)>max_bank+.116
		danger=clampf(danger+dt*(1. if bad else -1.73),0.,1.)
		if danger>(.61 if assist else .22):lose_balance("grip")
		if absf(bank)>max_bank+.243 or tr.basis.y.y<.341:lose_balance("lean")
	var up:=tr.basis.y
	var axis:=-tr.basis.z
	if fallen:
		fall_time+=dt
		if absf(bank)<1.17 and (front.touching or rear.touching):
			var side_sign:=signf(bank) if absf(bank)>.11 else (signf(commanded) if absf(commanded)>.12 else 1.)
			state.apply_torque(axis*side_sign*mass*1.18)
		balance_moment=0.
		return
	# A virtual rider moves the contact-to-CG resultant. At a standstill
	# foot support provides an upright moment. Assistance fades with speed.
	if front.touching or rear.touching:
		var natural:=0.
		for w in wheels:
			if w.touching:
				var f:=w.surface_normal*w.load+w.tyre_force
				natural+=(w.contact-tr.origin).cross(f).dot(axis)
		var damping:=lerpf(17.1,14.62 if assist else 7.36,speed_factor)
		var stiffness:=lerpf(96.,51.5 if assist else 31.,speed_factor)
		var compensate:=lerpf(.938,.643 if assist else .179,speed_factor)
		var support:=clampf((load_front+load_rear)/(mass*9.81),.0,1.)
		var target:=stiffness*(control_lean-bank)-damping*roll_speed
		var feedback:=spec.moment.z*target-natural*compensate
		var max_effort:=lerpf(3.83,2.24 if assist else 1.61,speed_factor)*mass
		balance_moment=clampf(feedback,-max_effort,max_effort)*support
		var shift_moment:=rider_kg*9.81*rider_forward*support
		state.apply_torque(axis*balance_moment-tr.basis.x*shift_moment)

func _integrate_forces(state:PhysicsDirectBodyState3D) -> void:
	var tr:=state.transform
	var dt:=state.step
	lifetime+=dt
	var v:=state.linear_velocity
	forward_speed=-tr.basis.z.dot(v)
	speed=Vector2(v.x,v.z).length()
	driven_distance+=speed*dt
	var dv:=(v-prev_vel)/dt
	forward_accel=lerpf(forward_accel,clampf(-tr.basis.z.dot(dv),-40.,40.),.136)
	lateral_accel=lerpf(lateral_accel,clampf(tr.basis.x.dot(dv),-40.,40.),.136)
	_read_impacts(state)
	prev_vel=v
	bank=atan2(-tr.basis.x.y,tr.basis.y.y)
	roll_speed=-state.angular_velocity.dot(tr.basis.z)
	pitch=asin(clampf(-tr.basis.z.y,-1.,1.))
	_steering(dt)
	_forces(state,tr,dt)
	state.apply_central_force(-v*v.length()*(.6125*spec.drag_area))
