extends SceneTree
## Deterministic input through the production session. No custom render geometry.
const Pilot=preload("res://tests/v1_street_driver.gd")
var pilot:Pilot
var phase_origin:=18.
var distance_min:=INF
var detail:=false
var seen_ids:={}
const Game=preload("res://src/v1/app.gd")
var game:Game
var dest:String
var clip:String
var frame:=0
var flags:=0

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	clip=args[0]
	dest=args[1]
	game=Game.new()
	game.testing=true
	root.add_child(game)
	game.driver.override_inputs=true
	if not clip.begins_with("stills") and clip not in ["bikes","south","sample-south","link","probe-link"]:
		game.quality=0
		game.apply_quality()
	await wait_frames(3)
	match clip:
		"stills":await stills()
		"launch":await launch()
		"stills-cars":await fleet_stills("car")
		"stills-cabin":await cabin_stills()
		"stills-collection":
			await fleet_stills("car")
			await cabin_stills()
		"collection":await collection()
		"stills-bikes":await show_bikes()
		"stills-map":await map_stills()
		"stills-network":await road_stills()
		"stills-sights":await monuments()
		"stills-south":await south_views()
		"stills-skyline":await city_art()
		"stills-sites":await locations_stills()
		"stills-guide":await guide_stills()
		"stills-traffic":await traffic_stills()
		"stills-garage":await garage_stills()
		"stills-finish":
			await guide_stills()
			await locations_stills()
			game.day=false
			game.twilight()
			await city_art()
			game.set_physics_process(true)
			game.player.visible=true
			game.player.freeze=false
			await traffic_stills()
		"south":await south_movie()
		"link":await link_movie(6,1,241)
		"probe-link":
			for row in [[6,1,241],[3,1,312],[5,2,84],[6,2,954],[3,2,881]]:await link_movie(row[0],row[1],row[2])
		"sample-south":await south_fixtures()
		"probe-south":await traffic_options()
		"mapping":await map_movie()
		"bikes":await bikes()
		_:
			printerr("Unknown shot list")
			flags+=1
	print("V1_DONE ",clip," ",frame," flags=",flags)
	if game.motor:game.motor.silence()
	if game.soundscape:game.soundscape.stop()
	await wait_frames(6)
	quit(int(flags>0))

func wait_frames(count:int) -> void:
	for i in range(count):
		await process_frame
		frame+=1

func shot(label:String) -> void:
	await wait_frames(2)
	await RenderingServer.frame_post_draw
	var picture:=root.get_texture().get_image()
	var err:=picture.save_jpg(dest.path_join(label+".jpg"),.965)
	if err!=OK:flags+=1
	print("SHOT ",label," ",picture.get_size()," ",game.page," ",game.fleet.selected().name," ",snappedf(game.player.speed*3.6,.1))

func stills() -> void:
	await shot("01-Title")
	game.action("settings")
	await shot("02-Settings")
	game.action("controls")
	await shot("03-Controls")
	game.back()
	game.back()
	game.action("start")
	game.action("car")
	await shot("04-Showroom")
	game.studio.turn(-1.81,.07)
	game.action("paint:4")
	game.action("rev")
	game.rev_time=1.12
	await shot("05-Paint")
	game.action("select")
	await shot("06-City")
	game.action("city")
	game.action("point:1")
	await shot("07-Location")
	game.action("begin")
	game.descent_time=1.2
	await shot("08-Fly")
	game.descent_time=2.375
	await wait_frames(3)
	game.driver.manual(.78,0,0)
	await shot("09-Drive")
	game.open_pause()
	await shot("10-Pause")
	game.action("settings")
	game.action("light")
	game.back()
	game.resume()
	await shot("11-Day")

func launch() -> void:
	await wait_frames(32)
	game.action("start")
	game.action("car")
	for i in range(61):
		if i==9:game.action("rev")
		if i==27:game.action("paint:4")
		if i>11:game.studio.turn(-.034,.001)
		await wait_frames(1)
	game.action("select")
	await wait_frames(17)
	game.action("city")
	game.action("point:1")
	await wait_frames(18)
	game.action("begin")
	for i in range(162):
		if game.page=="drive":game.driver.manual(.94,0,0)
		await wait_frames(1)
	print("LAUNCH ",game.page," station=",game.station," speed=",game.player.speed*3.6)
	if game.page!="drive" or game.player.speed<4.:flags+=1

