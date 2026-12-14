extends SceneTree
## A closed, fictional level runway. Accelerate all vehicles together in
## independent lanes with the full production solver. No speed target is fed in.
const Fleet=preload("res://src/v1/fleet.gd")
const Car=preload("res://src/vehicle/car.gd")
var fleet:=Fleet.new()
var cars:Array[Car]=[]
var table:Array[Dictionary]=[]
var csv:FileAccess
var timing:FileAccess
var folder:String
var failures:=0
var count:=0

func _initialize() -> void:
	go.call_deferred()

func check(ok:bool,s:String) -> void:
	count+=1
	if not ok:
		failures+=1
		printerr("FAIL ",s)

func go() -> void:
	var args:=OS.get_cmdline_user_args()
	folder=args[0]
	var strict:=args.has("strict")
	var ticks:=120*180
	if args.has("quick"):ticks=120*90
	var lane:=StaticBody3D.new()
	var floor_shape:=BoxShape3D.new()
	floor_shape.size=Vector3(640,2,26000)
	var solid:=CollisionShape3D.new()
	solid.shape=floor_shape
	lane.add_child(solid)
	root.add_child(lane)
	lane.position=Vector3(0,-1,-12740.)
	csv=FileAccess.open(folder.path_join("powertrain.csv"),FileAccess.WRITE)
	csv.store_csv_line(["vehicle","seconds","km_h","x_m","z_m","gear","rpm","load_front_N","load_rear_N","slip_f","slip_r","TCS","pitch_deg","up_y"])
	timing=FileAccess.open(folder.path_join("speeds.csv"),FileAccess.WRITE)
	timing.store_csv_line(["vehicle","s_0_60","s_0_100","s_0_160","peak_kmh","end_kmh","range_final_10s_kmh","last_gear","max_rpm","peak_hp","peak_nm","TCS_ticks","highest_pitch_deg","max_lateral_m"])
	for i in range(fleet.records.size()):
		var row:Dictionary=fleet.records[i]
		if args.has("cars") and row.kind!="car":continue
		if args.has("bikes") and row.kind!="bike":continue
		fleet.index=i
		var vehicle:=fleet.create_vehicle()
		root.add_child(vehicle)
		cars.append(vehicle)
		var x:float=12.*(i-5)
		vehicle.place(Transform3D(Basis.IDENTITY,Vector3(x,vehicle.spec.cg_height,0)))
		vehicle.controls(0,1,0)
		var hp:=0.
		var nm:=0.
		for rpm in range(roundi(vehicle.spec.idle_rpm),roundi(vehicle.spec.redline)):
			var torque:=vehicle.spec.torque_at(rpm)
			hp=maxf(hp,rpm*torque/7120.909)
			nm=maxf(nm,torque)
		table.append({"id":row.id,"spec":row,"x":x,"prev":0.,"t60":0.,"t100":0.,"t160":0.,"peak":0.,"low":999.,"high":0.,"gear":1,"rpm":0.,"hp":hp,"nm":nm,"tcs":0,"pitch":0.,"drift":0.})
	for j in range(115):await physics_frame
	for c in cars:c.controls(1,0,0)
	var start:=Time.get_ticks_usec()
	for j in range(1,ticks+1):
		await physics_frame
		for i in range(cars.size()):
			var c:=cars[i]
			var data:=table[i]
			var speed:=c.speed*3.6
			for goal in [60,100,160]:
				if speed>=goal and data.prev<goal and data["t"+str(goal)]==0.:
					data["t"+str(goal)]=(j-1.+(goal-data.prev)/maxf(speed-data.prev,.0000001))/120.
			data.prev=speed
			data.peak=maxf(data.peak,speed)
			data.gear=maxi(data.gear,c.gear)
			data.rpm=maxf(data.rpm,c.rpm)
			data.pitch=maxf(data.pitch,absf(rad_to_deg(c.rotation.x)))
			data.drift=maxf(data.drift,absf(c.position.x-data.x))
			var tcs:=false
			for w in c.wheels:tcs=tcs or w.drive_limited
			data.tcs+=int(tcs)
			if j>ticks-1200:
				data.low=minf(data.low,speed)
				data.high=maxf(data.high,speed)
			if j%24==0 or j==1:
				csv.store_csv_line([data.id,"%.5f"%(j/120.),"%.5f"%speed,"%.4f"%c.position.x,"%.3f"%c.position.z,str(c.gear),"%.1f"%c.rpm,"%.1f"%c.load_front,"%.1f"%c.load_rear,"%.5f"%c.wheels.front().slip,"%.5f"%c.wheels.back().slip,str(int(tcs)),"%.4f"%rad_to_deg(c.rotation.x),"%.5f"%c.global_basis.y.y])
	csv.close()
	for i in range(cars.size()):
		var c:=cars[i]
		var row:=table[i]
		var span:float=row.high-row.low
		timing.store_csv_line([row.id,"%.3f"%row.t60,"%.3f"%row.t100,"%.3f"%row.t160,"%.3f"%row.peak,"%.3f"%row.prev,"%.4f"%span,str(row.gear),"%.1f"%row.rpm,"%.1f"%row.hp,"%.1f"%row.nm,str(row.tcs),"%.4f"%row.pitch,"%.3f"%row.drift])
		print("SPEED ",row.id," 0-60 %.2f 0-100 %.2f peak %.2f end %.2f delta %.2f G%d %.1f hp %.0f Nm drift %.3f"%[row.t60,row.t100,row.peak,row.prev,span,row.gear,row.hp,row.nm,row.drift])
		check(row.t60>0 and row.t60<23.,row.id+" reaches 60")
		check(c.global_basis.y.y>.95 and row.drift<2.,row.id+" stays in lane")
		check(row.gear>=3 and row.rpm<=c.spec.redline+195.,row.id+" shifts and limits")
		check(absf(row.spec.hp-row.hp)<1.5 and absf(row.spec.nm-row.nm)<1.5,row.id+" crank output")
		if strict:
			check(absf(row.spec.vmax-row.peak)<2.2 and span<2.1,row.id+" measured maximum")
			check(absf(row.spec.sprint-row.t100)<.21,row.id+" measured acceleration")
	timing.close()
	var seconds:=(Time.get_ticks_usec()-start)/1e6
	print("BENCH_",("OK" if failures==0 else "FAIL")," tests=",count," failures=",failures," vehicles=",cars.size()," ticks=",ticks," elapsed_s=",seconds," vehicle_steps_per_s=",ticks*cars.size()/seconds)
	quit(int(failures>0))
