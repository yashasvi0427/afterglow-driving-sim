extends SceneTree
## A real signal approach, autonomous traffic at multiple densities, and
## impacts in two mass classes. Drives the same manager used in Free Drive.
const Game=preload("res://src/v1/app.gd")
const Net=preload("res://src/v1/network.gd")
const Signals=preload("res://src/v1/junctions.gd")
const Plan=preload("res://src/v1/lane_plan.gd")
const Actor=preload("res://src/v1/road_actor.gd")
const Flow=preload("res://src/v1/traffic.gd")
var game:Game
var net:Net
var lights:Signals
var traffic:Flow
var trials:={}
var checks:=0
var failed:=0
var dest:=""
var logbook:FileAccess
var initial:Dictionary={}
var chosen:=-1
var location:=0.
var baseline:=0.
var reached:=0
var sustained:=0.
var frames:=0
var last_tick:=0
var before_contacts:=0

func check(ok:bool,label:String) -> void:
	checks+=1
	if not ok:
		failed+=1
		if failed<=14:printerr("FAIL ",label)

func _initialize() -> void:
	main.call_deferred()

func setup() -> void:
	game=Game.new()
	game.graphics=false
	game.testing=true
	root.add_child(game)
	game.driver.override_inputs=true
	game.density=2
	game.enter("drive",[])
	game.player.freeze=false
	game.driver.manual(0.,.0,0.)
	net=game.urban.streets
	lights=game.urban.lights
	traffic=game.urban.traffic_flow
	traffic.auto_fill=false
	# Select a long, almost straight, major approach in South Mumbai.
	# The selection is by geometry, not by array slot in a particular bake.
	for i in range(net.count):
		if net.flags(i)&Net.SIGNAL==0 or net.flags(i)&(Net.UP|Net.DOWN|Net.COAST):continue
		if net.length_of(i)<87. or not Plan.usable(net,i,true):continue
		var at:=net.length_of(i)-79.
		var t:=net.sample(i,at)
		if t.origin.length()>3070.:continue
		if t.basis.z.dot(net.sample(i,at+46.).basis.z)<.998:continue
		if not traffic.make_plan(i,at+15.,0):continue
		var found:=game.picker.guard.street(i,at,game.player)
		if found.is_empty():continue
		initial=found
		location=at
		chosen=i
		break
	check(chosen!=-1,"straight approach found")
	if chosen<0:return
	print("CONTROLS ",net.way(chosen)," ",net.title(chosen)," at ",location)
	game.move_to(initial)
	game.driver.manual(0.,.0,0.)

func record(label:String,frame:int,actor:Actor) -> void:
	var p:=actor.global_position
	logbook.store_csv_line(PackedStringArray([label,frame,frame/120.,game.urban.tick_clock,actor.ident,actor.kind,actor.trip.edges[actor.trip.cx],actor.progress,
		p.x,p.y,p.z,actor.speed,actor.wanted,actor.lead,actor.linear_velocity.length(),actor.trip.red_idx,actor.unpiloted,
		game.player.speed,game.player.impact_count,game.player.impact_peak,game.player.global_position.x,game.player.global_position.z]))

