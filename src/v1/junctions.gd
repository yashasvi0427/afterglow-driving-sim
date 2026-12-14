extends RefCounted
## Two-phase controllers. Both the rendered aspects and AI read this clock.
## Locations are mapped. Timing, pole positions and approaches are estimates.
const Network=preload("res://src/v1/network.gd")
const Kit=preload("res://src/presentation/mesh_kit.gd")
const X:=Vector3.RIGHT
const Y:=Vector3.UP
const Z:=Vector3.BACK
const RED:=0
const AMBER:=1
const GREEN:=2
const PERIOD:=36.
const HALF:=18.
const LENS:=[Color("#ff3830"),Color("#ffb524"),Color("#38ffc1")]
const SILENT:=[Color("#542826"),Color("#634120"),Color("#1a493c")]
const BLACK:=Color("#262533")
const GREY:=Color("#54555e")
const HONEY:=Color("#ffc03b")
const LIGHT:=Color("#f6e6d5")
var net:Network
var display:Dictionary={}
var times:Dictionary={}
var enabled:Dictionary={}
var poles:=ArrayMesh.new()
var bulbs:Array[ArrayMesh]=[]
var lit:=0
var at:=0.
var switches:=0
var parts:Dictionary={}

func _init(source:Network,render:bool) -> void:
	net=source
	if render:make()

func make() -> void:
	var pole:=Kit.new()
	pole.cylinder(-Y*.22,Y*5.663,.113,BLACK,9,.066)
	pole.cylinder(-Y*.21,Y*2.411,.129,HONEY,8,.104)
	for k in range(4):
		pole.cylinder(Y*(k*.569+.11),Y*(k*.569+.387),.132-k*.005,BLACK,8)
	pole.beam(Y*4.852,Y*5.765+X*1.191,.125,.114,BLACK)
	pole.beam(Y*5.64,Y*5.968+X*3.66,.124,.137,GREY)
	pole.beam(Y*5.954+X*3.619,Y*5.893+X*4.318,.118,.118,GREY)
	var masks:=[Kit.new(),Kit.new(),Kit.new()]
	for pos:Vector3 in [Vector3(.114,3.732,.11),Vector3(4.15,5.248,.054)]:
		pole.box(pos-Z*.133,Vector3(.646,1.497,.129),LIGHT)
		pole.box(pos,Vector3(.542,1.414,.312),BLACK)
		for i in range(3):
			var p:=pos+Y*(1-i)*.429+Z*.155
			pole.cylinder(p,p+Z*.053,.188,GREY,12)
			pole.box(p+Y*.184+Z*.14,Vector3(.41,.052,.343),BLACK)
			for j in range(3):
				masks[j].cylinder(p+Z*.053,p+Z*.071,.163,LENS[i] if i==j else SILENT[i],12)
	poles=pole.build(Kit.solid(.489,.072))
	var mat:=Kit.solid(.47,.012,true)
	for kit:Kit in masks:bulbs.append(kit.build(mat))

func offset(edge:int) -> float:
	if times.has(edge):return times[edge]
	var end:=net.line(edge)
	var a:=end[-1]
	var d:=(a-end[-2]).normalized()
	# Opposing approaches share one half. Include the same all-red
	# clearance at the end of each half of the cycle.
	var east:=absf(d.x+.177*d.z)>absf(d.z-.177*d.x)
	var correction:=float(posmod(roundi((a.z-a.x)/255.),10))*2.1
	var initial:=correction+(HALF if east else .0)
	times[edge]=initial
	return initial

func aspect(edge:int,time:float) -> int:
	var period:=fposmod(time+offset(edge),PERIOD)
	return GREEN if period<13.9 else (AMBER if period<16.38 else RED)

func controls(edge:int) -> bool:
	if not net.flags(edge)&Network.SIGNAL:return false
	if enabled.has(edge):return enabled[edge]
	var length:=net.length_of(edge)
	var allow:=length>4.
	# One signal can have multiple stop, crossing and far-side nodes.
	# Do not queue a second vehicle across an intersection after entry.
	if allow and length<17.2:
		var start:=net.node(edge,false)
		var first:=net.line(edge)[0]
		for prev in net.candidates(Network.xz(first),2.3):
			if net.node(prev,true)!=start or net.group(prev)==net.group(edge):continue
			if net.flags(prev)&(Network.JUNCTION|Network.SIGNAL):
				allow=false
				break
	enabled[edge]=allow
	return allow

func setback(edge:int) -> float:
	return minf(8.22,maxf(.86,net.length_of(edge)-.35))

func locate(edge:int) -> Transform3D:
	var width:=net.half_width(edge)
	var end:=net.length_of(edge)
	return net.sample(edge,end-minf(end*.67,5.52),-width-.436)

func install(parent:Node3D,key:Vector2i,edges:Array) -> void:
	var members:=PackedInt32Array()
	for value in edges:
		var i:=int(value)
		if display.has(i) or not controls(i) or net.half_width(i)<1.67:continue
		var t:=locate(i)
		var mast:=MeshInstance3D.new()
		mast.name="Signal"
		mast.mesh=poles
		mast.transform=t
		mast.visibility_range_end=221.
		mast.visibility_range_end_margin=6.
		var mask:=MeshInstance3D.new()
		var code:=aspect(i,at)
		mask.name="Aspect"
		mask.mesh=bulbs[code]
		mask.visibility_range_end=185.
		mask.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mast.add_child(mask)
		display[i]=[mask,code,t.origin]
		members.append(i)
		parent.add_child(mast)
	if not members.is_empty():parts[key]=members

func remove(key:Vector2i) -> void:
	for i in parts.get(key,[]):display.erase(i)
	parts.erase(key)

func tick(time:float,where:Vector3) -> void:
	at=time
	lit=0
	for i:int in display:
		var row:Array=display[i]
		var p:Vector3=row[2]
		if p.distance_squared_to(where)>47100.:continue
		lit+=1
		var code:=aspect(i,time)
		if code==row[1]:continue
		row[0].mesh=bulbs[code]
		row[1]=code
		switches+=1
