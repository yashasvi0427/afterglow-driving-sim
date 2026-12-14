extends Node3D
## Local physics stays ahead of the driver. The street layer and decorative
## cells share independent lifetimes and are never part of the saved pose.
const Network=preload("res://src/v1/network.gd")
const Archive=preload("res://src/v1/tile_archive.gd")
const Grain=preload("res://src/presentation/grain.gd")
const Asphalt=preload("res://src/v1/streets.gdshader")
const Flow=preload("res://src/v1/traffic.gd")
const Signals=preload("res://src/v1/junctions.gd")
const District=preload("res://src/v1/district.gd")
const CELL:=Network.CELL
const GRIP:={1:.73,2:.57,3:.49,4:1.,5:.975,6:.84,7:.674,8:.814,9:.814,10:1.,16:.785,19:.785,21:1.}
const BLOCK:=[11,14,17,18,20]
const CONTROL_RATE:=.079
const NA:=Vector2i(-1000,-1000)
var streets:=Network.new()
var atlas:=Archive.new()
var cells:Dictionary={}
var distance_level:=1
var quality:=1
var graphics:=false
var active:=false
var material:=ShaderMaterial.new()
var target:=Vector3.ZERO
var recent:=NA
var queue:Array[Vector2i]=[]
var loaded:=0
var dropped:=0
var faults:=0
var peak:=0
var generated_us:=0
var longest_us:=0
var max_triangles:=0
var tick_clock:=0.
var pending_refresh:=0.
var next_update:=0.
var last_position:=Vector3.ZERO
var temp_age:=0.
var sampled:Dictionary={}
var saved:Dictionary={}
var stages:Dictionary={}
var game
var near_coast:=true
var area_name:=""
var landmarks
var lights:Signals
var city_blocks:=District.new()
var detail_wait:=0.
var traffic_flow:=Flow.new()
var drives:=false
var measure_only:=false
var active_criteria:=false
var focus_zone:=NA
var urgency:=false

func setup(session,graphics_on:bool) -> bool:
	name="Mumbai streets"
	game=session
	graphics=graphics_on
	if not streets.read_index(session.course):
		push_error("Cannot open street graph")
		return false
	if not atlas.setup("roads",streets.meta.region):
		push_error("Cannot open streets")
		return false
	add_child(city_blocks)
	if not city_blocks.setup(streets,graphics):
		push_error("Cannot read city blocks")
		return false
	lights=Signals.new(streets,graphics)
	add_child(traffic_flow)
	drives=session is Node3D
	if drives:traffic_flow.setup(session,streets,lights,graphics)
	var route=game.course
	material.shader=Asphalt
	if graphics:
		material.set_shader_parameter("grain",Grain.get_texture())
		landmarks=load("res://src/v1/city_icons.gd").new()
		add_child(landmarks)
		landmarks.setup(city_blocks.archive.info.landmarks)
		landmarks.fill_city(streets)
	protect_plazas()
	active=true
	route.network_active=true
	route.streets=streets
	route.gaps=streets.coast_ranges.duplicate()
	route.town=streets.inland.duplicate()
	route.bay=streets.seaward.duplicate()
	return true

func configure(tier:int,far_level:int,wet:bool) -> void:
	var change:=quality!=tier or distance_level!=far_level
	quality=tier
	distance_level=far_level
	material.set_shader_parameter("rain",float(wet))
	if city_blocks.ready_for_drive:city_blocks.configure(tier,far_level,game.day)
	if change:recent=NA

func draw_surface(parent:Node3D,shapes:Dictionary) -> void:
	var xyz:=PackedVector3Array()
	var uv:=PackedVector2Array()
	for k:int in shapes:
		if k==21:continue
		var vertices:PackedVector3Array=shapes[k]
		xyz.append_array(vertices)
		var tag:=PackedVector2Array()
		tag.resize(vertices.size())
		tag.fill(Vector2(k,0.))
		uv.append_array(tag)
	if xyz.is_empty():return
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=xyz
	arrays[Mesh.ARRAY_TEX_UV]=uv
	var m:=ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	m.surface_set_material(0,material)
	var ground:=MeshInstance3D.new()
	ground.name="Pavement"
	ground.mesh=m
	ground.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(ground)
	max_triangles=maxi(max_triangles,xyz.size()/3)