func fleet_stills(kind:String) -> void:
	game.open_studio()
	await shot("00-Original")
	for i in game.fleet.entries(kind):
		if i==0:continue
		game.change_model(i)
		game.studio.turn(0.,0.)
		game.studio.angle=2.38
		game.studio.pitch=.155
		var code:String=game.fleet.selected().id
		await shot("%02d-%s-front"%[i,code])
		game.studio.angle=-.815
		game.studio.pitch=.211
		await shot("%02d-%s-back"%[i,code])
		game.studio.angle=-1.571
		game.studio.pitch=.072
		await shot("%02d-%s-side"%[i,code])
	game.open_compare()
	await shot("20-Compare")

func bench_drive(id:int,back:=false) -> void:
	game.staged()
	game.fleet.index=id
	game.fleet.filter_kind=game.fleet.selected().kind
	game.configure_player()
	game.launch_index=1
	game.launch_back=back
	game.start_drive()
	game.descent_time=2.39
	game.fly_in()
	game.spawn(1011. if back else 831.,back,42.)
	game.driver.manual(.61,0,0)

func camera(k:int) -> void:
	game.chase.mode=k
	game.chase.snap()

func cabin_stills() -> void:
	for i in game.fleet.entries("car"):
		bench_drive(i,i%2==1)
		camera(4)
		var code:String=game.fleet.selected().id
		await shot("%02d-%s-cockpit"%[i,code])
		camera(0)
		await shot("%02d-%s-drive"%[i,code])
		if i in [2,3,6]:
			camera(2)
			await shot("%02d-%s-bonnet"%[i,code])
			camera(5)
			await shot("%02d-%s-cinema"%[i,code])

func collection() -> void:
	game.open_studio()
	game.action("compare")
	await wait_frames(24)
	for id in [4,5,6]:
		game.change_model(id)
		game.studio.angle=-2.09 if id!=6 else 2.14
		game.studio.pitch=.145
		game.studio.touched=true
		game.action("rev")
		for j in range(32):
			game.studio.turn(-.017 if id==4 else .017,.001)
			await wait_frames(1)
	for id in [4,3,6]:
		bench_drive(id,false)
		game.spawn(835.,false,27. if id==4 else 47.)
		camera(0)
		game.hud.run_age=14.
		for j in range(84):
			game.driver.manual(.86,0,.027 if j>18 else .0)
			if id==4 and j==31:camera(4)
			if id==3 and j==35:camera(5)
			if id==6 and j==54:camera(2)
			await wait_frames(1)
		print("TAKE ",game.fleet.selected().id," v=",game.player.speed*3.6," impact=",game.player.impact_peak)
		if game.player.speed<7. or game.player.impact_peak>500.:flags+=1

func show_bikes() -> void:
	game.action("start")
	await shot("01-Categories")
	game.action("bike")
	for i in game.fleet.entries("bike"):
		game.change_model(i)
		var code:String=game.fleet.selected().id
		game.studio.touched=true
		game.studio.pitch=.136
		game.studio.zoom=.964
		game.studio.angle=2.385
		await shot("%02d-%s-front"%[i,code])
		game.studio.angle=-.716
		await shot("%02d-%s-back"%[i,code])
		game.studio.angle=PI*.5
		game.studio.pitch=.066
		await shot("%02d-%s-side"%[i,code])
		game.action("rider")
		await shot("%02d-%s-rider"%[i,code])
		game.action("rider")
	game.open_compare()
	await shot("20-Compare")
	for i in game.fleet.entries("bike"):
		bench_drive(i,i%2==1)
		game.hud.run_age=14.
		var code:String=game.fleet.selected().id
		camera(4)
		await shot("%02d-%s-cockpit"%[i,code])
		camera(2)
		await shot("%02d-%s-bars"%[i,code])
		camera(0)
		await wait_frames(6)
		await shot("%02d-%s-drive"%[i,code])
		game.driver.manual(.14,.0,.592)
		await wait_frames(9)
		camera(5)
		await shot("%02d-%s-cinema"%[i,code])
		camera(1)
		await shot("%02d-%s-low"%[i,code])

