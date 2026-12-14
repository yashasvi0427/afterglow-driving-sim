extends Node3D
## Hard points are shared with the tyre, fork and rider controllers.
## Mesh positions in this node are rest heights above the road in metres.
const Bike=preload("res://src/vehicle/motorcycle.gd")
const Kit=preload("res://src/presentation/mesh_kit.gd")
const Form=preload("res://src/v1/forms.gd")
const Rider=preload("res://src/v1/rider.gd")
const Hatch=preload("res://src/vehicle/hatch_art.gd")
const Type=preload("res://src/presentation/type.gd")
const X:=Vector3.RIGHT
const Y:=Vector3.UP
const Z:=Vector3.BACK
const CHARCOAL:=Color("#191d29")
const DEEP:=Color("#090d17")
const TYRE:=Color("#1d1f27")
const ALLOY:=Color("#a4a7a7")
const DARK:=Color("#3d4750")
const CHROME:=Color("#d4d4cf")
const IVORY:=Color("#fff2d3")
const AMBER:=Color("#ff9d32")
const RED:=Color("#fb241c")
const COOL:=Color("#bfe9ff")
var bike:Bike
var record:Dictionary
var style:Dictionary
var id:String
var sport:=false
var classic:=false
var tour:=false
var super_bike:=false
var seat:float
var axle_f:float
var axle_r:float
var r:float
var tyre:float
var grip_y:float
var grip_z:float
var tank_y:float
var seat_r:float
var accent:Color
var alloy:=Kit.new()
var pipes:=Kit.new()
var shadow:=Kit.new()
var panels:=Kit.new()
var trim:=Kit.new()
var padding:=Kit.new()
var detail:=Kit.new()
var lights:=Kit.new()
var stop:=Kit.new()
var running:=Kit.new()
var hubs:Array[Node3D]=[]
var calipers:Array[Node3D]=[]
var sliders:Array[Node3D]=[]
var arms:Array[Node3D]=[]
var springs:Array[Node3D]=[]
var mono:=false
var bridge:Node3D
var drive_rows:Array[Node3D]=[]
var sprocket:Vector3
var steering:=Node3D.new()
var moving_fork:=Node3D.new()
var frame_light:=Node3D.new()
var pupil:=Node3D.new()
var rider:=Rider.new()
var paint_surface:ShaderMaterial
var brake_piece:MeshInstance3D
var night_piece:MeshInstance3D
var lamps_on:=true
var bar_ends:Array[Vector3]=[]
var grips:Array[Vector3]=[Vector3.ZERO,Vector3.ZERO]
var speed_text:Label3D
var gear_text:Label3D
var needle:=Node3D.new()
var shade:MeshInstance3D
var mirrors:Array[MeshInstance3D]=[]
var quality:=1
var first_person:=false
var feed:SubViewport
var rear_camera:Camera3D
var mirror_frames:=0
var mirror_time:=0.
var show_rider:=true
var last_digit:=-1
var last_gear:=-1

func attach(vehicle:Bike) -> void:
	bike=vehicle
	record=vehicle.record
	id=record.id
	style=record.cycle
	bike.add_child(self)
	name="Cycle"
	position=-Y*bike.spec.cg_height
	super_bike=id=="kaze"
	sport=id in ["vega","kaze"]
	classic=id=="riva"
	tour=id=="ghat"
	mono=sport or tour
	accent=Color({"raahi":"#d1bd91","riva":"#f1bf6e","vega":"#ffe8c7","ghat":"#eeead4","kaze":"#1d2833"}[id])
	seat=style.seat
	axle_f=-bike.spec.front_arm
	axle_r=bike.spec.rear_arm
	r=bike.spec.wheel_radius
	tyre=bike.spec.tyre_half_width
	grip_y=style.bar
	grip_z=axle_f+(grip_y-r)*tan(bike.fork_rake)
	tank_y=seat+.064 if sport else seat+.032
	seat_r=seat+(.182 if sport else (.048 if tour else .022))
	paint_surface=Hatch.finish(Color(record.colours[0][1]),.857)
	steering.name="Upper clamp"
	steering.position=Vector3(0,grip_y,grip_z)
	add_child(steering)
	moving_fork.name="Fork sliders"
	add_child(moving_fork)
	add_child(frame_light)
	build_wheels()
	chassis()
	engine()
	saddle()
	if sport:sport_shell()
	elif tour:tour_shell()
	else:roadster()
	exhaust()
	rear()
	controls()
	panels.bake(self,"Pressed panels",paint_surface)
	shadow.bake(self,"Powder coat",Kit.solid(.538,.123))
	trim.bake(self,"Trim",Kit.solid(.397,.209,false,true))
	pipes.bake(self,"Stainless exhaust",Kit.solid(.247,.581))
	alloy.bake(self,"Engine castings",Kit.solid(.524,.478))
	detail.bake(self,"Lettering and reflectors",Kit.solid(.34,.081,true,true),false)
	padding.bake(self,"Saddle",Kit.solid(.719,.032))
	night_piece=running.bake(frame_light,"Beam lenses",Kit.solid(.17,.0,true,true),false)
	lights.bake(self,"Tail lamps",Kit.solid(.191,.02,true),false)
	brake_piece=stop.bake(self,"Stop guide",Kit.solid(.13,.0,true),false)
	add_child(rider)
	rider.build(bike)
	shade=MeshInstance3D.new()
	shade.name="Contact"
	var floor_mesh:=PlaneMesh.new()
	floor_mesh.size=Vector2(1.212,2.981)
	shade.mesh=floor_mesh
	var ao:=ShaderMaterial.new()
	ao.shader=preload("res://src/presentation/blob.gdshader")
	ao.set_shader_parameter("density",.597)
	shade.material_override=ao
	shade.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shade)
	move(0.)

func recolour(c:Color) -> void:
	paint_surface.set_shader_parameter("pigment",c)

func label(parent:Node3D,text:String,at:Vector3,height:float,color:Color,turn:=0.,tilt:=0.,display:=false) -> Label3D:
	var item:=Label3D.new()
	item.font=Type.face(1 if display else 0)
	item.text=text
	item.pixel_size=height/51.
	item.font_size=72
	item.outline_size=0
	item.position=at
	item.rotation=Vector3(tilt,turn,0)
	item.modulate=color
	item.double_sided=false
	item.visibility_range_end=24.
	item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(item)
	return item

