extends "res://tests/v1_surface.gd"
## Look for walls, colliders or another road across a lane. Independent
## diagnostic. Covers a 1.8 m x 1.87 m envelope, with probes every 2 m.
## This is not an assertion that the whole network has clear shoulders.
var narrow:=0
var cross:=0
var vertical:=0
var core:=0
var outside:=0
var by_type:={}
var close:={}
var hits:FileAccess
var meters:=0.
var mask:=0
var axes:={}
var seek:=PackedInt32Array()
var filter:=0

func _initialize() -> void:
	scan.call_deferred()

func probe_segment(o:Vector3,d:Vector3) -> Dictionary:
	ray.from=o
	ray.to=o+d
	return room.intersect_ray(ray)

func measure(i:int,m:float) -> void:
	var t:=net.sample(i,m,-net.lane_offset(i))
	var mid:=t.origin
	var f:=-t.basis.z
	var x:=t.basis.x
	var y:=t.basis.y
	var sh:=.882
	var is_coast:=bool(net.flags(i)&Network.COAST)
	if is_coast:return
	if net.length_of(i)>150.:world.probe(mid)
	count+=1
	var centre:Vector3=mid+y*.573
	var tag:=""
	var gap:=0.
	ray.collision_mask=1|4
	var h:=probe_segment(mid+y*.148,y*1.731)
	if not h.is_empty():
		gap=mid.distance_to(h.position)
		vertical+=1
		tag="height"
	else:
		h=probe_segment(centre-f*1.025,f*2.05)
		if not h.is_empty():
			cross+=1
			tag="through"
		else:
			h=probe_segment(centre-sh*x,sh*2.*x)
			if not h.is_empty():
				gap=centre.distance_to(h.position)
				tag="width"
				narrow+=1
			elif net.flags(i)&3:
				# A span must supply both wheel tracks. Ignore small
				# kerb contacts here. The main tyre sweep is stricter.
				ray.collision_mask=1
				for side in [-1.,1.]:
					var q:Vector3=mid+x*(.766*side)
					h=probe_segment(q+y*.268,-y*.567)
					if h.is_empty() or absf(h.position.y-q.y)>.137:
						tag="edge"
						outside+=1
						gap=-1. if h.is_empty() else float(h.position.y-q.y)
						break
	if tag.is_empty():return
	var node:="air" if h.is_empty() else str(h.collider.name)
	var kind:=tag+" / "+node
	var name1:=net.title(i)
	by_type[kind]=int(by_type.get(kind,0))+1
	if tag=="height" or tag=="through":core+=1
	var k:=str(net.way(i))
	close[k]=int(close.get(k,0))+1
	if hits:hits.store_csv_line(PackedStringArray([i,k,name1,m,mid.x,mid.y,mid.z,tag,node,gap,maxf(0.,minf(m,net.length_of(i)-m))]))

func scan() -> void:
	var a:=OS.get_cmdline_user_args()
	var folder:=a[0]
	if a.size()>1:filter=int(a[1])
	hits=FileAccess.open(folder.path_join("lane-clearance.csv"),FileAccess.WRITE)
	hits.store_csv_line(PackedStringArray(["edge","way","street","m","x","y","z","issue","object","distance_m","end_gap"]))
	root.add_child(world)
	if not world.setup(self,false):
		printerr("FAIL road setup")
		quit(1)
		return
	root.add_child(road)
	road.generate(course,false)
	room=world.get_world_3d().direct_space_state
	ray.hit_from_inside=true
	await process_frame
	var start:=Time.get_ticks_usec()
	for i in range(net.count):
		if filter>0 and not (net.flags(i)&3) and net.rank_of(i)<filter:continue
		var p:=net.sample(i,net.length_of(i)*.5)
		var c:=net.cell(net.xz(p.origin))
		if not owner.has(c):owner[c]=[]
		owner[c].append(i)
	var keys:=owner.keys()
	keys.sort()
	var groups:=0
	for c:Vector2i in keys:
		world.focus(Network.xyz((Vector2(c)+Vector2(.5,.5))*Network.CELL))
		for i:int in owner[c]:
			var length:=net.length_of(i)
			var n:=maxi(1,ceili(length*.5))
			for j in range(n):measure(i,length*(j+.5)/n)
			edges+=1
			meters+=length
		groups+=1
		if groups%20==0:await process_frame
	var ranks:=close.keys()
	ranks.sort_custom(func(a,b):return close[a]>close[b])
	for k in ranks.slice(0,8):print("LANE ",k," ",close[k])
	hits.close()
	var r:={"edges":edges,"samples":count,"length":meters,"core":core,"overhead":vertical,
		"narrow":narrow,"blocked":cross,"wheel":outside,"objects":by_type,"ways":close.size(),
		"seconds":(Time.get_ticks_usec()-start)*.000001,"faults":world.faults}
	print("LANE_SAMPLE ",JSON.stringify(r))
	var out:=FileAccess.open(folder.path_join("clearance.json"),FileAccess.WRITE)
	out.store_string(JSON.stringify(r,"\t"))
	out.close()
	var ok:=count>4000 and world.faults==0 and outside==0 and core==0 and narrow==0
	print("LANE_SCAN_DONE " if ok else "LANE_SCAN_ERROR ",count)
	quit(int(not ok))
