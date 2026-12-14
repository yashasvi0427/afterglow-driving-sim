extends Node3D
## Only traffic near the explorer is populated. Short legal itineraries
## are generated on demand. Bodies and signal timing freeze with the city.
const Net=preload("res://src/v1/network.gd")
const Plan=preload("res://src/v1/lane_plan.gd")
const Signals=preload("res://src/v1/junctions.gd")
const Conflicts=preload("res://src/v1/conflicts.gd")
const Commuter=preload("res://src/v1/commuters.gd")
const Actor=preload("res://src/v1/road_actor.gd")
const Y:=Vector3.UP
const LIMIT:=[0,7,16,28]
const MIX:=[0,3,1,0,2,4,0,6,1,5,0,3,4,2,1,5,0]
const WIDTH:=208.
var game
var streets:Net
var signals:Signals
var residents:Array[Actor]=[]
var yields:=0
var brake_taxi:=false
var cab_wait:=.0
var nearby:=PackedInt32Array()
var hub:=Vector3(INF,0.,0.)
var rng:=RandomNumberGenerator.new()
var graphics:=false
var permitted:=true
var auto_fill:=true
var activity:=0.
var demand:=0
var initial:=true
var live:=0
var boxes:=0
var city_cabs:=0
var three_wheels:=0
var scooters:=0
var coaches:=0
var commuting:=0
var candidates:=0
var phase_changes:=0
var route_count:=0
var illegal:=0
var contraflow:=0
var red_passes:=0
var red_stops:=0
var restarts:=0
var blocked:=0
var road_time:=0.
var travelled:=0.
var contact_count:=0
var car_contact:=0
var brake_changes:=0
var at_speed:=0
var plans_us:=0
var plan_peak_us:=0
var computations:=0
var last_active:=0
var histogram:={}
var sparse:=0
var near:=0
var index:=0
var time:=0.
var offset:=0.

func setup(session,net:Net,controller:Signals,show:bool) -> void:
	name="Road traffic"
	game=session
	streets=net
	signals=controller
	graphics=show
	rng.seed=248505
	demand=LIMIT[game.density]

func clear() -> void:
	for car:Actor in residents:
		remove_child(car)
		car.queue_free()
	residents.clear()
	initial=true
	hub=Vector3(INF,0.,0.)
	activity=0.
	brake_taxi=false
	cab_wait=.0
	if game.hud:game.hud.traffic_icons.clear()

func refresh(p:Vector3) -> void:
	hub=p
	nearby.clear()
	for id in streets.candidates(Net.xz(p),WIDTH+21.):
		if not Plan.usable(streets,id,false) or streets.length_of(id)<12.4:continue
		var f:=streets.projection(id,p)
		if f.x<(WIDTH+12.)**2:nearby.append(id)

func prefer(v:Vector3) -> bool:
	return v.dot(-game.player.global_basis.z)>8.

func enough_space(p:Vector3,long:bool) -> bool:
	var gap:=23.5 if long else 14.35
	if p.distance_squared_to(game.player.global_position)<gap*gap:return false
	if game.taxi.visible and p.distance_squared_to(game.taxi.global_position)<gap*gap:return false
	for car in residents:
		var separation:=gap+(4.5 if car.kind==1 else .0)
		if p.distance_squared_to(car.global_position)<separation*separation:return false
	return true

func make_plan(i:int,at:float,kind:int,inside:=false) -> Plan:
	var plan:=Plan.new()
	var boot:=Time.get_ticks_usec()
	var good:=plan.build(streets,signals,rng,i,at,kind==1,inside)
	var ms:=Time.get_ticks_usec()-boot
	plans_us+=ms
	plan_peak_us=maxi(plan_peak_us,ms)
	if not good:return null
	return plan

