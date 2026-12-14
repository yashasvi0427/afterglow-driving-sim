extends Node3D
## Hand-authored parametric bodywork. All panels, glass, wheels and trim
## are made in Godot, in the chassis reference frame.
const Kit = preload("res://src/presentation/mesh_kit.gd")
const Car = preload("res://src/vehicle/car.gd")
const Finish = preload("res://src/presentation/paint.gdshader")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const BLACK := Color("#111723")
const TYRE := Color("#20202a")
const CHROME := Color("#c9cfca")
const SATIN := Color("#71808a")
const DEEP := Color("#080e1a")
const IVORY := Color("#fff0ca")
const RED := Color("#cc1723")
const STRIP := Color("#ff4432")
const AMBER := Color("#ffa040")
var car: Car
var cab := false
var shade: MeshInstance3D
var hubs: Array[Node3D] = []
var body := Kit.new()
var trim := Kit.new()
var glass := Kit.new()
var lamps := Kit.new()
var stop := Kit.new()
var roof := Kit.new()
var polished := Kit.new()
var brake_piece: MeshInstance3D
var reverse_piece: MeshInstance3D
var night_piece: MeshInstance3D
var plate_mat: StandardMaterial3D
var lamps_on := true
var wheels_only := false

# z, body half-width, shoulder height, upper skin height.
const BODY := [
	[-1.837, .595,.07,.179],[-1.807,.692,.081,.192],[-1.747,.766,.116,.209],
	[-1.625,.826,.167,.242],[-1.388,.864,.205,.274],[-1.1,.874,.227,.294],
	[-.75,.867,.247,.316],[-.3,.862,.267,.33],[.48,.858,.293,.353],
	[1.0,.879,.309,.37],[1.348,.888,.316,.385],[1.676,.875,.306,.398],
	[1.897,.85,.293,.383],[2.017,.806,.246,.338],[2.067,.744,.208,.298],
	[2.09,.639,.166,.26]
]
# z, base half-width, base height, roof half-width, roof edge, crown
const GREENHOUSE := [
	[-1.128,.725,.28,.714,.292,.3],[-1.05,.784,.282,.703,.374,.388],
	[-.85,.792,.286,.684,.538,.57],[-.465,.78,.300,.647,.818,.858],
	[-.315,.779,.304,.638,.883,.924],[-.16,.776,.308,.636,.918,.965],
	[.26,.775,.32,.646,.936,.982],[.88,.775,.345,.655,.935,.978],
	[1.38,.763,.378,.66,.904,.944],[1.56,.753,.395,.658,.874,.913],
	[1.655,.74,.4,.664,.816,.85],[1.874,.725,.396,.682,.51,.529],
	[1.942,.665,.37,.635,.391,.399]
]

static func finish(tone: Color, shininess: float = .68, window := false) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = Finish
	mat.set_shader_parameter("pigment",tone)
	mat.set_shader_parameter("coat",shininess)
	mat.set_shader_parameter("window",window)
	return mat

func attach(chassis: Car, taxi := false) -> void:
	car = chassis
	cab = taxi
	name = "Kiran"
	car.add_child(self)
	shell()
	cabin()
	rear()
	nose()
	body.bake(self,"Pressed panels",finish(Color("#151923") if cab else Color("#047988"),.85))
	glass.bake(self,"Solar glass",finish(Color("#122839"),.96,true))
	roof.bake(self,"Floating roof",finish(Color("#ffad13") if cab else Color("#121c28"),.94))
	trim.bake(self,"Graphite cladding",Kit.solid(.69))
	polished.bake(self,"Brightwork",Kit.solid(.26,.46))
	lamps.bake(self,"Light guides",Kit.solid(.28,.06,true),false)
	brake_piece = stop.bake(self,"Stop LEDs",Kit.solid(.2,.0,true),false)
	brake_piece.visible = false
	var rim := wheel_geometry()
	for i in range(4):
		var pivot := Node3D.new()
		pivot.name = ["FrontLeft","FrontRight","RearLeft","RearRight"][i]
		add_child(pivot)
		var rim_instance := MeshInstance3D.new()
		rim_instance.mesh = rim
		pivot.add_child(rim_instance)
		hubs.append(pivot)
	shade = MeshInstance3D.new()
	shade.name = "Ambient contact"
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(2.74,5.14)
	shade.mesh = mesh
	var shader := ShaderMaterial.new()
	shader.shader = preload("res://src/presentation/blob.gdshader")
	shade.material_override = shader
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shade)
	if cab:
		# At 45 metres a wheel is about ten pixels wide in the default view.
		# Preserve the tyre centres, roof, lamps and body silhouette at distance.
		for child in find_children("*","MeshInstance3D",true,false):
			if child!=shade:
				child.visibility_range_end=45.
				child.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_proxy()
	update_pose()

