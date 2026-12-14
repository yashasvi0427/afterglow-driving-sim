extends RefCounted
## One index for spawning, free-drive annotations, AI, and legal-route tests.
## The bytes are generated from the local OSM crop by tools/mumbai/roads.py.
const UP:=1
const DOWN:=2
const COAST:=4
const ONE_WAY:=8
const SIGNAL:=16
const CROSSING:=32
const JUNCTION:=64
const NAMED:=128
const AUTO:=1
const MOTO:=2
const HEADER:=24
const ROW:=56
const CELL:=192
const FORMAT:="AG05"
const FILE:="res://data/mumbai/network"
const XYZ:=Vector3(1,0,1)
var meta:Dictionary={}
var count:=0
var base:=0
var links:=0
var records:=PackedByteArray()
var tiles:Dictionary={}
var rules:Dictionary={}
var longest:=1
var memory:Dictionary={}
var lookups:=0
var tested:=0
var load_us:=0
var coast_ranges:Array[Vector2]=[]
var inland:Array[Vector2]=[]
var seaward:Array[Vector2]=[]
var coverage:=Rect2()
var areas:Array=[]
var midpoints:Dictionary={}
var course
var mode:=AUTO
var last_edge:=-1
var history:=PackedInt32Array()
var place:=""
var road:=""
var direction:=""

static func pair(key:Vector2i) -> int:
	return (key.x+512)*1024+key.y+512

static func cell(p:Vector2) -> Vector2i:
	return Vector2i((p/CELL).floor())

static func xz(p:Vector3) -> Vector2:
	return Vector2(p.x,p.z)

static func xyz(p:Vector2,h:=0.) -> Vector3:
	return Vector3(p.x,h,p.y)

func read_index(route) -> bool:
	course=route
	var start:=Time.get_ticks_usec()
	meta=JSON.parse_string(FileAccess.get_file_as_string(FILE+".json"))
	var b:Array=meta.bounds
	coverage=Rect2(b[0],b[1],b[2]-b[0],b[3]-b[1])
	var f:=FileAccess.open(FILE+".bin",FileAccess.READ)
	if not f or f.get_buffer(4).get_string_from_ascii()!=FORMAT:return false
	var length:=f.get_32()
	if length!=int(meta.bytes_unpacked) or length>96000000:return false
	records=f.get_buffer(f.get_length()-8).decompress(length,FileAccess.COMPRESSION_DEFLATE)
	if records.size()!=length:return false
	count=records.decode_u32(0)
	var n:=records.decode_u32(4)
	var m:=records.decode_u32(8)
	var cells:=records.decode_u32(12)
	if count!=int(meta.counts.directed) or records.decode_u32(16)!=CELL or records.decode_u32(20)!=ROW:return false
	base=HEADER+ROW*count
	links=base+n*12
	var offset:=links+m*4
	for k in range(cells):
		if offset+8>length:return false
		var key:=records.decode_s32(offset)
		var num:=records.decode_u32(offset+4)
		var end:=offset+8+num*4
		if end>length:return false
		tiles[key]=records.slice(offset+8,end).to_int32_array()
		offset=end
	if offset!=length:return false
	for rule:Array in meta.blocked:
		var last:=int(rule[-1])
		if not rules.has(last):rules[last]=[]
		rules[last].append(PackedInt32Array(rule))
		longest=maxi(longest,rule.size()-2)
	# The quick-start coast is still constructed by the original road
	# generator. Open only the strips touched by real branches.
	portals()
	course=null
	if meta.has("districts"):
		for item:Array in meta.districts:areas.append([Vector2(item[0],item[1]),item[2],item[3]])
	else:
		var chart:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/mumbai/chart.json"))
		for k in chart.places:
			if k.source[0]=="n":areas.append([Vector2(k.x,k.z),k.label,1.])
	load_us=Time.get_ticks_usec()-start
	return true

func area_at(p:Vector2) -> String:
	var dist:=INF
	var label:="Mumbai"
	for row:Array in areas:
		var q:Vector2=row[0]
		var d:float=p.distance_squared_to(q)*row[3]
		if d<dist:
			dist=d
			label=row[1]
	return label

