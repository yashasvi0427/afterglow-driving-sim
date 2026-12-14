extends "res://tests/v1_map.gd"
## User actions go through the map. Validate the route with the current
## graph reader and open the guide again while the trip is still running.
const Pilot=preload("res://tests/v1_street_driver.gd")
const Directions=preload("res://src/v1/directions.gd")
var data:Array=[]
var details:FileAccess

func _initialize() -> void:
	check_routes.call_deferred()

func place_start(name1:String,id:int) -> bool:
	game.staged()
	game.fleet.index=id
	game.fleet.filter_kind=game.fleet.selected().kind
	game.configure_player()
	game.open_city()
	game.open_locations()
	var pin:=identify(name1)
	if pin<0:return false
	game.picker.landmark(pin)
	if game.picker.map_only!=-1 or game.picker.current.is_empty():return false
	game.action("begin")
	game.descent_time=2.5
	game.fly_in()
	game.driver.override_inputs=true
	game.driver.manual(.0,.0,.0,1.)
	await frames(4)
	return game.page=="drive"

func await_guide() -> void:
	var end:=Time.get_ticks_msec()+35000
	while (game.guide.worker or not game.guide.pending.is_empty()) and Time.get_ticks_msec()<end:
		await process_frame
		if not game.graphics:OS.delay_msec(2)
	expect(game.guide.worker==null,"worker returned")

func verify(label:String) -> bool:
	var net:=game.urban.streets
	var plan:=game.guide.plan
	expect(not plan.is_empty(),"route computed "+label)
	if plan.is_empty():return false
	var sign:=net.mode
	var history:PackedInt32Array=plan.approach.duplicate()
	var distance:=-float(plan.initial)
	var length2:=.0
	var last:Vector3=plan.line[0]
	for p:Vector3 in plan.line:
		length2+=p.distance_to(last)
		last=p
	var ids:PackedInt32Array=plan.edges
	for j in range(ids.size()):
		var id:=ids[j]
		expect(net.can_take(history,id,sign),"permitted approach %d"%id)
		if j and label.begins_with("Worli to Bandra"):
			expect(net.group(ids[j-1])!=net.group(id),"avoid dead end reversal")
		if sign==net.MOTO:expect(not net.way(id) in [56683663,289540742],"bike avoids car-only bridge")
		details.store_csv_line(PackedStringArray([label,j,id,net.way(id),net.title(id),net.permits(id),net.length_of(id),net.node(id,false),net.node(id,true)]))
		history.append(id)
		if history.size()>net.longest:history.remove_at(0)
		distance+=net.length_of(id) if j+1<ids.size() else float(plan.target)
	expect(absf(distance-plan.length)<.06 and absf(length2-plan.length)<1.3,"path consistency "+label)
	expect(ids[-1]==plan.to_edge and plan.chart.size()==plan.line.size(),"end and map")
	expect(game.hud.gps_name!="" and game.hud.gps_distance>=0 and game.hud.gps_path.size()>=2,"instrument directions")
	var record:={"route":label,"mode":sign,"metres":distance,"shape":length2,"solver_us":plan.time_us,
		"edges":ids.size(),"visited":plan.visits,"cues":plan.turns.size(),"endpoint":plan.to_edge,"first_pass":plan.first_pass}
	data.append(record)
	print("GUIDANCE ",JSON.stringify(record))
	return true