func _process(_dt: float) -> void:
	update_pose()

func update_pose() -> void:
	for i in range(hubs.size()):
		var w := car.wheels[i]
		var hub := hubs[i]
		hub.position = w.arm-Y*w.length
		hub.basis = Basis(Y,w.steer) * Basis(X,w.spin) * Basis(Y,PI if i%2==0 else 0.0)
	var grounded := 0
	var ground := Vector3.ZERO
	var centre := Vector3.ZERO
	for w in car.wheels:
		if w.touching:
			ground += w.surface_normal
			centre += w.contact
			grounded += 1
	if grounded >= 3:
		var n := ground.normalized()
		var f := -car.global_basis.z.slide(n).normalized()
		var p := car.global_position
		shade.global_transform = Transform3D(Basis(f.cross(n),n,-f),p-n*((p-centre/grounded).dot(n)-.023)-f*.13)
		shade.visible = true
	else:
		shade.visible = car.freeze
		shade.position = Vector3(0,-car.spec.cg_height+.014,.13)
	brake_piece.visible = car.brake > .08 or car.handbrake > .08
	reverse_piece.visible = car.direction < 0
	night_piece.visible = lamps_on

func section(z:float, table:Array) -> Array:
	var i := 1
	while i < table.size()-1 and table[i][0] < z:
		i += 1
	var a: Array = table[i-1]
	var b: Array = table[i]
	var t := clampf((z-a[0])/(b[0]-a[0]),0,1)
	var out := [z]
	for j in range(1,a.size()):
		out.append(lerpf(a[j],b[j],t))
	return out

func contour(z:float, side:float) -> PackedVector3Array:
	var p := section(z,BODY)
	var width: float = p[1]
	var shoulder:float = p[2]
	var height:float = p[3]
	var dz := minf(absf(z+1.075),absf(z-1.355))
	var wing := 1.0-smoothstep(.28,.50,dz)
	var arch := -.352
	if dz<.369:
		arch = -.202 + .369 * sqrt(maxf(0.0, 1.0 - pow(dz/.369,2)))
	var fx := width+.015*wing
	return PackedVector3Array([
		Vector3(0.0,height,z), Vector3(.46*width*side,height-.009,z),
		Vector3(.77*width*side,height-.021,z), Vector3(.9*width*side,height-.036,z),
		Vector3(.971*fx*side,lerpf(shoulder,height,.27),z),
		Vector3(fx*side,shoulder,z),
		Vector3((fx-.004)*side,lerpf(shoulder,arch,.21),z),
		Vector3((fx-.012)*side,lerpf(shoulder,arch,.31),z),
		Vector3((width-.022+wing*.032)*side,lerpf(shoulder,arch,.83),z),
		Vector3((width-.044+wing*.06)*side,arch,z)
	])

func loft(kit:Kit,rows:Array, shade:Color, outside:Vector3, centre_flat:=false) -> void:
	# Normals are shared analytically across adjoining ribbon faces.
	var grid := []
	for i in range(rows.size()):
		var ns := PackedVector3Array()
		for j in range(rows[i].size()):
			var du: Vector3 = rows[i][mini(rows[i].size()-1,j+1)]-rows[i][maxi(0,j-1)]
			var dv: Vector3 = rows[mini(rows.size()-1,i+1)][j]-rows[maxi(0,i-1)][j]
			var n := dv.cross(du).normalized()
			if n.dot(outside)<0: n = -n
			if centre_flat and j==0: n = Vector3(0,n.y,n.z).normalized()
			ns.append(n)
		grid.append(ns)
	for i in range(rows.size()-1):
		for j in range(rows[i].size()-1):
			kit.smooth_patch(rows[i][j],rows[i][j+1],rows[i+1][j+1],rows[i+1][j],grid[i][j],grid[i][j+1],grid[i+1][j+1],grid[i+1][j],shade)

