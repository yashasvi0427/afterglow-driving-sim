extends SceneTree
## A launch matrix across every active district and powertrain. All starts
## go through the picker, clearance queries, handoff and real body solver.
const Game=preload("res://src/v1/app.gd")
const Net=preload("res://src/v1/network.gd")
var game:Game
var net:Net
var dest:=""
var checks:=0
var failed:=0
var starts:=0
var blocked:=0
var coast:=0
var other:=0
var shortest:=INF
var longest:=0.
var names:={}
var total_reversed:=0
var total_edges:=0
var total_legal:=0
var corrected_turns:=0
var height_seen:=0.
var turns:=0
var report:Dictionary={}
var notes:Array=[]
var rows:FileAccess
var ceiling:=0.
var max_displacement:=.0
var stop_watch:=0

func _initialize() -> void:
	run.call_deferred()

func test(good:bool,message:String) -> void:
	checks+=1
	if good:return
	failed+=1
	if failed<=14:printerr("FAIL ",message)
	if notes.size()<100:notes.append(message)

func advance(n:int) -> void:
	for i in range(n):await physics_frame

func setup_vehicle(i:int) -> void:
	if i!=game.fleet.index:
		game.fleet.index=i
		game.fleet.filter_kind=game.fleet.selected().kind
		game.configure_player()
	game.driver.override_inputs=true
	game.driver.reset()

func start_at(idx:int,vehicle:int) -> void:
	game.open_city()
	setup_vehicle(vehicle)
	game.open_locations()
	var map:=game.picker
	var place:Dictionary=map.dests[idx]
	var car:=game.player
	var title:String=place.title
	var bike:=car.wheels.size()==2
	var expected:bool=place.zone in ["South","Coast"] or (net.meta.region=="mumbai" and not (bike and title.contains("Sea Link")))
	var label:="%s / %s"%[title,game.fleet.selected().id]
	test(place.open==expected,"availability "+label)
	map.landmark(idx)
	if not expected:
		blocked+=1
		test(map.map_only==idx,"blocked launch "+label)
		return
	var pin:=map.current.duplicate()
	test(not pin.is_empty() and map.map_only<0 and map.selected==idx,"road found "+label)
	if pin.is_empty():return
	test(map.guard.recheck(pin,car),"valid start "+label)
	var way:=-1
	var shift:float=pin.point.distance_to(place.pos)
	if pin.kind=="street":
		way=net.way(pin.edge)
		test(net.permits(pin.edge)&(Net.MOTO if bike else Net.AUTO)!=0,"vehicle permitted "+label)
		test(not net.flags(pin.edge)&Net.COAST,"urban pose "+label)
		if pin.can_flip:
			var flip:=map.guard.reverse(pin,car)
			if not flip.is_empty():
				test(net.opposite(pin.edge)==flip.edge and map.guard.recheck(flip,car),"return lane "+label)
				total_reversed+=1
		else:
			test(map.guard.reverse(pin,car).is_empty(),"no opposing one-way "+label)
			corrected_turns+=1
		other+=1
	else:coast+=1
	var start:Transform3D=pin.transform
	shortest=minf(shortest,shift)
	longest=maxf(longest,shift)
	test(shift<650.,"distance from place "+label)
	game.action("begin")
	test(game.page=="descent" and car.freeze and car.global_position.distance_to(start.origin)<.053,"cinematic start "+label)
	game.descent_time=2.46
	game.fly_in()
	test(game.page=="drive" and game.chase.current and not car.freeze,"hand over "+label)
	await advance(18)
	var drift:=car.global_position.distance_to(start.origin)
	var touch:=0
	for w in car.wheels:
		if w.touching:touch+=1
	test(touch==car.wheels.size(),"settled contact "+label)
	test(car.speed<.595 and car.impact_count==0 and drift<.231,"clear body "+label)
	max_displacement=maxf(max_displacement,drift)
	test(net.road!="" and net.place!="","address readout "+label)
	if vehicle==0 or vehicle==11:
		var before:=game.world_resets
		game.command(KEY_R)
		test(game.world_resets==before+1,"recover "+label)
		await advance(8)
		test(car.speed<.735 and car.impact_count==0 and car.wheels.all(func(w):return w.touching),"recovery stable "+label)
		if pin.can_flip and pin.kind=="street":
			var reset_dir:=-car.global_basis.z
			var count:=game.world_resets
			game.command(KEY_T)
			if game.world_resets==count+1:
				await advance(8)
				test((-car.global_basis.z).dot(reset_dir)<.13,"turns on two-way "+label)
				turns+=1
	var result:=[game.fleet.selected().id,title,pin.kind,pin.street,pin.area,pin.heading,way,start.origin.x,start.origin.y,start.origin.z,shift,touch,drift,car.speed,car.impact_count]
	rows.store_csv_line(PackedStringArray(result))
	if not names.has(title):names[title]=[0,pin.street,shift,pin.heading]
	names[title][0]+=1
	height_seen=maxf(height_seen,absf(start.origin.y))
	starts+=1

