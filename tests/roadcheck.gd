extends SceneTree
## Integration checks for the playable roads, shortcuts and trial director.
const Pilot=preload("res://tests/pilot.gd")
const Drive = preload("res://src/game/drive.gd")
var g: Drive
var checks:=0
var failures: Array[String]=[]
var results:Dictionary={}
var output:=""
var ticks:=0
var trace:FileAccess
var phase:="control"

func _initialize() -> void:
	call_deferred("run")

func check(ok:bool,label:String) -> void:
	checks+=1
	if not ok:
		failures.append(label)
		print("FAIL ",label)

func sample(seconds:float) -> Dictionary:
	var max_bump:=0.
	var max_steer:=0.
	var max_roll:=0.
	var lost:=0
	var max_speed:=0.
	var min_speed:=0.
	var max_yaw:=0.
	var car:=g.player
	var begin:=car.global_position
	var p0:=g.station
	var early:=Vector2.ZERO
	var late:=Vector2.ZERO
	var hit:=-1
	var peak_offset:=0.
	var peak_tangent:=0.
	var cab_s:=g.cab_station
	var cab_error:=0.
	var cab_speed:=0.
	for k in range(roundi(120.*seconds)):
		await physics_frame
		ticks+=1
		var fl:=car.wheels[0]
		max_bump=maxf(max_bump,fl.compression-car.spec.droop(true))
		max_steer=maxf(max_steer,absf(car.steer))
		max_roll=maxf(max_roll,absf(car.rotation.z))
		max_speed=maxf(max_speed,car.forward_speed)
		min_speed=minf(min_speed,car.forward_speed)
		max_yaw=maxf(max_yaw,absf(car.angular_velocity.y))
		if k>8 and not fl.touching: lost+=1
		peak_offset=maxf(peak_offset,absf(g.lateral-g.course.lane(g.station,g.on_return)))
		peak_tangent=maxf(peak_tangent,absf(car.global_basis.x.dot(car.linear_velocity)))
		if g.cab_active:
			cab_error=maxf(cab_error,absf(g.cab_error))
			cab_speed=maxf(cab_speed,g.taxi.speed)
		if hit<0 and car.car_contacts>0: hit=k
		var speeds:=Vector2(car.speed,g.taxi.speed)*3.6
		if hit<0: early=speeds
		if hit>=0 and k==hit+3: late=speeds
		if trace:
			var row:=PackedStringArray([phase,str(k)])
			for v in [g.station,g.lateral,car.speed*3.6,g.taxi.speed*3.6,car.forward_speed,car.steer,car.angular_velocity.y,car.rotation.z,car.brake,car.rpm,fl.compression,fl.load,car.impact_peak]:
				row.append("%.5f"%v)
			trace.store_csv_line(row)
	var report:={"start_m":p0,"end_m":g.station,"s":seconds,"kmh":car.speed*3.6,"peak_kmh":max_speed*3.6,"min_kmh":min_speed*3.6,
		"delta_m":car.global_position.distance_to(begin),"offset_peak_m":peak_offset,"bump_mm":1000.*max_bump,"no_fl_ticks":lost,"steer_deg":rad_to_deg(max_steer),
		"roll_deg":rad_to_deg(max_roll),"yaw_peak_rad_s":max_yaw,"peak_lateral_mps":peak_tangent,"impulse_Ns":car.impact_peak,"region":car.impact_zone,
		"cab_station_delta_m":g.cab_station-cab_s,"cab_max_error_m":cab_error,"cab_peak_kmh":3.6*cab_speed,
		"cab_contact_tick":hit,"message":g.hud.challenge}
	if hit>=0:
		report["approach_kmh"]=[early.x,early.y]
		report["exit_kmh"]=[late.x,late.y]
	results[phase]=report
	print("DRIVE ",phase," %.2f m Δ   %.2f km/h   %.2f mm   "%[report.delta_m,report.kmh,report.bump_mm],report.message," ",report.region)
	return report