func build_wheels() -> void:
	for i in range(2):
		var axle:=Node3D.new()
		add_child(axle)
		calipers.append(axle)
		var hub:=Node3D.new()
		hub.name="Rim"
		axle.add_child(hub)
		hubs.append(hub)
		var wheel:=Kit.new()
		var rotor:=Kit.new()
		var brake:=Kit.new()
		var half_width:=tyre*(.762 if i==0 and sport else (1.107 if i==1 else .926))
		var rim:=r*(.72 if not tour else .702)
		if classic:rim=r*.706
		var ring:=r-half_width
		# Rounded radial profile, side ribs, shoulder grooves and tread blocks.
		var profile:=[[-.784,rim],[-.986,rim+.014],[-1.,ring],[-.931,ring+.392*half_width],[-.748,ring+.661*half_width],[-.43,ring+.898*half_width],[-.074,r-.001],[.074,r-.001],[.43,ring+.898*half_width],[.748,ring+.661*half_width],[.931,ring+.392*half_width],[1.,ring],[.986,rim+.014],[.784,rim]]
		for j in range(54):
			var a:=Y.rotated(X,TAU*j/54.)
			var b:=Y.rotated(X,TAU*(j+1)/54.)
			for q in range(profile.size()-1):
				var start:Array=profile[q]
				var end:Array=profile[q+1]
				var tangent:Vector3=X*(end[0]-start[0])*half_width+Y*(end[1]-start[1])
				var n0:Vector3=(a*tangent.x-X*tangent.y).normalized()
				var n1:Vector3=(b*tangent.x-X*tangent.y).normalized()
				wheel.smooth_patch(X*half_width*start[0]+a*start[1],X*half_width*end[0]+a*end[1],X*half_width*end[0]+b*end[1],X*half_width*start[0]+b*start[1],n0,n0,n1,n1,TYRE)
			if j%2==0 or tour:
				for side:float in [-1.,1.]:
					var p:=a*(r-.002)+X*side*.005
					var q:Vector3=b*(ring+half_width*.84)+X*side*.499*half_width
					wheel.beam(p,q,.031 if tour else .009,.009 if tour else .005,Color("#101420"),a)
		var spoke_color:=CHROME if classic or tour else (DARK if sport else ALLOY)
		for s:float in [-1.,1.]:
			var at:=X*s*half_width
			wheel.torus(at*.885,X,rim-.001,.012,spoke_color,48,7)
			wheel.torus(at*.949,X,rim+.012,.004,accent if not classic else IVORY,48,6)
			wheel.torus(at,X,rim+.023,.003,Color("#42414a"),48,5)
			if classic:wheel.torus(at*.986,X,r*.814,.014,Color("#dfdbcc"),48,7)
			if i==0 or s>0.:
				var origin:=at+X*s*.006
				var rotor_r:=.148 if sport and i==0 else (.128 if i==0 else .107)
				rotor.cylinder(origin-X*.004,origin+X*.004,rotor_r,ALLOY,40)
				rotor.cylinder(origin+X*.004*s,origin+X*.009*s,rotor_r*.569,DARK,24)
				rotor.torus(origin+X*.005*s,X,rotor_r*.837,.003,Color("#818894"),34,5)
				for j in range(17):
					var p:=origin+Y.rotated(X,TAU*j/17.)*rotor_r*.924
					rotor.cylinder(p,p+X*s*.006,.005,DEEP,6)
				var caliper:=origin+Z*(rotor_r*.925 if i==0 else -rotor_r*.925)
				brake.box(caliper+X*s*.014,Vector3(.028,.106,.05),Color("#c43a28") if sport else DARK)
		wheel.cylinder(-X*(half_width+.02),X*(half_width+.02),.047,DARK,20)
		var count:=34 if classic or tour else (6 if not sport else 5)
		for j in range(count):
			var direction:=Y.rotated(X,TAU*j/count)
			if classic or tour:
				var s:float=1. if j%2==0 else -1.
				wheel.cylinder(X*s*half_width*.72+direction*.037,X*s*half_width*.602+direction.rotated(X,s*.224)*rim,.003,spoke_color,5)
			else:
				for s:float in [-1.,1.]:
					var mate:=direction.rotated(X,s*.151+.157)
					wheel.beam(direction*.038,mate*rim,.019,.033 if sport else .028,spoke_color,X)
					wheel.beam(mate*(rim-.001)-X*half_width*.881,mate*(rim-.001)+X*half_width*.881,.023,.017,DARK,mate)
					wheel.cylinder(X*half_width*.786*s+mate*rim,direction*.095,.008,CHARCOAL,7)
		wheel.bake(hub,"Rubber and rim",Kit.solid(.53,.163))
		rotor.bake(hub,"Perforated disc",Kit.solid(.258,.421))
		brake.bake(axle,"Fixed caliper",Kit.solid(.291,.31))
	var lower:=Kit.new()
	var cover:=Kit.new()
	for s:float in [-1.,1.]:
		var q:=Vector3(s*(tyre+.044),0,0)
		var b:=q+Vector3(0,.239,tan(bike.fork_rake)*.239)
		lower.cylinder(q-Y*.027,b,.036,CHARCOAL,18)
		lower.cylinder(b-Y*.023,b,.039,CHROME,16)
		lower.cylinder(q-X*s*.042,q+X*s*.044,.026,ALLOY,16)
		lower.cylinder(q+X*s*.042,q+X*s*.051,.018,CHROME,6)
		lower.beam(q+Y*.105,Vector3(s*tyre,r+.021,.107),.012,.032,DARK)
		sliders.append(Form.rod(self,"Fork",.024,Color("#dcb55c") if sport else CHROME,-1.,true))
		arms.append(Form.rod(self,"Swing arm",.046 if mono else .033,CHARCOAL if classic else DARK,.031,true))
		if not mono or s<.0:springs.append(Form.rod(self,"Shock",.026 if mono else .024,ALLOY if mono else CHROME,.017,true))
	if mono:bridge=Form.rod(self,"Suspension link",.037,DARK,-1.,true)
	for j in range(18):
		var a:=Y.rotated(X,-.981+j*.122)*(r+.033)
		var b:=Y.rotated(X,-.981+(j+1)*.122)*(r+.033)
		for s:float in [-1.,1.]:
			var u:=X*s*(tyre+.022)-Y*.022
			cover.patch(a,b,b+u,a+u,Color.WHITE,a.normalized())
			cover.patch(a+u,b+u,b+u-Y*.036,a+u-Y*.036,Color.WHITE,X*s)
	lower.bake(moving_fork,"Axle and sliders",Kit.solid(.343,.395))
	cover.bake(moving_fork,"Mudguard",paint_surface)

func shock_pin(side:float) -> Vector3:
	return Vector3(side*(tyre+.059),seat_r-.117,.434 if not sport else .283)

