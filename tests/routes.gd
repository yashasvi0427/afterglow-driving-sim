extends SceneTree
## Both ways on both roads. End gates are inside the closure barriers.
const Drive=preload("res://src/game/drive.gd")
const Pilot=preload("res://tests/pilot.gd")
var g:Drive
var path:=""
var entries:Dictionary={}
var recording:FileAccess
var failed:=0
var ticks:=0
var reset_count:=0
var called:=false

func _initialize() -> void:
	call_deferred("run")

func trip(back:bool) -> void:
	var course:=g.course
	var pilot:=Pilot.new()
	pilot.bind(g,back,49. if course.mountain else 70.)
	var id:=("jibhi" if course.mountain else "marine")+("_return" if back else "_out")
	var start:=course.length-12. if back else 12.
	pilot.ending=12. if back else course.length-12.
	var lane_offset:=pilot.centre(start)-course.lane(start,back)
	g.spawn(start,back,0,lane_offset)
	var car:=g.player
	var max_error:=0.
	var worst:=start
	var max_roll:=0.
	var speed:=0.
	var hits:=0
	var first_hit:=-1.
	var no_contact:=0
	var t:=0
	var rms:=0.
	var next:=200.
	var offset:=0.
	var wrong:=0
	var stopped:=0
	var highest:=0.
	var lowest:=0.
	var cases:=[]
	reset_count=0
	while t<(165000 if course.mountain else 54000):
		pilot.follow()
		await physics_frame
		t+=1
		ticks+=1
		var error:=absf(pilot.error)
		var d:=g.station
		if error>max_error:
			max_error=error
			worst=d
		rms+=error*error
		speed=maxf(speed,car.speed)
		max_roll=maxf(max_roll,absf(rad_to_deg(car.rotation.z)))
		highest=maxf(highest,car.global_position.y)
		lowest=minf(lowest,car.global_position.y)
		if g.hits>hits:
			hits=g.hits
			if first_hit<0.: first_hit=d
			if cases.size()<5: cases.append([d,g.lateral,car.impact_zone,car.impact_peak])
		if car.wheels.all(func(w): return not w.touching): no_contact+=1
		if course.mountain:
			if g.lateral*pilot.sign_d>0.: wrong+=1
		elif not course.in_gap(d):
			if (g.lateral<course.value(course.left,d))==back: wrong+=1
		if absf(car.forward_speed)<.35: stopped+=1
		else: stopped=0
		if recording and t%12==0:
			var row:=PackedStringArray([id,str(t)])
			for v in [d,g.lateral,pilot.error,car.speed*3.6,car.forward_speed,pilot.steer,pilot.throttle,pilot.brake,car.global_position.x,car.global_position.y,car.global_position.z,car.impact_peak]:
				row.append("%.4f"%v)
			recording.store_csv_line(row)
		if reset_count>0 or pilot.finished or stopped>440: break
	var report:={"station_start":start,"station_goal":pilot.ending,"station_final":g.station,"simulated_s":t/120.,"peak_kmh":speed*3.6,
		"max_lateral_error_m":max_error,"worst_station":worst,"rms_error_m":sqrt(rms/t),"roll_max_deg":max_roll,
		"impacts":hits,"first_hit":first_hit,"strike_samples":cases,"wrong_side_ticks":wrong,"recoveries":reset_count,"airborne_ticks":no_contact,
		"goal_reached":pilot.finished,"low_y":lowest,"high_y":highest}
	var ok:=pilot.finished and hits==0 and reset_count==0 and wrong==0 and no_contact<9 and max_error<1.21
	report["pass"]=ok
	if not ok: failed+=1
	print("ROUTE ",id," ",JSON.stringify(report))
	entries[id]=report
	save()

func save() -> void:
	if recording:
		recording.flush()
		var file:=FileAccess.open(path.path_join("routes.json"),FileAccess.WRITE)
		file.store_line(JSON.stringify({"version":Engine.get_version_info().string,"physics_hz":Engine.physics_ticks_per_second,"ticks":ticks,"failures":failed,"routes":entries},"  ",true,false))
		file.close()

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	if args.size()>0:
		path=args[0]
		DirAccess.make_dir_recursive_absolute(path)
		recording=FileAccess.open(path.path_join("routes.csv"),FileAccess.WRITE)
		recording.store_line("trip,tick,station_m,lateral_m,error_m,speed_kmh,forward_mps,rack_command,throttle,brake,x,y,z,peak_Ns")
	var start:=Time.get_ticks_msec()
	g=Drive.new()
	g.graphics=args.has("art")
	root.add_child(g)
	g.recovered.connect(func(_d:float,_back:bool): reset_count+=1)
	for region in ["marine","jibhi"]:
		if region=="jibhi": g.command(KEY_3)
		for back in [false,true]: await trip(back)
	if recording: recording.close()
	print("ROUTES ",ticks," ticks, ",failed," failures, wall seconds ",(Time.get_ticks_msec()-start)*.001)
	if failed==0: print("ROUTES_OK")
	quit(int(failed>0))
