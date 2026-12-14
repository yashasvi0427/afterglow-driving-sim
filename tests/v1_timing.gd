extends "res://tests/v1_camera.gd"
## This is a wall-clock test. Never pass --fixed-fps or --write-movie.
## One fresh process per quality level. Full production view, normal
## traffic, same player and start. Exclude loading and shader warmup.
var settings:=0
var sample_count:=60

func rss() -> int:
	if OS.get_name()!="Linux":return -1
	var f:=FileAccess.open("/proc/self/status",FileAccess.READ)
	if not f:return -1
	for i in range(45):
		var row:=f.get_line()
		if row.begins_with("VmRSS:"):return row.replace("\t"," ").split(" ",false)[1].to_int()*1024
	return -1

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	dest=args[0]
	settings=clampi(int(args[1]),0,2) if args.size()>1 else 1
	if args.size()>2:sample_count=clampi(int(args[2]),24,1800)
	var boot:=Time.get_ticks_usec()
	Engine.max_fps=0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	game=Game.new()
	game.testing=true
	root.add_child(game)
	game.driver.override_inputs=true
	game.density=2
	game.range_level=1
	game.quality=settings
	game.apply_quality()
	await wait_frames(4)
	var start:=Time.get_ticks_usec()
	game.urban.traffic_flow.rng.seed=205
	var launch:=await interior_launch(1,"Lower Parel")
	if not launch or game.page!="drive":
		printerr("FAIL drive not ready")
		quit(2)
		return
	# Hands off. Holding the combined brake/reverse pedal at rest
	# for more than .43 s engages reverse on the production gearbox.
	game.driver.manual(.0,.0,.0)
	game.hud.run_age=15.
	var spawned:=Time.get_ticks_usec()
	await wait_frames(23)
	await RenderingServer.frame_post_draw
	if game.driver.backwards or game.player.speed>.38 or game.player.impact_count:
		printerr("FAIL renderer warmup moved the driver")
		quit(3)
		return
	var cpu_start:=game.urban.generated_us
	var stream_start:=game.urban.loaded
	var region:=game.player.global_position
	var initial_ticks:=Engine.get_physics_frames()
	var results:=PackedFloat64Array()
	var times:=[]
	var peak_rss:=rss()
	var rsum:=0.
	var render:=0.
	var phys:=0.
	var objects:=0.
	var total:=.0
	var major:=0
	var warm:=Time.get_ticks_usec()
	var last:=warm
	for i in range(sample_count):
		var v:=game.player.speed
		game.driver.manual(clampf((6.4-v)*.26,.0,.45),clampf((v-6.64)*.32,.0,.48),.0)
		await RenderingServer.frame_post_draw
		var now:=Time.get_ticks_usec()
		var millis:=(now-last)*.001
		last=now
		total+=millis
		var triangles:=Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
		var calls:=Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		var cpu:=Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)*1000.
		var obj:=Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)
		render+=calls
		objects+=obj
		phys+=cpu
		if i%10==0:peak_rss=maxi(peak_rss,rss())
		if millis>33.3334:major+=1
		results.append(millis)
		rsum+=triangles
		times.append([i,millis,Engine.get_physics_frames()-initial_ticks,v*3.6,game.urban.cells.size(),game.urban.traffic_flow.residents.size(),calls,triangles,cpu])
	results.sort()
	var preset:String=game.NAMES[settings]
	var stem:=dest.path_join("render-"+preset)
	var trace:=FileAccess.open(stem+".csv",FileAccess.WRITE)
	trace.store_csv_line(["frame","wall_ms","ticks_since_start","kmh","loaded_cells","traffic","calls","primitives","godot_physics_ms"])
	for row in times:trace.store_csv_line(PackedStringArray(row))
	trace.close()
	var stats:={"preset":preset,"start":"Lower Parel","model":game.fleet.selected().id,"density":game.density,"distance":game.range_level,"frames":sample_count,
		"resolution":[root.size.x,root.size.y],"viewport_scale":root.scaling_3d_scale,"msaa":root.msaa_3d,
		"device":RenderingServer.get_video_adapter_name(),"driver":RenderingServer.get_current_rendering_driver_name(),
		"window_vsync":DisplayServer.window_get_vsync_mode(),"boot_ms":(start-boot)*.001,"location_ms":(spawned-start)*.001,"warmup_ms":(warm-spawned)*.001,
		"wall_s":total*.001,"fps":sample_count*1.e3/total,"frame_ms":total/sample_count,
		"median_ms":results[sample_count/2],"p95_ms":results[ceili(.95*sample_count)-1],"worst_ms":results[-1],"over_33ms":major,
		"physics_ticks":Engine.get_physics_frames()-initial_ticks,"simulated_m":region.distance_to(game.player.global_position),
		"max_sample_rss_bytes":peak_rss,"godot_static_bytes":OS.get_static_memory_usage(),"peak_static_bytes":OS.get_static_memory_peak_usage(),
		"visual_memory":Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED),
		"mean_draw_calls":render/sample_count,"mean_primitives":rsum/sample_count,"mean_objects":objects/sample_count,
		"mean_physics_monitor_ms":phys/sample_count,"streamed":game.urban.loaded-stream_start,"stream_work_us":game.urban.generated_us-cpu_start,
		"city":game.urban.measurements(),"traffic":game.urban.traffic_flow.report(),"collisions":game.player.impact_count}
	var f:=FileAccess.open(stem+".json",FileAccess.WRITE)
	f.store_string(JSON.stringify(stats,"\t"))
	f.close()
	var good:=game.page=="drive" and game.urban.faults==0 and game.player.impact_count==0 and not game.driver.backwards and sample_count>20 and rsum>20000 and render>10 and total>0.
	print("TIMING_OK " if good else "TIMING_FAILED ",preset," ",JSON.stringify(stats))
	await shot("Profile-"+preset)
	quit(int(not good or flags>0))