func press(k:Key) -> void:
	var e:=InputEventKey.new()
	e.physical_keycode=k
	e.keycode=k
	e.pressed=true
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	e=e.duplicate()
	e.pressed=false
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func key_state(k:Key,pressed:bool) -> void:
	var e:=InputEventKey.new()
	e.physical_keycode=k
	e.keycode=k
	e.pressed=pressed
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func keys_and_timing() -> void:
	# Held key events exercise the input layer in addition to manual pedals.
	g.driver.override_inputs=false
	g.command(KEY_1)
	phase="keyboard"
	key_state(KEY_W,true)
	var accel:=await sample(1.49)
	key_state(KEY_W,false)
	check(accel.peak_kmh>9.5,"physical W reaches powertrain")
	key_state(KEY_A,true)
	phase="keyboard_steer"
	await sample(.147)
	check(g.player.steer<-.036,"physical A reaches rack")
	key_state(KEY_A,false)
	key_state(KEY_S,true)
	key_state(KEY_SPACE,true)
	phase="keyboard_brake"
	var stop:=await sample(2.12)
	check(stop.kmh<1. and g.player.direction==1 and g.player.handbrake>.9,"S and Space hold without reversing")
	key_state(KEY_SPACE,false)
	key_state(KEY_S,false)
	press(KEY_B)
	for k in range(9): await process_frame
	check(g.recorder.on and g.recorder.samples.size()>=5,"frame sample runs")
	press(KEY_B)
	await process_frame
	check(not g.recorder.on and g.recorder.written and g.recorder.report.p95_ms>0,"B saves actual frame intervals")
	press(KEY_B)
	await process_frame
	press(KEY_P)
	await process_frame
	check(not g.recorder.on and g.hud.economy and root.msaa_3d==Viewport.MSAA_DISABLED,"profile change cancels sample")
	press(KEY_P)
	await process_frame
	check(not g.hud.economy and root.msaa_3d==Viewport.MSAA_2X,"P restores quality")
	g.driver.override_inputs=true

func operator_checks() -> void:
	check(g.course.mountain==false and g.station>200.,"boots near M02")
	g.driver.override_inputs=true
	phase="start"
	var still:=await sample(.66)
	check(still.delta_m<.075,"start holds")
	g.driver.manual(1,0,0)
	phase="accelerate"
	var gas:=await sample(2.9)
	check(gas.cab_station_delta_m< -14. and gas.cab_max_error_m<.63 and gas.cab_peak_kmh>19.,"cab follows the opposite carriageway")
	check(gas.peak_kmh>29. and gas.delta_m>12.,"accelerator moves chassis")
	g.driver.manual(0,0,1)
	phase="right"
	var turn:=await sample(.31)
	check(turn.steer_deg>6 and turn.yaw_peak_rad_s>.23,"digital steering")
	g.driver.manual(0,1,0)
	phase="reverse"
	var rev:=await sample(2.52)
	check(rev.min_kmh< -2. and g.player.direction==-1,"brake, stop and reverse")
	press(KEY_R)
	await process_frame
	check(g.player.direction==1 and g.player.speed<.1,"R resets speed")
	press(KEY_T)
	await process_frame
	check(g.on_return and g.lateral>g.course.value(g.course.left,g.station),"T left lane on return")
	press(KEY_C)
	await process_frame
	check(g.chase.mode==1 and g.chase.current,"C changes camera")
	press(KEY_ESCAPE)
	await process_frame
	check(paused and g.hud.pause_card,"Roadbook pauses")
	var last:=g.player.global_position
	for i in range(4): await process_frame
	check(last==g.player.global_position,"vehicle stationary while paused")
	press(KEY_G)
	await process_frame
	check(is_instance_valid(g.study) and g.study.points.size()==9,"location study")
	press(KEY_G)
	await process_frame
	check(not paused and not g.study,"resume from location study")
	if paused: g.set_pause(false)
	press(KEY_2)
	await process_frame
	check(g.on_return and absf(g.station-g.course.mark(137188112)-83.)<1.,"M03 approach")
	g.chase.mode=0
	g.driver.manual(.65,0,0)
	phase="return"
	var go:=await sample(2.4)
	check(go.end_m+5.<go.start_m,"return route direction")
	g.driver.manual(0,0,0)
	press(KEY_H)
	press(KEY_F3)
	await process_frame
	check(g.hud.quiet and g.hud.diagnostic,"HUD toggles")
	press(KEY_H)
	press(KEY_F3)

