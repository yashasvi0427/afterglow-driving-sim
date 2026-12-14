extends "res://tests/v1_guide.gd"
## Cross districts in one real vehicle with the map and HUD engaged.
## Disable traffic to isolate route geometry and streaming. The test driver
## supplies the normal controls, including the steering and brake limits.
const Route=preload("res://src/v1/router.gd")
const RUNS:=[
	["Churchgate","Gateway of India",4,44.],
	["Worli","Bandra",10,54.],
	["Worli","Bandra",3,62.],
	["Juhu","Powai",11,55.],
	["Nariman Point","Borivali",1,68.],
	["Chembur","Mulund",0,61.]]
var drives:=[]

func _initialize() -> void:
	tour.call_deferred()

func tour() -> void:
	var args:=OS.get_cmdline_user_args()
	results=args[0]
	var runs:=args[1].split(",") if args.size()>1 else PackedStringArray(["0","1","2"])
	game=Game.new()
	game.testing=true
	game.graphics=false
	root.add_child(game)
	game.driver.override_inputs=true
	game.density=0
	details=FileAccess.open(results.path_join("tour-edges.csv"),FileAccess.WRITE)
	details.store_csv_line(["trip","order","edge","way","name","access","span_m","from","to"])
	await frames(2)
	for key in runs:
		var r:Array=RUNS[key.to_int()]
		await trip(r[0],r[1],r[2],r[3])
		var out:=FileAccess.open(results.path_join("tour.json"),FileAccess.WRITE)
		out.store_string(JSON.stringify({"routes":data,"drives":drives,"checks":cases,"failed":failed},"\t"))
		out.close()
	details.close()
	print("TOUR_OK " if not failed else "TOUR_FAILED ","drives=",drives.size()," checks=",cases," failed=",failed)
	quit(int(failed>0))

