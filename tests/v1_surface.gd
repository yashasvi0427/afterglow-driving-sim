extends SceneTree
## Sweep the game colliders, not the compiler's source shapes. The report
## separates missing road support, raised contacts and authored depressions.
const Borough=preload("res://src/v1/borough.gd")
const Road=preload("res://src/world/road.gd")
const Course=preload("res://src/world/course.gd")
const Network=preload("res://src/v1/network.gd")
var course:=Course.new("marine")
var day:=false
var world:=Borough.new()
var road:=Road.new()
var net:=world.streets
var ray:=PhysicsRayQueryParameters3D.new()
var room:PhysicsDirectSpaceState3D
var severe:=0
var missing:=0
var raised:=0
var bumps:=0
var count:=0
var edges:=0
var elevated:=0
var wet:=0
var seams:=0
var dims:={}
var worst:={}
var errors:FileAccess
var path:=""
var dips:=0
var unseen:=0
var max_grade:=.0
var owner:Dictionary={}
var boot:=0
var coast_tests:=0

func _initialize() -> void:
	run.call_deferred()

func check(i:int,d:float,offset:float,at:Transform3D,coast:=false) -> void:
	var p:=at.origin
	ray.from=p+Vector3.UP*.426
	ray.to=p-Vector3.UP*.56
	var hit:=room.intersect_ray(ray)
	count+=1
	if coast:coast_tests+=1
	var diff:float=-1. if hit.is_empty() else hit.position.y-p.y
	var fault:=""
	if hit.is_empty():
		missing+=1
		fault="no collision"
	elif diff>.084:
		raised+=1
		fault="high"
	elif diff<-.067:
		severe+=1
		fault="low"
	elif diff<-.004:bumps+=1
	if fault!="":
		var title:="Marine" if i<0 else net.title(i)
		var key:="waterfront" if i<0 else str(net.way(i))
		worst[key]=int(worst.get(key,0))+1
		var row:=[i,key,title,d,offset,p.x,p.y,p.z,fault,diff,"" if hit.is_empty() else hit.collider.name]
		if missing+raised+severe<=7:print("PROBE ",row)
		if errors:errors.store_csv_line(PackedStringArray(row))

func edge(i:int) -> void:
	var length:=net.length_of(i)
	var n:=maxi(1,ceili(length/4.))
	edges+=1
	if net.flags(i)&(Network.UP|Network.DOWN):elevated+=1
	if net.flags(i)&Network.COAST:return
	for j in range(n):
		var d:=length*(j+.5)/n
		var off:=-net.lane_offset(i)
		var at:=net.sample(i,d,off)
		if length>150.:world.probe(at.origin)
		check(i,d,off,at)

func coast() -> void:
	for k in range(1,1960):
		var d:=k*2.
		var a:=course.at(d)
		world.focus(a)
		for back:bool in [false,true]:
			var x:=course.lane(d,back)
			var tr:=Transform3D(course.basis_at(d),course.at(d,x))
			check(-1,d,x,tr,true)
			for offset in [-.83,.83]:
				tr.origin=course.at(d,x+offset)
				check(-1,d,x+offset,tr,true)
		if k%93==0:await process_frame

func run() -> void:
	boot=Time.get_ticks_usec()
	if not OS.get_cmdline_user_args().is_empty():
		path=OS.get_cmdline_user_args()[0]
		errors=FileAccess.open(path.path_join("surface-bounds.csv"),FileAccess.WRITE)
		errors.store_csv_line(PackedStringArray(["edge","way","street","m","shift","x","y","z","fault","height","shape"]))
	root.add_child(world)
	if not world.setup(self,false):
		printerr("FAIL surface setup")
		quit(1)
		return
	root.add_child(road)
	road.generate(course,false)
	ray.collision_mask=1
	ray.hit_from_inside=true
	room=world.get_world_3d().direct_space_state
	await process_frame
	for i in range(net.count):
		var at:=net.sample(i,net.length_of(i)*.50)
		var k:=net.cell(net.xz(at.origin))
		if not owner.has(k):owner[k]=[]
		owner[k].append(i)
	var keys:=owner.keys()
	keys.sort()
	var j:=0
	for k:Vector2i in keys:
		world.focus(Network.xyz((Vector2(k)+Vector2(.5,.5))*Network.CELL))
		for i:int in owner[k]:edge(i)
		if world.cells.has(k):
			var cell:Node3D=world.cells[k]
			if cell.has_meta(&"street"):
				for pit:Array in cell.get_meta(&"street").get("dip",[]):
					var centre:=Vector3(pit[0],0.,pit[1])
					ray.from=centre+Vector3.UP*.23
					ray.to=centre-Vector3.UP*.26
					var hit:=room.intersect_ray(ray)
					dips+=1
					if hit.is_empty() or absf(hit.position.y+pit[2])>.003:
						unseen+=1
						if unseen<=7:print("PIT_OBSCURED ",pit," got ","none" if hit.is_empty() else hit.position.y)
		j+=1
		if j%20==0:await process_frame
	await coast()
	var total:=missing+severe+raised
	var result={"probe_count":count,"waterfront_probes":coast_tests,"directed_edges":edges,"deck_edges":elevated,"no_support":missing,"low":severe,"raised":raised,"depression_samples":bumps,"pit_tests":dips,"unseen_pits":unseen,"wall_us":Time.get_ticks_usec()-boot,"stats":world.measurements()}
	var ranks:=worst.keys()
	ranks.sort_custom(func(a,b):return worst[a]>worst[b])
	for k in ranks.slice(0,8):print("ISSUE ",k," ",worst[k])
	print("SURFACE_SAMPLE ",JSON.stringify(result))
	if not path.is_empty():
		var out:=FileAccess.open(path.path_join("surface-results.json"),FileAccess.WRITE)
		if out:out.store_string(JSON.stringify(result,"\t"))
		errors.close()
	var success:=count>90000 and world.faults==0 and missing==0 and total==0 and unseen==0
	print("SURFACE_OK " if success else "SURFACE_DEFECTS ",count," samples ",total," outside limits")
	quit(0 if success else 1)