func variety(plan:Plan,kind:int) -> int:
	# A short motorcar itinerary can double as a scooter itinerary only
	# when every edge AND ordered turn permits motorcycles. The suburban
	# tricycle zone is an art choice, without real-world permit claims.
	if kind not in [2,3,4,5]:return kind
	var auto:=kind in [3,4] and plan.path[0].z< -14300.
	if not auto and kind not in [2,5]:return kind
	if kind==2 and index%3==1:return kind
	var past:=PackedInt32Array()
	for e in plan.edges:
		if streets.rank_of(e)>=11:return kind
		if auto and (streets.flags(e)&(Net.UP|Net.DOWN|Net.COAST) or streets.rank_of(e)>=10):return kind
		if not streets.can_take(past,e,Net.MOTO):return kind
		past.append(e)
	return Commuter.TRIKE if auto else Commuter.SCOOTER

func insert(plan:Plan,kind:int,speed:float) -> Actor:
	index+=1
	var actor:=Actor.new()
	actor.setup(plan,kind,index,graphics,not game.day,speed)
	actor.set_meta(&"local_traffic",true)
	actor.wait_control=(index%7)/120.
	add_child(actor)
	actor.reset_physics_interpolation()
	residents.append(actor)
	var prior:=PackedInt32Array()
	for e in plan.edges:
		if not streets.can_take(prior,e,Net.MOTO if kind==Commuter.SCOOTER else Net.AUTO):illegal+=1
		if plan.left(e)>.067:contraflow+=1
		prior.append(e)
		route_count+=1
		# Keep the path intact through the longest via-way restriction.
		if prior.size()>streets.longest:prior.remove_at(0)
	if kind==0:city_cabs+=1
	elif kind==1:coaches+=1
	elif kind==Commuter.SCOOTER:scooters+=1
	elif kind==Commuter.TRIKE:three_wheels+=1
	else:commuting+=1
	live=maxi(live,residents.size())
	last_active=actor.ident
	return actor

func populate(p:Vector3,eager:bool) -> bool:
	if nearby.is_empty():return false
	var count:=residents.size()
	var choose:=int(MIX[index%MIX.size()])
	var best:=INF
	var id:=-1
	var pick:=-1
	var pos:=0.
	var lane:=false
	for trial in range(23):
		var e:=nearby[rng.randi_range(0,nearby.size()-1)]
		var length_m:=streets.length_of(e)
		var bus:=choose==1 and Plan.usable(streets,e,true)
		if choose==1 and not bus and trial<17:continue
		var along:=rng.randf_range(2.33,length_m-3.647)
		var inner:=streets.flags(e)&Net.ONE_WAY and streets.lane_count(e)>=3 and not bus and rng.randf()<.28
		var t:=streets.sample(e,along,.0 if inner else -streets.lane_offset(e))
		var rel:=t.origin-p
		var gap:=rel.length()
		if gap>WIDTH or gap<(16.3 if eager else (127. if prefer(rel) else 79.)):continue
		if gap>133. and eager and count<3:continue
		candidates+=1
		if not enough_space(t.origin,bus):continue
		var same:=float(t.basis.z.dot(game.player.global_basis.z))
		var offset_to_player:=absf(rel.dot(game.player.global_basis.x))
		var score:=gap
		if prefer(rel):
			score-=58. if count<4 else 31.
			if offset_to_player<13. and absf(same)>.51:score-=41.
		if bus:score-=74.
		if score<best:
			id=e
			pick=choose if choose!=1 or bus else 3
			best=score
			pos=along
			lane=inner
	if id<0:return false
	var route:=make_plan(id,pos,pick,lane)
	if route==null:return false
	pick=variety(route,pick)
	if pick==Commuter.TRIKE:
		for k in range(route.speed_limits.size()):route.speed_limits[k]=minf(9.3,route.speed_limits[k])
	var velocity:=minf(rng.randf_range(5.84,11.52),route.limit(0.,0.,signals,time,Actor.front_extent(pick)))
	var new_vehicle:=insert(route,pick,velocity)
	new_vehicle.wanted=velocity
	return true

func prime(p:Vector3,amount:=6) -> void:
	if not auto_fill or demand<=0:return
	if hub.distance_squared_to(p)>1815.:refresh(p)
	for j in range(amount):
		if residents.size()>=demand:break
		populate(p,true)
	initial=false
	icons()