func signal_run() -> void:
	var r:=traffic.make_plan(chosen,location+16.,0)
	check(r!=null,"legal route to a traffic light")
	if not r:return
	var tr:=net.sample(chosen,location+16.,-net.lane_offset(chosen))
	var occupied:=game.picker.guard.street(chosen,location+16.,game.player)
	check(not occupied.is_empty(),"approach clear before placement")
	game.urban.tick_clock=Signals.PERIOD+17.-lights.offset(chosen)
	var actor:=traffic.insert(r,0,8.66)
	actor.wanted=8.66
	var stop:=r.stops[0]-actor.half_length
	var waiting:=.0
	var most:=.0
	var moved:=.0
	var peak_drift:=.0
	var states:={}
	for j in range(3024):
		await physics_frame
		if not is_instance_valid(actor):
			check(false,"car remains on approach")
			return
		var colour:=lights.aspect(chosen,game.urban.tick_clock)
		states[colour]=1
		if j==40:
			check(not game.picker.guard.footprint(game.player,actor.global_transform),"spawn guard refuses occupied lane")
			check(actor.global_position.distance_to(tr.origin)>.61,"traffic moves")
		if j%8==0:record("approach",j,actor)
		if colour==Signals.RED:
			if actor.speed<.2 and actor.progress>stop-1.641:waiting+=1./120.
			most=maxf(most,actor.progress)
		elif colour==Signals.GREEN:
			moved=maxf(moved,actor.progress-stop)
		peak_drift=maxf(peak_drift,actor.global_position.distance_to(actor.guide.origin))
	check(waiting>4.,"red yields a complete stop")
	check(most<=stop+.09,"front bumper clear of stop line")
	check(moved>8.,"green permits traffic")
	check(peak_drift<.924,"guide tracks body")
	check(not actor.unpiloted,"no contact during signal run")
	check(traffic.red_stops>=1 and traffic.restarts>=1 and traffic.red_passes==0,"single signal stop, resume and zero violations")
	for k in range(72):states[lights.aspect(chosen,.5*k)]=1
	check(states.size()==3,"three coloured states")
	trials["approach"]={"way":net.way(chosen),"street":net.title(chosen),"station":location,"stopped_seconds":waiting,"line_gap_m":stop-most,"green_distance_m":moved,"max_body_error":peak_drift}
	print("SIGNAL ",JSON.stringify(trials.approach))
	traffic.clear()
	await process_frame

func impact(kind:int) -> Dictionary:
	game.move_to(initial,51.)
	game.driver.manual(0.,0.,0.)
	var path:=traffic.make_plan(chosen,location+16.,kind)
	check(path!=null,"impact fixture lane")
	if not path:return {}
	var actor:=traffic.insert(path,kind,.0)
	actor.wait_control=9.
	var point:=actor.global_position
	var before:=.0
	var driver:=0.
	var other:=0.
	var touch:=-1
	var steps:=0
	var start:=0.
	var initial_distance:=actor.global_position.distance_to(game.player.global_position)
	var peak_forward:=.0
	for j in range(314):
		await physics_frame
		if j%3==0 or (j>61 and j<118):record("crash-%d"%kind,j,actor)
		if j==2:start=game.player.speed
		peak_forward=maxf(peak_forward,actor.linear_velocity.dot(-initial.transform.basis.z))
		if not actor.unpiloted:
			before=game.player.speed
		elif touch<0:touch=j
		if touch>=0 and j==touch+4:
			driver=game.player.speed
			other=actor.linear_velocity.length()
			steps+=1
		if touch>0 and j==touch+33:game.driver.manual(0.,.91,0.)
	var moved:=point.distance_to(actor.global_position)
	check(touch>15 and steps==1,"solver contact for actor "+str(kind))
	check(actor.unpiloted and actor.gravity_scale==1.,"guide releases on contact "+str(kind))
	check(driver<start and other>.344,"player slows and body gains speed "+str(kind))
	check(moved>.085 and game.player.impact_count>0 and peak_forward>.47,"impact seen and body displaced "+str(kind))
	var dev:={"class":"bus" if kind else "taxi","kg":actor.mass,"t":touch/120.,"approach_mps":start,"last_mps":before,"distance_m":initial_distance,"peak_forward":peak_forward,"solver_delta":actor.release_delta,
		"player_after_4_ticks_mps":driver,"other_after_4_ticks_mps":other,"displacement_m":moved,"peak_Ns":game.player.impact_peak,"inferred":game.player.impact_estimated}
	print("CONTACT ",JSON.stringify(dev))
	traffic.clear()
	await process_frame
	return dev

