extends SceneTree
## Both carriageways in the actual city. Start through the map, let the
## input driver merge, cruise, brake to a stop, and measure the journey.
const Game=preload("res://src/v1/app.gd")
const Pilot=preload("res://tests/v1_street_driver.gd")
var game:Game
var dest:=""
var trials:Array=[]
var checks:=0
var failed:=0
var all_models:=false
var cap:=80.

func _initialize() -> void:
	run.call_deferred()

func test(ok:bool,label:String) -> void:
	checks+=1
	if not ok:
		failed+=1
		printerr("FAIL ",label)

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	dest=args[0]
	all_models=args.size()>1 and args[1]=="fleet"
	if args.size()>2:cap=float(args[2])
	game=Game.new()
	game.graphics=false
	game.testing=true
	root.add_child(game)
	game.density=0
	game.driver.override_inputs=true
	await process_frame
	for i in range(game.fleet.records.size()):
		if game.fleet.records[i].kind=="bike":continue
		if not all_models and not i in [0,6]:continue
		for north:bool in [false,true]:
			await drive(i,north)
	var out:=FileAccess.open(dest.path_join("crossing.json"),FileAccess.WRITE)
	out.store_string(JSON.stringify({"cases":trials,"checks":checks,"failures":failed,"target_kmh":cap},"\t"))
	out.close()
	print("CROSSING_OK " if failed==0 else "CROSSING_FAILED ","runs=",trials.size()," checks=",checks," failed=",failed)
	quit(int(failed>0))

