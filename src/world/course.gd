extends RefCounted
## Compact offline road coordinates. City and mountain never share world coordinates.
## Increasing station follows the outbound carriageway or the climb. Lateral offset
## is measured to the right of this axis, even when the driver heads back.
var info: Dictionary
var mountain := false
var length := 0.0
var length_3d := 0.0
var step := 3.0
var points := PackedVector3Array()
var rights := PackedVector3Array()
var normals := PackedVector3Array()
var metre := PackedFloat32Array()
var other := PackedFloat32Array()
var left := PackedFloat32Array()
var right := PackedFloat32Array()
var lanes_a := PackedInt32Array()
var lanes_b := PackedInt32Array()
var gaps: Array[Vector2] = []
var marks: Dictionary = {}
var route_name := ""
var start_at := 0.0
var lower_place:=""
var upper_place:=""
var slope_name:=""
var city := ""
var slots: Array[float] = []
var network_active:=false
var town:Array[Vector2]=[]
var bay:Array[Vector2]=[]
var streets

func crossing(d:float,sea_side:bool,margin:=0.) -> bool:
	if not network_active:return false
	for opening:Vector2 in (bay if sea_side else town):
		if d>=opening.x-margin and d<=opening.y+margin:return true
	return false

func _init(key: String="marine") -> void:
	info = JSON.parse_string(FileAccess.get_file_as_string("res://data/roads/%s.json"%key))
	mountain = not info.has("northbound")
	route_name = "" if mountain else "Marine Drive"
	city = "" if mountain else "MUMBAI"
	for v in info.rows:
		metre.append(v[0])
		points.append(Vector3(v[1],v[2],v[3]))
		other.append(v[4])
		left.append(v[5])
		right.append(v[6])
		lanes_a.append(roundi(v[7]))
		lanes_b.append(roundi(v[8]))
	length = metre[-1]
	step = length / (points.size()-1)
	for i in range(points.size()):
		var f := (points[mini(points.size()-1,i+1)]-points[maxi(0,i-1)]).normalized()
		var r := f.cross(Vector3.UP).normalized()
		rights.append(r)
		normals.append(r.cross(f).normalized())
		if i>0: length_3d += points[i].distance_to(points[i-1])
	if not mountain:
		marks = info.marks
		var j: Dictionary = info.junctions
		gaps = [Vector2(0,23),Vector2(j["11052576142"][0]-5,j["245653928"][0]+6),
			Vector2(j["245654001"][0]-10,j["245654001"][0]+10),
			Vector2(j["10595675493"][0]-5,j["10595675492"][0]+6),
			Vector2(j["13167820405"][0]-7,j["13167820405"][0]+7),
			Vector2(length-30,length)]
		start_at = maxf(54.0,mark(753875938)-65.0)
		slots = [start_at,mark(137188112)-69.0,mark(137188112)+74.0, minf(length-360,2130), length-116.0]
	else:
		start_at = 35.0
		slots = [start_at,length*.16,length*.36,length*.61,length*.86]

func mark(id: int) -> float:
	return float(marks[str(id)][0]) if marks.has(str(id)) else 0.0

func index_at(d:float) -> int:
	var i := clampi(int(d/step),0,points.size()-2)
	while i>0 and metre[i]>d:
		i -= 1
	while i<points.size()-2 and metre[i+1]<d:
		i += 1
	return i

func u_at(d:float,i:int) -> float:
	return clampf((d-metre[i])/(metre[i+1]-metre[i]),0.0,1.0)

func value(channel:PackedFloat32Array, d:float) -> float:
	var i := index_at(d)
	return lerpf(channel[i],channel[i+1],u_at(d,i))

func basis_at(d:float) -> Basis:
	var i := index_at(d)
	var a := u_at(d,i)
	var x := rights[i].lerp(rights[i+1],a).normalized()
	var y := normals[i].lerp(normals[i+1],a).normalized()
	return Basis(x,y,x.cross(y)).orthonormalized()

func at(d:float, offset:float=0.0, h:float=0.0) -> Vector3:
	var i := index_at(d)
	var a := u_at(d,i)
	var p := points[i].lerp(points[i+1],a)
	p += rights[i].lerp(rights[i+1],a).normalized() * offset
	p.y += h
	if d<0 or d>length:
		p -= basis_at(d).z*(d-clampf(d,0,length))
	return p

func lane(d:float, back:bool=false, extra:float=0.0) -> float:
	if mountain:
		return (1.47 if back else -1.47) + extra
	var i := index_at(d)
	if back:
		return value(other,d) + (1.73 if lanes_b[i]==2 else 0.0) + extra
	return (-1.72 if lanes_a[i]==2 else 0.0) + extra

func spawn(d:float, back:bool=false, extra:float=0.0, height:float=0.535) -> Transform3D:
	d = clampf(d,7.0,length-7)
	var base := basis_at(d)
	var pos := at(d,lane(d,back,extra)) + base.y * (height+.008)
	if back: base = base.rotated(base.y, PI)
	return Transform3D(base,pos)

func nearest(p: Vector3, previous: float = -500.0) -> Vector2:
	var i0 := 0
	var i1 := points.size()-2
	if previous >= 0.0:
		i0 = index_at(previous-42.0)
		i1 = index_at(previous+42.0)
	var shortest := INF
	var best := Vector2.ZERO
	for i in range(i0,i1+1):
		var ab := points[i+1]-points[i]
		var f := clampf((p-points[i]).dot(ab)/maxf(.001,ab.length_squared()),0,1)
		var offset := p-points[i]-ab*f
		var squared := offset.length_squared()
		if squared < shortest:
			shortest = squared
			best = Vector2(lerpf(metre[i],metre[i+1],f),offset.dot(rights[i].lerp(rights[i+1],f)))
	if previous>=0.0 and shortest > 38.0*38.0:
		return nearest(p)
	return best

func in_gap(d:float, margin:float=0) -> bool:
	for g in gaps:
		if g.x-margin<=d and d<=g.y+margin: return true
	return false

func place_name(d:float) -> String:
	if mountain:
		if d < 700: return lower_place
		if d > length-900: return upper_place
		return slope_name
	if d<mark(137188112)-330: return "Nariman Point"
	if d<mark(137188112)+344: return "Churchgate"
	if d<2290: return "Marine Lines"
	return "Back Bay"