func bikes() -> void:
	game.action("start")
	game.shell.pick("bike")
	await wait_frames(16)
	game.action("bike")
	for id in [8,10,11]:
		game.change_model(id)
		game.studio.angle=2.241 if id!=10 else -.863
		game.studio.pitch=.103
		game.studio.zoom=.956
		game.studio.touched=true
		game.action("rev")
		if id==10:game.action("rider")
		for j in range(23):
			game.studio.turn(-.022 if id!=10 else .029,.0023)
			await wait_frames(1)
	for id in [8,10,11]:
		bench_drive(id,false)
		game.spawn(835.,false,35. if id==8 else 46.)
		camera(0 if id!=10 else 4)
		game.hud.run_age=14.
		for j in range(94):
			var right:=.33 if j>8 and j<21 else (-.34 if j>35 and j<52 else .0)
			if j>60 and j<71:right=.115
			game.driver.manual(.46 if id==11 else .78,0,right)
			if id==8 and j==41:camera(5)
			if id==10 and j==53:camera(1)
			if id==11 and j==46:camera(2)
			await wait_frames(1)
		print("TAKE ",game.fleet.selected().id," v=",game.player.speed*3.6," impact=",game.player.impact_peak," bank=",game.player.bank," lateral=",game.lateral)
		if game.player.speed<6. or game.player.impact_peak>480. or game.player.fallen:flags+=1

func map_stills() -> void:
	game.change_model(3)
	game.action("select")
	game.action("city")
	await wait_frames(3)
	await shot("01-Map")
	game.action("city_view")
	await shot("02-Mumbai")
	game.action("search")
	game.picker.text_query="Gate"
	game.picker.filter_list()
	await shot("03-Search")
	game.picker.text_query="Gateway"
	game.picker.filter_list()
	game.picker.submit_search()
	await shot("04-Landmark")
	game.action("begin")
	await shot("05-Snap")
	game.picker.close_search()
	game.action("point:1")
	game.action("recentre")
	game.action("direction")
	game.picker.zoom_at(3.)
	await shot("06-Churchgate")
	game.picker.drop(Vector2(317,-698))
	await shot("07-Road-pin")
	game.action("begin")
	game.descent_time=.804
	await shot("08-Descent")
	game.descent_time=2.367
	await wait_frames(3)
	game.driver.manual(.8,.0,.0)
	await wait_frames(19)
	await shot("09-Free-drive")
	game.command(KEY_G)
	await shot("10-Driving-map")
	game.close_map()
	game.change_model(10)
	game.action("select")
	game.action("city")
	game.action("point:4")
	game.picker.zoom_at(1.)
	await shot("11-Chowpatty")
	game.action("direction")
	await shot("12-Heading")
	print("CHART ",game.picker.chart.timings," drawn ",game.picker.chart.draw_batches," of ",game.picker.chart.groups.size())

func map_movie() -> void:
	game.change_model(5)
	await wait_frames(16)
	game.action("select")
	await wait_frames(17)
	game.action("city")
	await wait_frames(20)
	var page:=game.picker
	game.action("search")
	for c in "Churchgate":
		page.text_query+=c
		page.filter_list()
		await wait_frames(3)
	await wait_frames(8)
	page.submit_search()
	for j in range(21):
		page.zoom_at(.231)
		await wait_frames(1)
	await wait_frames(6)
	page.drop(Vector2(289,-785))
	await wait_frames(21)
	game.action("begin")
	await wait_frames(75)
	game.driver.manual(.86,0.,-.035)
	await wait_frames(78)
	print("TAKE ",game.page," ",game.station," ",game.player.speed*3.6," ",game.player.impact_peak)
	if game.page!="drive" or game.player.speed<6. or game.player.impact_peak>1200.:flags+=1

func landmark_id(title:String) -> int:
	for i in range(game.picker.num_sites):
		if game.picker.dests[i].title==title:return i
	flags+=1
	return -1

func select_point(title:String,angle:=0,drive:=true) -> bool:
	if game.page!="locations":game.open_locations()
	game.picker.landmark(landmark_id(title))
	var pose:=game.picker.current
	if pose.is_empty() or game.picker.map_only>=0:
		flags+=1
		print("MISSED ",title)
		return false
	if angle>0 and pose.can_flip:game.picker.flip()
	pose=game.picker.current
	print("POSITION ",title," ",pose.street," ",pose.point," ",pose.heading," shift=",pose.moved," edge=",pose.get("edge",-1))
	if drive:
		game.action("begin")
		game.descent_time=2.51
		game.fly_in()
		game.hud.run_age=11.
		await wait_frames(3)
	return true

