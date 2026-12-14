extends SceneTree
const Bike=preload("res://src/vehicle/motorcycle.gd")
const Car=preload("res://src/vehicle/car.gd")
const Fleet=preload("res://src/v1/fleet.gd")
var fleet:=Fleet.new()
var lab:Node3D
var rider:Bike
var output:String
var results:Dictionary={}
var code:String
var trace:FileAccess
var summary:FileAccess
var tests:=0
var failures:=0
var test_name:=""
var tick_count:=0

func _initialize() -> void:
	run.call_deferred()

func check(ok:bool,text:String) -> void:
	tests+=1
	if not ok:
		failures+=1
		printerr("FAIL ",code," ",test_name," ",text)

func box(p:Vector3,ext:Vector3) -> void:
	var ground:=StaticBody3D.new()
	var col:=CollisionShape3D.new()
	var shape:=BoxShape3D.new()
	shape.size=ext
	col.shape=shape
	ground.add_child(col)
	lab.add_child(ground)
	ground.position=p

func start(key:String,kmh:float,wet:=false,aid:=true) -> void:
	if lab:lab.free()
	lab=Node3D.new()
	root.add_child(lab)
	box(Vector3(0,-.25,0),Vector3(720,.5,720))
	test_name=key
	rider=fleet.create_vehicle() as Bike
	lab.add_child(rider)
	rider.place(Transform3D(Basis.IDENTITY,Vector3(0,rider.spec.cg_height,0)),kmh/3.6)
	rider.assist=aid
	rider.mu_factor=.605 if wet else 1.

func record(j:int) -> void:
	tick_count+=1
	if j%4!=0:return
	var row:=PackedStringArray([code,test_name,str(j)])
	for v in [rider.position.x,rider.position.y,rider.position.z,rider.speed*3.6,rad_to_deg(rider.bank),rad_to_deg(rider.bank_request),rad_to_deg(rider.bar_angle),rad_to_deg(rider.counter),-rad_to_deg(rider.rotation.y),rad_to_deg(rider.pitch),rider.load_front,rider.load_rear,rider.travel_front*1000.,rider.travel_rear*1000.,rider.wheels[0].side_slip,rider.wheels[1].side_slip,rider.wheels[0].slip,rider.wheels[1].slip,rider.front_pressure,rider.rear_pressure,rider.rider_side,rider.rider_forward,rider.rpm,rider.gear,rider.balance_moment,int(rider.fallen),rider.impact_peak]:
		row.append("%.5f"%v)
	trace.store_csv_line(row)

func steering(kmh:float,turn:float,wet:bool,assisted:bool) -> Dictionary:
	var title:="turn_%d_%s_%s"%[kmh,"wet" if wet else "dry","on" if assisted else "off"]
	start(title,kmh,wet,assisted)
	var max_angle:=0.
	var min_bar:=0.
	var max_bar:=0.
	var lean_at:=0.
	var bar_at:=0.
	var yaw:=0.
	var bank_end:=0.
	var drift:=0.
	var min_load:=100000.
	var max_requested:=0.
	var torso:=0.
	for j in range(648):
		await physics_frame
		record(j)
		var steering_input:=turn*(smoothstep(.44,.711,j/120.)-smoothstep(2.87,3.25,j/120.))
		var target:=kmh/3.6
		var pedal:=clampf(.084+(target-rider.speed)*.18,0.,.61)
		rider.controls(pedal,0.,steering_input)
		min_load=minf(min_load,minf(rider.load_front,rider.load_rear)) if j>44 else min_load
		max_angle=maxf(max_angle,absf(rad_to_deg(rider.bank)))
		max_requested=maxf(max_requested,rad_to_deg(rider.bank_request))
		if j>44 and j<150:min_bar=minf(min_bar,rad_to_deg(rider.bar_angle))
		max_bar=maxf(max_bar,rad_to_deg(rider.bar_angle))
		if j==280:
			lean_at=rad_to_deg(rider.bank)
			bar_at=rad_to_deg(rider.bar_angle)
			yaw=-rad_to_deg(rider.rotation.y)
			drift=rider.position.x
			torso=rider.rider_side
	bank_end=absf(rad_to_deg(rider.bank))
	check(not rider.fallen and max_angle<rad_to_deg(rider.max_bank)+5.8,"stable at requested bank")
	check(drift>.25 and yaw>.82,"steers right")
	if kmh>29:
		check(min_bar<-.042 and bar_at>.017,"countersteer, then steer into lean")
		check(lean_at>4. and torso>.009,"rider moves with lean")
	check(bank_end<2.48,"re-centres")
	print("BANK ",code," ",title," peak %.2f target %.2f minbar %.2f steady %.2f %.2f yaw %.2f end %.2f right %.2f slip %.3f fall %s"%[max_angle,max_requested,min_bar,bar_at,lean_at,yaw,bank_end,drift,rider.slip_peak,rider.fall_reason])
	return {"counter_deg":min_bar,"steer_deg":bar_at,"lean_deg":lean_at,"peak_deg":max_angle,"exit_deg":bank_end,"target_deg":max_requested,"yaw_deg":yaw,"right_m":drift,"min_load_N":min_load,"rider_shift_m":torso,"slip_rad":rider.slip_peak,"fall":rider.fall_reason}