func shell() -> void:
	var zs := []
	for col in BODY: zs.append(col[0])
	for axle in [-1.075,1.355]:
		for i in range(23):
			zs.append(axle - cos(PI*i/22.0)*.3688)
		zs.append(axle-.37)
		zs.append(axle+.37)
	zs.sort()
	for side in [-1.0,1.0]:
		var rows := []
		for z in zs:
			rows.append(contour(z,side))
		loft(body,rows,Color.WHITE,Vector3(side,1,0),true)
		for i in range(rows.size()-1):
			var a:Vector3 = rows[i][-1]
			var b:Vector3 = rows[i+1][-1]
			var na: Vector3 = X*side
			var t0 := a + .005*na
			var t1 := b + .005*na
			var lift := Y*.025
			trim.patch(t0,t1,t1+lift,t0+lift,BLACK,na)
			trim.patch(t0,t1,t1-na*.265,t0-na*.265,DEEP,-Y)
		for axle in [-1.075,1.355]:
			var last := Vector3.ZERO
			for j in range(31):
				var t := PI*j/30.0
				var v := Vector3(side*(.892-.013*absf(cos(t))),-.205+.375*sin(t),axle-.376*cos(t))
				if j>0:
					trim.cylinder(last,v,.018,BLACK,7,-1,false)
				last = v
			trim.cylinder(Vector3(side*.615,-.20,axle),Vector3(side*.64,-.20,axle),.365,DEEP,24)
		trim.box(Vector3(side*.831,-.335,.14),Vector3(.058,.076,1.70),BLACK)
		polished.box(Vector3(side*.863,-.33,.14),Vector3(.008,.014,1.62),SATIN)
		for seam in [-.630,.312,1.182]:
			var last := Vector3.ZERO
			for j in range(3,10):
				var z:float = seam + .032*sin(PI*(j-3)/6.0)
				var panel := contour(z,side)
				var next:Vector3 = panel[j]+X*side*.003
				if j>3: trim.cylinder(last,next,.004,BLACK,6,-1,false)
				last = next
		for z in [.118,.958]:
			var h: float = .227 + .033*z
			var back := Vector3(side*(.864+.019*z),h,z)
			trim.box(back,Vector3(.023,.047,.174),BLACK)
			polished.box(back+X*side*.013+Y*.007,Vector3(.023,.019,.138),CHROME)
		var mirror := Vector3(side*.995,.422,-.65)
		trim.beam(Vector3(side*.777,.335,-.60),mirror,.052,.052,BLACK)
		trim.cylinder(mirror-X*side*.096,mirror+X*side*.095,.068,BLACK,10,.062)
		trim.cylinder(mirror+X*side*.095,mirror+X*side*.121,.061,BLACK,10,.034)
		body.box(mirror-Y*.04,Vector3(.19,.047,.135),Color.WHITE,Basis(Y,side*.23))
		polished.box(mirror+Z*.069,Vector3(.164,.068,.012),CHROME,Basis(Y,side*.23))
		lamps.box(mirror-Z*.065,Vector3(.144,.013,.02),IVORY,Basis(Y,side*.23))
	trim.box(Vector3(0,-.328,.135),Vector3(1.43,.095,3.572),DEEP)
	for end in [0,-1]:
		var z:float = BODY[end][0]
		for side in [-1,1]:
			var row := contour(z,side)
			for i in range(row.size()-1):
				body.tri(row[i],row[i+1],Vector3(0,-.354,z),Color.WHITE,signf(z)*Z)

