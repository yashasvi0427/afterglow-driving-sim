extends "res://tests/v1_surface.gd"
## Scan the Sea Link's carriageways at much higher density than the
## regular city test. Record every missing contact through the physical
## road, including the shoulder side of the lanes at map node joins.
var lanes:=0
var station_count:=0
var joins:=0
var ends:=0
var total_metres:=.0

func _initialize() -> void:
	scan.call_deferred()

func trace(i:int,d:float,n:int,step:float) -> void:
	var tr:=net.sample(i,d)
	world.focus(tr.origin)
	station_count+=1
	for k in range(n):
		var side:=step*(float(k)-float(n-1)*.5)
		for patch:float in [-.781,0.,.781]:
			var point:=tr.translated_local(Vector3.RIGHT*(side+patch))
			check(i,d,side+patch,point)

func scan() -> void:
	var folder:=OS.get_cmdline_user_args()[0]
	path=folder
	errors=FileAccess.open(folder.path_join("bridge-gaps.csv"),FileAccess.WRITE)
	errors.store_csv_line(["edge","way","name","metres","offset","x","y","z","fault","error_m","collider"])
	root.add_child(world)
	if not world.setup(self,false):
		printerr("FAIL city")
		quit(1)
		return
	root.add_child(road)
	road.generate(course,false)
	room=world.get_world_3d().direct_space_state
	ray.collision_mask=1
	ray.hit_back_faces=true
	await process_frame
	for i in range(net.count):
		if not net.way(i) in [56683663,289540742]:continue
		var num:=net.lane_count(i)
		var length:=net.length_of(i)
		var pitch:=2.*net.half_width(i)/num
		var steps:=int(ceil(length/.087))
		edges+=1
		lanes=maxi(lanes,num)
		total_metres+=length
		for j in range(steps+1):
			var d:=length*j/steps
			trace(i,d,num,pitch)
			if j%1900==0:await process_frame
		ends+=2
	errors.close()
	var summary:={"edges":edges,"carriageway_m":total_metres,"lanes":lanes,"step_m":.087,"cross_sections":station_count,
		"ends":ends,"rays":count,"low":severe,"high":raised,"no_support":missing,"depressions":bumps,"tile_faults":world.faults}
	var file:=FileAccess.open(folder.path_join("bridge-deck.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify(summary,"\t"))
	file.close()
	var ok:=count>615000 and edges>8 and severe+raised+missing+world.faults==0
	print("DECK_OK " if ok else "DECK_FAILED ",JSON.stringify(summary))
	quit(int(not ok))