func monoshock_top() -> Vector3:
	return Vector3(.0,seat-.042,.186)

func frame_pin(side:float) -> Vector3:
	return Vector3(side*(tyre+.043),.389 if not tour else .418,.155)

func chains(k:Kit,points:Array,thick:float,colour:Color) -> void:
	for i in range(1,points.size()):
		k.cylinder(points[i-1],points[i],thick,colour,12)
		if i<points.size()-1:Form.ellipsoid(k,points[i],Vector3.ONE*thick,colour,Basis.IDENTITY,10,6)

func chassis() -> void:
	var rails:=panels if super_bike or classic else shadow
	var bar:=tyre+.044
	var gearing:=Kit.new()
	var link:=Kit.new()
	var pin:=Vector3(-tyre-.064,.372,.104)
	sprocket=pin
	gearing.cylinder(-X*(tyre+.038),-X*(tyre+.061),.106,DARK,28)
	gearing.torus(-X*(tyre+.061),X,.105,.008,ALLOY,36,6)
	for j in range(9):
		var c:=-X*(tyre+.061)+Y.rotated(X,j*TAU/9.)*.068
		gearing.cylinder(c,c-X*.002,.018,DEEP,12)
	gearing.bake(hubs[1],"Final drive",Kit.solid(.327,.36))
	for strand in range(2):
		drive_rows.append(Form.rod(self,"Drive chain",.008,Color("#505159"),-1.,true))
	if mono:
		var top:=monoshock_top()
		for s:float in [-1.,1.]:
			shadow.cylinder(shock_pin(s),top,.018,CHARCOAL,10)
			shadow.cylinder(frame_pin(s),top,.019,DARK,10)
		pipes.cylinder(top-X*.063,top+X*.063,.024,ALLOY,10)
		var hugger:=Kit.new()
		for i in range(13):
			var a:=Y.rotated(X,-1.39+i*.152)*(r+.036)
			var b:=Y.rotated(X,-1.39+(i+1)*.152)*(r+.036)
			var width:=X*(tyre+.019)
			hugger.patch(a-width,b-width,b+width,a+width,CHARCOAL,(a+b).normalized())
			for s:float in [-1.,1.]:
				hugger.patch(a+width*s,b+width*s,b+width*s-Y*.034,a+width*s-Y*.034,DARK,X*s)
		hugger.bake(calipers[1],"Hugger",Kit.solid(.476,.039,false,true))
	link.cylinder(pin,pin-X*.009,.061,DARK,26)
	link.bake(self,"Chain",Kit.solid(.53,.18))
	for s:float in [-1.,1.]:
		var steering_bolt:=Vector3(s*bar,grip_y-.081,grip_z-.043)
		var mid:=Vector3(s*.094,seat-.14,-.096)
		var mount:=frame_pin(s)
		var tail:=Vector3(s*.078,seat_r-.066,axle_r+.104)
		var base:=Vector3(s*.081,bike.spec.clearance+.053,-.138)
		var chin:=Vector3(s*.128,seat-.143,grip_z+.067)
		shadow.cylinder(steering_bolt-X*bar*s,steering_bolt,.044,CHARCOAL,12)
		shadow.cylinder(steering_bolt-Z*.051-Y*.094,steering_bolt-Z*.041-Y*.084-X*s*bar,.037,DARK,12)
		chains(rails,[steering_bolt,mid,mount],.028,CHARCOAL)
		chains(shadow,[steering_bolt,chin,base,mount,shock_pin(s),tail],.021,CHARCOAL)
		chains(rails,[mid,shock_pin(s)],.023,CHARCOAL)
		rails.cylinder(chin,mid,.022,CHARCOAL,12)
		var peg:=Vector3(s*.174,.286 if sport else .26,.196 if sport else (-.062 if classic else .025))
		alloy.cylinder(mount,peg-X*s*.046,.022,ALLOY,9)
		shadow.cylinder(peg-X*s*.047,peg+X*s*.073,.022,CHARCOAL,12)
		shadow.cylinder(peg-X*s*.044,peg-Z*.124,.007,ALLOY,8)
		shadow.cylinder(peg-Z*.124,peg-Z*.124-X*s*.019,.011,CHARCOAL,10)
		for j in range(5):
			alloy.cylinder(peg+X*s*(.026+.008*j),peg+X*s*(.029+.008*j),.023,ALLOY,12)
		pipes.cylinder(shock_pin(s),shock_pin(s)+X*s*.019,.024,CHROME,6)
		# The sporty and adventure frames use one shock on the
		# swing-arm crosspiece. Roadster and commuter have two.
		if mono and s>.0:continue
		var coil:=Kit.new()
		var route:=PackedVector3Array()
		for j in range(83):
			route.append((X*cos(j*.63)+Z*sin(j*.63))*.035+Y*(.096+.0089*j))
		coil.line(route,.006,CHROME if classic else (AMBER if sport or tour else ALLOY),6)
		coil.cylinder(Y*.013,Y*.14,.041,CHARCOAL,12)
		coil.cylinder(Y*.83,Y*.919,.042,CHARCOAL,12)
		coil.bake(springs[0 if s<0. else 1],"Coil",Kit.solid(.32,.38))