func cabin() -> void:
	for side in [-1.0,1.0]:
		var windshield := []
		var top := []
		var hatch := []
		for a in GREENHOUSE:
			var z: float = a[0]
			var row := PackedVector3Array()
			for f in [0.0,.45,.82,.94,1.0]:
				row.append(Vector3(side*a[3]*f,lerpf(a[5],a[4],pow(f,3)),z))
			if z <= -.315: windshield.append(row)
			if z >= -.315 and z <= 1.56: top.append(row)
			if z >= 1.56: hatch.append(row)
		loft(glass,windshield,Color.WHITE,Vector3(side*.25,.5,-1.0),true)
		loft(roof,top,Color.WHITE,Vector3(side*.25,1.0,0),true)
		loft(glass,hatch,Color.WHITE,Vector3(side*.25,.52,1.0),true)
		for i in range(GREENHOUSE.size()-1):
			var a: Array = GREENHOUSE[i]
			var b: Array = GREENHOUSE[i+1]
			var s := Vector3(side*a[1],a[2],a[0])
			var t := Vector3(side*b[1],b[2],b[0])
			var u := Vector3(side*b[3],b[4],b[0])
			var v := Vector3(side*a[3],a[4],a[0])
			var na := Vector3(side,0.24,0.0).normalized()
			var vis := glass if i>0 and i<8 else body
			vis.patch(s,t,u,v,Color.WHITE,na)
			var belt1 := section(a[0],BODY)
			var belt2 := section(b[0],BODY)
			body.patch(s,t,Vector3(side*belt2[1]*.96,belt2[2],b[0]),Vector3(side*belt1[1]*.96,belt1[2],a[0]),Color.WHITE,Vector3(side,.72,0).normalized())
			trim.cylinder(s,t,.022,DEEP,8,-1,false)
			polished.cylinder(s+X*side*.019,t+X*side*.019,.007,SATIN,6,-1,false)
			var pillar := body if i<4 or i>=8 else roof
			pillar.cylinder(u,v,.035, Color.WHITE,10,-1,false)
		for z in [.295,1.117]:
			var a := section(z,GREENHOUSE)
			var b := section(z-.025,GREENHOUSE)
			var s := Vector3(side*(a[1]+.006),a[2],z)
			var t := Vector3(side*(b[3]+.01),b[4],z-.025)
			var strut := .091 if z<1.0 else .078
			var dark := trim if z<1.2 else body
			dark.beam(s,t,strut,.038,BLACK if z<1.2 else Color.WHITE,X)
		trim.cylinder(Vector3(side*.765,.38,1.378),Vector3(side*.662,.906,1.378),.016,BLACK,7)
		polished.cylinder(Vector3(side*.788,.36,1.281), Vector3(side*.779,.38,1.38),.008,CHROME,6)
		for j in range(3):
			var p := Vector3(side*(.711-.009*j),.62+.036*j,1.532)
			trim.beam(p,p+Vector3(0,.016,.086),.009,.011,BLACK,X)
		for z in [-1.105,-1.076]:
			trim.beam(Vector3(0,.333,z),Vector3(side*.69,.313,z),.019,.012,BLACK)
	# Spoiler, high-mounted stop light, aerial and rear defogger wires.
	roof.box(Vector3(0,.894,1.599),Vector3(1.343,.058,.31),Color.WHITE,Basis(X,.081))
	trim.box(Vector3(0,.857,1.723),Vector3(1.334,.031,.062),DEEP)
	trim.box(Vector3(0,.850,1.759),Vector3(.644,.033,.021),RED)
	stop.box(Vector3(0,.854,1.774),Vector3(.593,.018,.016),STRIP)
	trim.beam(Vector3(0,.947,1.036),Vector3(0,1.048,1.2),.054,.049,BLACK)
	trim.cylinder(Vector3(0,1.04,1.2),Vector3(0,1.121,1.29),.014,BLACK,7,.004)
	for i in range(8):
		var z := 1.71 + i*.022
		var sec := section(z,GREENHOUSE)
		for side in [-1.0,1.0]:
			var start := Vector3(0,sec[5]+.003,z+.006)
			for f in [.45,.82,.93]:
				var end := Vector3(side*sec[3]*f,lerpf(sec[5],sec[4],pow(f,3.0))+.003,z+.006)
				trim.beam(start,end,.0029,.0022,Color("#27333b"),Y)
				start = end
	trim.cylinder(Vector3(0,.44,1.937),Vector3(0,.44,1.989),.034,BLACK)
	trim.beam(Vector3(0,.45,1.978),Vector3(.447,.474,1.955),.019,.02,BLACK)
	trim.beam(Vector3(.16,.476,1.966),Vector3(.612,.51,1.894),.025,.013,DEEP)
	if cab:
		trim.box(Vector3(0,1.04,.25),Vector3(.57,.162,.25),BLACK)
		lamps.box(Vector3(0,1.055,.25),Vector3(.534,.107,.26),AMBER)
		text_badge("T A X I",Vector3(0,1.05,.39),.086,BLACK)
		text_badge("T A X I",Vector3(0,1.05,.11),.086,BLACK,true)

