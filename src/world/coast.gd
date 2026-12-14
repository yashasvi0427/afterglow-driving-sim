extends "res://src/world/site.gd"
## Original scenic details. No boat berths, wildlife or wave defences are surveyed.
const Road=preload("res://src/world/road.gd")
const Gull=preload("res://src/presentation/gull.gdshader")
const WOOD:=Color("#784637")
const RAIL:=Color("#bba17c")
const INK:=Color("#122b3d")
const FOAM:=Color("#c0bbab")
const SAFFRON:=Color("#f0642c")
const SEA:=-2.55
const COLOURS:=[Color("#276379"),Color("#157771"),Color("#29334d"),Color("#a93b2c")]
var track:Course
var boats:Array[MeshInstance3D]
var anchor:Array[Transform3D]
var time:=0.

func setup(course:Course) -> void:
	name="Back Bay"
	track=course
	random.seed=47395
	for i in range(14):
		var s:=float([147,318,532,752,859,975,1297,1806,2220,2414,2777,2979,3290,3664][i])
		var gap:=random.randf_range(63.,162.) if i%3 else random.randf_range(178.,349.)
		var p:=track.at(s,-gap,SEA)
		var orient:=track.basis_at(s)*Basis(Y,random.randf_range(-.88,.93))
		var size:=random.randf_range(.76,1.145)
		var pose:=Transform3D(orient.scaled(Vector3.ONE*size),p)
		anchor.append(pose)
		var boat:=instance(self,trawler(i),pose,"Fishing boat",730.,false)
		boats.append(boat)
	flock()
	breakwater()

func _process(delta:float) -> void:
	time=fmod(time+delta,TAU*1000.)
	for i in range(boats.size()):
		var pose:=anchor[i]
		pose.origin.y+=.076*sin(1.54*time+i)
		pose.basis=pose.basis*Basis.from_euler(Vector3(.017*cos(1.28*time+i),.022*sin(.47*time+i),.037*sin(1.584*time-i)))
		boats[i].transform=pose

func trawler(index:int) -> ArrayMesh:
	var kit:=Kit.new()
	var tone:Color=COLOURS[index%4]
	var band:=Color("#ffb036") if index%3==2 else WHITE
	var rows:=[
		Vector3(.00,1.83,-5.76),Vector3(.72,1.47,-4.36),
		Vector3(1.33,1.19,-2.63),Vector3(1.56,1.08,.92),
		Vector3(1.47,1.04,3.46),Vector3(1.27,1.23,4.48)]
	for sign_x:float in [-1.,1.]:
		var r:=X*sign_x
		for i in range(rows.size()-1):
			var p:Vector3=rows[i]
			var q:Vector3=rows[i+1]
			p.x*=sign_x
			q.x*=sign_x
			var a:=Vector3(p.x*.715,-.57,p.z*.917)
			var b:=Vector3(q.x*.715,-.57,q.z*.917)
			kit.patch(a,b,q,p,tone,r)
			kit.patch(a.lerp(p,.728)+r*.012,b.lerp(q,.728)+r*.012,q+r*.012,p+r*.012,band,r)
			kit.beam(p,q,.1,.107,WOOD)
			kit.patch(p,q,q-X*q.x,p-X*p.x,WOOD,Y)
		for n in range(3):
			var hub:=r*1.55+Y*.764+Z*(-1.849+n*2.12)
			kit.torus(hub,r,.251,.109,CHARCOAL,8,3)
		kit.beam(r*1.28+Y*1.065+Z*3.33,r*1.28+Y*2.607+Z*3.33,.067,.067,METAL)
		kit.beam(r*1.28+Y*2.607+Z*3.33,r*1.28+Y*2.607+Z*.384,.067,.067,METAL)
	kit.box(Vector3(0,.645,4.349),Vector3(2.56,1.135,.21),tone)
	kit.box(Vector3(0,1.567,-.94),Vector3(2.239,1.076,2.519),WHITE)
	kit.box(Vector3(0,2.269,-.824),Vector3(2.03,.681,2.304),INK)
	kit.box(Vector3(0,2.704,-.71),Vector3(2.533,.212,2.737),band)
	kit.box(Vector3(0,2.603,1.98),Vector3(2.71,.097,2.977),tone)
	var mast:=Vector3(.15,1.7,.893)
	kit.cylinder(mast,mast+Y*4.194,.074,RAIL,5,.04)
	kit.beam(mast+Y*2.31-X*1.57,mast+Y*2.31+X*1.57,.071,.084,RAIL)
	kit.tri(mast+Y*4.1,mast+Y*3.272,mast+Y*3.71+X*.762+Z*1.34,SAFFRON)
	kit.beam(mast+Y*3.056,Z*4.08+Y*1.25,.044,.044,CHARCOAL)
	return kit.build(both)

