extends SceneTree
## Stress repeated region unloads against a packaged game, outside res://.
## This is a short resource-retention check. Fixed-fps is unsuitable for FPS.
var g
var out:String
var cycles:int
var history:Array=[]
var problems:Array[String]=[]
var results:={}
var version:String=Engine.get_version_info().string

func _initialize() -> void:
	call_deferred("check_all")

func validate(valid:bool,message:String) -> void:
	if not valid:
		problems.append(message)
		printerr("FAIL ",message)

func memory() -> Dictionary:
	var state:={"nodes":int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"objects":int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		"resources":int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
		"orphan_nodes":int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
		"render_mem_MiB":Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)/1048576.,
		"tracked_MiB":OS.get_static_memory_usage()/1048576.}
	if OS.get_name()=="Linux":
		var f:=FileAccess.open("/proc/self/status",FileAccess.READ)
		if f:
			while not f.eof_reached():
				var row:=f.get_line()
				if row.begins_with("VmRSS:") or row.begins_with("VmHWM:"):
					state[row.split(":")[0]+"_MiB"]=row.split(":")[1].strip_edges().split(" ")[0].to_float()/1024.
			f.close()
	return state

func save() -> void:
	var file:=FileAccess.open(out.path_join("switches.json"),FileAccess.WRITE)
	file.store_line(JSON.stringify({"cycles":cycles,"engine":version,"adapter":RenderingServer.get_video_adapter_name(),
		"display":DisplayServer.get_name(),"fixed_cadence":30,"warmup_cycles":2,"samples":history,"regions":results,"failures":problems},"  ",true,false))
	file.close()

func check_all() -> void:
	var args:=OS.get_cmdline_user_args()
	out=args[0]
	cycles=int(args[1])
	if cycles<4 or cycles>40: quit(2); return
	if DisplayServer.get_name()=="headless": quit(2); return
	var scene=load(ProjectSettings.get_setting("application/run/main_scene"))
	g=scene.instantiate()
	root.add_child(g)
	for frame in range(6): await RenderingServer.frame_post_draw
	var controller=g.player
	var cab=g.taxi
	for cycle in range(cycles):
		for region in ["jibhi","marine"]:
			var departed:WeakRef=weakref(g.area)
			var old_road:WeakRef=weakref(g.road)
			var old_course:WeakRef=weakref(g.course)
			var started:=Time.get_ticks_usec()
			g.command(KEY_3 if region=="jibhi" else KEY_1)
			var load_ms:=(Time.get_ticks_usec()-started)/1000.
			for frame in range(5): await RenderingServer.frame_post_draw
			validate(departed.get_ref()==null and old_road.get_ref()==null and old_course.get_ref()==null,"region objects released "+region+" "+str(cycle))
			validate(g.course.mountain==(region=="jibhi") and g.road.track==g.course and g.chase.target==controller,"scene references "+region)
			validate(controller==g.player and cab==g.taxi and controller.wheels.size()==4,"preserved chassis")
			validate(controller.global_position.is_finite() and g.hits==0 and controller.speed<.25,"valid post-load pose")
			var m:=memory()
			m["region"]=region
			m["cycle"]=cycle+1
			m["load_command_ms"]=load_ms
			history.append(m)
			print("SWAP ",cycle+1," ",region," ",JSON.stringify(m))
			save()
	for name in ["marine","jibhi"]:
		var samples:=history.filter(func(q):return q.region==name and q.cycle>=3)
		var summary:={}
		for key in ["nodes","objects","resources","orphan_nodes","render_mem_MiB","tracked_MiB","VmRSS_MiB","VmHWM_MiB"]:
			if not samples[0].has(key): continue
			var values:=samples.map(func(q):return q[key])
			summary[key]={"min":values.min(),"max":values.max(),"last_minus_first":values[-1]-values[0]}
		results[name]=summary
		validate(summary.nodes.max==summary.nodes.min,"constant repeated node count "+name)
		validate(summary.orphan_nodes.max==summary.orphan_nodes.min,"constant orphan count "+name)
	save()
	if problems.is_empty():print("SWITCHES_OK ",cycles*2," changes")
	quit(int(not problems.is_empty()))
