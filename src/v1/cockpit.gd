extends Node3D
## Right hand drive, with gauges and steering rig tied to the physical chassis.
## Local origin follows the driver's eyes. Instruments occupy the real dash.
const Car=preload("res://src/vehicle/car.gd")
const Kit=preload("res://src/presentation/mesh_kit.gd")
const Type=preload("res://src/presentation/type.gd")
const X:=Vector3.RIGHT
const Y:=Vector3.UP
const Z:=Vector3.BACK
const TYRE:=Color("#151823")
const VOID:=Color("#060c13")
const CHROME:=Color("#acb3b3")
const IVORY:=Color("#fff5db")
const RED:=Color("#ff5a37")
const GLASS:=Color("#12232c")
const SEA:=Color("#58c9c4")
var car:Car
var record:Dictionary
var eye:=Vector3.ZERO
var half:float
var offset:float
var old:bool
var sport:bool
var trim:Color
var hue:Color
var dial:Color
var skin:=Kit.new()
var light:=Kit.new()
var bright:=Kit.new()
var foam:=Kit.new()
var wheel:=Node3D.new()
var tach:=Node3D.new()
var speed_needle:=Node3D.new()
var digital:Label3D
var gear:Label3D
var top_speed:float
var red:float
var fuel:=1.
var fuel_lamp:MeshInstance3D
var camera_ref:Camera3D
var needles:Array[Node3D]=[]
var needles_max:Array[float]=[]
var mirror:MeshInstance3D
var mirror_view:SubViewport
var rear_camera:Camera3D
var next_update:=.0
var quality:=1
var tint:=Color("#00737c")
var hood:MeshInstance3D
var glass_material:=ShaderMaterial.new()
var mirror_loc:=Vector3.ZERO

func build(vehicle:Car,entry:Dictionary) -> Vector3:
	car=vehicle
	record=entry
	name="Driver cabin"
	car.add_child(self)
	half=car.spec.dimensions.x*.5
	old=record.id in ["meher","tara"]
	sport=record.id in ["vayu","agni","tara"]
	offset=half*(.396 if old else .42)
	eye=Vector3(offset,record.dimensions[1]-(.201 if sport else .251)-car.spec.cg_height,record.canopy.cowl+1.15)
	if record.id=="sahyadri":eye.y-=.083
	position=eye
	hue=Color({"kiran":"#70e6db","aara":"#f8874e","sahyadri":"#f5bf4a","vayu":"#ef6b2a","meher":"#ffe6aa","tara":"#f2c589","agni":"#caff52"}[record.id])
	trim=Color({"kiran":"#384e51","aara":"#592d37","sahyadri":"#584637","vayu":"#392828","meher":"#925f3d","tara":"#88422c","agni":"#353744"}[record.id])
	dial=Color("#18242d") if not old else Color("#292322")
	top_speed=ceil((record.vmax+9.)/20.)*20.
	red=ceil(car.spec.redline/1000.)*1000.
	top()
	windscreen()
	switchgear()
	steering()
	skin.bake(self,"Dashboard",Kit.solid(.682,.062),false)
	foam.bake(self,"Textured trim",Kit.solid(.825,.01,false,true),false)
	bright.bake(self,"Anodised frames",Kit.solid(.302,.447),false)
	light.bake(self,"Backlit instruments",Kit.solid(.47,.0,true),false)
	visible=false
	return eye

func label(value:String,p:Vector3,size:float,c:Color,face:=0) -> Label3D:
	var out:=Label3D.new()
	out.font=Type.face(face)
	out.text=value
	out.font_size=68
	out.outline_size=0
	out.pixel_size=size/49.
	out.position=p
	out.modulate=c
	out.double_sided=false
	out.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(out)
	return out