func start_trip(a:String,b:String,id:int,pad:bool) -> void:
	var ready:=await place_start(a,id)
	expect(ready,"spawn "+a)
	if not ready:return
	var loc:=game.player.global_position
	keyboard(KEY_G)
	expect(game.picker.live and get_tree_paused(),"retain player in map")
	game.picker.landmark(identify(b))
	expect(game.picker.map_only<0 and game.picker.changed,"active target "+b)
	var edge:=int(game.picker.current.get("edge",-1))
	var station:=float(game.picker.current.get("distance",.0))
	if pad:
		press(JOY_BUTTON_DPAD_DOWN)
		expect(game.shell.focus()=="guide","d-pad route")
		press(JOY_BUTTON_A)
	else:keyboard(KEY_N)
	expect(game.page=="drive" and game.guide.active(),"resume with route "+b)
	expect(game.player.global_position.distance_to(loc)<.01,"navigation never relocates")
	await await_guide()
	if not verify("%s to %s"%[a,b]):return
	if edge>=0:
		var nav:=game.guide.plan
		var net:=game.urban.streets
		if nav.first_pass:
			expect(nav.to_edge==net.opposite(edge),"arrival on opposite side of same physical street")
			expect(nav.line[-1].distance_to(net.sample(edge,station).origin)<.015,"same pin on first pass")
		else:expect(nav.to_edge==edge,"destination of route")
		if b=="Mulund":
			for i in range(1,nav.edges.size()):
				expect(net.opposite(nav.edges[i-1])!=nav.edges[i],"avoid out-and-back past destination")
	keyboard(KEY_G)
	expect(not game.picker.changed and game.guide.active(),"route retained")
	var inside:=true
	for p:Vector2 in game.guide.plan.chart:
		if not game.picker.SHEET.has_point(game.picker.point(p)):inside=false
	expect(inside,"route fits on the overview")
	var end:=game.picker.point(game.guide.plan.chart[-1])
	expect(end.y>113. and end.y<477. and end.x>455. and end.x<1140.,"destination clear of vehicle preview")
	game.action("recentre")
	expect(game.picker.centre.distance_to(game.picker.current.point)<.01,"return to position")
	game.action("guide")
	expect(not game.guide.active() and game.hud.gps_name=="","cancel route")
	keyboard(KEY_G)
	expect(game.page=="drive","resume after cancel")

func get_tree_paused() -> bool:
	return paused

func bridge_trip() -> void:
	if not await place_start("Bandra–Worli Sea Link",3):
		expect(false,"bridge spawn")
		return
	var pilot:=Pilot.new()
	var start:=game.destination.duplicate()
	expect(pilot.bridge(game,start,80.),"driver ready")
	keyboard(KEY_G)
	game.picker.drop(Vector2(-393.,-12025.))
	keyboard(KEY_N)
	await await_guide()
	if not verify("Bandra first curve"):return
	var count:=game.guide.achieved
	var before:=game.world_resets
	var step:=0
	var updates:=0
	var last:=game.hud.gps_distance
	while game.guide.active() and step<120*64:
		await physics_frame
		pilot.update(1./120.)
		step+=1
		if game.hud.gps_distance<last-2.:
			last=game.hud.gps_distance
			updates+=1
	expect(game.guide.achieved==count+1 and not game.guide.active(),"arrival")
	expect(updates>30 and game.hud.gps_distance<0. and game.hud.gps_path.is_empty(),"live countdown and clear")
	expect(game.player.impact_count==0 and game.world_resets==before,"no contact on route")
	print("GUIDE_ARRIVAL ",step," ticks ",updates," updates ",pilot.distance," m")
	game.driver.manual(.0,.8,.0)