func text_badge(words: String, at:Vector3, height:float, tone:Color, front:=false) -> void:
	var label := Label3D.new()
	label.text = words
	label.font_size = 72
	label.outline_size = 0
	label.pixel_size = height/51.0
	label.modulate = tone
	label.position = at
	label.no_depth_test = false
	label.shaded = false
	label.visibility_range_end=36.
	label.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	label.double_sided = false
	if front: label.rotation.y = PI
	add_child(label)

func licence(back:bool) -> void:
	var n := Z if back else -Z
	var p := Vector3(0,-.081,2.10) if back else Vector3(0,-.155,-1.85)
	trim.box(p,Vector3(.557,.149,.017),DEEP)
	var fill := AMBER if cab else Color("#ebe8d9")
	lamps.box(p+n*.011,Vector3(.518,.122,.011),fill)
	lamps.box(p+n*.018-Vector3(.237*n.z,0,0),Vector3(.039,.12,.001),Color("#274978"))
	text_badge("MH 01 SV 1186" if cab else "MH 01 AG 0427",p+n*.021 + X*.019*n.z,.043,BLACK,not back)
	for side in [-1.0,1.0]:
		polished.cylinder(p+X*side*.259,p+X*side*.259+n*.021,.007,SATIN,6)

func rear() -> void:
	# Recessed graphite tail panel with folded light pipes, hatch reveal and diffuser.
	trim.box(Vector3(0,.204,2.086),Vector3(1.434,.127,.042),DEEP)
	polished.box(Vector3(0,.134,2.098),Vector3(1.181,.009,.017),SATIN)
	trim.box(Vector3(0,.047,2.092),Vector3(.474,.033,.023),BLACK)
	trim.box(Vector3(0,-.25,2.069),Vector3(1.415,.168,.077),BLACK)
	trim.box(Vector3(0,-.314,2.101),Vector3(1.29,.082,.076),DEEP)
	polished.box(Vector3(0,-.283,2.14),Vector3(.808,.028,.027),SATIN)
	trim.box(Vector3(0,-.35,1.979),Vector3(1.284,.043,.23),BLACK)
	for j in range(-3,4):
		trim.box(Vector3(j*.098,-.327,2.086),Vector3(.021,.072,.113),TYRE)
	var rev := Kit.new()
	for side in [-1.0,1.0]:
		var p := Vector3(side*.521,.219,2.115)
		trim.box(p,Vector3(.434,.126,.024),Color("#491728"))
		var path := PackedVector3Array([Vector3(.257*side,.246,2.132),Vector3(.611*side,.246,2.132),Vector3(.712*side,.265,2.129),Vector3(.748*side,.257,2.1),Vector3(.820*side,.265,2.004),Vector3(.86*side,.289,1.82)])
		for i in range(path.size()-1):
			lamps.beam(path[i],path[i+1],.021,.028,Color("#ff3829"))
			stop.beam(path[i]+Z*.011,path[i+1]+Z*.011,.025,.037,Color("#ff8063"))
		lamps.beam(Vector3(.628*side,.246,2.134),Vector3(.581*side,.189,2.134),.014,.023,STRIP,Z)
		lamps.box(Vector3(.508*side,.183,2.134),Vector3(.16,.019,.011),RED)
		for j in range(4):
			stop.box(Vector3((.315+.068*j)*side,.213,2.139),Vector3(.049,.023,.008),STRIP)
		trim.box(Vector3(.671*side,.196,2.13),Vector3(.086,.024,.009),Color("#9b8e80"))
		rev.box(Vector3(.671*side,.196,2.139),Vector3(.083,.022,.009),IVORY)
		trim.box(Vector3(.68*side,-.201,2.109),Vector3(.102,.110,.036),DEEP)
		lamps.box(Vector3(.683*side,-.188,2.131),Vector3(.071,.025,.012),RED)
		trim.beam(Vector3(side*.699,-.139,2.072),Vector3(side*.681,.12,2.079),.008,.010,BLACK,Z)
		polished.cylinder(Vector3(.515*side,-.318,2.085),Vector3(.515*side,-.318,2.163),.044,SATIN,20)
		trim.cylinder(Vector3(.515*side,-.318,2.164),Vector3(.515*side,-.318,2.169),.034,DEEP,20)
		# Original interlocked chevron crest.
		polished.beam(Vector3(0,.178,2.126),Vector3(side*.079,.246,2.126),.012,.016,CHROME,Z)
		polished.beam(Vector3(side*.079,.246,2.126),Vector3(0,.223,2.126),.009,.014,CHROME,Z)
	reverse_piece = rev.bake(self,"Reverse lamps",Kit.solid(.24,0,true),false)
	text_badge("K I R A N", Vector3(-.453,.035,2.105),.028,CHROME)
	text_badge("1.3 S", Vector3(.553,.035,2.105),.026,CHROME)
	licence(true)

