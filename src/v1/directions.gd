extends RefCounted
## Compute a path away from the render and vehicle threads. This worker
## owns a reader with a private line cache over the immutable graph bytes.
## The returned plan consists of values. No scene node is used here.
const Network=preload("res://src/v1/network.gd")
const Router=preload("res://src/v1/router.gd")
var graph:=Network.new()

func _init(source:Network) -> void:
	graph.records=source.records
	graph.count=source.count
	graph.base=source.base
	graph.links=source.links
	graph.longest=source.longest
	graph.rules=source.rules
	graph.meta=source.meta

func plan(job:Dictionary) -> Dictionary:
	var route:=Router.new(graph)
	var from_edge:=int(job.from_edge)
	var to_edge:=int(job.to_edge)
	var initial:=float(job.initial)
	var target:=float(job.target)
	var around:=from_edge==to_edge and initial>target+2.5
	var edges:=route.join_edges(from_edge,to_edge,job.mode,around,job.approach)
	# A target on the return side of a dead end may be crossed on
	# entry. Stop on that same physical road at the exact pin instead
	# of sending a driver onwards for a needless three-point turn.
	# A manually chosen heading always takes priority.
	var first_pass:=false
	if job.get("first_pass",false) and not around and edges.size()>2:
		var reverse:=graph.opposite(to_edge)
		var entry:=edges.find(reverse) if reverse>=0 else -1
		if entry>=0 and (entry>0 or graph.length_of(reverse)-target>initial+.2):
			for j in range(entry+1,edges.size()):
				if graph.opposite(edges[j-1])!=edges[j]:continue
				edges=edges.slice(0,entry+1)
				target=graph.length_of(reverse)-target
				to_edge=reverse
				first_pass=true
				break
	var result:={"first_pass":first_pass,"serial":job.serial,"edges":edges,"length":.0,"visits":route.visits,"time_us":route.time_us,"mode":job.mode,
		"initial":initial,"target":target,"to_edge":to_edge,"name":job.name,"approach":job.approach}
	if edges.is_empty():return result
	var marks:=PackedFloat32Array()
	var offsets:=PackedInt32Array()
	var line:=PackedVector3Array()
	var chart:=PackedVector2Array()
	var turns:Array=[]
	var length:=-initial
	for j in range(edges.size()):
		var k:=edges[j]
		marks.append(length)
		offsets.append(line.size())
		var pair:=graph.line(k)
		var d:=.0
		var start:=initial if not j else .0
		var end:=target if j==edges.size()-1 else graph.length_of(k)
		var first:=graph.sample(k,start).origin
		if not j:line.append(first)
		for n in range(1,pair.size()-1):
			d+=pair[n].distance_to(pair[n-1])
			if d>start+.05 and d<end-.05:line.append(pair[n])
		line.append(graph.sample(k,end).origin)
		length+=end
		if j+1==edges.size():break
		var after:=edges[j+1]
		var a:=first if graph.length_of(k)<9. else graph.sample(k,graph.length_of(k)-9.).origin
		var b:=pair[-1]
		var c:=graph.sample(after,minf(12.,graph.length_of(after))).origin
		var prev:=Network.xz(b-a)
		var next:=Network.xz(c-b)
		var turn:=rad_to_deg(prev.angle_to(next))
		if absf(turn)<29.5:continue
		if not (graph.flags(k)&Network.JUNCTION) and absf(turn)<61.:continue
		var road:=graph.title(after)
		if not graph.flags(after)&Network.NAMED:
			var ahead:=.0
			for m in range(j+1,mini(edges.size(),j+5)):
				if graph.flags(edges[m])&Network.NAMED:
					road=graph.title(edges[m])
					break
				ahead+=graph.length_of(edges[m])
				if ahead>75.:break
		turns.append([length,signf(turn) if absf(turn)<144. else 2.,road])
	for p in line:chart.append(Network.xz(p))
	turns.append([length,.0,job.name])
	result.merge({"marks":marks,"offsets":offsets,"line":line,"chart":chart,"length":maxf(.0,length),"turns":turns},true)
	return result
