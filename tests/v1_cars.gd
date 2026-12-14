extends SceneTree
## Independent tests on an instrumented flat course. Every value comes
## from running the same 120 Hz rigid bodies selected in the garage.
const Fleet=preload("res://src/v1/fleet.gd")
const Car=preload("res://src/vehicle/car.gd")
var fleet:=Fleet.new()
var records:Dictionary={}
var lab:Node3D
var count:=0
var failures:=0
var trace:FileAccess
var summary:FileAccess
var folder:String
var entry:Dictionary
var code:String
var step_count:=0
var path:String

func _initialize() -> void:
	start.call_deferred()

func check(ok:bool,s:String) -> void:
	count+=1
	if not ok:
		failures+=1
		printerr("FAIL ",code," ",s)

func box(c:Vector3,extents:Vector3) -> void:
	var floor_body:=StaticBody3D.new()
	var floor_shape:=BoxShape3D.new()
	floor_shape.size=extents
	var node:=CollisionShape3D.new()
	node.shape=floor_shape
	floor_body.add_child(node)
	lab.add_child(floor_body)
	floor_body.position=c

func begin(kind:String,kmh:float,wet:=false) -> Car:
	if lab:lab.free()
	lab=Node3D.new()
	root.add_child(lab)
	path=kind
	if kind=="pothole":
		# A physical 55 mm depression only beneath the left tyre line.
		box(Vector3(0,-.25,45),Vector3(25,.5,106))
		box(Vector3(0,-.25,-62),Vector3(25,.5,106))
		box(Vector3(.75,-.25,-8.5),Vector3(1.9,.5,1.))
		box(Vector3(-.914,-.305,-8.5),Vector3(1.43,.5,1.))
	else:
		box(Vector3(0,-.25,0),Vector3(680,.5,680))
		if kind=="kerb":box(Vector3(-1.62,.0635,-18.),Vector3(2.642,.127,18.))
	var c:=fleet.create_vehicle()
	lab.add_child(c)
	c.place(Transform3D(Basis.IDENTITY,Vector3(0,c.spec.cg_height,0)),kmh/3.6)
	c.mu_factor=.605 if wet else 1.
	return c

func log_state(c:Car,j:int) -> void:
	step_count+=1
	if j%6!=0:return
	var row:=PackedStringArray([code,path,str(j)])
	for v in [c.speed*3.6,c.position.x,c.position.y,c.position.z,c.rotation.x,c.rotation.y,c.rotation.z,c.rpm,c.gear,c.load_front,c.load_rear,c.grip,c.lateral_accel,c.forward_accel,c.impact_peak]:
		row.append("%.5f"%v)
	for w in c.wheels:
		for v in [w.load,w.compression,w.slip,w.side_slip]:
			row.append("%.6f"%v)
	trace.store_csv_line(row)

func braking(wet:bool) -> Dictionary:
	var c:=begin("wet" if wet else "dry",60.,wet)
	for i in range(60):await physics_frame
	var start_z:=c.position.z
	c.linear_velocity=Vector3.FORWARD*(60./3.6)
	for w in c.wheels:w.omega=60./3.6/c.spec.wheel_radius
	c.controls(0,1,0)
	var load:=c.load_front
	var shift:=0.
	var abs_count:=0
	var t:=0.
	var m:=0.
	var pitch:=0.
	for j in range(1,780):
		await physics_frame
		log_state(c,j)
		shift=maxf(shift,c.load_front-load)
		pitch=maxf(pitch,absf(rad_to_deg(c.rotation.x)))
		abs_count+=int(c.abs_active)
		if c.speed<.14:
			t=j/120.
			m=start_z-c.position.z
			break
	check(t>0 and m>8 and m<44,path+" 60 km/h full stop")
	check(shift>490. and pitch>.24,path+" load transfer")
	check(abs_count>0,path+" ABS active")
	check(absf(c.position.x)<.085,path+" straight")
	return {"m":m,"s":t,"front_transfer_N":shift,"peak_pitch_deg":pitch,"ABS_ticks":abs_count}