func engine() -> void:
	var silver:=ALLOY if classic else (Color("#887b5d") if super_bike else DARK)
	var bottom:=bike.spec.clearance
	var block:=Vector3(0,bottom+.171,-.058)
	Form.loft(alloy,[[-.229,bottom+.167,.076,.092],[-.13,bottom+.146,.123,.144],[.063,bottom+.134,.121,.119],[.153,bottom+.171,.08,.059]],silver,.57)
	var cyl:int=record.cylinders
	var pitch:=.124 if cyl==2 else .071
	for i in range(cyl):
		var centre:=block+X*(i-.5*(cyl-1))*pitch
		var axis:=Y.rotated(X,-.135 if classic else -.317)
		var radius:=.093 if cyl==1 else pitch*.469
		alloy.cylinder(centre,centre+axis*.237,radius,DEEP,16)
		for j in range(10 if cyl==1 else 6):
			var q:=centre+axis*(.067+j*(.016 if cyl==1 else .027))
			alloy.cylinder(q,q+axis*.007,radius+.011,silver,12)
		alloy.cylinder(centre+axis*.213,centre+axis*.264,radius+.009,ALLOY if classic else silver,10)
		var edge:=centre+axis*.263
		chains(shadow,[edge,edge+Y*.045,edge+Y*.055+Z*.064,edge+Z*.191],.009,CHARCOAL)
	for s:float in [-1.,1.]:
		var side:=block+X*s*.103
		alloy.cylinder(side,side+X*s*.065,.114,silver,36,.103)
		pipes.torus(side+X*s*.068,X,.092,.004,ALLOY,32)
		alloy.cylinder(side+X*s*.063,side+X*s*.076,.081,silver,28,.064)
		pipes.cylinder(side+X*s*.079,side+X*s*.083,.031,CHROME,18,.024)
		for j in range(7):
			var pos:=side+X*s*.068+Y.rotated(X,j*TAU/7.)*.078
			pipes.cylinder(pos,pos+X*s*.008,.007,CHROME,6)
		var smaller:=side+Z*.146+Y*.064
		alloy.cylinder(smaller,smaller+X*s*.041,.076,silver,23)
		alloy.cylinder(smaller+X*s*.041,smaller+X*s*.048,.042,CHARCOAL,22)
		var vent:=Vector3(s*.123,seat-.197,.143)
		Form.ellipsoid(shadow,vent,Vector3(.021,.107,.148),CHARCOAL,Basis(X,.365))
		for j in range(3):
			var p:=vent+X*s*.021+Z*(-.066+j*.024)
			trim.beam(p-Y*.038,p+Y*.027+Z*.029,.009,.007,DARK if not classic else CHROME,Z)
	if tour or sport:
		shadow.box(Vector3(0,.516,-.305),Vector3(.287,.219,.053),CHARCOAL,Basis(X,.21))
		for j in range(13):
			var p:=Vector3(0,.427+j*.015,-.357+j*.003)
			alloy.cylinder(p-X*.14,p+X*.14,.003,DARK,5)

func saddle() -> void:
	var w:=.151 if id=="raahi" else (.185 if not sport else .179)
	var h:=tank_y
	var high:=.147 if sport else .119
	var z:=grip_z-.014
	Form.loft(panels,[[z,h-.015,.066,.046],[z+.054,h-.002,.128,.095],[-.247,h+.008,w,high],[-.169,h+.003,w*.988,high*.948],[-.061,h-.012,w*.879,high*.799],[.023,h-.052,.111,.071],[.071,h-.079,.082,.028]],Color.WHITE,.89 if classic else .693,30)
	var fuel:=Vector3(0,h+high+.005,-.202)
	pipes.cylinder(fuel-Y*.007,fuel+Y*.01,.054,CHROME,24)
	alloy.cylinder(fuel+Y*.01,fuel+Y*.014,.044,DARK,24)
	pipes.box(fuel+Y*.016,Vector3(.011,.004,.027),CHROME)
	for s:float in [-1.,1.]:
		var p:=Vector3(w*s,h,-.233)
		if classic:
			Form.ellipsoid(trim,p-X*.012*s,Vector3(.018,.058,.108),Color("#502733"))
			for i in range(36):
				var a:=TAU*i/36.
				var b:=a+TAU/36.
				detail.beam(p+Vector3(.002*s,.058*cos(a),.11*sin(a)),p+Vector3(.002*s,.058*cos(b),.11*sin(b)),.004,.004,accent,X)
		else:
			for j in range(2):
				var begin:=p+Z*(.006+j*.036)-Y*.02
				detail.beam(begin,begin-Y*.032+Z*.028,.018,.005,accent,X)
		label(self,record.name.get_slice(" ",0).to_upper(),p+X*.01*s+Y*.008,.025 if classic else .019,accent,s*PI*.5,0.,true)
	var ramp:=.365 if sport else .247
	var last:=axle_r+.098
	Form.loft(shadow,[[-.081,seat-.105,.068,.038],[.072,seat-.116,.11,.067],[ramp,seat-.072,.128,.084],[axle_r,seat_r-.086,.09,.045],[last,seat_r-.068,.043,.019]],CHARCOAL,.58)
	Form.loft(panels,[[.196,seat-.115,.095,.033],[ramp+.023,seat-.076,.149,.051],[axle_r-.103,seat_r-.093,.146,.059],[last-.012,seat_r-.061,.096,.041],[last+.079,seat_r-.034,.026,.008]],Color.WHITE,.64)
	var cushion:=[[.002,seat-.02,.074,.036],[.08,seat-.036,.12,.039],[.212,seat-.046,.152,.045],[ramp+.045,seat-.019,.145,.049]]
	if sport:
		cushion.append([.479,seat_r-.061,.124,.042])
		cushion.append([.561,seat_r-.047,.107,.041])
	else:cushion.append([.407,seat_r-.05,.154,.055])
	cushion.append([axle_r+.003,seat_r-.042,.117 if sport else .149,.051])
	cushion.append([last,seat_r-.039,.064 if sport else .104,.027])
	Form.loft(padding,cushion,Color("#613928") if classic else CHARCOAL,.598,24)
	if not sport:
		for j in range(6):
			var p:=Vector3(0,seat_r+.002,.444+j*.042)
			padding.cylinder(p-X*.119,p+X*.119,.004,Color("#90664b") if classic else DARK,6)
		for s:float in [-1.,1.]:
			var side:=X*s*.157
			chains(pipes,[side+Vector3(0,seat_r-.081,.39),side+Vector3(0,seat_r-.024,.513),side+Vector3(0,seat_r+.016,last+.005),Vector3(0,seat_r+.025,last+.04)],.015,CHROME)

func glass(shield_top:float,low:Vector3,sweep:float,width:float) -> void:
	# A formed, translucent screen keeps a clear line over the instruments.
	var pane:=Kit.new()
	for j in range(14):
		var a:=j/7.-1.
		var b:=(j+1)/7.-1.
		var bot_a:=low+Vector3(width*a,0,.113*a*a)
		var bot_b:=low+Vector3(width*b,0,.113*b*b)
		var top_a:=Vector3(1.018*width*a,shield_top-.044*a*a,low.z+sweep+.051*a*a)
		var top_b:=Vector3(1.018*width*b,shield_top-.044*b*b,low.z+sweep+.051*b*b)
		pane.patch(bot_a,top_a,top_b,bot_b,Color("#293f56ad"))
		shadow.cylinder(top_a,top_b,.004,CHARCOAL,6)
		if j==0 or j==13:
			shadow.beam(bot_a,top_a,.009,.008,CHARCOAL)
	var material:=Kit.solid(.115,.235,false,true)
	material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color.a=.583 if not tour else .336
	pane.bake(self,"Smoked screen",material,false)