func road_stills() -> void:
	await shot("01-Coast")
	game.action("start")
	game.action("car")
	game.change_model(3)
	game.action("select")
	game.action("city")
	await wait_frames(2)
	await shot("02-Districts")
	await select_point("Gateway of India",0,false)
	await shot("03-Apollo")
	game.picker.zoom=.922
	game.picker.invalidate()
	await shot("04-Road-choice")
	game.action("begin")
	game.descent_time=.764
	game.fly_in()
	await shot("05-Overhead")
	game.descent_time=2.54
	game.fly_in()
	game.hud.run_age=11.
	await wait_frames(4)
	await shot("06-Gateway")
	var num:=7
	for place in ["Fort","Kala Ghoda","Colaba","CSMT","Oval Maidan","Girgaon Chowpatty","Marine Lines","Churchgate"]:
		if not await select_point(place,0):continue
		await shot("%02d-%s"%[num,place.replace(" ","-")])
		num+=1
	game.open_locations()
	game.picker.drop(Vector2(520.,-677.))
	game.action("begin")
	game.descent_time=.823
	game.fly_in()
	await shot("15-Side-street")
	print("STREAMED ",JSON.stringify(game.urban.measurements()))

func monuments() -> void:
	game.action("start")
	game.action("car")
	game.change_model(4)
	game.action("select")
	game.action("city")
	for p in ["Gateway of India","CSMT","Kala Ghoda"]:
		await select_point(p)
		await wait_frames(1)
		await shot("01-"+p.replace(" ","-"))
	# Off-road positions are free camera studies, never labelled gameplay.
	# Keep tile streaming tied to the film camera for these stills.
	game.set_physics_process(false)
	game.player.freeze=true
	game.hud.visible=false
	game.player.visible=false
	game.view.h_offset=0.
	game.view.fov=51.
	var k:=2
	for row in [
			["Gateway",Vector3(1378.2,2.643,593.6),Vector3(1425.4,11.,628.4),36.],
			["Quay",Vector3(1428.1,18.51,695.5),Vector3(1339.,13.38,591.),52.],
			["Palace",Vector3(1353.2,5.07,647.79),Vector3(1290.,16.457,646.42),54.],
			["Railway",Vector3(1413.3,6.13,-1346.94),Vector3(1501.,20.,-1353.),48.],
			["Rajabai",Vector3(793.21,2.72,-177.23),Vector3(952.,26.5,-236.6),43.],
			["Court",Vector3(846.41,4.53,-381.21),Vector3(976.,9.817,-383.5),49.],
			["Fountain",Vector3(1070.82,2.439,-540.1),Vector3(1102.9,3.85,-537.),34.],
			["Cricket",Vector3(312.,62.303,-1208.661),Vector3(490.,7.51,-1259.6),57.],
			["Cinema",Vector3(1244.11,3.93,307.87),Vector3(1210.2,7.85,337.1),46.],
			["Coastal-ramp",Vector3(-175.,17.21,-2531.74),Vector3(62.,2.,-2511.),53.]]:
		game.urban.teleport(row[1])
		game.view.current=true
		await wait_frames(2)
		game.view.global_position=row[1]
		game.view.fov=row[3]
		game.view.look_at(row[2],Vector3.UP)
		await shot("%02d-%s"%[k,row[0]])
		k+=1

func interior_launch(model:int,place:String,heading:=0) -> bool:
	game.staged()
	game.fleet.index=model
	game.fleet.filter_kind=game.fleet.selected().kind
	game.configure_player()
	game.open_city()
	game.open_locations()
	return await select_point(place,heading)