func top() -> void:
	var w:=half*.912
	var span:=Vector3(w*2.,.311,.522)
	var centre:=Vector3(-offset,-.435,-.875)
	foam.box(centre,span,TYRE)
	foam.box(centre+Vector3(0,.131,-.069),Vector3(w*2.,.092,.662),Color("#141926"),Basis(X,.066))
	skin.box(centre+Z*.307,Vector3(w*2.,.211,.097),trim)
	bright.box(centre+Z*.356+Y*.095,Vector3(w*1.983,.013,.008),CHROME)
	skin.box(centre+Z*.361+Y*.116,Vector3(w*1.991,.029,.018),VOID)
	light.box(centre+Z*.363+Y*.084,Vector3(w*1.975,.004,.008),hue)
	if old:
		for j in range(24):
			var y:float=-.531+.0073*j
			var p:=Vector3(-offset-w+.054,y,-.516)
			for q in range(12):
				var a:=p+X*(w*1.85*q/12.)+Y*.002*sin(q+j)
				var b:=p+X*(w*1.85*(q+1)/12.)+Y*.002*sin(q+1+j)
				skin.beam(a,b,.0011,.001,Color("#5c3727"))
	for s:float in [-1.,1.]:
		# Windscreen pillars are trimmed on the cabin-facing side.
		var bottom:=Vector3(s*half*.89-offset,-.288,-1.026)
		var high:=Vector3(s*half*.752-offset,.224,-.33)
		foam.beam(bottom,high,.068,.066,TYRE,X)
		foam.beam(bottom+X*s*.041,high+X*s*.039,.043,.062,trim,X)
		bright.beam(bottom-X*s*.043,high-X*s*.035,.006,.013,CHROME if old else GLASS,X)
		var side:=Vector3(s*(w-.018)-offset,-.406,-.063)
		foam.box(side,Vector3(.061,.332,1.615),TYRE)
		skin.box(side+Y*.036-X*s*.028,Vector3(.047,.095,1.434),trim)
		bright.beam(side-Y*.012-X*s*.04+Z*.081,side+Y*.064-X*s*.041-Z*.234,.013,.017,CHROME)
		foam.box(side+Y*.084+Z*.439,Vector3(.121,.85,.135),TYRE)
		var head:=Vector3((s-1.)*offset,.023,.344)
		foam.box(head,Vector3(.244,.198,.133),trim)
		for j in [-1.,1.]:
			bright.cylinder(head+X*j*.068-Y*.181,head+X*j*.068-Y*.077,.009,CHROME,8)
		foam.box(head-Y*.42,Vector3(.422,.57,.164),trim,Basis(X,-.138))
	var mark:=Vector3(-offset-.38,-.378,-.51)
	label(record.name.to_upper(),mark,.029,CHROME,1)
	if not sport:
		var pad:=Vector3(-offset-.374,-.31,-.553)
		skin.box(pad,Vector3(.307,.038,.098),VOID)
		for i in range(10):
			bright.box(pad-Z*.003+Y*(i*.0035-.011),Vector3(.285,.001,.109),Color("#4e5459"))

func switchgear() -> void:
	var main:=Vector3(0,-.203,-.7)
	var single:bool=record.id=="agni" or record.id=="meher"
	var cluster_w:=.197 if not single else .175
	var height:float=.108 if old else .099
	foam.box(main-Z*.045-Y*.043,Vector3(.443,.281,.132),TYRE)
	foam.box(main+Y*(height+.018)-Z*.075,Vector3(.446,.035,.225),TYRE,Basis(X,.102))
	light.box(main+Z*.024-Y*.007,Vector3(2.*cluster_w,.197,.013),VOID)
	if single:
		add_child(speed_needle)
		gauge(main+Z*.036,.082,true)
		digital=label("0",main+X*.127+Z*.048,.056,IVORY,1)
		label("KM/H",main+X*.126-Y*.036+Z*.047,.011,hue)
		gear=label("D1",main-X*.129+Z*.045,.035,hue,1)
	else:
		gauge(main-X*.112+Z*.036,.078,true)
		gauge(main+X*.112+Z*.036,.078,false)
		digital=label("0",main+Z*.052,.039,IVORY,1)
		label("KM/H",main-Y*.026+Z*.052,.008,hue)
		gear=label("D1",main+Y*.042+Z*.049,.019,hue)
	var console:=Vector3(-offset,-.321,-.553)
	if old:
		# The four-button radio and its own warm backlight.
		skin.box(console,Vector3(.253,.091,.079),TYRE)
		light.box(console+Z*.044+Y*.008,Vector3(.143,.033,.009),hue)
		for j in range(-7,8):
			light.box(console+Z*.05+Y*.008+X*(.009*j),Vector3(.002,.008 if j%2==0 else .017,.002),VOID)
		for j in range(5):
			bright.box(console+Z*.047-Y*.026+X*(.029*(j-2)),Vector3(.024,.011,.021),CHROME)
	else:
		var f:=console+Y*.044-Z*.018
		skin.box(f,Vector3(.281,.177,.045),TYRE)
		light.box(f+Z*.023,Vector3(.264,.159,.006),GLASS)
		label("AFTERGLOW",f+Z*.029+Y*.038,.019,IVORY,1)
		label("M U M B A I",f+Z*.029-Y*.01,.01,hue)
		for j in range(25):
			light.box(f+Z*.029+X*(.0087*(j-12))-Y*.049,Vector3(.004,.015+.009*sin(j*1.68),.004),hue)
	for j:float in [-1.,1.]:
		var q:=console+X*(.101*j)+Y*(0. if old else -.081)
		bright.cylinder(q+Z*.039,q+Z*.067,.023,CHROME,18)
		skin.cylinder(q+Z*.067,q+Z*.07,.019,TYRE,18)
		light.box(q+Z*.071+Y*.013,Vector3(.003,.008,.001),hue)
		var vent:=Vector3(.276*j,-.293,-.53)
		skin.box(vent,Vector3(.086,.062,.063),VOID)
		for i in range(5):bright.box(vent+Z*.033+Y*((i-2)*.01),Vector3(.071,.002,.012),CHROME if old else Color("#545765"))