func trip(a:String,b:String,id:int,cap:float) -> void:
	var ready:=await place_start(a,id)
	expect(ready,"spawn "+a)
	if not ready:return
	var model:String=game.fleet.selected().id
	var label:=a+" to "+b+" / "+model
	var net:=game.urban.streets
	var car:=game.player
	var origin:=car.global_transform
	keyboard(KEY_G)
	game.picker.landmark(identify(b))
	keyboard(KEY_N)
	await await_guide()
	if not verify(label):return
	var plan:=game.guide.plan
	var route:=Route.new(net)
	var path:=route.controls(plan.edges,plan.initial,plan.target)
	var anchor:=origin.origin-origin.basis.y*car.spec.cg_height
	var foot:=path[0]
	for i in range(path.size()):
		var d:=path[i].distance_to(foot)
		if d>17.:break
		path[i]=path[i].lerp(anchor-origin.basis.z*d,1.-smoothstep(1.,15.,d))
	route.build(path,5)
	var pilot:=Pilot.new()
	pilot.game=game
	pilot.car=car
	pilot.bike=car.wheels.size()==2
	pilot.route=route
	pilot.speed_cap=cap/3.6
	var go:=pilot.calibrate()
	expect(go,"stable path")
	if not go:return
	# When a tight return requires most of the rack, keep the turn
	# at walking pace until the rear axle is also on the exit lane.
	# Only change this driver's target. Player steering is unchanged.
	if not pilot.bike:
		var limits:=pilot.limits
		var bends:=limits.duplicate()
		var count1:=limits.size()
		for k in range(1,count1-9):
			if bends[k]>3.91:continue
			for j in range(maxi(0,k-10),mini(count1,k+7)):
				limits[j]=minf(limits[j],1.86)
		for j in range(count1-2,-1,-1):
			var span:=route.travelled[j+1]-route.travelled[j]
			limits[j]=minf(limits[j],sqrt(limits[j+1]*limits[j+1]+4.72*span))
		pilot.limits=limits
	var resets:=game.world_resets
	var tiles:=game.urban.loaded
	var evicted:=game.urban.dropped
	var impacts:=car.impact_count
	var reroute:=game.guide.revisits
	var arrived:=game.guide.achieved
	var f:=FileAccess.open(results.path_join("tour-"+model+".csv"),FileAccess.WRITE)
	f.store_csv_line(["tick","cursor_m","deviation_m","speed_kmh","x","y","z","edge","contacts","impact","nodes","guide_m","tiles","resets","target_kmh","bank_deg"])
	var tick:=0
	var step:=0
	var last:=.0
	var stuck:=0
	var airborne:=0
	var partial:=0
	var start_at:=Time.get_ticks_usec()
	var gap:=.0
	var event:={}
	var worst:={}
	var turns:=0
	var prior:=""
	var low:=INF
	var high:=-INF
	while not pilot.finished and tick<int((route.length/3.8+90.)*120.):
		await physics_frame
		tick+=1
		pilot.update(1./120.)
		var p:=car.global_position
		low=minf(low,p.y)
		high=maxf(high,p.y)
		var contacts:=0
		for w in car.wheels:
			if w.touching:contacts+=1
		if not contacts:airborne+=1
		elif contacts<car.wheels.size():partial+=1
		if pilot.cursor>last+.135:
			last=pilot.cursor
			stuck=0
		else:stuck+=1
		var index:=clampi(game.guide.cursor,0,plan.edges.size()-1)
		var edge:=int(plan.edges[index])
		var street:=net.title(edge)
		if prior!=street:
			prior=street
			turns+=1
		var danger:=car.impact_count>impacts or game.world_resets>resets or stuck>480 or pilot.error>6.6
		if tick%36==0 or danger or not contacts:
			f.store_csv_line(PackedStringArray([tick,pilot.cursor,pilot.error,car.speed*3.6,p.x,p.y,p.z,edge,contacts,car.impact_count,root.get_tree().get_node_count(),game.hud.gps_distance,game.urban.loaded,game.world_resets,pilot.target*3.6,rad_to_deg(float(car.get("bank"))) if pilot.bike else .0]))
		if pilot.error>gap or danger:
			var row:={"x":p.x,"z":p.z,"y":p.y,"edge":edge,"street":street,"metres":pilot.cursor,"tick":tick,
				"gap":pilot.error,"speed":car.speed*3.6,"contacts":contacts,"hit":car.impact_zone,"stuck":stuck}
			if pilot.error>gap:
				gap=pilot.error
				worst=row
			if danger:
				event=row
				break
		if step*2000.<pilot.cursor:
			step+=1
			f.flush()
			print("TOUR_POSITION ",model," ",snappedf(pilot.cursor,.1)," / ",snappedf(route.length,.1)," m ",street," cells ",game.urban.loaded-tiles)
	f.close()
	game.driver.manual(.0,.0,.0,1.)
	var report1:={"route":label,"target_kmh":cap,"peak_kmh":pilot.peak_speed*3.6,"metres":pilot.cursor,
		"control_length":route.length,"elapsed_s":tick/120.,"arrived":game.guide.achieved-arrived,"stopped":pilot.finished,
		"resets":game.world_resets-resets,"hits":car.impact_count-impacts,"tiles_in":game.urban.loaded-tiles,
		"tiles_out":game.urban.dropped-evicted,"name_changes":turns,"reroutes":game.guide.revisits-reroute,
		"seconds_wall":(Time.get_ticks_usec()-start_at)*.000001,"max_lean_deg":rad_to_deg(pilot.peak_bank),
		"airborne":airborne,"partial_wheel_ticks":partial,"min_y":low,"max_y":high,"worst":worst,"event":event}
	drives.append(report1)
	print("TOUR_MEASURE ",JSON.stringify(report1))
	expect(report1.arrived==1 and pilot.finished,"arrived and stopped "+label)
	expect(report1.resets==0 and report1.hits==0 and event.is_empty(),"continuous "+label)
	expect(airborne==0 and game.urban.faults==0,"surface support "+label)