func nose() -> void:
	var lights := Kit.new()
	trim.box(Vector3(0,.042,-1.835),Vector3(1.225,.118,.031),DEEP)
	trim.box(Vector3(0,-.189,-1.819),Vector3(1.075,.2,.051),BLACK)
	for i in range(5):
		trim.box(Vector3(0,-.263+i*.037,-1.85),Vector3(.953,.016,.018),TYRE)
	for s in [-1.0,1.0]:
		trim.box(Vector3(s*.568,.072,-1.78),Vector3(.429,.133,.106),DEEP,Basis(Y,-s*.22))
		lights.beam(Vector3(.376*s,.105,-1.875),Vector3(.732*s,.111,-1.829),.025,.021,IVORY,Z)
		for j in range(2):
			var p := Vector3(s*(.509+j*.129),.031,-1.855+j*.026)
			polished.cylinder(p,p-Z*.02,.055,SATIN,14)
			lights.cylinder(p-Z*.022,p-Z*.029,.04,IVORY,14)
		trim.box(Vector3(.651*s,-.201,-1.828),Vector3(.157,.127,.033),DEEP)
		lights.box(Vector3(.65*s,-.188,-1.848),Vector3(.122,.028,.014),IVORY)
		polished.beam(Vector3(0,.013,-1.872),Vector3(s*.078,.082,-1.872),.012,.016,CHROME,Z)
		polished.beam(Vector3(s*.078,.082,-1.872),Vector3(0,.065,-1.872),.009,.014,CHROME,Z)
		# Tapered shut lines and rolled creases on either side of the bonnet.
		for j in range(5):
			var a:float=BODY[j][0]
			var b:float=BODY[j+1][0]
			var p0:Vector3=contour(a,s)[2]+Y*.001
			var p1:Vector3=contour(b,s)[2]+Y*.001
			trim.beam(p0,p1,.004,.003,BLACK)
			var lower:Vector3=p0-X*s*.048
			var upper:Vector3=p1-X*s*.048
			var peak:Vector3=Y*.016+X*s*.023
			body.patch(lower,upper,upper+peak,lower+peak,Color.WHITE,(Y-.69*s*X).normalized())
			body.patch(lower+peak,upper+peak,p1,p0,Color.WHITE,(Y+.54*s*X).normalized())
	trim.box(Vector3(0,-.338,-1.775),Vector3(1.456,.052,.182),BLACK)
	night_piece = lights.bake(self,"Running lights",Kit.solid(.34,.0,true),false)
	licence(false)