func gauge(origin:Vector3,r:float,rev:bool) -> void:
	var steps:=8 if rev else 10
	var ring:=Kit.new()
	ring.cylinder(origin-Z*.006,origin+Z*.004,r*1.075,CHROME if old else Color("#334250"),42)
	ring.cylinder(origin+Z*.004,origin+Z*.007,r,dial,42)
	ring.torus(origin+Z*.006,Z,r,.0013,hue,44,5)
	for j in range(steps*5+1):
		var frac:=j/(steps*5.)
		var d:=Y.rotated(Z,(.746-1.492*frac)*PI)
		var major:=j%5==0
		var c:=RED if rev and frac>.819 else (IVORY if major else hue)
		ring.beam(origin+Z*.009+d*r*(.786 if major else .879),origin+Z*.009+d*r*.955,.0017 if major else .00093,.0013,c,Z)
		if major and j%10==0:
			var number:=red/1000. if rev else top_speed
			label(str(roundi(number*frac)),origin+Z*.012+d*r*.668,.008,c)
	ring.bake(self,"Dial",Kit.solid(.27,.0,true),false)
	var needle:=tach if rev else speed_needle
	var gauge_kit:=Kit.new()
	gauge_kit.box(Y*(r*.394),Vector3(.0023,r*.896,.0023),RED if rev else hue)
	gauge_kit.cylinder(-Z*.002,Z*.004,.007,CHROME,12)
	add_child(needle)
	needle.position=origin+Z*.016
	gauge_kit.bake(needle,"Pointer",Kit.solid(.2,.0,true),false)
	label("RPM" if rev else "km/h",origin+Z*.012-Y*.029,.009,IVORY)

func steering() -> void:
	var leather:=Kit.new()
	var hub:=Kit.new()
	var detail:=Kit.new()
	add_child(wheel)
	wheel.position=Vector3(0,-.371,-.488)
	var rad:=.184 if old else (.152 if sport else .169)
	var rim:=trim if old else Color("#1b1e25")
	leather.torus(Vector3.ZERO,Z,rad,.012 if old else .018,rim,58,10)
	leather.torus(-Z*.005,Z,rad-.011,.005,CHROME if old else trim,54,6)
	for j in range(3):
		var d:=Y.rotated(Z,PI+j*TAU/3.)
		d.y*=.64 if j>0 else 1.
		d=d.normalized()
		hub.beam(d*.041,d*rad,.039 if not old else .021,.012,CHROME if old else Color("#4b5660"),Z)
		if not old:
			leather.beam(d*.032+Z*.009,d*rad*.854+Z*.009,.023,.012,TYRE,Z)
			for b in range(3):
				detail.box(d*(.072+b*.009)+Z*.017,Vector3(.004,.006,.003),hue)
	leather.cylinder(-Z*.033,Z*.024,.047 if old else .069,TYRE,24)
	hub.torus(Z*.024,Z,.037 if old else .052,.0023,CHROME,32,6)
	for s:float in [-1.,1.]:
		hub.beam(Z*.026+X*s*.027+Y*.008,Z*.026-Y*.015,.005,.003,CHROME,Z)
	if sport:detail.box(Y*rad,Vector3(.016,.028,.037),hue)
	leather.bake(wheel,"Rim",Kit.solid(.62),false)
	hub.bake(wheel,"Spokes",Kit.solid(.312,.514),false)
	detail.bake(wheel,"Buttons",Kit.solid(.481,.0,true),false)
	skin.cylinder(wheel.position-Z*.196-Y*.093,wheel.position,.052,TYRE,22)

func _process(_dt:float) -> void:
	if not visible:return
	if DisplayServer.get_name()!="headless":refresh_mirror(_dt)
	wheel.basis=Basis(X,-.186)*Basis(Z,-car.steer*8.96)
	tach.rotation.z=(.746-1.492*minf(1.,car.rpm/red))*PI
	if speed_needle.is_inside_tree():speed_needle.rotation.z=(.746-1.492*minf(1.,car.speed*3.6/top_speed))*PI
	digital.text=str(roundi(car.speed*3.6))
	gear.text="R" if car.direction<0 else "D%d"%car.gear