func crowds(tier:int,seconds:float) -> void:
	game.density=tier
	traffic.auto_fill=true
	traffic.demand=Flow.LIMIT[tier]
	game.move_to(initial)
	game.driver.manual(0.,.0,.0)
	traffic.prime(game.player.global_position,14)
	var peak:=0
	var moving:=0
	var start_actors:=traffic.index
	var stamp:=Time.get_ticks_usec()
	var previous:=traffic.report()
	var closest:=INF
	var people:=0.
	for j in range(roundi(seconds*120.)):
		await physics_frame
		if j%12!=0:continue
		peak=maxi(peak,traffic.residents.size())
		var n:=0
		for car:Actor in traffic.residents:
			closest=minf(closest,car.global_position.distance_to(game.player.global_position))
			if car.speed>1.02:n+=1
			if j%60==0:record("flow-%d"%tier,j,car)
		people+=n*.1
		moving=maxi(moving,n)
		if j%120==36:check(traffic.residents.size()<=Flow.LIMIT[tier],"density limit")
	check(peak==Flow.LIMIT[tier],"complete traffic population at "+str(tier))
	check(tier==0 or moving>0,"moving population")
	check(game.player.impact_count==0,"traffic keeps parked player clear")
	check(game.hud.traffic_icons.size()<=Flow.LIMIT[tier],"bounded radar")
	var measurement:=traffic.report()
	var delta:=func(field:String):return measurement[field]-previous[field]
	var row:={"density":tier,"seconds":seconds,"count":peak,"moving_max":moving,"minimum_centre_m":closest if tier else 0.,"vehicle_s":people,
		"retired_or_spawned":traffic.index-start_actors,"AI_bodies_touched":delta.call("in_contact"),"stops":delta.call("red_stops"),
		"resumes":delta.call("resumed"),"red_violations":delta.call("red_passes"),"km":delta.call("vehicle_metres")*.001,"wall_ms":(Time.get_ticks_usec()-stamp)*.001}
	trials["flow_"+str(tier)]=row
	print("CROWD ",JSON.stringify(row))
	traffic.auto_fill=false
	traffic.clear()
	await process_frame

func main() -> void:
	dest=OS.get_cmdline_user_args()[0]
	logbook=FileAccess.open(dest.path_join("traffic.csv"),FileAccess.WRITE)
	logbook.store_csv_line(["test","tick","s","signal_s","vehicle","kind","edge","distance","x","y","z","mps","goal","gap","body_speed","red_idx","hit","player_mps","count","Ns","px","pz"])
	setup()
	await process_frame
	if chosen>=0:
		await signal_run()
		var cab:=await impact(0)
		var bus:=await impact(1)
		trials["collision"]=[cab,bus]
		if not bus.is_empty() and not cab.is_empty():
			check(cab.displacement_m>bus.displacement_m,"taxi travels farther under the same impact")
			check(cab.other_after_4_ticks_mps>bus.other_after_4_ticks_mps,"heavier target deflects less")
			check(cab.player_after_4_ticks_mps>bus.player_after_4_ticks_mps,"heavier target takes more of the player's speed")
		for k in [0,1,2,3]:await crowds(k,[1.,10.,25.,39.][k])
		check(traffic.illegal==0 and traffic.contraflow==0,"no unlawful choice or side")
		check(traffic.coaches>1 and traffic.city_cabs>2 and traffic.commuting>0,"mixed local fleet")
		check(traffic.red_passes==0,"no red violation")
		trials["summary"]=traffic.report()
		print("FLOWS ",JSON.stringify(trials.summary))
	logbook.close()
	trials["checks"]=checks
	trials["failed"]=failed
	var out:=FileAccess.open(dest.path_join("traffic.json"),FileAccess.WRITE)
	out.store_string(JSON.stringify(trials,"\t"))
	out.close()
	print("TRAFFIC_OK " if not failed else "TRAFFIC_FAIL ","checks=",checks," failed=",failed)
	quit(int(failed>0))