func road_access() -> void:
	setup_vehicle(0)
	var guard:=game.picker.guard
	var car:=game.player
	var by_type:={}
	for mode in [Net.AUTO,Net.MOTO]:
		if mode==Net.MOTO:setup_vehicle(10)
		car=game.player
		for k in range(net.count):
			if net.permits(k)&mode:continue
			var key:=str(mode)
			if int(by_type.get(key,0))>99:continue
			test(guard.street(k,net.length_of(k)*.5,car).is_empty(),"excluded road")
			by_type[key]=int(by_type.get(key,0))+1
	for area in [Vector2(-1609.,-1533.),Vector2(1928.,913.),Vector2(1509.,732.),Vector2(-35500.,-31700.)]:
		var found:=guard.nearest(area,false,car)
		if not found.is_empty():
			test(guard.recheck(found,car) and found.point.distance_to(area)>12.,"water snaps before placement")
	report["blocked_lanes"]=by_type
	var markers:Array=net.meta.bookmarks
	var seen:={}
	for rec:Array in markers:
		var id:=int(rec[1])
		test(id>=0 and id<net.count and net.flags(id)&Net.NAMED!=0,"named road index")
		seen[net.title(id)]=true
		total_edges+=1
	report["streets"]=seen.size()
	test(total_edges>610,"searchable roads")
	# Check elevation and appropriate road occupancy on over/underpasses.
	setup_vehicle(0)
	for label in ["raised","tunnel"]:
		var actual:=0
		for id_ in net.meta.get("examples",{}).get(label,[]):
			var id:=int(id_)
			if not net.permits(id)&Net.AUTO:continue
			var span:=net.length_of(id)
			var pose:=guard.nearest_on(id,span*.5,game.player)
			if pose.is_empty():continue
			test(guard.recheck(pose,game.player),"level separation")
			actual+=1
			if actual==14:break
		report[label]=actual

func run() -> void:
	var a:=OS.get_cmdline_user_args()
	dest=a[0]
	rows=FileAccess.open(dest.path_join("district-starts.csv"),FileAccess.WRITE)
	rows.store_csv_line(["vehicle","selection","type","street","neighbourhood","heading","way","x","y","z","offset_m","tyres","drift_m","after_mps","impacts"])
	game=Game.new()
	game.graphics=false
	game.testing=true
	game.density=0
	root.add_child(game)
	game.driver.override_inputs=true
	await process_frame
	net=game.urban.streets
	game.open_city()
	game.open_locations()
	var places:=game.picker.num_sites
	var models:=game.fleet.records.size()
	stop_watch=Time.get_ticks_usec()
	for i in range(places):
		for j in range(models):await start_at(i,j)
		if not names.has(game.picker.dests[i].title):continue
		print("PLACE ",game.picker.dests[i].title," ",names[game.picker.dests[i].title])
		await process_frame
	game.open_title()
	road_access()
	test(names.size()>17,"minimum city coverage")
	test(starts+blocked==models*places,"complete matrix")
	test(game.urban.faults==0,"no streaming faults")
	test(game.urban.dropped>45,"spatial eviction")
	test(total_reversed+corrected_turns>35,"two-way or restricted")
	rows.close()
	report.merge({"region":net.meta.region,"catalogue":places,"models":models,"sites":names.size(),"coastal_starts":coast,"street_starts":other,
		"starts":starts,"map_only":blocked,"max_nearest_m":longest,"highest_m":height_seen,"max_drift_m":max_displacement,"flips":total_reversed,
		"one_way_or_restricted":corrected_turns,"actual_turns":turns,"checks":checks,"failed":failed,"failures":notes,"places":names,
		"world":game.urban.measurements(),"elapsed_s":(Time.get_ticks_usec()-stop_watch)*.000001})
	var out:=FileAccess.open(dest.path_join("district.json"),FileAccess.WRITE)
	out.store_string(JSON.stringify(report,"\t"))
	out.close()
	print("DISTRICT_OK " if failed==0 else "DISTRICT_FAIL ","checks=",checks," starts=",starts," blocked=",blocked," failed=",failed)
	quit(int(failed>0))