func sport_shell() -> void:
	var tip:=axle_f-.184 if super_bike else axle_f-.162
	var h:=.907 if super_bike else .874
	Form.loft(panels,[[tip,h-.049,.037,.021],[tip+.051,h-.027,.127,.071],[tip+.159,h+.012,.221,.115],[tip+.243,h+.031,.239,.105],[grip_z-.135,h+.017,.178,.083],[grip_z-.047,h-.035,.127,.056]],Color.WHITE,.581,20)
	Form.loft(shadow,[[tip-.003,h-.054,.029,.018],[tip+.028,h-.068,.048,.029],[tip+.181,h-.067,.166,.066],[grip_z-.147,h-.07,.119,.044]],CHARCOAL,.634)
	Form.loft(panels,[[-.31,.292,.102,.055],[-.242,.263,.164,.083],[-.059,.23,.167,.067],[.026,.255,.144,.057],[.213,.288,.08,.024]],Color.WHITE,.606,16)
	for s:float in [-1.,1.]:
		var normal:=X*s
		var a:=Vector3(.224*s,h+.03,axle_f-.016)
		var b:=Vector3(.247*s,h+.086,grip_z-.074)
		var c:=Vector3(.184*s,.787,-.166)
		var d:=Vector3(.174*s,.658,-.054)
		var p:=Vector3(.21*s,.558,-.222)
		var q:=Vector3(.173*s,.294,-.259)
		var m:=Vector3(.193*s,.668,-.466)
		var n:=Vector3(.204*s,.731,-.594)
		var lip:=Vector3(.209*s,.372,.062)
		panels.patch(a,b,c,n,Color.WHITE,normal)
		panels.patch(n,c,d,m,Color.WHITE,normal)
		panels.patch(m,d,p,p+Z*.008,Color.WHITE,normal)
		panels.tri(m,p,q,Color.WHITE,normal)
		panels.tri(p,q,lip,Color.WHITE,normal)
		panels.patch(lip,q,Vector3(.146*s,.203,-.192),Vector3(.144*s,.214,.034),Color.WHITE,normal)
		# Return flanges and lining tie the fairing back to the tubular frame.
		for edge in [[a,b],[b,c],[c,d],[m,q],[q,lip],[lip,p],[p,d],[n,m]]:
			var u:Vector3=edge[0]
			var v:Vector3=edge[1]
			var sink:=normal*.067
			trim.patch(u,v,v-sink,u-sink,CHARCOAL)
			trim.cylinder(u,v,.0045,CHARCOAL,7)
		trim.tri(m-normal*.043,d-normal*.049,q-normal*.049,CHARCOAL,normal)
		var vent:=normal*.012
		trim.tri(n+vent,d+vent*1.97,p+vent*2.,DEEP,normal)
		trim.tri(m+vent*1.7,p+vent*1.785,n+vent,CHARCOAL,normal)
		trim.tri(q+vent*1.2,p+vent*1.8,lip+vent,accent if super_bike else DEEP,normal)
		var v1:=Vector3(.227*s,.696,-.449)
		var v2:=Vector3(.231*s,.633,-.212)
		for i in range(3):
			var down:=Vector3(0,-.031*i,.021*i)
			trim.beam(v1+down,v2+down,.012,.013,DARK,normal)
		detail.beam(n+normal*.031,c+normal*.041,.016,.005,accent,normal)
		detail.beam(lip+normal*.018,p+normal*.029,.017,.009,accent,normal)
		label(self,"900 R" if super_bike else "450 R",Vector3(.227*s,.459,-.171),.045,IVORY if super_bike else accent,s*PI*.5,0.,true)
		var lens:=Vector3(.083*s,h-.019,tip+.011)
		var edge:=Vector3(.208*s,h+.068,tip+.147)
		var mid:=lens+Vector3(.094*s,.016,.072)
		shadow.beam(lens,edge,.061,.053,DEEP,Z)
		shadow.cylinder(lens,lens+Z*.064,.04,DARK,17)
		shadow.cylinder(lens-Z*.003,lens,.024,COOL,18)
		running.cylinder(lens-Z*.006,lens-Z*.004,.023,IVORY*1.4,17)
		var offset:=-Z*.029
		if super_bike:
			running.beam(lens+offset,mid+offset,.014,.013,COOL*1.37,Z)
			running.beam(mid+offset,edge+offset,.014,.014,COOL*1.37,Z)
			var wing:=Vector3(.312*s,h-.033,tip+.216)
			shadow.beam(a-Y*.082,wing,.074,.015,CHARCOAL)
			shadow.beam(wing,wing+Y*.046,.017,.032,CHARCOAL,Z)
		else:
			running.beam(lens+offset-Y*.035,edge+offset,.023,.016,IVORY*1.16,Z)
			running.beam(lens+offset-Y*.035,lens+offset-X*s*.018,.012,.009,IVORY*1.16,Z)
		var blinker:=b+X*s*.023-Y*.079
		shadow.cylinder(blinker-X*s*.073,blinker,.022,CHARCOAL,9)
		detail.box(blinker,Vector3(.032,.019,.019),AMBER)
	glass(1.161 if super_bike else 1.139,Vector3(0,h+.047,tip+.127),.233,.164)

func projector(centre:Vector3,size_:float) -> void:
	var rim:=CHROME if classic else DARK
	pipes.cylinder(centre,centre+Z*.088,size_,rim,36,size_*.794)
	shadow.cylinder(centre,centre-Z*.003,size_*.923,CHARCOAL,32)
	pipes.torus(centre-Z*.004,Z,size_*.927,.009,rim,38,7)
	Form.ellipsoid(alloy,centre-Z*.012,Vector3(.826*size_,.826*size_,.024),Color("#8f989d"))
	running.torus(centre-Z*.033,Z,size_*.791,.007,IVORY*1.25,32,7)
	running.cylinder(centre-Z*.037,centre-Z*.04,size_*.643,IVORY*1.5,32)
	if tour:running.box(centre-Z*.042,Vector3(.203,.012,.009),COOL)
	for s:float in [-1.,1.]:
		var indicator:=centre+X*s*(size_+.091)+Y*.004+Z*.046
		shadow.cylinder(centre+Z*.042,indicator,.012,CHARCOAL,11)
		pipes.cylinder(indicator-Z*.018,indicator+Z*.021,.033,rim,16,.021)
		Form.ellipsoid(detail,indicator-Z*.021,Vector3(.03,.03,.015),AMBER)
		shadow.cylinder(centre+Z*.072,Vector3(s*(tyre+.044),grip_y-.076,grip_z-.034),.023,CHARCOAL,13)

