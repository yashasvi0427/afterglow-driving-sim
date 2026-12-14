extends SceneTree
## Wall-clock benchmark for a real display. Do not use --fixed-fps or --write-movie.
const Drive=preload("res://src/game/drive.gd")
const FrameLog=preload("res://src/presentation/frame_log.gd")
const Pilot=preload("res://tests/pilot.gd")
var game:Drive
var pilot:=Pilot.new()
var folder:=""
var frames:=90
var summary:Dictionary={}
var csv:FileAccess
var active:=false
var steps:=0

func _initialize() -> void:
	call_deferred("run")

func _physics_process(_dt:float) -> bool:
	if active:
		pilot.follow()
		steps+=1
	return false

func resident() -> Dictionary:
	var result:Dictionary={}
	if OS.get_name()=="Linux":
		var f:=FileAccess.open("/proc/self/status",FileAccess.READ)
		if f:
			while not f.eof_reached():
				var line:=f.get_line()
				for key in ["VmHWM","VmRSS"]:
					if line.begins_with(key):
						result[key+"_MiB"]=line.split(":")[1].strip_edges().split(" ")[0].to_float()/1024.
			f.close()
	if OS.get_static_memory_usage()>0:
		result["godot_tracked_MiB"]=OS.get_static_memory_usage()/1048576.
	return result

func measure(hill:bool,eco:bool) -> void:
	var key:=("jibhi" if hill else "marine")+("_economy" if eco else "_quality")
	var build:=Time.get_ticks_usec()
	if game==null:
		game=Drive.new()
		root.add_child(game)
	if hill!=game.course.mountain:
		game.command(KEY_3 if hill else KEY_1)
	if eco!=game.hud.economy: game.command(KEY_P)
	var build_ms:=(Time.get_ticks_usec()-build)*.001
	pilot.bind(game,false,31. if hill else 51.)
	var d:=2754. if hill else 807.
	var offset:=pilot.centre(d)-game.course.lane(d)
	game.spawn(d,false,29. if hill else 46.,offset)
	game.hud.run_age=18.
	active=true
	# Driver and rendering stay enabled, including the UI, car and shadows.
	for i in range(14): await RenderingServer.frame_post_draw
	var times:=PackedFloat64Array()
	var calls:=PackedFloat64Array()
	var primitives:=PackedFloat64Array()
	var begin:=Time.get_ticks_usec()
	var prev:=begin
	var first_tick:=steps
	var begin_m:=game.station
	for i in range(frames):
		await RenderingServer.frame_post_draw
		var now:=Time.get_ticks_usec()
		var ms:=(now-prev)*.001
		prev=now
		times.append(ms)
		calls.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		primitives.append(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		csv.store_line("%s,%d,%.3f,%d,%d,%.3f,%.2f,%d"%[key,i,ms,calls[-1],primitives[-1],game.station,game.player.speed*3.6,steps-first_tick])
	var wall_seconds:=(prev-begin)*.000001
	active=false
	times.sort()
	calls.sort()
	primitives.sort()
	var result:={"frames":frames,"wall_s":wall_seconds,"fps":frames/wall_seconds,"frame_ms_mean":wall_seconds*1000./frames,
		"frame_ms_p50":FrameLog.percentile(times,.5),"frame_ms_p95":FrameLog.percentile(times,.95),"frame_ms_p99":FrameLog.percentile(times,.99),"frame_ms_max":times[-1],
		"cpu_ticks":steps-first_tick,"steps_per_s":(steps-first_tick)/wall_seconds,
		"calls_p50":FrameLog.percentile(calls,.5),"primitives_p50":FrameLog.percentile(primitives,.5),"primitives_max":primitives[-1],
		"3d_scale_setting":root.scaling_3d_scale,"msaa_enum":root.msaa_3d,"load_or_switch_ms":build_ms,
		"memory":resident(),"station_initial_m":begin_m,"station_final_m":game.station,"hits":game.hits}
	summary[key]=result
	print("PROFILE ",key," ",JSON.stringify(result))
	csv.flush()
	save()

func save() -> void:
	var file:=FileAccess.open(folder.path_join("performance.json"),FileAccess.WRITE)
	var meta:={"os":OS.get_name(),"processor":OS.get_processor_name(),"adapter":RenderingServer.get_video_adapter_name(),
		"renderer":RenderingServer.get_current_rendering_method(),"version":Engine.get_version_info().string,"display":DisplayServer.get_name(),
		"width":root.size.x,"height":root.size.y,"warmup_frames":14,"physics_hz":Engine.physics_ticks_per_second,
		"physics_cap_per_frame":Engine.max_physics_steps_per_frame,"runs":summary}
	file.store_line(JSON.stringify(meta,"  ",true,false))
	file.close()

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	if args.is_empty() or DisplayServer.get_name()=="headless":
		print("Run graphically, pass a results directory and optional sample count")
		quit(1)
		return
	folder=args[0]
	if args.size()>1: frames=clampi(int(args[1]),5,12000)
	DirAccess.make_dir_recursive_absolute(folder)
	csv=FileAccess.open(folder.path_join("frames.csv"),FileAccess.WRITE)
	csv.store_line("profile,frame,real_ms,draw_calls,primitives,station_m,kmh,sim_ticks_elapsed")
	for hill in [false,true]:
		for eco in [false,true]:
			await measure(hill,eco)
	csv.close()
	# Yield to the mix thread outside the timed region, as in the movie
	# harness. Do not exit from inside a post-draw signal with audio active.
	if game.motor:
		game.motor.silence()
		for i in range(8): await process_frame
	print("PERFORMANCE_OK")
	quit()