func south_views() -> void:
	await shot("01-Waterfront")
	game.action("start")
	game.action("car")
	game.change_model(4)
	game.action("select")
	game.action("city")
	await select_point("Gateway of India",0,false)
	game.picker.zoom=.474
	game.picker.invalidate()
	await shot("02-Apollo")
	game.action("begin")
	game.descent_time=.531
	game.fly_in()
	await shot("03-Descent")
	game.descent_time=2.46
	game.fly_in()
	game.hud.run_age=14.
	game.driver.manual(.636,0.,.0)
	await wait_frames(22)
	await shot("04-Meher-at-the-harbour")
	camera(5)
	await shot("05-Meher")
	camera(0)
	game.density=3
	var number:=6
	for row in [[3,"Fort"],[11,"Kala Ghoda"],[9,"CSMT"],[0,"Colaba"],[2,"Oval Maidan"],[7,"Gateway of India"],[5,"Marine Lines"],[6,"Girgaon Chowpatty"]]:
		if not await interior_launch(row[0],row[1]):continue
		game.driver.manual(.68,.0,.0)
		await wait_frames(14)
		await shot("%02d-%s"%[number,row[1].replace(" ","-")])
		number+=1
		if row[0]==7:
			camera(4)
			await shot("13-In-the-saddle")
			camera(0)
	game.density=2
	game.day=true
	game.twilight()
	await interior_launch(10,"Oval Maidan")
	game.driver.manual(.92,.0,.0)
	await wait_frames(19)
	await shot("14-Ghat-day")
	camera(2)
	await shot("15-Handlebar")
	print("STREAMED ",JSON.stringify(game.urban.measurements()))
	print("SIGHT_TRAFFIC ",JSON.stringify(game.urban.traffic_flow.report()))

func follow_street() -> void:
	if not pilot:return
	pilot.update(1./120.)
	if detail:
		for car in game.urban.traffic_flow.residents:
			var gap:float=car.global_position.distance_to(game.player.global_position)
			distance_min=minf(distance_min,gap)
			if gap<7. and not seen_ids.has(car.ident):
				seen_ids[car.ident]=true
				var i:int=car.trip.edges[car.trip.cx]
				print("NEAR ",car.kind," ",car.ident," at ",car.global_position," ",game.urban.streets.title(i)," ",car.speed," ",car.contact_type," phase=",game.urban.tick_clock," path=",pilot.cursor)

func start_take(id:int,seed_value:int,tier:int) -> void:
	var traffic:=game.urban.traffic_flow
	game.density=0
	bench_drive(id)
	game.spawn(755.,false,45.)
	game.hud.run_age=12.
	game.hud.odometer=0.
	game.chase.snap()
	game.chase.current=true
	pilot=Pilot.new()
	if not pilot.prepare(game,50.):
		flags+=1
		return
	pilot.cursor=755.-pilot.began_at
	game.density=tier
	traffic.rng.seed=seed_value
	traffic.index=0
	traffic.time=phase_origin
	game.urban.tick_clock=phase_origin
	traffic.offset=phase_origin
	traffic.demand=traffic.LIMIT[tier]
	traffic.prime(game.player.global_position,16)
	if not physics_frame.is_connected(follow_street):physics_frame.connect(follow_street)

func stop_take() -> void:
	if physics_frame.is_connected(follow_street):physics_frame.disconnect(follow_street)
	print("TAKE ",game.current_record.id," path=",snappedf(pilot.cursor,.01)," real_m=",snappedf(pilot.distance,.01),
		" error=",snappedf(pilot.peak,.01)," street=",game.urban.streets.road," km/h=",snappedf(game.player.speed*3.6,.1),
		" touches=",game.player.impact_count," traffic=",game.urban.traffic_flow.residents.size()," lean=",snappedf(rad_to_deg(pilot.peak_bank),.1))
	var fell:bool=pilot.bike and (game.player.get("fallen") or pilot.peak_bank>1.1)
	if pilot.peak>4. or game.player.impact_count>0 or fell or not detail and not game.on_streets:flags+=1
	pilot=null

func south_fixtures() -> void:
	for id in [3,4,10,11]:
		start_take(id,18842,2)
		await wait_frames(328)
		stop_take()

func south_movie() -> void:
	start_take(10,18842,2)
	await wait_frames(248)
	camera(2)
	await wait_frames(92)
	stop_take()

func traffic_options() -> void:
	detail=true
	for seq in [[18842,2,18.],[27,2,18.],[866,1,21.],[47,2,17.],[4174,1,20.],[12518,2,22.],[2,0,19.],[2026,1,19.],[448,3,20.],[234,2,18.]]:
		phase_origin=seq[2]
		seen_ids.clear()
		distance_min=INF
		var before:=game.urban.traffic_flow.contact_count
		start_take(10,seq[0],seq[1])
		await wait_frames(340)
		var dots:=game.urban.traffic_flow.report()
		print("CONTEXT ",seq," min=",snappedf(distance_min,.01)," traffic=",dots.active," stopped=",dots.red_stops," contact_bodies=",dots.in_contact-before)
		stop_take()