func roadster() -> void:
	var h:=grip_y-.053
	if classic:
		projector(Vector3(0,h,grip_z-.241),.111)
		for s:float in [-1.,1.]:
			var bar:=Vector3(s*(tyre+.044),h-.078,grip_z-.068)
			panels.cylinder(bar,bar-Y*.218-Z*.092,.041,Color.WHITE,18)
			for j in range(7):
				var off:=j*.013
				shadow.torus(bar-Y*(.224+off)-Z*(.094+off*.42),Y.rotated(X,.413),.034,.007,CHARCOAL,16,6)
	else:
		var nose:=grip_z-.236
		Form.loft(panels,[[nose,h-.036,.061,.04],[nose+.058,h,.146,.105],[nose+.138,h+.017,.164,.129],[grip_z-.026,h-.014,.121,.069]],Color.WHITE,.64)
		var p:=Vector3(0,h-.012,nose-.008)
		shadow.cylinder(p,p+Z*.03,.069,CHARCOAL,20)
		running.cylinder(p-Z*.008,p,.051,IVORY,18)
		for s:float in [-1.,1.]:
			var tip:=p+Vector3(.129*s,.077,.041)
			running.beam(p+X*s*.026,tip,.014,.021,IVORY*1.22,Z)
			var light:=tip+Vector3(s*.048,-.063,.046)
			shadow.cylinder(tip+Z*.072-Y*.061,light,.014,CHARCOAL,10)
			detail.box(light,Vector3(.052,.02,.027),AMBER)
		glass(1.061,Vector3(0,h+.036,nose+.005),.123,.122)

func tour_shell() -> void:
	var h:=grip_y-.042
	var nose:=grip_z-.329
	projector(Vector3(0,h,nose+.064),.112)
	Form.loft(panels,[[nose-.169,h-.162,.042,.009],[nose-.081,h-.136,.107,.036],[nose+.122,h-.128,.164,.054],[grip_z-.024,h-.176,.147,.037]],Color.WHITE,.586)
	glass(1.372,Vector3(0,h+.084,nose+.003),.142,.182)
	for s:float in [-1.,1.]:
		var guard:=Vector3(.171*s,h-.088,nose+.11)
		chains(shadow,[Vector3(.175*s,h+.066,grip_z-.052),guard+Y*.248,guard,Vector3(s*.238,.703,-.248),Vector3(s*.229,.366,-.224),Vector3(s*.089,.281,-.224)],.018,CHARCOAL)
		var spot:=guard+X*s*.044-Y*.095
		shadow.cylinder(spot,spot+Z*.071,.059,CHARCOAL,14)
		running.cylinder(spot-Z*.002,spot,.043,AMBER,14)
		var flank:=Vector3(s*.174,seat-.126,-.241)
		panels.box(flank,Vector3(.073,.184,.339),Color.WHITE,Basis(X,-.267))
		detail.beam(flank+X*s*.043+Vector3(0,-.04,.147),flank+X*s*.043+Vector3(0,.053,-.159),.028,.006,accent,X)
		var bag:=Vector3(s*.267,seat_r-.221,axle_r+.026)
		var size_:=Vector3(.214,.318,.479)
		alloy.box(bag,size_,Color("#979896"))
		shadow.box(bag+Y*.145,size_ * Vector3(1.026,.158,1.015),CHARCOAL)
		for a:float in [-1.,1.]:
			var end:=bag+Z*a*.221
			chains(shadow,[Vector3(.128*s,seat_r-.031,end.z),end+Y*.094,end-Y*.1,Vector3(.174*s,seat_r-.27,end.z)],.016,CHARCOAL)
			shadow.box(end,Vector3(.223,.303,.041),DARK)
			for b:float in [-1.,1.]:
				shadow.box(end+Y*b*.126,Vector3(.226,.081,.069),CHARCOAL)
			shadow.box(bag+Z*a*.127+X*.113*s+Y*.106,Vector3(.014,.079,.043),CHARCOAL)
			pipes.box(bag+Z*a*.127+X*.123*s+Y*.109,Vector3(.007,.031,.024),CHROME)
		detail.box(bag+Z*.248-Y*.055,Vector3(.112,.039,.014),Color("#ef4626"))
		label(self,"W E S T   G H A T S",bag+X*.115*s-Y*.033,.014,DEEP,s*PI*.5)
	for j in range(4):
		var p:=Vector3(0,seat_r+.031,axle_r+.127+j*.045)
		pipes.cylinder(p-X*.141,p+X*.141,.011,ALLOY,9)
	for s:float in [-1.,1.]:
		chains(shadow,[Vector3(s*.128,seat_r-.038,axle_r),Vector3(s*.14,seat_r+.024,axle_r+.123),Vector3(s*.14,seat_r+.024,axle_r+.277),Vector3(s*.092,seat_r-.17,axle_r+.143)],.014,CHARCOAL)

func exhaust() -> void:
	var cyl:int=record.cylinders
	var base:=bike.spec.clearance
	for i in range(cyl):
		var x:float=.059*(i-.5*(cyl-1))
		var p:=Vector3(x,base+.344,-.141)
		chains(pipes,[p,p+Vector3(.0,-.05,-.092),Vector3(x,base+.188,-.26),Vector3(x+.03,base+.072,-.172),Vector3(.123+x*.246,base+.055,-.028),Vector3(.158,base+.068,.167)],.023 if cyl<=2 else .017,Color("#ab9679") if sport else CHROME)
	var end:=Vector3(.211,.382 if classic else (.474 if sport else .405),axle_r+(.238 if classic else .083))
	var begin:=Vector3(.177,base+.111,.241)
	if super_bike:
		end.y=.438
		end.z-=.143
	if tour:end.y=.395
	var axis:=(end-begin).normalized()
	var rad:=.061 if classic else (.067 if id=="raahi" else .084)
	var wall:=CHROME if classic else DARK
	pipes.cylinder(Vector3(.158,base+.068,.167),begin,.037,CHROME,14)
	pipes.cylinder(begin,begin+axis*.112,.039,ALLOY,16,rad)
	pipes.cylinder(begin+axis*.108,end,rad,wall,18,rad*.893)
	for j in [.122,.172,begin.distance_to(end)-.058]:
		var at:=begin+axis*float(j)
		pipes.cylinder(at,at+axis*.019,rad,ALLOY,18)
	pipes.cylinder(end,end+axis*.029,rad*.896,ALLOY,18,rad*.683)
	shadow.cylinder(end+axis*.028,end+axis*.039,rad*.612,DEEP,19)
	if not classic:
		pipes.beam(begin+axis*.134+X*rad*.92,end-axis*.014+X*rad*.829,.062,.008,ALLOY,X)