func nearby_limit(actor:Actor,pos:Vector3,forward:Vector3,width:float,half:float,v:float,source:int) -> float:
	var base:=actor.guide
	var d:=pos-base.origin
	if absf(d.y)>2.75 or d.length_squared()>2304.:return INF
	var distance:=-d.dot(base.basis.z)
	if distance<.32:return INF
	var side:=absf(d.dot(base.basis.x))
	var dir:=forward.dot(-base.basis.z)
	var heading:=absf(dir)
	var cross:=sqrt(maxf(.0,1.-dir*dir))
	var reach:=actor.half_length+half*heading+width*cross
	var buffer:=actor.half_width+width*heading+cross*half+.31
	var gap:=distance-reach
	# Crossing traffic yields by ETA with a deterministic tie-break.
	if side>buffer:
		if heading>.713 or distance>23. or source==0 and v<.2:return INF
		var lateral:=forward.dot(base.basis.x)
		if absf(lateral)<.25 or d.dot(base.basis.x)*lateral>=.0:return INF
		var crossing_time:=(side-buffer*.69)/maxf(.1,v*absf(lateral))
		var eta:=maxf(.0,gap+.625*reach)/maxf(.73,actor.speed)
		if crossing_time>eta+1.053 or crossing_time<eta-2.26:return INF
		if crossing_time>eta+.409 and source>0 or absf(crossing_time-eta)<.413 and source>actor.ident:return INF
		return maxf(.0,gap-.733)
	if dir<-.77 and side>buffer-.45:return INF
	var headway:=clampf(actor.speed*.466,1.628,6.81)
	if dir>.684:
		if v<.0:return gap+v*.87-headway
		return gap+minf(.68,v*.114)*v-headway
	return gap-1.189

func decide(car:Actor,p:Vector3) -> void:
	computations+=1
	var sq:=car.guide.origin.distance_squared_to(p)
	car.step_period=2./120. if sq<70.**2 else (6./120. if sq<139.**2 else 14./120.)
	car.wait_control=7./120. if sq<83.**2 else (13./120. if sq<144.**2 else 22./120.)
	car.wet=game.hud.wet
	car.intent.clear()
	var plan:=car.trip
	var old:=car.wanted
	var target:=plan.limit(car.progress,car.speed,signals,time,car.half_length)
	if car.wet:target*=.828
	var dim:Vector4=game.player.spec.dimensions
	# A player backing towards a following vehicle closes the gap. Never
	# count speed in reverse as extra stopping room for the vehicle behind.
	var velocity:Vector3=game.player.linear_velocity
	var travel:float=velocity.dot(-game.player.global_basis.z)
	var gap:=nearby_limit(car,p,-game.player.global_basis.z,dim.x*.5,maxf(dim.z,dim.w),travel,0)
	if game.taxi.visible:
		gap=minf(gap,nearby_limit(car,game.taxi.global_position,-game.taxi.global_basis.z,.87,2.135,game.taxi.speed,0))
	for other:Actor in residents:
		if other==car:continue
		var tr:=other.global_transform if other.unpiloted else other.guide
		if tr.origin.distance_squared_to(car.guide.origin)>2304.:continue
		gap=minf(gap,nearby_limit(car,tr.origin,-tr.basis.z,other.half_width,other.half_length,
			other.linear_velocity.length() if other.unpiloted else other.speed,other.ident))
	var ahead:=gap
	if game.taxi.visible and game.cab_active:
		ahead=minf(ahead,Conflicts.avoid_cab(car,game.taxi.global_transform,game.taxi.linear_velocity))
	for other:Actor in residents:
		if other==car or other.unpiloted:continue
		if other.guide.origin.distance_squared_to(car.guide.origin)>2304.:continue
		ahead=minf(ahead,Conflicts.along(car,other))
	if ahead<gap:
		gap=ahead
		yields+=1
	if gap<38.:
		var follow:=sqrt(maxf(0.,gap-.793)*(4.42 if car.kind==1 else 5.871))
		target=minf(target,follow)
	car.lead=minf(gap,plan.next_stop)
	if plan.red_idx>=0 and plan.next_stop<2. and car.speed<.324:
		if not car.waiting:red_stops+=1
		car.waiting=true
	elif car.waiting and plan.red_idx<0 and car.speed>.382:
		car.waiting=false
		restarts+=1
	if old-target>.36:brake_changes+=1
	car.wanted=target
	if car.head_lamps and car.head_lamps.visible==game.day:car.head_lamps.visible=not game.day