func city_art() -> void:
	game.range_level=2
	game.apply_quality()
	game.action("start")
	game.action("car")
	game.action("select")
	game.action("city")
	await select_point("Worli")
	game.set_physics_process(false)
	game.player.freeze=true
	game.hud.visible=false
	game.player.visible=false
	game.view.h_offset=0.
	var k:=1
	var marks=game.urban.landmarks
	print("BRIDGE ",marks.spines.size()," ",marks.anchor_count," ",marks.lamp_count," ",marks.stays)
	if marks.spines.size()!=2 or marks.anchor_count!=6 or marks.lamp_count<160 or marks.stays!=368:flags+=1
	var lineup:=[
		["Link-south",Vector3(-424.1,7.91,-11899.65),Vector3(-486.,36.72,-11663.),45.],
		["Link-north",Vector3(-698.,14.35,-10993.),Vector3(-515.,36.,-11542.),32.],
		["Arabian-sea",Vector3(147.,39.42,-11429.),Vector3(-462.,32.,-11580.),32.],
		["Bandra",Vector3(-532.,31.94,-12737.67),Vector3(-169.,12.4,-12631.),45.],
		["Haji-Ali",Vector3(-1189.2,8.04,-5958.732),Vector3(-1277.,11.3,-6098.),29.],
		["Worli",Vector3(-698.,27.17,-9241.),Vector3(0.,81.,-8799.),34.],
		["Science",Vector3(-675.,37.,-6971.7),Vector3(-658.,10.,-6912.),44.],
		["BKC",Vector3(4556.,26.1,-15547.),Vector3(4822.,16.8,-15741.),48.],
		["Lower-Parel",Vector3(285.,144.,-8889.),Vector3(866.,105.,-8302.),36.],
		["Fountain",Vector3(1070.82,2.439,-540.1),Vector3(1102.9,3.85,-537.),34.],
		["Cinema",Vector3(1244.11,3.93,307.87),Vector3(1210.2,7.85,337.1),46.],
		["Gateway",Vector3(1378.2,2.643,593.6),Vector3(1425.4,11.,628.4),36.],
		["Juhu",Vector3(-155.,9.27,-20214.),Vector3(448.,4.8,-20277.),27.],
		["Powai",Vector3(9139.,51.,-21291.),Vector3(8843.,8.3,-21901.),35.],
		["Borivali-station",Vector3(3845.,12.74,-33488.),Vector3(3770.,2.32,-33381.),38.]]
	for row in lineup:
		game.urban.teleport(row[1])
		game.view.current=true
		game.view.far=4800.
		await wait_frames(2)
		game.view.global_position=row[1]
		game.view.fov=row[3]
		game.view.look_at(row[2],Vector3.UP)
		await shot("%02d-%s"%[k,row[0]])
		k+=1

func locations_stills() -> void:
	game.action("start")
	game.action("car")
	game.action("select")
	game.action("city")
	game.range_level=2
	game.apply_quality()
	game.density=2
	var i:=0
	for row in [[3,"Bandra–Worli Sea Link"],[2,"Haji Ali"],[11,"Worli"],[1,"Lower Parel"],
			[10,"Dadar"],[0,"Shivaji Park"],[7,"Mahim"],[5,"Bandra"],[6,"BKC"],[4,"Juhu"],
			[7,"Andheri"],[8,"Powai"],[9,"Chembur"],[11,"Borivali"],[6,"Mulund"]]:
		i+=1
		if i==7:
			game.day=true
			game.twilight()
		if not await interior_launch(row[0],row[1]):continue
		game.driver.manual(.635,.0,.0)
		await wait_frames(12)
		await shot("%02d-%s"%[i,row[1].replace(" ","-")])
		if i==1:
			camera(4)
			await shot("01-Cockpit")
			camera(0)
	print("STREAMED ",JSON.stringify(game.urban.measurements()))

