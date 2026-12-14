extends RefCounted
## Free-drive route guidance. A pin is a destination only after a separate
## command. The map's original relocation command remains independent.
const Network=preload("res://src/v1/network.gd")
const Directions=preload("res://src/v1/directions.gd")
const HUD=preload("res://src/presentation/hud.gd")
var network:Network
var hud:HUD
var worker:Thread
var reader:Directions
var pending:Dictionary={}
var plan:Dictionary={}
var target:Dictionary={}
var serial:=0
var cursor:=0
var turn:=0
var last_progress:=0.
var age:=0.
var stray:=0.
var revisits:=0
var jobs:=0
var achieved:=0
var wait:=.0
var errors:=0
var reported:=""
var update_count:=0

func setup(net:Network,instruments:HUD) -> void:
	network=net
	hud=instruments
	reader=Directions.new(net)

func active() -> bool:
	return not target.is_empty()

func finish() -> void:
	if worker:
		worker.wait_to_finish()
		worker=null

func clear() -> void:
	serial+=1
	target={}
	plan={}
	pending={}
	age=.0
	stray=.0
	wait=.0
	cursor=0
	turn=0
	last_progress=.0
	if hud:
		hud.gps_distance=-1.
		hud.gps_path.clear()
		hud.gps_name=""
		hud.gps_instruction=""
		hud.gps_next=-1.
		hud.gps_turn=0

func pin(pose:Dictionary,title:String) -> Dictionary:
	if pose.get("kind","")=="street":
		return {"edge":int(pose.edge),"d":float(pose.distance),"name":title,"first_pass":not pose.get("explicit_heading",false)}
	if pose.get("kind","")!="marine":return {}
	var tr:Transform3D=pose.transform
	var mooring:=network.local(tr.origin,-tr.basis.z)
	if mooring.is_empty():return {}
	return {"edge":mooring.edge,"d":mooring.d,"name":title}

func from_here(tr:Transform3D,to:Dictionary,kind:int) -> bool:
	if to.is_empty() or not network.permits(to.edge)&kind:return false
	var at:=network.local(tr.origin,-tr.basis.z,network.last_edge)
	if at.is_empty() or at.distance>16. or not network.permits(at.edge)&kind:return false
	var seen:=PackedInt32Array()
	var history:=network.history
	if not history.is_empty() and history[-1]==at.edge:seen=history.slice(0,history.size()-1)
	clear()
	target=to
	pending={"from_edge":int(at.edge),"initial":float(at.d),"to_edge":int(to.edge),"target":float(to.d),"mode":kind,"name":to.name,
		"serial":serial,"approach":seen,"first_pass":to.get("first_pass",false)}
	hud.gps_name=to.name
	hud.gps_instruction="Finding a route…"
	launch()
	return true

func launch() -> void:
	if worker or pending.is_empty():return
	worker=Thread.new()
	var err:=worker.start(reader.plan.bind(pending))
	if err==OK:
		jobs+=1
		pending={}
	else:
		worker=null
		errors+=1
		clear()
		hud.display("Route unavailable")

func poll() -> void:
	if not worker or worker.is_alive():return
	var result=worker.wait_to_finish()
	worker=null
	if result is Dictionary and result.get("serial",-1)==serial:
		if result.edges.is_empty():
			clear()
			reported="No connected route for this vehicle"
			hud.display(reported,3.)
		else:
			plan=result
			reported="Ready"
			cursor=0
			turn=0
			stray=.0
			wait=.0
			last_progress=.0
			hud.gps_distance=plan.length
			hud.gps_path=plan.line.slice(0,28)
			instructions()
			update_count+=1
	elif not result is Dictionary:
		errors+=1
		if pending.is_empty():clear()
	launch()

func instructions() -> void:
	while turn+1<plan.turns.size() and float(plan.turns[turn][0])<last_progress-2.4:turn+=1
	var cue:Array=plan.turns[turn]
	hud.gps_next=maxf(.0,float(cue[0])-last_progress)
	hud.gps_distance=maxf(.0,float(plan.length)-last_progress)
	hud.gps_turn=int(cue[1])
	hud.gps_instruction=cue[2]

func tick(dt:float,tr:Transform3D,kind:int) -> void:
	if plan.is_empty():return
	if plan.mode!=kind:
		clear()
		return
	age+=dt
	wait-=dt
	if wait>0.:return
	wait=.153
	var p:=tr.origin
	var edges:PackedInt32Array=plan.edges
	var markers:PackedFloat32Array=plan.marks
	var best:=INF
	var cost:=INF
	var along:=.0
	var chosen:=-1
	var alignment:=-1.
	for j in range(maxi(0,cursor-3),mini(edges.size(),cursor+19)):
		var i:=edges[j]
		var sample:=network.projection(i,p)
		var dot:float=network.sample(i,sample.y).basis.z.dot(tr.basis.z)
		var diff:=sample.x+maxf(.0,.54-dot)*7.38
		if j==cursor:diff-=.9
		if diff<cost:
			best=sample.x
			cost=diff
			along=sample.y
			chosen=j
			alignment=dot
	if chosen<0:return
	var i:=edges[chosen]
	if best>pow(maxf(11.6,network.half_width(i)+5.),2.) or alignment<-.56:
		stray+=wait
		if stray>1.76 and age>2.83:
			if from_here(tr,target,kind):
				revisits+=1
			else:
				hud.gps_instruction="Return to a road"
				stray=.0
		return
	stray=.0
	cursor=chosen
	last_progress=clampf(markers[cursor]+along,.0,plan.length)
	var close:bool=float(plan.length)-last_progress<10. and p.distance_to(plan.line[-1])<13.8
	if close:
		achieved+=1
		hud.display("Arrived   ·   "+str(target.name).left(29),3.7)
		reported="Arrived"
		clear()
		return
	instructions()
	var line:PackedVector3Array=plan.line
	var begin:=int(plan.offsets[cursor])
	var segment:=PackedVector3Array([network.sample(i,along).origin])
	var end_idx:=int(plan.offsets[cursor+1]) if cursor+1<edges.size() else line.size()
	# Skip vertices behind the current projection on this edge, so the
	# route shown in the small dial never doubles back behind the vehicle.
	var tick:=float(plan.initial) if cursor==0 else .0
	var prior:=network.sample(i,tick).origin
	for j in range(begin,line.size()):
		if j<end_idx:
			tick+=prior.distance_to(line[j])
			prior=line[j]
			if tick<along+.02:continue
		segment.append(line[j])
		if line[j].distance_squared_to(p)>440.*440.:break
	hud.gps_path=segment
	update_count+=1