func braking(key:String,wet:bool) -> Dictionary:
	start(key+("_wet" if wet else "_dry"),60.,wet)
	for i in range(68):await physics_frame
	var position:=rider.position
	var initial:=rider.load_front
	rider.linear_velocity=Vector3.FORWARD*60./3.6
	for w in rider.wheels:w.omega=60./3.6/rider.spec.wheel_radius
	rider.controls(0.,1. if key=="both" else 0.,0.)
	rider.levers(1. if key=="front" else 0.,1. if key=="rear" else 0.)
	var m:=0.
	var t:=0.
	var peak:=0.
	var rear_drop:=0.
	var peak_abs:=0
	var pitch:=0.
	var fork:=0.
	var transfer:=0.
	var ft:=0.
	var rt:=0.
	var body_advance:=0.
	for i in range(1,1801):
		await physics_frame
		record(i)
		pitch=maxf(pitch,absf(rad_to_deg(rider.pitch)))
		fork=maxf(fork,rider.travel_front)
		rear_drop=minf(rear_drop,rider.travel_rear)
		transfer=maxf(transfer,rider.load_front-initial)
		peak_abs+=int(rider.abs_active)
		ft=maxf(ft,rider.front_pressure)
		rt=maxf(rt,rider.rear_pressure)
		body_advance=maxf(body_advance,rider.rider_forward)
		if rider.speed<.14:
			m=position.z-rider.position.z
			t=i/120.
			break
	check(m>7. and m<105. and t>0. and not rider.fallen,"brakes upright")
	check(transfer>70. and pitch>.25 and fork>.003 and rear_drop<-.001,"weight transfer")
	check(body_advance>.009,"rider moves forward")
	if key=="front":check(ft>.44 and rt==0.,"front lever isolated")
	if key=="rear":check(rt>.23 and ft==0.,"rear pedal isolated")
	print("STOP ",code," ",test_name," m %.2f s %.2f pitch %.2f fork %.1f rear %.1f abs %d fall %s"%[m,t,pitch,fork*1000.,rear_drop*1000.,peak_abs,rider.fall_reason])
	return {"m":m,"s":t,"pitch_deg":pitch,"fork_mm":fork*1000.,"rear_mm":rear_drop*1000.,"transfer_N":transfer,"abs_ticks":peak_abs,"front_pressure":ft,"rear_pressure":rt,"rider_shift_m":body_advance}