func corner(parking:bool) -> Dictionary:
	var c:=begin("handbrake" if parking else "turn",64.)
	var yaw:=0.
	var roll:=0.
	var g:=0.
	var slip_front:=0.
	var slip_rear:=0.
	var slip_long:=0.
	var yaw_final:=0.
	var yaw_first:=0.
	var lateral_mark:=0.
	for j in range(440):
		await physics_frame
		log_state(c,j)
		var steer:=smoothstep(.09,.46,j/120.)*.519
		c.controls(.214,0.,steer,1. if parking and j>=137 and j<212 else 0.)
		if j==119:yaw_first=c.angular_velocity.y
		if j==252:lateral_mark=c.position.x
		roll=maxf(roll,absf(rad_to_deg(c.rotation.z)))
		yaw=maxf(yaw,absf(rad_to_deg(c.angular_velocity.y)))
		yaw_final=absf(rad_to_deg(c.rotation.y))
		g=maxf(g,absf(c.lateral_accel/9.81))
		slip_front=maxf(slip_front,absf(rad_to_deg(c.wheels[0].side_slip)))
		slip_rear=maxf(slip_rear,absf(rad_to_deg(c.wheels[2].side_slip)))
		slip_long=maxf(slip_long,absf(c.wheels[2].slip))
	check(yaw_first<-.08 and lateral_mark>2.,path+" steers right")
	check(c.global_basis.y.y>.7 and roll>.16 and roll<28.,path+" roll and recovery")
	if parking:check(slip_long>.77,"rear lock")
	return {"yaw_rate_deg_s":yaw,"yaw_end_deg":yaw_final,"roll_deg":roll,"corner_g":g,"front_slip_deg":slip_front,"rear_slip_deg":slip_rear,"rear_longitudinal_slip":slip_long,"end_kmh":c.speed*3.6,"rightward_m":lateral_mark}

func surface(trial:String) -> Dictionary:
	var c:=begin(trial,28.)
	var base:=c.spec.droop(true)
	var max_bump:=0.
	var min_dip:=0.
	var right_first:=0.
	var rear:=0.
	var first_edge:=0.
	var rear_edge:=0.
	var max_y:=0.
	var min_y:=100.
	var peak_kick:=0.
	for j in range(314):
		await physics_frame
		log_state(c,j)
		c.controls(.08,0.,0.)
		var delta:=c.wheels[0].compression-base
		var back:=c.wheels[2].compression-c.spec.droop(false)
		if absf(delta)>.009 and first_edge==0.:
			first_edge=j/120.
			right_first=absf(c.wheels[1].compression-base)
		if absf(back)>.018 and rear_edge==0.:rear_edge=j/120.
		rear=maxf(rear,absf(back))
		max_bump=maxf(max_bump,delta)
		min_dip=minf(min_dip,delta)
		max_y=maxf(max_y,c.position.y)
		min_y=minf(min_y,c.position.y)
		peak_kick=maxf(peak_kick,absf(c.steer_kick))
	check(first_edge>.4 and right_first<.009,trial+" independent left tyre")
	check(max_bump>.011 and rear>.015,trial+" rebound and rear travel")
	if trial=="pothole":check(min_dip<-.025,"tyre drops into depression")
	else:check(peak_kick>.0001,"steering kick")
	check(c.global_basis.y.y>.79 and c.position.y>0.,trial+" remains upright")
	return {"front_up_mm":max_bump*1000.,"front_down_mm":min_dip*1000.,"right_at_entry_mm":right_first*1000.,"rear_delta_mm":rear*1000.,"body_heave_mm":(max_y-min_y)*1000.,"front_s":first_edge,"rear_s":rear_edge,"kick_rad":peak_kick}