static func collision(parent:Node3D,faces:PackedVector3Array,mask:int,grip:float,label:String) -> void:
	if faces.is_empty():return
	var geom:=ConcavePolygonShape3D.new()
	geom.set_faces(faces)
	geom.backface_collision=true
	var collider:=CollisionShape3D.new()
	collider.shape=geom
	var body:=StaticBody3D.new()
	body.collision_layer=mask
	body.collision_mask=2
	body.name=label
	body.set_meta(&"grip",grip)
	body.add_child(collider)
	parent.add_child(body)

func contact(part:Node3D,shapes:Dictionary) -> void:
	var masks:={}
	for k:int in shapes:
		if not GRIP.has(k) and not BLOCK.has(k):continue
		var factor:=float(GRIP.get(k,0.))
		var group:PackedVector3Array=masks.get(factor,PackedVector3Array())
		group.append_array(shapes[k])
		masks[factor]=group
	for grip:float in masks:
		collision(part,masks[grip],1 if grip>0 else 4,grip,"Guide" if grip==0. else ("Asphalt" if grip==1. else "Surface"))

func load_tile(key:Vector2i) -> bool:
	if cells.has(key):return true
	if not atlas.sections.has(key):return false
	var start:=Time.get_ticks_usec()
	var data:=atlas.read(key)
	if data.is_empty():
		faults+=1
		return false
	var part:=Node3D.new()
	part.name="Streets_%d_%d"%[key.x,key.y]
	part.set_meta(&"cell",key)
	contact(part,data.geometry)
	city_blocks.install(part,key,self)
	if graphics:
		draw_surface(part,data.geometry)
		lights.install(part,key,data.detail.get("signal",[]))
	add_child(part)
	if not data.detail.is_empty():part.set_meta(&"street",data.detail)
	cells[key]=part
	loaded+=1
	peak=maxi(peak,cells.size())
	var time:=Time.get_ticks_usec()-start
	generated_us+=time
	longest_us=maxi(longest_us,time)
	return true

func release(key:Vector2i) -> void:
	if not cells.has(key):return
	var old:Node3D=cells[key]
	cells.erase(key)
	city_blocks.remove(key)
	lights.remove(key)
	remove_child(old)
	old.queue_free()
	dropped+=1

func clear_all() -> void:
	for k in cells.keys():release(k)
	queue.clear()
	recent=NA

func nearby(centre:Vector2i,r:int) -> Array[Vector2i]:
	var list:Array[Vector2i]=[]
	for i in range(centre.x-r,centre.x+r+1):
		for j in range(centre.y-r,centre.y+r+1):
			var k:=Vector2i(i,j)
			if atlas.sections.has(k):list.append(k)
	return list

func radius() -> int:
	if not graphics:return 1
	return [2,3,4][distance_level]

func refresh(key:Vector2i,eager:bool) -> void:
	var r:=radius()
	var future:=nearby(key,r)
	var centre:=Vector2(target.x,target.z)/CELL
	var by_distance:=func(a:Vector2i,b:Vector2i):
		return (Vector2(a)+Vector2(.5,.5)).distance_squared_to(centre)<(Vector2(b)+Vector2(.5,.5)).distance_squared_to(centre)
	future.sort_custom(by_distance)
	queue.clear()
	for k:Vector2i in cells.keys():
		var q:Vector2i=(k-key).abs()
		if q.x>r+1 or q.y>r+1:release(k)
	for k in future:
		if cells.has(k):continue
		var delta:=(k-key).abs()
		if (delta.x<=1 and delta.y<=1) or eager:load_tile(k)
		else:queue.append(k)
	recent=key
	if graphics:
		city_blocks.skyline(recent,cells)
		city_blocks.foreground_step(cells,target,eager)

func focus(p:Vector3,eager:=false) -> void:
	target=p
	var key:=Network.cell(Network.xz(target))
	if key!=recent or eager:refresh(key,eager)

func probe(p:Vector3) -> void:
	# Collision probes may refer to another district while the map is up.
	# Retain the current camera area until the player confirms the new start.
	var key:=Network.cell(Network.xz(p))
	if key==focus_zone and cells.has(key):return
	if cells.size()>(2*radius()+3)**2+24:
		for old:Vector2i in cells.keys():
			var delta:=(old-recent).abs()
			if maxi(delta.x,delta.y)>radius()+1:release(old)
	for k in nearby(key,1):load_tile(k)
	focus_zone=key