func drive(id:int,north:bool) -> void:
	game.staged()
	game.driver.override_inputs=true
	game.fleet.index=id
	game.fleet.filter_kind="car"
	game.configure_player()
	game.open_city()
	game.open_locations()
	var car:=game.player
	var name1:String=game.fleet.selected().id+("-north" if north else "-south")
	var map:=game.picker
	if north:map.drop(Vector2(-916.,-9987.))
	else:
		for i in range(map.num_sites):
			if map.dests[i].title.contains("Sea Link"):map.landmark(i)
	var pose:=map.current.duplicate()
	var edge:=int(pose.get("edge",-1))
	var net:=game.urban.streets
	var way:=net.way(edge) if edge>=0 else -1
	var pilot:=Pilot.new()
	var ok:=edge>=0 and way==(289540742 if north else 56683663) and pilot.bridge(game,pose,cap)
	test(ok,name1+" bridge path "+str(edge)+"/"+str(way))
	if not ok:return
	test(pilot.route.length>2200.,name1+" route length")
	for k in pilot.route.route:test(net.permits(k)==net.AUTO and net.way(k)==way,name1+" access")
	game.action("begin")
	game.descent_time=2.51
	game.fly_in()
	test(game.page=="drive",name1+" handoff")
	game.driver.manual(.0,.0,.0)
	for k in range(17):await physics_frame
	var base:=game.world_resets
	var base_cells:=game.urban.loaded
	var base_stream:=game.urban.dropped
	var f:=FileAccess.open(dest.path_join("bridge-"+name1+".csv"),FileAccess.WRITE)
	f.store_csv_line(["tick","travel_m","error_m","kmh","x","y","z","impact","wheel_contacts","way","loaded_tiles","evictions"])
	var loss:=0
	var strikes:=0
	var step:=0
	var unlabelled:=0
	var stuck:=0
	var last:=.0
	var started:=Time.get_ticks_usec()
	var lo:=INF
	var hi:=-INF
	var actual:=PackedInt32Array()
	var passed:={}
	var missing:=0
	var owned:={}
	var adjacent_ticks:=0
	var lost:={}
	var absent:=0
	var stale:=0
	var unknown:=0
	var peak_separation:=0
	var layer:=car.get_world_3d().direct_space_state
	var probe:=PhysicsRayQueryParameters3D.new()
	probe.collision_mask=1
	while step<120*212 and not pilot.finished:
		await physics_frame
		pilot.update(1./120.)
		step+=1
		if pilot.cursor>last+.064:
			last=pilot.cursor
			stuck=0
		else:stuck+=1
		var count:=0
		for w in car.wheels:
			if w.touching:count+=1
		if count<4:loss+=1
		strikes=maxi(strikes,car.impact_count)
		var p:=car.global_position
		var tile:=net.cell(net.xz(p))
		passed[tile]=true
		# A 146 m strip can cross a cell boundary. Its actual owner is
		# the midpoint's tile. Cast through the live deck and verify that
		# owner remains in the active cache throughout the crossing.
		probe.from=p+Vector3.UP*.38
		probe.to=p-Vector3.UP*1.25
		var result:=layer.intersect_ray(probe)
		if result.is_empty():
			missing+=1
			absent+=1
			if lost.is_empty():lost={"step":step,"point":str(p),"issue":"no vertical deck contact"}
		else:
			var section:Node=result.collider.get_parent()
			var key:Vector2i=section.get_meta(&"cell",Vector2i(-400,-400))
			peak_separation=maxi(peak_separation,(key-tile).length_squared())
			if game.urban.cells.get(key)!=section or (key-tile).length_squared()>2:
				stale+=1
				missing+=1
				if lost.is_empty():lost={"step":step,"point":str(p),"issue":"stale owner","owner":str(key),"tile":str(tile),"node":str(section.name)}
			if key!=tile:adjacent_ticks+=1
			owned[key]=true
		if game.urban.atlas.sections.has(tile) and not game.urban.cells.has(tile):
			unknown+=1
			missing+=1
			if lost.is_empty():lost={"step":step,"point":str(p),"issue":"owner missing","tile":str(tile),"centre":str(game.urban.recent)}
		lo=minf(lo,p.y)
		hi=maxf(hi,p.y)
		var at:=net.last_edge
		var active:=net.way(at) if at>=0 else -1
		if active!=way:unlabelled+=1
		if actual.is_empty() or at!=actual[-1]:actual.append(at)
		if step%12==0 or count!=4 or strikes>0:
			f.store_csv_line(PackedStringArray([step,pilot.cursor,pilot.error,car.speed*3.6,p.x,p.y,p.z,strikes,count,active,game.urban.loaded-base_cells,game.urban.dropped-base_stream]))
		if stuck>120*4 or pilot.error>7. or game.world_resets!=base or strikes>0:break
	f.close()
	var elapsed:=(Time.get_ticks_usec()-started)*.000001
	var high:=pilot.peak_speed*3.6
	var record:={"vehicle":name1,"way":way,"planned_m":pilot.route.length,"travel_m":pilot.distance,"route_m":pilot.cursor,"seconds":step/120.,
		"max_offset_m":pilot.peak,"peak_kmh":high,"end_kmh":car.speed*3.6,"impacts":strikes,"missing_tyre_ticks":loss,
		"height_range_m":hi-lo,"out_of_area_ticks":unlabelled,"active_edges":Array(actual),"resets":game.world_resets-base,
		"first_issue":lost,"without_hit":absent,"stale":stale,"unknown":unknown,"max_owner_delta_sq":peak_separation,
		"crossed_tiles":passed.size(),"deck_owners":owned.size(),"adjacent_ticks":adjacent_ticks,"missing_ticks":missing,"loaded":game.urban.loaded-base_cells,"evicted":game.urban.dropped-base_stream,"wall_s":elapsed}
	trials.append(record)
	print("BRIDGE_DRIVE ",JSON.stringify(record))
	test(pilot.finished and pilot.cursor>pilot.route.length-2.,name1+" complete")
	test(strikes==0 and game.world_resets==base,name1+" no reset or impact")
	test(loss==0,name1+" all wheels")
	test(pilot.peak<1.8,name1+" hold lane")
	test(high>=cap-6.0 and high<cap+5.,name1+" reach cruise")
	test(unlabelled<25,name1+" street")
	# Water cells need no assets. Validate every occupied cell and count
	# evictions against the actual route, allowing for the retained ring.
	test(passed.size()>=12 and owned.size()>=10 and missing==0,name1+" continuous tiles")
	test(game.urban.dropped-base_stream>=passed.size()-5 and game.urban.loaded>base_cells and game.urban.faults==0,name1+" streaming")
