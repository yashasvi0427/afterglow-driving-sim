extends RefCounted
## A* over directed OSM edges. Retain the approach history only while
## it could still match an ordered, multi-way turn restriction.
const Net=preload("res://src/v1/network.gd")
var streets:Net
var prefixes:Dictionary={}
var queue:Array=[]
var visits:=0
var cost:=0.
var time_us:=0
var route:=PackedInt32Array()
var points:=PackedVector3Array()
var travelled:=PackedFloat32Array()
var length:=0.
var travel_mode:=Net.AUTO
var lookup:Dictionary={}
var farthest:=0

func _init(net:Net) -> void:
	streets=net
	for row:Array in net.meta.blocked:
		for i in range(2,row.size()):
			prefixes[PackedInt32Array(row.slice(1,i))]=true

func insert(row:Array) -> void:
	var k:=queue.size()
	queue.append(row)
	while k>0:
		var p:=(k-1)>>1
		if queue[p][0]<=row[0]:break
		queue[k]=queue[p]
		k=p
	queue[k]=row
	farthest=maxi(farthest,queue.size())

func first() -> Array:
	var a:Array=queue[0]
	var end:Array=queue.pop_back()
	var n:=queue.size()
	if not n:return a
	var i:=0
	while (i<<1)+1<n:
		var j:=(i<<1)+1
		if j+1<n and queue[j+1][0]<queue[j][0]:j+=1
		if queue[j][0]>=end[0]:break
		queue[i]=queue[j]
		i=j
	queue[i]=end
	return a

func prefix(prior:PackedInt32Array,i:int) -> PackedInt32Array:
	var key:=prior.duplicate()
	key.append(i)
	if key.size()>streets.longest:key.remove_at(0)
	while key.size()>1 and not prefixes.has(key):key.remove_at(0)
	return key

func forward_edges(node_id:int) -> PackedInt32Array:
	if lookup.is_empty():
		for edge in range(streets.count):
			var u:=streets.node(edge,false)
			var set_:PackedInt32Array=lookup.get(u,PackedInt32Array())
			set_.append(edge)
			lookup[u]=set_
	return lookup.get(node_id,PackedInt32Array())

func leg(start:int,goal:int,mode:int,via_way:=-1,avoid_coast:=false) -> PackedInt32Array:
	var incoming:=PackedInt32Array()
	for i in forward_edges(start):
		if via_way<0 or streets.way(i)==via_way:incoming.append(i)
	var end:=forward_edges(goal)
	if end.is_empty():return PackedInt32Array()
	return solve(incoming,goal,streets.line(end[0])[0],mode,avoid_coast)

func join_edges(from_edge:int,to_edge:int,mode:int,loop_back:=false,approach:=PackedInt32Array()) -> PackedInt32Array:
	if from_edge<0 or to_edge<0:return PackedInt32Array()
	return solve(PackedInt32Array([from_edge]),streets.node(to_edge,true),streets.line(to_edge)[-1],mode,false,to_edge,loop_back,approach)

func solve(starts:PackedInt32Array,end_node:int,target:Vector3,mode:int,avoid_coast:bool,final_edge:=-1,loop_back:=false,approach:=PackedInt32Array()) -> PackedInt32Array:
	var began:=Time.get_ticks_usec()
	queue.clear()
	route.clear()
	visits=0
	farthest=0
	cost=0.
	travel_mode=mode
	var best:={}
	var parent:={}
	for i in starts:
		if not streets.permits(i)&mode:continue
		var state:=prefix(approach,i)
		# A pin behind the vehicle on its current directed edge requires a
		# real loop. Distinguish the starting state from a later return.
		if loop_back:state.insert(0,-1)
		best[state]=streets.length_of(i)
		parent[state]=PackedInt32Array()
		insert([best[state],best[state],state])
	while queue.size()>0:
		var row:=first()
		var path:PackedInt32Array=row[2]
		if float(row[1])>best[path]+.00001:continue
		visits+=1
		var last:int=path[-1]
		if streets.node(last,true)==end_node and (final_edge<0 or last==final_edge) and (not loop_back or path[0]!=-1):
			var selected:=path
			while not selected.is_empty():
				var edge:int=selected[-1]
				cost+=streets.length_of(edge)
				route.append(edge)
				selected=parent[selected]
			route.reverse()
			break
		for edge in streets.choices(path,mode):
			if avoid_coast and streets.flags(edge)&Net.COAST:continue
			var old:=streets.line(last)
			var pts:=streets.line(edge)
			var cosine:=(old[-1]-old[-2]).normalized().dot((pts[1]-pts[0]).normalized())
			var turn:=maxf(0.,1.-cosine)*3.46
			var class_cost:=1.+maxf(0.,9.-streets.rank_of(edge))*.087
			if final_edge>=0:
				# The graph permits reversing out of an otherwise sealed
				# street. Avoid suggesting a detour down it just to turn
				# around. Starting in a cul-de-sac still has a legal exit.
				if streets.group(last)==streets.group(edge):turn+=24000.
				# A pair of acute corners on a short divider cut can cost
				# less than one block in metres, but leave little lock or
				# braking distance. Prefer flowing turns on through roads.
				var bend:=1.-clampf(cosine,-1.,1.)
				turn+=6.*bend+12.*bend*bend*bend
				var space:=minf(streets.length_of(last),streets.length_of(edge))
				if space<14. and cosine<.47:turn+=64.*(1.-space/16.)*bend*bend
				# Check the whole return across a divider, too. Treating the
				# two 90-degree turns in isolation can recommend a reversal
				# on a three-metre median with no room for a turning circle.
				var prior:PackedInt32Array=parent[path]
				if streets.length_of(last)<13. and not prior.is_empty():
					var entry_edge:=prior[-1]
					var previous:=streets.line(entry_edge)
					var fwd:=(previous[-1]-previous[-2]).normalized()
					var after:=(pts[1]-pts[0]).normalized()
					if fwd.dot(after)<-.76:
						var separation:=absf(fwd.cross(old[-1]-old[0]).y)
						var useable:=separation+absf(lane(entry_edge))+absf(lane(edge))
						if useable<10.4:turn+=(10.4-useable)*450.
				class_cost+=maxf(0.,9.-streets.rank_of(edge))*.063
			var d:=float(row[1])+streets.length_of(edge)*class_cost+turn
			var entry:=prefix(path,edge)
			if d>=float(best.get(entry,INF)):continue
			parent[entry]=path
			best[entry]=d
			insert([d+pts[-1].distance_to(target),d,entry])
	time_us=Time.get_ticks_usec()-began
	return route