func rear() -> void:
	var tail:=Vector3(0,seat_r-.061,axle_r+.138)
	var plate:=tail+Vector3(0,-.164,.131)
	chains(shadow,[tail-Z*.063,tail+Z*.055-Y*.102,plate,plate-Y*.092],.021,CHARCOAL)
	shadow.box(tail,Vector3(.175,.084,.058),DEEP)
	if classic:
		pipes.cylinder(tail,tail+Z*.045,.061,CHROME,18)
		lights.cylinder(tail+Z*.044,tail+Z*.054,.053,Color("#a51b19"),18)
		stop.cylinder(tail+Z*.053,tail+Z*.061,.052,RED*1.3,18)
	else:
		for s:float in [-1.,1.]:
			var inboard:=tail+Z*.036-Y*.009
			var end:=inboard+Vector3(s*.128,.038,-.052)
			lights.beam(inboard,end,.026,.026,RED,Z)
			lights.beam(inboard+Y*.03,end+Y*.02,.008,.018,Color("#b92422"),Z)
			stop.beam(inboard+Z*.006,end+Z*.006,.035,.036,RED*1.429,Z)
	shadow.box(plate,Vector3(.225,.132,.016),DEEP)
	detail.box(plate+Z*.011,Vector3(.214,.119,.009),IVORY)
	detail.box(plate+Z*.016-X*.093,Vector3(.021,.115,.003),Color("#173279"))
	label(self,"IND",plate+Z*.019-X*.093-Y*.023,.006,IVORY)
	label(self,record.plate.left(5),plate+Z*.018+Y*.026+X*.009,.029,DEEP)
	label(self,record.plate.substr(6),plate+Z*.018-Y*.023+X*.009,.029,DEEP)
	for s:float in [-1.,1.]:
		var marker:=tail+Vector3(.17*s,-.071,.018)
		shadow.cylinder(tail-Y*.061,marker,.014,CHARCOAL,9)
		shadow.cylinder(marker-Z*.029,marker,.032,DEEP,16)
		Form.ellipsoid(detail,marker,Vector3(.031,.024,.016),AMBER)
	if not sport:
		var mud:=panels if classic else shadow
		for j in range(18):
			var a:=Y.rotated(X,-.424+j*.103)*(r+.064)
			var b:=Y.rotated(X,-.424+(j+1)*.103)*(r+.064)
			var v:=X*(tyre+.023)
			var centre:=Vector3(0,r,axle_r)
			mud.patch(centre+a-v,centre+a+v,centre+b+v,centre+b-v,CHARCOAL,a.normalized())
			for s:float in [-1.,1.]:
				mud.patch(centre+a+v*s,centre+b+v*s,centre+b*.898+v*s,centre+a*.898+v*s,CHARCOAL,X*s)

func controls() -> void:
	var bar:=Kit.new()
	var handle:=Kit.new()
	var switches:=Kit.new()
	var mirror:=Kit.new()
	var half:=bike.spec.dimensions.x*.409
	for s:float in [-1.,1.]:
		var grip:=Vector3(s*half,.035,.069 if sport else .086)
		bar_ends.append(grip)
		var b:=grip-X*s*.083
		chains(bar,[X*s*.054-Y*.044,Vector3(.103*s,.01,-.009),Vector3(.173*s,.049,.027),grip],.017,CHROME if classic else DARK)
		handle.cylinder(b,grip+X*s*.075,.022,DEEP,16)
		handle.cylinder(b-X*s*.03,b+X*s*.015,.042,CHARCOAL,15)
		bar.cylinder(grip+X*s*.075,grip+X*s*.089,.025,CHROME,16,.018)
		switches.box(b+Vector3(-.013*s,.024,.03),Vector3(.032,.018,.014),RED if s>0. else ALLOY)
		switches.box(b+Vector3(-.017*s,-.009,.045),Vector3(.017,.014,.008),AMBER)
		for j in range(8):
			var at:=b+X*s*(.022+j*.016)
			handle.torus(at,X,.022,.002,DARK,11,5)
		var lever:=grip+Vector3(.071*s,-.016,-.067)
		chains(bar,[b-Z*.027,b+Vector3(.042*s,-.011,-.092),lever],.008,ALLOY)
		Form.ellipsoid(bar,lever,Vector3.ONE*.015,CHROME)
		if tour:
			chains(handle,[grip+X*s*.079,lever+X*.036*s-Z*.055,b-Z*.136,b-X*s*.02-Z*.027],.019,CHARCOAL)
		var glass_at:=Vector3((half+.069)*s,.182 if sport else .216,-.111 if not sport else -.213)
		var shape:=Vector3(.102,.058,.025) if sport else (Vector3(.067,.067,.023) if classic else Vector3(.094,.061,.026))
		var yaw:=Basis(Y,-s*.425)*Basis(X,-.246)
		chains(bar,[b-Z*.013,b+Vector3(.109*s,.115,-.248 if sport else -.161),glass_at-yaw.z*.021],.009,DARK if sport else CHROME)
		Form.ellipsoid(handle,glass_at,shape,CHARCOAL,yaw)
		Form.ellipsoid(mirror,glass_at+yaw.z*.014,shape*Vector3(.927,.908,.792),Color("#9ba8ad"),yaw)
		var pad:=MeshInstance3D.new()
		pad.name="Left lens" if s<0. else "Right lens"
		var card:=QuadMesh.new()
		card.size=Vector2(shape.x*1.879,shape.y*1.851)
		pad.mesh=card
		pad.transform=Transform3D(yaw,glass_at+yaw.z*(shape.z*1.433+.006))
		pad.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var surface:=ShaderMaterial.new()
		surface.shader=preload("res://src/v1/bike_mirror.gdshader")
		surface.set_shader_parameter("side",s)
		surface.set_shader_parameter("circle",classic)
		pad.material_override=surface
		pad.visible=false
		steering.add_child(pad)
		mirrors.append(pad)
		var fork_head:=X*s*(tyre+.044)
		bar.cylinder(fork_head-Y*.081,fork_head,.03,DARK,14)
		bar.cylinder(fork_head,fork_head+Y*.018,.027,Color("#ce913e") if sport else CHROME,6)
		bar.cylinder(fork_head+Y*.017,fork_head+Y*.024,.012,DARK,6)
		handle.cylinder(fork_head-Y*.023,-Y*.013,.026,CHARCOAL,10)
	bar.bake(steering,"Clamp and levers",Kit.solid(.257,.456))
	handle.bake(steering,"Grips",Kit.solid(.653))
	switches.bake(steering,"Switchgear",Kit.solid(.33,.012,true),false)
	mirror.bake(steering,"Mirrors",Hatch.finish(Color("#8899a9"),.982,true),false)
	pupil.position=Vector3(0,.106,-.126)
	pupil.basis=Basis(X,-.702 if not sport else -.779)
	steering.add_child(pupil)
	var panel:=Kit.new()
	var screen:=Kit.new()
	if not classic:
		panel.box(Vector3.ZERO,Vector3(.239,.128,.038),CHARCOAL)
		screen.box(Z*.02,Vector3(.217,.107,.01),Color("#101927"))
	var at:=Vector3(-.055,0,.022)
	if classic:
		panel.cylinder(Vector3(.064,0,-.041),Vector3(.064,0,.024),.061,CHROME,25)
		screen.cylinder(Vector3(.064,0,.022),Vector3(.064,0,.026),.054,Color("#231e20"),23)
	panel.cylinder(at-Z*.064,at+Z*.004,.054,CHROME if classic else DARK,25)
	screen.cylinder(at+Z*.004,at+Z*.008,.049,Color("#131a29"),32)
	var tick:=Kit.new()
	for i in range(27):
		var f:=Y.rotated(Z,2.283-i*4.58/26.)
		var t:=at+Z*.01
		screen.beam(t+f*.046,t+f*(.035 if i%2==0 else .04),.002,.002,(RED if i>22 else IVORY),Z)
	pupil.add_child(needle)
	needle.position=at+Z*.014
	tick.cylinder(-Y*.009,Y*.038,.0021,RED,6,.001)
	tick.cylinder(Vector3.ZERO,Z*.003,.005,ALLOY,10)
	tick.bake(needle,"Tach pointer",Kit.solid(.46,.18,true),false)
	panel.bake(pupil,"Instruments",Kit.solid(.362,.231))
	screen.bake(pupil,"Display",Kit.solid(.416,.024,true),false)
	label(pupil,"r/min",at+Z*.012-Y*.023,.006,IVORY)
	var digits:=Vector3(.057,.009,.032)
	speed_text=label(pupil,"0",digits,.033,IVORY)
	gear_text=label(pupil,"1",digits+Vector3(-.026,-.035,0),.013,Color("#6ee6ba"))
	label(pupil,"km/h",digits+Vector3(.013,-.035,0),.008,IVORY)