func impact() -> Dictionary:
	var c:=begin("contact",40.)
	var other:=Car.new()
	lab.add_child(other)
	other.place(Transform3D(Basis.IDENTITY,Vector3(0,other.spec.cg_height,-14)),10./3.6)
	var closing:=0.
	var end_gap:=0.
	var first:=0.
	var loss:=0.
	var gain:=0.
	var before_me:=0.
	var before_target:=0.
	var momentum_error:=0.
	for j in range(320):
		await physics_frame
		log_state(c,j)
		if c.car_contacts==0 and other.car_contacts==0:
			before_me=-c.linear_velocity.z
			before_target=-other.linear_velocity.z
		elif first==0.:
			first=j/120.
			closing=before_me-before_target
		if first>0. and j/120.-first<.115:
			loss=before_me+c.linear_velocity.z
			gain=-other.linear_velocity.z-before_target
			end_gap=-other.linear_velocity.z+c.linear_velocity.z
			momentum_error=absf(c.mass*loss-other.mass*gain)
	check(first>.2 and closing>6.,"actual relative impact")
	check(loss>.6 and gain>.6,"momentum exchange")
	check(c.impact_peak>450. and other.impact_peak>450.,"both solver responses")
	check(momentum_error<430.,"longitudinal impulse residual")
	return {"first_contact_s":first,"relative_m_s":closing,"loss_m_s":loss,"gain_m_s":gain,"separation_m_s":end_gap,"impulse_Ns":c.impact_peak,"target_Ns":other.impact_peak,"inferred":c.impact_estimated,"residual_Ns":momentum_error,"mass_kg":c.mass,"target_kg":other.mass}

func start() -> void:
	folder=OS.get_cmdline_user_args()[0]
	trace=FileAccess.open(folder.path_join("cars-trace.csv"),FileAccess.WRITE)
	summary=FileAccess.open(folder.path_join("cars.csv"),FileAccess.WRITE)
	summary.store_csv_line(["model","dry_60_m","wet_60_m","dry_load_shift_N","peak_roll_deg","peak_yaw_deg_s","rear_slip_deg","handbrake_rear_deg","kerb_up_mm","pothole_down_mm","collision_Ns","delta_player_m_s","delta_target_m_s"])
	var header:=PackedStringArray(["id","test","tick","kmh","x","y","z","pitch_rad","yaw_rad","roll_rad","rpm","gear","front_N","rear_N","grip","lat_m_s2","long_m_s2","impact_Ns"])
	for wheel in ["FL","FR","RL","RR"]:
		for field in ["load_N","travel_m","slip","slip_rad"]:header.append(wheel+"_"+field)
	trace.store_csv_line(header)
	for i in fleet.entries("car"):
		fleet.index=i
		entry=fleet.selected()
		code=entry.id
		var record:={}
		record.dry=await braking(false)
		record.wet=await braking(true)
		record.corner=await corner(false)
		record.handbrake=await corner(true)
		record.kerb=await surface("kerb")
		record.pothole=await surface("pothole")
		record.contact=await impact()
		check(record.wet.m>record.dry.m*1.28,"wet braking longer")
		records[code]=record
		var line:=PackedStringArray([code])
		for value in [record.dry.m,record.wet.m,record.dry.front_transfer_N,record.corner.roll_deg,record.corner.yaw_rate_deg_s,record.corner.rear_slip_deg,record.handbrake.rear_slip_deg,record.kerb.front_up_mm,record.pothole.front_down_mm,record.contact.impulse_Ns,record.contact.loss_m_s,record.contact.gain_m_s]:
			line.append("%.3f"%value)
		summary.store_csv_line(line)
		print("CAR ",",".join(line))
	check(records.sahyadri.corner.roll_deg>records.vayu.corner.roll_deg,"SUV rolls more than coupe")
	check(records.sahyadri.contact.gain_m_s>records.kiran.contact.gain_m_s,"heavy car imparts greater target velocity")
	var file:=FileAccess.open(folder.path_join("cars.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify({"engine":Engine.get_version_info().string,"rate":Engine.physics_ticks_per_second,"checks":count,"failures":failures,"trials":records},"  ",true,false))
	file.close()
	summary.close()
	trace.close()
	print("CARS_",("OK" if failures==0 else "FAIL")," checks=",count," failed=",failures," steps=",step_count)
	quit(int(failures>0))