func loss(overreach:=false) -> Dictionary:
	start("unassisted_overreach" if overreach else "unassisted_lock",57.,true,false)
	var slip:=0.
	var fall_s:=.0
	var roll:=0.
	for j in range(642):
		await physics_frame
		record(j)
		rider.controls(.0,.0,smoothstep(.367,.92,j/120.)*(1. if overreach else .455))
		if not overreach and j>161:rider.levers(1.,1.)
		slip=maxf(slip,absf(rider.wheels[0].slip))
		roll=maxf(roll,absf(rad_to_deg(rider.bank)))
		if rider.fallen and fall_s==.0:fall_s=j/120.
	if overreach:
		check(rider.fallen and absf(roll)>35.,"rider exceeds wet lean envelope")
	else:
		check(slip>.61 and rider.fallen and fall_s>161./120.,"wet lock leads to loss of balance after braking")
	var why:=rider.fall_reason
	rider.place(Transform3D(Basis.IDENTITY,Vector3(2,rider.spec.cg_height,0)))
	rider.controls(0,1,0)
	for i in range(95):await physics_frame
	check(not rider.fallen and absf(rider.bank)<.05 and rider.wheels[0].touching and rider.speed<.4,"upright recovery")
	return {"fall_s":fall_s,"reason":why,"slip":slip,"roll_deg":roll,"recovered":not rider.fallen}

func collision() -> Dictionary:
	start("contact",43.)
	var other:=Car.new()
	lab.add_child(other)
	other.place(Transform3D(Basis.IDENTITY,Vector3(.083,other.spec.cg_height,-13.)),8./3.6)
	var gain:=0.
	var fall_at:=0.
	for j in range(448):
		await physics_frame
		record(j)
		gain=maxf(gain,-other.linear_velocity.z-8./3.6)
		if rider.fallen and fall_at==0.:fall_at=j/120.
	check(gain>.38 and rider.impact_peak>300. and rider.car_contacts>0,"impact exchanged momentum")
	check(fall_at>.12 and rider.fall_reason=="impact","collision fall")
	return {"impulse_Ns":rider.impact_peak,"inferred":rider.impact_estimated,"target_gain_m_s":gain,"loss_s":fall_at,"reason":rider.fall_reason}

func run() -> void:
	var a:=OS.get_cmdline_user_args()
	output=a[0]
	trace=FileAccess.open(output.path_join("bikes-trace.csv"),FileAccess.WRITE)
	trace.store_csv_line(["bike","test","tick","x","y","z","kmh","lean_deg","requested_deg","bar_deg","counter_deg","yaw_deg","pitch_deg","load_f","load_r","fork_mm","rear_mm","side_f_rad","side_r_rad","long_f","long_r","front_brake","rear_brake","rider_side_m","rider_fore_m","rpm","gear","balance_Nm","fallen","impulse_Ns"])
	summary=FileAccess.open(output.path_join("bikes.csv"),FileAccess.WRITE)
	summary.store_csv_line(["model","dry60_m","wet60_m","front_m","rear_m","fork_mm","rear_mm","counter_deg","lean_deg","exit_deg","collision_Ns","wet_loss_s"])
	for i in fleet.entries("bike"):
		fleet.index=i
		code=fleet.selected().id
		var data:={}
		data.walk=await steering(11.,.41,false,true)
		data.turn=await steering(56.,.592,false,true)
		data.rain=await steering(48.,.669,true,true)
		data.manual=await steering(72.,.497,false,false)
		data.dry=await braking("both",false)
		data.wet=await braking("both",true)
		data.front=await braking("front",false)
		data.rear=await braking("rear",false)
		check(data.wet.m>data.dry.m*1.22 and data.rear.m>data.front.m,"longer wet and rear-only stops")
		data.lock=await loss()
		data.overreach=await loss(true)
		data.maximum=await steering(67.,1.,false,true)
		data.maximum_wet=await steering(67.,1.,true,true)
		data.impact=await collision()
		results[code]=data
		var row:=PackedStringArray([code])
		for value in [data.dry.m,data.wet.m,data.front.m,data.rear.m,data.dry.fork_mm,data.dry.rear_mm,data.turn.counter_deg,data.turn.lean_deg,data.turn.exit_deg,data.impact.impulse_Ns,data.lock.fall_s]:
			row.append("%.4f"%value)
		summary.store_csv_line(row)
		print("BIKE ",",".join(row))
	trace.close()
	summary.close()
	var f:=FileAccess.open(output.path_join("bikes.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify({"engine":Engine.get_version_info().string,"rate":Engine.physics_ticks_per_second,"checks":tests,"failed":failures,"results":results},"  ",true,false))
	f.close()
	print("BIKES_",("OK" if failures==0 else "FAIL")," checks=",tests," failed=",failures," ticks=",tick_count)
	quit(int(failures>0))