func move(dt:float) -> void:
	var points:=Vector3.ZERO
	var normal:=Vector3.ZERO
	var count:=0
	for i in range(2):
		var w:=bike.wheels[i]
		var axle:=calipers[i]
		axle.transform=Transform3D(Basis(Y,-bike.bar_angle if i==0 else 0.),Vector3(0,bike.spec.cg_height-w.length,w.arm.z))
		hubs[i].basis=Basis(X,w.spin)
		if w.touching:
			count+=1
			points+=w.contact
			normal+=w.surface_normal
	steering.basis=Basis(Y,-bike.bar_angle)
	moving_fork.transform=calipers[0].transform
	for i in range(2):
		var s:float=-1. if i==0 else 1.
		var foot:=moving_fork.transform*Vector3(s*(tyre+.044),.181,.181*tan(bike.fork_rake))
		var head:=steering.transform*Vector3(s*(tyre+.044),-.045,-.045*tan(bike.fork_rake))
		Form.strut(sliders[i],foot,head)
		var peg:=calipers[1].position+X*s*(tyre+.049)
		Form.strut(arms[i],frame_pin(s),peg)
		if not mono:Form.strut(springs[i],shock_pin(s),peg)
		Form.strut(drive_rows[i],sprocket+Y*(.057*s),calipers[1].position+X*sprocket.x+Y*(.106*s))
		grips[i]=steering.transform*bar_ends[i]
	if mono:
		var base:=frame_pin(.0).lerp(calipers[1].position,.242)
		var side:=X*(tyre+.047)
		Form.strut(bridge,base-side,base+side,Vector3.UP)
		Form.strut(springs[0],monoshock_top(),base)
	rider.visible=show_rider
	if show_rider:rider.pose(grips,dt,bike.freeze)
	night_piece.visible=lamps_on
	brake_piece.visible=bike.front_pressure>.061 or bike.rear_pressure>.040
	var kmh:=roundi(bike.speed*3.6)
	var slot:=bike.gear*bike.direction
	if kmh!=last_digit:
		speed_text.text=str(kmh)
		last_digit=kmh
	if slot!=last_gear:
		gear_text.text="R" if slot<0 else str(slot)
		last_gear=slot
	needle.rotation.z=2.283-clampf(bike.rpm/bike.spec.redline,0.,1.)*4.58
	shade.visible=bike.freeze or count>0
	if bike.freeze:shade.transform=Transform3D(Basis.IDENTITY,Y*.019)
	elif count>0:
		var n:=normal.normalized()
		var f:=-bike.global_basis.z.slide(n).normalized()
		if f.length_squared()>.49:
			var p:=bike.global_position
			shade.global_transform=Transform3D(Basis(f.cross(n),n,-f),p-n*((p-points/count).dot(n)-.024))

func update_glass(dt:float) -> void:
	var active:=first_person and not bike.freeze and DisplayServer.get_name()!="headless"
	for surface in mirrors:surface.visible=active
	if not active:
		mirror_time=0.
		return
	if not feed:
		feed=SubViewport.new()
		feed.name="Rear view"
		feed.size=Vector2i(352,116)
		feed.render_target_update_mode=SubViewport.UPDATE_DISABLED
		feed.render_target_clear_mode=SubViewport.CLEAR_MODE_ALWAYS
		feed.world_3d=get_viewport().world_3d
		feed.positional_shadow_atlas_size=0
		add_child(feed)
		rear_camera=Camera3D.new()
		feed.add_child(rear_camera)
		rear_camera.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
		rear_camera.near=.192
		rear_camera.far=185.
		rear_camera.fov=43.
		rear_camera.current=true
		for surface in mirrors:surface.material_override.set_shader_parameter("feed",feed.get_texture())
	mirror_time-=dt
	if mirror_time>0.:return
	mirror_time=1./[8.,15.,24.][quality]
	var pose:=bike.get_global_transform_interpolated()
	rear_camera.global_position=pose*Vector3(0,grip_y+.181-bike.spec.cg_height,bike.spec.dimensions.w+.081)
	rear_camera.look_at(rear_camera.global_position+pose.basis.z-Y*.099,pose.basis.y)
	feed.render_target_update_mode=SubViewport.UPDATE_ONCE
	mirror_frames+=1

func _process(dt:float) -> void:
	move(dt)
	update_glass(dt)