func link_movie(which:int,tier:int,seed1:int) -> void:
	game.range_level=2
	game.apply_quality()
	game.density=0
	game.staged()
	game.fleet.index=which
	game.fleet.filter_kind="car"
	game.configure_player()
	game.open_city()
	game.open_locations()
	game.picker.drop(Vector2(-396.,-11958.))
	var at:=game.picker.current.duplicate()
	pilot=Pilot.new()
	if not pilot.bridge(game,at,80.):
		flags+=1
		print("NO_BRIDGE ",at)
		pilot=null
		return
	var flow:=game.urban.traffic_flow
	flow.rng.seed=seed1
	flow.index=0
	game.density=tier
	game.action("begin")
	game.descent_time=2.51
	game.fly_in()
	game.chase.snap()
	game.chase.current=true
	game.hud.run_age=13.
	game.hud.odometer=0.
	if not physics_frame.is_connected(follow_street):physics_frame.connect(follow_street)
	await wait_frames(151)
	camera(4)
	await wait_frames(145)
	camera(5)
	await wait_frames(60)
	if pilot.distance<152.:flags+=1
	# The release shot must reach the speed cue. Alternate traffic tests
	# can end behind slower vehicles and report their measured speeds.
	if clip=="link" and game.player.speed*3.6<64.:flags+=1
	stop_take()

func guide_stills() -> void:
	game.range_level=1
	game.quality=1
	game.density=2
	game.apply_quality()
	if not await interior_launch(3,"Churchgate"):return
	game.open_locations()
	game.picker.landmark(landmark_id("Gateway of India"))
	await shot("16-Destination")
	game.action("guide")
	for j in range(51):
		await wait_frames(1)
		if not game.guide.worker:break
	if game.guide.plan.is_empty() or game.page!="drive":
		flags+=1
		printerr("FAIL no guide")
		return
	await shot("17-Free-drive-guide")
	game.open_locations()
	await shot("18-Route-overview")
	game.close_map()
	game.guide.clear()
	if not await interior_launch(10,"Mahim"):return
	game.open_locations()
	game.picker.landmark(landmark_id("Bandra"))
	game.action("guide")
	for j in range(60):
		await wait_frames(1)
		if not game.guide.worker:break
	if game.guide.plan.is_empty():
		flags+=1
		printerr("FAIL no bike guide")
		return
	game.driver.manual(.523,.0,.0)
	await wait_frames(17)
	camera(4)
	await shot("19-Ghat-instruments")
	camera(0)
	await shot("20-North-on-the-Ghat")
	game.driver.manual(.0,.0,.0)
	game.guide.clear()

func traffic_stills() -> void:
	game.density=3
	if not await interior_launch(1,"Borivali"):return
	await wait_frames(17)
	game.hud.visible=false
	game.view.current=true
	game.view.fov=44.
	game.view.h_offset=0.
	game.set_physics_process(false)
	game.player.freeze=true
	game.player.visible=false
	var seen:={}
	var actors:=game.urban.traffic_flow.residents
	print("TRAFFIC_MODELS ",actors.size())
	for actor in actors:
		if seen.has(actor.kind):continue
		seen[actor.kind]=true
		var t:=actor.global_transform
		var scale:=2.05 if actor.kind==1 else (.717 if actor.kind>=7 else 1.)
		var side:=-1. if actor.kind%2==1 else 1.
		game.view.global_position=t*(Vector3(3.795*side,.77,-4.637)*scale)
		game.view.look_at(t.origin,Vector3.UP)
		await shot("21-Ambient-%d-front"%actor.kind)
		if actor.kind in [0,1,7,8]:
			game.view.global_position=t*(Vector3(2.76,.89,4.233)*scale)
			game.view.look_at(t.origin,Vector3.UP)
			await shot("22-Ambient-%d-rear"%actor.kind)

func garage_stills() -> void:
	# A reproducible view of each showroom model without interface chrome.
	# Use the real showroom, lamps and orbit distance limits.
	game.quality=2
	game.apply_quality()
	game.open_studio()
	for id in range(12):
		game.change_model(id)
		game.shell.visible=false
		game.studio.touched=true
		var code:String=game.fleet.selected().id
		var small:=id>=7
		game.studio.pitch=.081 if not small else .071
		game.studio.angle=2.171 if small else 2.256
		game.studio.zoom=[.671,.643,.653,.61,.611,.601,.634,.704,.734,.707,.802,.699][id]
		await wait_frames(3)
		game.set_process(false)
		game.view.h_offset=0.
		if small:game.view.v_offset=-.121
		await shot("Garage-%02d-%s"%[id,code])
		game.studio.angle=-1.593 if small else -1.672
		game.studio.pitch=.043
		game.studio.frame(game.view,.0,small,id>0 and not small)
		game.view.h_offset=.012
		await shot("Line-%02d-%s"%[id,code])
		game.view.v_offset=.0
		game.set_process(true)