# Record the signal at bumper crossing on the 120 Hz step. Control
# decisions for far traffic can be up to .183 s apart.
func observe_stop(car:Actor) -> void:
	var plan:=car.trip
	while car.advanced<plan.stops.size():
		var stop:=plan.stops[car.advanced]
		if is_inf(stop):
			car.advanced+=1
			continue
		if car.progress+car.half_length<=stop:break
		if stop>car.half_length and signals.aspect(plan.edges[car.advanced],time)==Signals.RED:
			red_passes+=1
			if game.testing:print("SIGNAL_CROSSING ",[car.ident,car.kind,plan.edges[car.advanced],time,stop,car.progress,car.speed,car.wanted,plan.next_stop,car.life])
		car.advanced+=1

func icons() -> void:
	var dots:=PackedVector3Array()
	if game.taxi.visible:dots.append(game.taxi.global_position)
	for actor in residents:dots.append(actor.global_position)
	game.hud.traffic_icons=dots

func retire(car:Actor) -> void:
	residents.erase(car)
	remove_child(car)
	car.queue_free()

func tick(dt:float,now:float) -> void:
	time=now
	if not permitted or game.challenge!=0 or game.practice:demand=0
	else:demand=LIMIT[game.density]
	if demand==0:
		if not residents.is_empty():clear()
		return
	var p:Vector3=game.player.global_position
	activity-=dt
	if activity<=.0:
		activity=.107
		var cap:=demand
		if auto_fill and hub.distance_squared_to(p)>3225.:refresh(p)
		for car:Actor in residents.duplicate():
			var far:=car.global_position.distance_squared_to(p)
			var finished:=car.progress>car.trip.length-car.half_length-2.61 and car.stopped_for>1.719
			var discard:=far>254.**2 or (car.unpiloted and (far>74.**2 or car.released_for>21.))
			if far>64.**2 and (finished or car.stopped_for>35.):discard=true
			if discard or residents.size()>cap:retire(car)
		if auto_fill and residents.size()<cap:
			for j in range(2):
				if residents.size()>=cap:break
				populate(p,initial or (residents.size()<3 and not game.player.speed>4.))
		icons()
		if residents.size()>=mini(6,demand) or time-offset>2.48:initial=false
	cab_wait-=dt
	if cab_wait<=.0:
		cab_wait=.061
		brake_taxi=game.taxi.visible and game.cab_active and Conflicts.cab_needs_brakes(game.taxi,residents)
	near=0
	sparse=0
	road_time+=dt
	for car in residents:
		if not car.unpiloted:
			if car.wait_control<=.0:decide(car,p)
			if car.step_period>.076:sparse+=1
			else:near+=1
			travelled+=car.speed*dt
		elif not car.tracked:
			car.tracked=true
			contact_count+=1
			if car.contact_type=="vehicle":car_contact+=1
		car.update(dt)
		if not car.unpiloted and car.advanced<car.trip.stops.size():observe_stop(car)

func report() -> Dictionary:
	return {"active":residents.size(),"max_active":live,"near":near,"distant":sparse,"admitted":index,
		"seconds":road_time,"vehicle_metres":travelled,"taxis":city_cabs,"buses":coaches,"cars":commuting,"rickshaws":three_wheels,"scooters":scooters,
		"edges":route_count,"illegal":illegal,"right_bias":contraflow,"red_passes":red_passes,
		"red_stops":red_stops,"resumed":restarts,"in_contact":contact_count,"player_or_cab":car_contact,
		"yields":yields,"brake_commands":brake_changes,"route_time_us":plans_us,"max_plan_us":plan_peak_us,"decisions":computations}
