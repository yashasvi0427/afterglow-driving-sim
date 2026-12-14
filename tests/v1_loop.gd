extends SceneTree
const Game=preload("res://src/v1/app.gd")
const Pilot=preload("res://tests/v1_street_driver.gd")
var game:Game
var pilot:Pilot
var path:=""
var f:FileAccess
var failed:=0
var stats:Array=[]
var clock:=.0
var worst_off:=.0
var ticks:=0
var discharged:=0
var total_lost:=0
var critical:=0
var lost_front:=0
var lost_rear:=0
var last_contact:=0
var first_missing:=-1.
var last_missing:=0.
var fastest_missing:=0.
var impacts:=0
var seen:={}
var before:=0
var after:=0
var miles:=0.
var captured:=false
var limit:=180.
var sequence:=PackedInt32Array()
var progress:=0.
var still:=0.

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var a:=OS.get_cmdline_user_args()
	path=a[0]
	game=Game.new()
	game.graphics=false
	game.testing=true
	root.add_child(game)
	game.driver.override_inputs=true
	game.density=0
	for j in range(3):await process_frame
	var models:=a[1].split(",") if a.size()>1 else PackedStringArray(["0"])
	for id in models:
		await scenario(int(id),float(a[2]) if a.size()>2 else 50.)
	var out:=FileAccess.open(path.path_join("loop.json"),FileAccess.WRITE)
	out.store_string(JSON.stringify(stats,"\t"))
	out.close()
	print("STREET_LOOP_OK " if not failed else "STREET_LOOP_FAIL ","runs=",stats.size()," failed=",failed)
	quit(int(failed>0))

func scenario(id:int,top:float) -> void:
	game.fleet.index=id
	game.fleet.filter_kind=game.fleet.selected().kind
	game.configure_player()
	game.enter("drive",[])
	game.player.freeze=false
	var car:=game.player
	pilot=Pilot.new()
	if not pilot.prepare(game,top):
		printerr("FAIL route")
		failed+=1
		return
	var words:=[]
	for edge in pilot.route.route:
		var way:=game.urban.streets.way(edge)
		if not words.has(way):words.append(way)
	print("PATH ",words," ",pilot.route.cost,"m")
	game.spawn(pilot.began_at)
	game.player.controls(0,1,0)
	game.driver.override_inputs=true
	await process_frame
	before=game.world_resets
	after=before
	clock=.0
	worst_off=.0
	ticks=0
	discharged=0
	total_lost=0
	critical=0
	lost_front=0
	lost_rear=0
	last_contact=0
	first_missing=-1.
	last_missing=0.
	fastest_missing=0.
	impacts=0
	seen.clear()
	sequence.clear()
	captured=false
	progress=0.
	still=0.
	miles=0.
	f=FileAccess.open(path.path_join("loop-%s.csv"%game.fleet.selected().id),FileAccess.WRITE)
	f.store_csv_line(["step","second","progress","path_error","x","y","z","kmh","wanted","pedal","brakes","steer","contact","impact","edge","street","locality","coastal","station","lateral","front_count","rear_count","front_force","rear_force","pitch_deg"])
	var boot:=Time.get_ticks_usec()
	while not pilot.finished and clock<limit:
		await physics_frame
		pilot.update(1./120.)
		ticks+=1
		clock=ticks/120.
		var count:=0
		var front:=0
		for w in car.wheels:
			if w.touching:
				if w.index<2:front+=1
				count+=1
		if count<car.wheels.size():
			total_lost+=1
			if front<car.wheels.size()/2:lost_front+=1
			if count-front<car.wheels.size()/2:lost_rear+=1
			if first_missing<0.:first_missing=clock
			last_missing=clock
			fastest_missing=maxf(fastest_missing,car.speed*3.6)
		if count==0:discharged+=1
		if count<=1:critical+=1
		var net:=game.urban.streets
		if net.last_edge>=0 and (sequence.is_empty() or net.last_edge!=sequence[-1]):sequence.append(net.last_edge)
		if net.road!="":seen[net.road]=true
		if game.on_streets:captured=true
		if pilot.cursor>progress+.12:
			progress=pilot.cursor
			still=0.
		else:still+=1./120.
		if ticks%8==0 or car.impact_count>impacts or last_contact!=count or count!=car.wheels.size():
			var p:=car.global_position
			f.store_csv_line(PackedStringArray([ticks,clock,pilot.cursor,pilot.error,p.x,p.y,p.z,car.speed*3.6,pilot.target*3.6,game.driver.gas,game.driver.slow,game.driver.steer,count,car.impact_count,net.last_edge,net.road,net.place,int(not game.on_streets),game.station,game.lateral,front,count-front,car.load_front,car.load_rear,rad_to_deg(asin(clampf(-car.global_basis.z.y,-1.,1.)))]))
		last_contact=count
		impacts=maxi(impacts,car.impact_count)
		if still>4. or pilot.error>15. or game.world_resets!=before:break
	var pos:=car.global_position
	var ms:=(Time.get_ticks_usec()-boot)/1000.
	after=game.world_resets
	var success:=pilot.finished and pilot.cursor>pilot.route.length-2. and pilot.peak<3.95 and impacts==0 and discharged==0 and captured and not game.on_streets and before==after and seen.has("Jamshedji Tata Road") and seen.has("Veer Nariman Road") and seen.has("Dinshaw Wachha Road")
	var row:={"id":game.fleet.selected().id,"success":success,"endpoint":[pos.x,pos.y,pos.z],"seconds":clock,"sim_wall_ms":ms,"distance_m":pilot.distance,"length_m":pilot.route.length,"progress":pilot.cursor,"resets":after-before,"impacts":impacts,"station":game.station,"inland":captured,"coast_finish":not game.on_streets,"ticks":ticks,"partial_wheel_ticks":total_lost,"no_contact_ticks":discharged,"front_partial_ticks":lost_front,"rear_partial_ticks":lost_rear,"start_of_unload_s":first_missing,"end_of_unload_s":last_missing,"max_kmh_during_unload":fastest_missing,"peak_bank":rad_to_deg(pilot.peak_bank),"max_error":pilot.peak,"peak_kmh":pilot.peak_speed*3.6,"streets":seen.keys(),"measured_edges":Array(sequence),"route_ways":words,"astar_visited":pilot.route.visits,"streaming":game.urban.measurements()}
	stats.append(row)
	print("LOOP ",JSON.stringify(row).left(915))
	if not success:failed+=1
	f.close()
