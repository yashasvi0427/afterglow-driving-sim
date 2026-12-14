extends "res://tests/v1_camera.gd"
## Evaluate dynamic traffic coming up to the driver after the map hand-off.
## Player stays hands off, then repeats the renderer test.
var results:=[]
var trace:FileAccess
var faults:=0

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	dest=args[0]
	var full:=args.size()>1 and args[1]=="all"
	var smoke:=args.size()>1 and args[1]=="smoke"
	var cases:=args.size()>1 and args[1]=="signals"
	trace=FileAccess.open(dest.path_join("close-approaches.csv"),FileAccess.WRITE)
	trace.store_csv_line(["place","seed","moving","tick","player_kmh","player_hits","id","kind","progress","actor_kmh","direction","to_right","ahead","alignment","gap","desired_mps","detached","event","edge_id","ddx","ddz","world_x","world_z","world_y","drop_age","front_obstacle"])
	var locations:Array=["Lower Parel","Fort","Churchgate","Bandra","Chembur","Dadar","Powai","Juhu","Andheri","Borivali"]
	if smoke:locations=["Lower Parel"]
	if full:locations=[]
	if cases:locations=["Haji Ali","Borivali"]
	for number:int in [205,248505,92801] if full or cases else [205]:
		if full and locations.is_empty():
			var game1:=Game.new()
			game1.testing=true
			game1.graphics=false
			root.add_child(game1)
			game1.open_locations()
			for i in range(game1.picker.num_sites):locations.append(game1.picker.dests[i].title)
			root.remove_child(game1)
			game1.queue_free()
			await process_frame
		for title:String in locations:
			await scenario(number,title,false)
		await scenario(number,"Lower Parel",true)
	trace.close()
	var output:=FileAccess.open(dest.path_join("traffic-spawns.json"),FileAccess.WRITE)
	output.store_string(JSON.stringify({"cases":results,"unsafe":faults,"flags":flags},"\t"))
	output.close()
	print("WAIT_OK " if faults+flags==0 else "WAIT_FAIL ","runs=",results.size()," unsafe=",faults," errors=",flags)
	quit(int(faults+flags>0))

func scenario(number:int,place:String,moving:bool) -> void:
	game=Game.new()
	game.testing=true
	game.graphics=false
	root.add_child(game)
	game.driver.override_inputs=true
	game.density=2
	var flow:=game.urban.traffic_flow
	flow.rng.seed=number
	var okay:=await interior_launch(1,place)
	if not okay:
		faults+=1
		printerr("FAIL playing ",place)
		root.remove_child(game)
		game.queue_free()
		await process_frame
		return
	var car:=game.player
	var initial:=car.global_position
	var near:=INF
	var active:=0
	var owner:=0
	var worst:=.0
	var hits:=0
	# Hands off. Holding the combined brake/reverse pedal at rest
	# for more than .43 s engages reverse on the production gearbox.
	game.driver.manual(.0,.0,.0)
	var n:=1200
	for i in range(n):
		await physics_frame
		if moving and i>=368:
			game.driver.manual(clampf((6.4-car.speed)*.26,.0,.45),clampf((car.speed-6.64)*.32,.0,.48),.0)
		var focus:=car.impact_count>hits
		hits=car.impact_count
		worst=maxf(worst,car.impact_peak)
		active=maxi(active,flow.residents.size())
		if i%9!=0 and not focus:continue
		for actor in flow.residents:
			var p:Vector3=car.global_transform.affine_inverse()*actor.global_position
			if p.length()>64. and not (actor.unpiloted and actor.released_for<.3):continue
			var dir:=car.global_basis.z.dot(actor.global_basis.z)
			if p.length()<near:
				owner=actor.ident
				near=p.length()
			trace.store_csv_line(PackedStringArray([place,number,moving,i,car.speed*3.6,hits,actor.ident,actor.kind,actor.progress,actor.speed*3.6,actor.global_basis.z.z,p.x,-p.z,dir,actor.lead,actor.wanted,actor.unpiloted,actor.contact_type,actor.trip.edges[actor.trip.cx],-actor.global_basis.z.x,-actor.global_basis.z.z,actor.global_position.x,actor.global_position.z,actor.global_position.y,actor.released_for,actor.trip.next_stop]))
	var r:={"place":place,"ticks":n,"seed":number,"moving":moving,"shift":initial.distance_to(car.global_position),"min_centre_gap":near,
		"nearest_id":owner,"player_impacts":hits,"contacts":car.car_contacts,"zone":car.impact_zone,"peak_ns":worst,
		"rickshaws":flow.three_wheels,"scooters":flow.scooters,"admitted":flow.index,"active":active,"traffic_incidents":flow.contact_count,"player_or_cab":flow.car_contact,"red":flow.red_passes,"forbidden":flow.illegal}
	results.append(r)
	if active<3 or game.driver.backwards or flow.illegal or flow.red_passes or flow.contact_count or hits>0 or car.car_contacts or (not moving and r.shift>.43) or (moving and r.shift<14.):
		faults+=1
		print("WAIT_UNSAFE ",JSON.stringify(r))
	else:print("WAIT ",JSON.stringify(r))
	root.remove_child(game)
	game.queue_free()
	await process_frame