func flock() -> void:
	var bird:=Kit.new()
	var back:=Color("#51464a")
	bird.tri(Vector3(0,0,-.343),Vector3(-.089,0,.163),Vector3(.089,0,.163),back)
	for sign_x:float in [-1.,1.]:
		var base:=X*sign_x
		var a:=base*.292+Vector3(0,.146,-.137)
		var b:=base*.314+Vector3(0,.107,.09)
		bird.patch(-Z*.104,a,b,Z*.149,back)
		bird.tri(a,b,base*.747+Z*.168-Y*.026,Color("#3a3743"))
	var mat:=ShaderMaterial.new()
	mat.shader=Gull
	var mesh:=bird.build(mat)
	for j in range(8):
		var p:=track.at(307.+j*462.,-64.,14.)
		var mm:=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.use_custom_data=true
		mm.mesh=mesh
		mm.instance_count=random.randi_range(5,13)
		for i in range(mm.instance_count):
			var scale1:=random.randf_range(.811,1.436)
			var pos:=Vector3(random.randf_range(-9.,12.),random.randf_range(-6.,7.),random.randf_range(-15.,15.))
			mm.set_instance_transform(i,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*scale1),pos))
			mm.set_instance_custom_data(i,Color(random.randf(),random.randf(),0.,0.))
		var flock_node:=MultiMeshInstance3D.new()
		flock_node.multimesh=mm
		flock_node.position=p
		flock_node.extra_cull_margin=62.
		flock_node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		flock_node.visibility_range_end=369.
		add_child(flock_node)

func breakwater() -> void:
	var tetra:=Kit.new()
	var directions:=[Y]
	for i in range(3): directions.append(normal_at(TAU*i/3.)*.94281-Y/3.)
	for axis:Vector3 in directions:
		tetra.cylinder(-axis*.184,axis*1.297,.408,Color("#807d75"),6,.236,true,false)
	var shape:=tetra.build(matte)
	# Two offset rows, at changing levels on the seaward side of the parapet.
	for start in range(0,int(track.length),85):
		var mm:=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.use_colors=true
		mm.mesh=shape
		mm.instance_count=82
		var visible_count:=0
		for i in range(82):
			var s:=start+i*(85./82.)
			var row:=float(i%2)
			var x:=-track.value(track.left,s)-Road.PROMENADE-1.085-row*1.69
			var p:=track.at(s,x,-.949-.74*row+random.randf_range(-.19,.093))
			var grey:=random.randf_range(.736,1.)
			var axis:=Basis.from_euler(Vector3(random.randf()*TAU,random.randf()*TAU,random.randf()*TAU))
			if track.crossing(s,true,4.):continue
			mm.set_instance_transform(visible_count,Transform3D(axis,p))
			mm.set_instance_color(visible_count,Color(grey,grey,grey))
			visible_count+=1
		if not visible_count:continue
		mm.visible_instance_count=visible_count
		var node:=MultiMeshInstance3D.new()
		node.multimesh=mm
		node.visibility_range_end=107.
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