func lane(i:int) -> float:
	if streets.flags(i)&Net.COAST:return 0.
	# Stay in the left half, with room to begin a turn without scraping
	# the inside kerb. One-way lanes can also use the centre at a merge.
	if streets.flags(i)&Net.ONE_WAY:return -minf(1.35,streets.lane_offset(i))
	return -minf(1.995,streets.lane_offset(i))

func controls(edges:PackedInt32Array,from:=0.,to:=INF) -> PackedVector3Array:
	var raw:=PackedVector3Array()
	for index in range(edges.size()):
		var id:=edges[index]
		var road:=streets.line(id)
		var offset:=lane(id)
		var first_d:=from if index==0 else .0
		var last_d:=minf(to,streets.length_of(id)) if index==edges.size()-1 else streets.length_of(id)
		if last_d<first_d:continue
		var n:=maxi(1,ceili((last_d-first_d)/3.25))
		for j in range(n+1):
			var d:=lerpf(first_d,last_d,float(j)/n)
			var point:=streets.sample(id,d,offset).origin
			if raw.size()>0:
				if j==0:
					raw[-1]=(raw[-1]+point)*.5
					continue
				if raw[-1].distance_to(point)<.26:continue
			raw.append(point)
	return raw

func resample(input:PackedVector3Array,step:float) -> PackedVector3Array:
	var output:=PackedVector3Array()
	if input.size()<2:return output
	var q:=0.
	for j in range(1,input.size()):
		var a:=input[j-1]
		var ab:=input[j]-a
		var size:=ab.length()
		if size<=.003:continue
		while q<size:
			output.append(a+ab*q/size)
			q+=step
		q-=size
	if output.size()==0 or output[-1].distance_to(input[-1])>.04:output.append(input[-1])
	return output

func build(raw:PackedVector3Array,smoothness:=3) -> void:
	# A local low-pass removes discontinuities in lane width without
	# inventing new links. Preserve the selected endpoints exactly.
	var src:=resample(raw,1.04)
	for k in range(smoothness):
		var refined:=src.duplicate()
		for i in range(1,src.size()-1):
			var a:=src[maxi(i-2,0)]+src[mini(i+2,src.size()-1)]
			var b:=src[i-1]+src[i+1]
			refined[i]=(a+b*2.+src[i]*3.)/9.
		src=refined
	points=resample(src,.583)
	travelled.clear()
	length=0.
	for j in range(points.size()):
		if j:length+=points[j-1].distance_to(points[j])
		travelled.append(length)

func part_at(metre:float) -> int:
	return clampi(travelled.bsearch(metre)-1,0,points.size()-2)

func point_at(d:float) -> Vector3:
	var j:=part_at(d)
	var t:=clampf((d-travelled[j])/maxf(.0001,travelled[j+1]-travelled[j]),0.,1.)
	return points[j].lerp(points[j+1],t)

func nearest(p:Vector3,prior:=-1.) -> Vector2:
	if points.size()<2:return Vector2(-1.,INF)
	var lo:=0 if prior<0 else part_at(prior-6.)
	var hi:=points.size()-2 if prior<0 else part_at(prior+27.)
	var minimum:=INF
	var found:=.0
	for j in range(lo,hi+1):
		var a:=points[j]
		var d:=points[j+1]-a
		var t:=clampf((p-a).dot(d)/maxf(.0001,d.length_squared()),0.,1.)
		var dist:=p.distance_squared_to(a+t*d)
		if dist<minimum:
			minimum=dist
			found=lerpf(travelled[j],travelled[j+1],t)
	return Vector2(found,sqrt(minimum))