func portals() -> void:
	coast_ranges.clear()
	inland.clear()
	seaward.clear()
	for k in ["northbound","southbound"]:
		for row:Array in meta.portals[k]:
			var d:=float(row[0])
			for approach:Array in row[2]:
				var x:=float(approach[1])
				var y:=float(approach[2])
				var w:=float(approach[3])
				var dx:=maxf(absf(x),.8)
				var shear:=clampf(y/dx,-2.86,2.86)
				var margin:=w*sqrt(1.+shear*shear)+2.93
				var edge:=Vector2(d-margin+minf(0.,shear*14.),d+margin+maxf(0.,shear*14.))
				if k=="northbound":
					if x>0.:coast_ranges.append(edge)
					elif d>200.:seaward.append(edge)
				else:
					if x>0.:inland.append(edge)
	coast_ranges.append(Vector2(0.,23.))
	coast_ranges.append(Vector2(course.length-24.,course.length+20.))
	inland.append(Vector2(course.length-24.,course.length+20.))
	seaward.append(Vector2(course.length-5.,course.length+8.))
	for cut:Array in meta.get("sea_cuts",[]):seaward.append(Vector2(cut[0],cut[1]))
	for list:Array in [coast_ranges,inland,seaward]:
		list.sort_custom(func(a:Vector2,b:Vector2):return a.x<b.x)
		for n in range(list.size()-1,0,-1):
			if list[n-1].y>list[n].x-5.3:
				list[n-1]=Vector2(list[n-1].x,maxf(list[n-1].y,list[n].y))
				list.remove_at(n)

func way(i:int) -> int:
	return records.decode_u32(HEADER+i*ROW+12)

func title(i:int) -> String:
	return meta.names[records.decode_u32(HEADER+i*ROW+16)] if i>=0 else "Mumbai"

func group(i:int) -> int:
	return records.decode_u32(HEADER+i*ROW+20)

func flags(i:int) -> int:
	return records[HEADER+i*ROW+27]

func permits(i:int) -> int:
	return records[HEADER+i*ROW+28]

func rank_of(i:int) -> int:
	return records[HEADER+i*ROW+30]

func lane_count(i:int) -> int:
	return records[HEADER+i*ROW+29]

func surface(i:int) -> int:
	return records[HEADER+i*ROW+31]

func opposite(i:int) -> int:
	return records.decode_s32(HEADER+i*ROW+8)

func half_width(i:int) -> float:
	return records.decode_float(HEADER+i*ROW+32)

func lane_offset(i:int) -> float:
	var half:=half_width(i)
	var n:=lane_count(i)
	if flags(i)&ONE_WAY:
		return 0. if n==1 else maxf(0.,half-half/n)
	# Use the left lane of a two-way street. On a shared lane, bias left
	# only as far as there is clearance for a wide vehicle's mirrors.
	return maxf(0.,minf(half-1.37,half-half/n if n>1 else .76))

func length_of(i:int) -> float:
	return records.decode_float(HEADER+i*ROW+36)

func node(i:int,at_end:bool) -> int:
	return records.decode_u64(HEADER+i*ROW+(48 if at_end else 40))

func outgoing(i:int) -> PackedInt32Array:
	var start:=HEADER+i*ROW
	var a:=links+4*records.decode_u32(start+4)
	return records.slice(a,a+4*records[start+26]).to_int32_array()

func line(i:int) -> PackedVector3Array:
	if memory.has(i):return memory[i]
	var start:=HEADER+i*ROW
	var ofs:=base+12*records.decode_u32(start)
	var many:=records.decode_u16(start+24)
	var pts:=PackedVector3Array()
	pts.resize(many)
	for k in range(many):
		pts[k]=Vector3(records.decode_float(ofs),records.decode_float(ofs+4),records.decode_float(ofs+8))
		ofs+=12
	if memory.size()>1536:memory.clear()
	memory[i]=pts
	return pts

func can_take(prior:PackedInt32Array,i:int,kind:int,check_node:=true) -> bool:
	if i<0 or i>=count or permits(i)&kind==0:return false
	if check_node and not prior.is_empty() and node(prior[-1],true)!=node(i,false):return false
	if not rules.has(i):return true
	for restriction:PackedInt32Array in rules[i]:
		var size:=restriction.size()-2
		if size>prior.size() or restriction[0]&kind==0:continue
		var match_all:=true
		for j in range(size):
			if prior[-size+j]!=restriction[j+1]:
				match_all=false
				break
		if match_all:return false
	return true