func pickup_checks() -> void:
	press(KEY_7)
	await process_frame
	if not g.practice:
		check(false,"key 7")
		return
	var zone:=g.practice
	var at:=zone.station
	var x:=zone.lane(at)
	check(not g.course.in_gap(at,8.),"box clear of junction")
	check(zone.classify(at,g.course.lane(at),-1.,0.,true)!="Holding","pickup across divider rejected")
	check(zone.classify(at,x,1.,0.,true)!="Holding","wrong heading rejected")
	check(zone.classify(at,x+1.9,-1.,0.,true)!="Holding","footway rejected")
	check(zone.classify(at,x,-1.,4.,true)!="Holding","passing through rejected")
	check(zone.classify(at,x,-1.,0.,false)!="Holding","upturned rejected")
	var drive:=Pilot.new()
	drive.bind(g,true,38.)
	drive.ending=at
	var peak:=0.
	var anchor:=g.station
	var t:=0
	for k in range(2650):
		if drive.finished:
			g.driver.manual(0.,0.,0.,1.)
		else:
			drive.follow()
		await physics_frame
		t+=1
		ticks+=1
		peak=maxf(peak,g.player.speed)
		if zone.done or g.hits>0: break
	var observation:={"start_m":anchor,"target_m":at,"end_m":g.station,"box_error_m":g.lateral-x,
		"seconds":t/120.,"kmh":g.player.speed*3.6,"peak_kmh":peak*3.6,"dwell_s":zone.linger,
		"prompt":zone.prompt,"hits":g.hits,"taxi_hits":g.taxi.impact_count,"taxi_distance_m":g.taxi.driven_distance}
	print("PICKUP ",JSON.stringify(observation))
	results["pickup"]=observation
	check(zone.done and drive.finished and absf(g.station-at)<1.1 and g.hits==0,"pickup using pedals and steering")
	check(g.taxi.impact_count==0 and g.taxi.driven_distance>86.,"cab passes during approach")
	g.driver.manual(0,0,0)
	press(KEY_R)
	await process_frame
	check(not g.practice and not g.hud.pickup,"pickup cancelled on reset")

func trials() -> void:
	g.driver.manual(0,0,0)
	g.command(KEY_4)
	phase="contact"
	var hit:=await sample(3.75)
	check(hit.cab_contact_tick>0 and hit.impulse_Ns>1200.,"taxi contact")
	check(hit.region.begins_with("front"),"front bumper detection")
	g.command(KEY_5)
	phase="dry"
	var dry:=await sample(3.5)
	check(dry.kmh<.5 and dry.delta_m>13. and dry.delta_m<22.,"road dry stop")
	g.command(KEY_V)
	g.command(KEY_5)
	phase="wet"
	var wet:=await sample(4.4)
	check(wet.kmh<.65 and wet.delta_m>dry.delta_m*1.36,"road wet stop")
	g.command(KEY_V)
	g.command(KEY_6)
	phase="kerb"
	var edge:=await sample(3.76)
	check(edge.bump_mm>45. and edge.roll_deg>1.76,"kerb compliance")
	check(edge.kmh<1 and edge.impulse_Ns<30.,"kerb run stops clear of obstacles")

func hill_start() -> void:
	g.command(KEY_3)
	phase="hill_hold"
	var hold:=await sample(1.4)
	check(g.course.mountain and hold.delta_m<.145,"hill standstill")
	g.driver.manual(.84,0,0)
	phase="hill_drive"
	var hill:=await sample(2.45)
	check(hill.end_m>hill.start_m+6. and hill.no_fl_ticks<20,"hill launch")
	g.command(KEY_T)
	g.driver.manual(.28,0,0)
	phase="descent"
	var descent:=await sample(1.47)
	check(descent.end_m<descent.start_m,"downhill progression")
	g.command(KEY_1)
	check(not g.course.mountain and g.station<300,"reload waterfront")

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	if args.size()>0:
		output=args[0]
		DirAccess.make_dir_recursive_absolute(output)
		trace=FileAccess.open(output.path_join("road.csv"),FileAccess.WRITE)
		trace.store_line("phase,tick,station_m,lateral_m,kmh,cab_kmh,forward_mps,steer_rad,yaw_rate,roll_rad,brake,rpm,fl_compression_m,fl_load_N,impulse_Ns")
	g=Drive.new()
	g.graphics=args.has("art")
	root.add_child(g)
	await operator_checks()
	await pickup_checks()
	await trials()
	await hill_start()
	if not output.is_empty():
		g.recorder.result_path=output.path_join("timing_smoke.json")
		await keys_and_timing()
	print("ROAD_CHECK ",checks," checks ",failures.size()," failures ",ticks," ticks")
	var report:={"version":Engine.get_version_info().string,"physics_hz":Engine.physics_ticks_per_second,"checks":checks,"failures":failures,"ticks":ticks,"results":results}
	if trace:
		trace.close()
		var file:=FileAccess.open(output.path_join("road.json"),FileAccess.WRITE)
		file.store_line(JSON.stringify(report,"  ",true,false))
		file.close()
	if failures.is_empty(): print("ROAD_CHECK_OK")
	quit(int(not failures.is_empty()))