func wheel_geometry() -> ArrayMesh:
	var wheel := Kit.new()
	# Lathed tyre profile, separate tread ribs, barrel, rotor, two-tone split spokes.
	var profile := [[-.094,.214],[-.1,.263],[-.088,.294],[-.072,.304],[-.061,.307],[-.035,.307],[-.03,.302],[-.022,.307],[.022,.307],[.03,.302],[.035,.307],[.061,.307],[.072,.304],[.087,.294],[.1,.262],[.098,.238],[.094,.214]]
	for i in range(48):
		var phi := i*TAU/48.0
		var radial := Vector3(0,sin(phi),cos(phi))
		for j in range(profile.size()-1):
			var q := Vector3(0,sin(phi+TAU/48.0),cos(phi+TAU/48.0))
			var a: Array = profile[j]
			var b: Array = profile[j+1]
			var na: Vector3 = (radial*(b[0]-a[0])-X*(b[1]-a[1])).normalized()
			var nb: Vector3 = (q*(b[0]-a[0])-X*(b[1]-a[1])).normalized()
			wheel.smooth_patch(X*a[0]+radial*a[1],X*b[0]+radial*b[1],X*b[0]+q*b[1],X*a[0]+q*a[1],na,na,nb,nb,TYRE if j%4!=1 else Color("#191923"))
	wheel.torus(X*.097,X,.278,.003,Color("#37333a"),40,5)
	wheel.cylinder(-X*.085,X*.067,.218,DEEP,36)
	wheel.cylinder(X*.066,X*.07,.166,SATIN,32)
	wheel.torus(X*.091,X,.202,.012,CHROME,40)
	wheel.torus(X*.077,X,.137,.004,Color("#494955"),32,4)
	for i in range(5):
		var ang := i*TAU/5
		var dir := Vector3(0,cos(ang),sin(ang))
		for s in [-1.0,1.0]:
			var d2 := dir.rotated(X,s*.214)
			wheel.beam(dir*.046+X*.097, d2*.196+X*.087,.023,.022,CHROME,X)
		wheel.beam(dir*.032+X*.088,dir*.199+X*.076,.051,.026,BLACK,X)
		wheel.cylinder(X*.109+dir*.037,X*.119+dir*.037,.009,SATIN,7)
	wheel.cylinder(X*.079,X*.108,.062,BLACK,20)
	wheel.cylinder(X*.108,X*.115,.027,CHROME,16)
	return wheel.build(Kit.solid(.51,.15))

func add_proxy() -> void:
	var kit:=Kit.new()
	kit.box(Vector3(0,-.028,.14),Vector3(1.714,.565,3.898),Color("#191d24"))
	for side:float in [-1.,1.]:
		var base:=Vector3(side*.83,.24,-1.14)
		var top:=Vector3(side*.661,.905,-.325)
		var rear:=Vector3(side*.667,.864,1.585)
		var end:=Vector3(side*.831,.288,1.985)
		kit.patch(base,top,rear,end,Color("#1d3040"),X*side)
		kit.box(Vector3(side*.571,.113,-1.826),Vector3(.451,.076,.056),IVORY)
		kit.box(Vector3(side*.571,.125,2.102),Vector3(.482,.11,.046),RED)
		for axle:float in [-car.spec.front_arm,car.spec.rear_arm]:
			var at:=Vector3(side*.743,-.226,axle)
			kit.cylinder(at-X*.074*side,at+X*.146*side,.314,TYRE,10)
			kit.cylinder(at+X*.146*side,at+X*.152*side,.211,SATIN,8)
	kit.patch(Vector3(-.831,.24,-1.14),Vector3(-.661,.905,-.325),Vector3(.661,.905,-.325),Vector3(.831,.24,-1.14),Color("#3b4a59"),-Z)
	kit.patch(Vector3(-.831,.288,1.985),Vector3(-.667,.864,1.585),Vector3(.667,.864,1.585),Vector3(.831,.288,1.985),Color("#283544"),Z)
	kit.box(Vector3(0,.901,.655),Vector3(1.37,.129,1.985),AMBER)
	kit.box(Vector3(0,1.061,.25),Vector3(.577,.183,.27),AMBER)
	var shape:=kit.build(Kit.solid(.36,.1,false,true))
	var distant:=MeshInstance3D.new()
	distant.mesh=shape
	distant.visibility_range_begin=45.
	distant.visibility_range_end=333.
	add_child(distant)
	var shadow:=MeshInstance3D.new()
	shadow.mesh=shape
	shadow.visibility_range_end=45.
	shadow.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	add_child(shadow)