func stream() -> void:
	if not graphics:return
	if queue.is_empty():
		if detail_wait>0.:detail_wait-=1.
		else:
			city_blocks.foreground_step(cells,target,false)
			detail_wait=3.
		return
	var deadline:=Time.get_ticks_usec()+(1800 if quality>0 else 1000)
	while not queue.is_empty():
		load_tile(queue.pop_front())
		if Time.get_ticks_usec()>=deadline:break
	city_blocks.skyline(recent,cells)
	city_blocks.foreground_step(cells,target,false)

func teleport(p:Vector3) -> void:
	if drives:
		traffic_flow.clear()
		traffic_flow.offset=tick_clock
	focus(p,true)
	streets.clear_history()
	sampled={}
	next_update=0.
	near_coast=coast_distance(p)<51.
	last_position=p

func coast_distance(p:Vector3) -> float:
	if p.x>451. or p.y>15. or p.z>323. or p.x< -1042. or p.z< -3210.:return INF
	var q:Vector2=game.course.nearest(p)
	return p.distance_to(game.course.at(q.x))

func tick(dt:float) -> void:
	tick_clock+=dt
	if drives and game.page=="drive":traffic_flow.tick(dt,tick_clock)
	next_update-=dt
	if next_update>0.:return
	next_update=CONTROL_RATE
	var player=game.player
	var p:Vector3=player.global_position
	focus(p)
	if graphics:lights.tick(tick_clock,p)
	var look:Vector3=-player.global_basis.z
	streets.mode=Network.MOTO if player.wheels.size()==2 else Network.AUTO
	sampled=streets.local(p,look,streets.last_edge,39.)
	var previous:=streets.direction
	var issue:=streets.observe(sampled,streets.mode)
	near_coast=false
	if not sampled.is_empty():
		var edge:int=sampled.edge
		near_coast=bool(streets.flags(edge)&Network.COAST)
		if not near_coast and sampled.distance<15. and p.x<445. and p.z> -3180. and p.z<298.:
			near_coast=coast_distance(p)<25.
	if player.speed>1.3 and issue!="" and issue!=previous:game.hud.display(issue,2.58)

func measurements() -> Dictionary:
	return {"active_signals":lights.lit,"signals_switched":lights.switches,"reads":atlas.reads,"loaded":loaded,"dropped":dropped,"live":cells.size(),"peak":peak,
		"longest_cell_us":longest_us,"cpu_build_us":generated_us,"decode_us":atlas.micros,
		"buildings_read":city_blocks.archive.reads,"block_bytes":city_blocks.archive.bytes,"detail_cells":city_blocks.foreground.size(),"active_horizon":city_blocks.sky_nodes.size(),"horizon_instances":city_blocks.sky_instances,"horizon_read_us":city_blocks.sky_read_us,"horizon_build_us":city_blocks.sky_build_us,"decoded_bytes":atlas.bytes,"largest_cell":atlas.largest,"faults":faults,"lookups":streets.lookups,
		"candidate_edges":streets.tested,"max_visible_cell_triangles":max_triangles}

func protect_plazas() -> void:
	# These plaza landmarks are not solid outline extrusions. Preserve
	# the three actual openings in the Gateway in both test and play.
	var body:=StaticBody3D.new()
	body.name="Plaza architecture"
	body.collision_layer=4
	body.collision_mask=2
	var n:=Vector3(-.615,0.,-.789).normalized()
	var t:=Transform3D(Basis(Vector3.UP.cross(n),Vector3.UP,n),Vector3(1425.45,.0,628.38))
	for side:float in [-1.,1.]:
		for arch:Vector3 in [Vector3(7.401,4.504,14.871),Vector3(18.342,4.023,11.93)]:
			var item:=CollisionShape3D.new()
			var stone:=BoxShape3D.new()
			stone.size=Vector3(arch.y,9.35,arch.z)
			item.shape=stone
			item.transform=t*Transform3D(Basis.IDENTITY,Vector3(arch.x*side,4.538,.0))
			body.add_child(item)
	for p:Vector3 in [Vector3(1102.88,.882,-537.),Vector3(485.,7.843,-1256.)]:
		var piece:=CollisionShape3D.new()
		var base:=CylinderShape3D.new()
		base.height=p.y*2.12
		base.radius=6.913 if p.y<2. else 85.
		piece.shape=base
		piece.position=p
		body.add_child(piece)
	add_child(body)