func choices(prior:PackedInt32Array,kind:int) -> PackedInt32Array:
	var result:=PackedInt32Array()
	if prior.is_empty():return result
	var last:=prior[-1]
	var uturn:=-1
	for edge in outgoing(last):
		if not can_take(prior,edge,kind):continue
		if group(edge)==group(last):uturn=edge
		else:result.append(edge)
	if result.is_empty() and uturn!=-1:result.append(uturn)
	return result

func sample(i:int,at:float,shift:=0.) -> Transform3D:
	var pts:=line(i)
	for j in range(1,pts.size()):
		var ab:=pts[j]-pts[j-1]
		var size:=ab.length()
		if size<.001:continue
		if at<=size or j==pts.size()-1:
			var f:=ab/size
			var r:=f.cross(Vector3.UP).normalized()
			var up:=r.cross(f)
			return Transform3D(Basis(r,up,-f),pts[j-1]+f*clampf(at,0.,size)+r*shift)
		at-=size
	return Transform3D.IDENTITY

func candidates(centre:Vector2,limit:float) -> PackedInt32Array:
	var found:={}
	var lo:=cell(centre-Vector2.ONE*limit)
	var hi:=cell(centre+Vector2.ONE*limit)
	for i in range(lo.x,hi.x+1):
		for j in range(lo.y,hi.y+1):
			var k:=pair(Vector2i(i,j))
			if tiles.has(k):
				for x in tiles[k]:found[x]=true
	return PackedInt32Array(found.keys())

func projection(i:int,position:Vector3,altitude:=true) -> Vector3:
	var pts:=line(i)
	var best:=Vector3(INF,0,0)
	var sum:=.0
	var factor:=Vector3(1.,1.93 if altitude else .0,1.)
	for j in range(1,pts.size()):
		var a:=pts[j-1]
		var ab:=pts[j]-a
		var side:=(position-a)*factor
		var track:=ab*factor
		var f:=clampf(side.dot(track)/maxf(.0001,track.length_squared()),0.,1.)
		var len:=ab.length()
		var d:=(side-track*f).length_squared()
		if d<best.x:
			best=Vector3(d,sum+len*f,(position-a).dot(ab.cross(Vector3.UP).normalized()))
		sum+=len
	return best

func local(position:Vector3,forward:Vector3,prior:=-1,limit:=38.) -> Dictionary:
	var best:={}
	var cost:=limit*limit
	lookups+=1
	for i in candidates(xz(position),limit):
		tested+=1
		var a:=projection(i,position)
		if a.x>cost+2.1:continue
		var tr:=sample(i,a.y)
		var facing:=-tr.basis.z.dot(forward)
		var penalty:=.08*absf(a.z+lane_offset(i))
		if facing<.0:penalty+=.51-facing*1.21
		elif flags(i)&ONE_WAY==0:penalty+=.38*(1.-facing)
		var adjusted:=a.x+penalty-(1.67 if prior==i else 0.)
		if adjusted<cost:
			cost=adjusted
			best={"edge":i,"d":a.y,"side":a.z,"distance":sqrt(a.x),"tr":tr,"dot":facing}
	return best

func observe(item:Dictionary,kind:int) -> String:
	if item.is_empty():return ""
	var i:int=item.edge
	var reason:=""
	if permits(i)&kind==0:reason="Restricted road"
	elif item.dot<-.58 and flags(i)&ONE_WAY:reason="One way"
	if i!=last_edge:
		if last_edge>=0 and node(last_edge,true)==node(i,false):
			if reason=="" and not can_take(history,i,kind):reason="Restricted turn"
		else:history.clear()
		history.append(i)
		if history.size()>longest:history.remove_at(0)
		last_edge=i
		road=title(i)
		place=area_at(xz(item.tr.origin))
	direction=reason
	return reason

func clear_history() -> void:
	last_edge=-1
	history.clear()
	road=""
	place=""
	direction=""