func windscreen() -> void:
	# Interior visibility is independent of exterior skin geometry. Use the
	# same front length and pigment for a cowl which never cuts the instruments.
	var metal:=Kit.new()
	var car_width:=half*.938
	var nose:float=car.spec.dimensions.z+eye.z-.076
	for side:float in [-1.,1.]:
		for j in range(12):
			var a:=j/12.
			var b:=(j+1)/12.
			var p:=Vector3(-offset,-.314-a*.159,-.99-(nose-.99)*a)
			var q:=Vector3(-offset,-.314-b*.159,-.99-(nose-.99)*b)
			var u:=p+X*car_width*side*(1.-a*a*.118)+Y*.025*sin(PI*a)
			var v:=q+X*car_width*side*(1.-b*b*.118)+Y*.025*sin(PI*b)
			metal.patch(p,q,v,u,Color.WHITE,Vector3(0,1,-.145).normalized())
			metal.patch(u,v,v-Y*.073,u-Y*.073,Color.WHITE,X*side)
			if old:
				bright.beam(u.lerp(p,.162)+Y*.017,v.lerp(q,.162)+Y*.017,.01,.009,CHROME)
		skin.beam(Vector3(-offset,-.258,-1.012),Vector3(-offset+side*half*.79,-.24,-1.058),.017,.014,VOID)
	var material:=preload("res://src/vehicle/hatch_art.gd").finish(Color(record.colours[0][1]),.737)
	hood=metal.bake(self,"Bonnet crown",material,false)
	var frame:=Vector3(.656,-.16,-.747)
	if old:frame+=Vector3(-.023,.028,0.)
	var post:=Vector3(.417,-.252,-.684)
	foam.beam(post,frame-Y*(.072 if old else .055),.039 if not old else .017,.024,CHROME if old else TYRE)
	var panel:=Node3D.new()
	add_child(panel)
	panel.position=frame
	panel.rotation.y=-.55
	var rim:=Kit.new()
	if old:rim.cylinder(-Z*.051,Z*.003,.106,CHROME,42,.098)
	else:rim.box(Vector3.ZERO,Vector3(.25,.135,.048),TYRE)
	rim.bake(panel,"Mirror casing",Kit.solid(.388,.192),false)
	mirror=MeshInstance3D.new()
	var quad:=QuadMesh.new()
	quad.size=Vector2(.177,.177) if old else Vector2(.225,.116)
	mirror.mesh=quad
	mirror.position.z=.007 if old else .026
	mirror.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glass_material.shader=preload("res://src/v1/mirror.gdshader")
	glass_material.set_shader_parameter("round_shape",old)
	mirror.material_override=glass_material
	panel.add_child(mirror)
	mirror_loc=frame
	if not old:
		foam.box(Vector3(-offset,.295,-.323),Vector3(1.546,.046,.344),TYRE)
		foam.beam(Vector3(-offset-half*.744,.279,-.488),Vector3(-offset+half*.744,.279,-.488),.036,.028,trim)

func refresh_mirror(dt:float) -> void:
	if not mirror_view:
		mirror_view=SubViewport.new()
		mirror_view.name="Right mirror feed"
		mirror_view.size=Vector2i(160,160) if old else Vector2i(256,128)
		mirror_view.render_target_update_mode=SubViewport.UPDATE_DISABLED
		mirror_view.render_target_clear_mode=SubViewport.CLEAR_MODE_ALWAYS
		mirror_view.world_3d=get_viewport().world_3d
		mirror_view.positional_shadow_atlas_size=0
		add_child(mirror_view)
		rear_camera=Camera3D.new()
		mirror_view.add_child(rear_camera)
		rear_camera.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
		rear_camera.near=.149
		rear_camera.far=218.
		rear_camera.fov=56. if old else 42.
		rear_camera.current=true
		glass_material.set_shader_parameter("feed",mirror_view.get_texture())
	next_update-=dt
	if next_update>0.:return
	next_update=1./[8.,15.,24.][quality]
	var pose:=car.get_global_transform_interpolated()
	rear_camera.global_position=pose*(eye+mirror_loc+Vector3(.107,.018,.02))
	var dir:=pose.basis*Vector3(.396,-.115,1.)
	rear_camera.look_at(rear_camera.global_position+dir,pose.basis.y)
	mirror_view.render_target_update_mode=SubViewport.UPDATE_ONCE

func paint(c:Color) -> void:
	var material:=hood.mesh.surface_get_material(0) as ShaderMaterial
	material.set_shader_parameter("pigment",c)