func replan() -> void:
	if not await place_start("Nariman Point",0):return
	var nav:=game.guide
	var net:=game.urban.streets
	keyboard(KEY_G)
	game.picker.landmark(identify("Borivali"))
	var far:=nav.pin(game.picker.current,"Borivali")
	game.picker.landmark(identify("CSMT"))
	var near:=nav.pin(game.picker.current,"CSMT")
	keyboard(KEY_G)
	var tr:=game.player.global_transform
	expect(nav.from_here(tr,far,net.mode),"long trip request")
	expect(nav.from_here(tr,near,net.mode),"replace pending trip")
	await await_guide()
	if not verify("Replaced destination"):return
	expect(nav.target.name=="CSMT" and nav.plan.name=="CSMT","stale request ignored")
	var n:=nav.revisits
	var off:=game.picker.guard.nearest(Vector2(1917.,-10849.),false,game.player)
	expect(not off.is_empty(),"alternative route")
	if not off.is_empty():
		for i in range(29):nav.tick(.181,off.transform,net.mode)
		expect(nav.revisits==n+1,"replan after missed turn")
		await await_guide()
		if verify("Recalculated from Dadar"):expect(nav.target.name=="CSMT","same goal")
	nav.clear()
	# Behind the driver on the very same one-way section. A valid plan
	# must leave the edge and re-enter it in its mapped direction.
	var first:=int(net.local(tr.origin,-tr.basis.z).edge)
	var worker:=Directions.new(net)
	var loop:=worker.plan({"serial":1,"from_edge":first,"to_edge":first,"mode":net.AUTO,"initial":net.length_of(first)*.86,
		"target":net.length_of(first)*.14,"approach":PackedInt32Array(),"name":"Return"})
	expect(loop.edges.size()>1 and loop.length>net.length_of(first)*.20,"loop rather than reverse")
	expect(nav.errors==0,"worker errors")

func direction_pin() -> void:
	# A pin that has been deliberately turned around in the map must
	# keep the requested arrival side even when the other side of this
	# road was reached earlier. Check both directions via input events.
	for times in [1,2]:
		if not await place_start("Chembur",0):
			expect(false,"explicit pin origin")
			return
		var p:=game.player.global_position
		keyboard(KEY_G)
		game.picker.landmark(identify("Mulund"))
		var old:=int(game.picker.current.get("edge",-1))
		expect(old>=0 and game.picker.current.get("can_flip",false),"two directional destination")
		if old<0:return
		for j in range(times):
			if j==0:press(JOY_BUTTON_Y)
			else:keyboard(KEY_LEFT)
			var new_edge:=int(game.picker.current.get("edge",-1))
			expect(new_edge==game.urban.streets.opposite(old),"explicit opposite lane")
			old=new_edge
		var requested:=float(game.picker.current.get("distance",-1.))
		expect(game.picker.current.get("explicit_heading",false),"requested arrival heading recorded")
		keyboard(KEY_N)
		await await_guide()
		if not verify("Mulund explicit heading %d"%times):return
		var selected:=game.guide.plan
		expect(not selected.first_pass and selected.to_edge==old,"keep requested arrival direction")
		expect(absf(float(selected.target)-requested)<.05,"keep requested arrival position")
		expect(game.player.global_position.distance_to(p)<.2,"new direction leaves player in place")

func check_routes() -> void:
	var args:=OS.get_cmdline_user_args()
	results=args[0]
	game=Game.new()
	game.testing=true
	game.graphics=false
	root.add_child(game)
	game.driver.override_inputs=true
	game.density=0
	details=FileAccess.open(results.path_join("guidance-edges.csv"),FileAccess.WRITE)
	details.store_csv_line(["trip","order","edge","way","name","access","span_m","from","to"])
	await frames(2)
	await start_trip("Churchgate","Gateway of India",0,false)
	await start_trip("Fort","Girgaon Chowpatty",10,true)
	if game.urban.streets.meta.region=="mumbai":
		await start_trip("Worli","Bandra",3,true)
		await start_trip("Worli","Bandra",11,false)
		await start_trip("Juhu","Powai",4,false)
		await start_trip("Chembur","Mulund",7,false)
		await start_trip("Nariman Point","Borivali",1,true)
		await bridge_trip()
		await replan()
		await direction_pin()
	details.close()
	var out:=FileAccess.open(results.path_join("guidance.json"),FileAccess.WRITE)
	out.store_string(JSON.stringify({"routes":data,"workers":game.guide.jobs,"errors":game.guide.errors,"arrivals":game.guide.achieved,"reroutes":game.guide.revisits,"checks":cases,"failed":failed},"\t"))
	print("GUIDE_OK " if not failed else "GUIDE_FAILED ","checks=",cases," failed=",failed)
	quit(int(failed>0))
