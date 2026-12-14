extends "res://src/vehicle/hatch_art.gd"
## Section lofts are defined per body in fleet.json in a ground reference.
## This adapter converts stations to the physics frame, adds wheel wells,
## frames the greenhouse and builds each marque's own fascia and trim.
var model:Dictionary
var cab_shape:Dictionary
var code:String
var sidewall:=Color("#191a21")
var lamp_kit:=Kit.new()
var backup:=Kit.new()
var steel:=Kit.new()
var contrast:=Kit.new()
var paint_surface:ShaderMaterial
var body_width:float
var height:float
var fore:float
var aft:float
var cg:float
var sills:float
var radius:float
var crown:float
var old:=false
var sport:=false
var two:=false
var truck:=false
var tables:Array
var lacquer:=Color("#1a2736")
var nickel:=Color("#a9b0b0")

func prepare(record:Dictionary) -> void:
	model=record
	code=model.id
	cab_shape=model.canopy
	tables=model.stations
	sport=code in ["vayu","agni"]
	old=code in ["meher","tara"]
	truck=code=="sahyadri"
	two=sport or code=="tara"
	body_width=model.dimensions[0]*.5
	height=model.dimensions[1]
	fore=-model.dimensions[2]
	aft=model.dimensions[3]
	cg=model.physics.cg_height
	sills=model.clearance*.001
	radius=model.physics.wheel_radius
	crown=radius+(.091 if truck else (.066 if old else .051))

func attach(chassis:Car,taxi:=false) -> void:
	car=chassis
	cab=taxi
	car.add_child(self)
	name=model.id+"_body"
	lower_body()
	greenhouse()
	faces()
	extras()
	paint_surface=finish(Color(model.colours[0][1]),.903 if not old else .731)
	body.bake(self,"Pressed panels",paint_surface)
	glass.bake(self,"Solar glass",finish(Color("#162e43") if not old else Color("#26383e"),.96,true))
	roof.bake(self,"Obsidian roof",finish(Color("#10151c"),.94))
	trim.bake(self,"Intakes and shut lines",Kit.solid(.668,.02))
	polished.bake(self,"Brightwork",Kit.solid(.208,.554))
	steel.bake(self,"Cast aluminium",Kit.solid(.41,.305))
	contrast.bake(self,"Two tone",Kit.solid(.36,.148))
	lamps.bake(self,"Tail and side markers",Kit.solid(.18,.01,true),false)
	night_piece=lamp_kit.bake(self,"Projectors",Kit.solid(.192,.02,true),false)
	brake_piece=stop.bake(self,"Brake lights",Kit.solid(.19,.0,true),false)
	reverse_piece=backup.bake(self,"Reversing lights",Kit.solid(.2,.0,true),false)
	var alloy:=road_wheel()
	for i in range(4):
		var axis:=Node3D.new()
		axis.name=["FrontLeft","FrontRight","RearLeft","RearRight"][i]
		add_child(axis)
		var rim:=MeshInstance3D.new()
		rim.mesh=alloy
		axis.add_child(rim)
		hubs.append(axis)
	shade=MeshInstance3D.new()
	shade.name="Ambient contact"
	var floor_mesh:=PlaneMesh.new()
	floor_mesh.size=Vector2(2.*body_width+1.,aft-fore+1.11)
	shade.mesh=floor_mesh
	var ao:=ShaderMaterial.new()
	ao.shader=preload("res://src/presentation/blob.gdshader")
	shade.material_override=ao
	shade.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shade)
	update_pose()

func recolour(colour:Color) -> void:
	paint_surface.set_shader_parameter("pigment",colour)

func at_ground(x:float,y:float,z:float) -> Vector3:
	return Vector3(x,y-cg,z)

func wing(z:float) -> float:
	return minf(absf(z+car.spec.front_arm),absf(z-car.spec.rear_arm))

func wing_width(z:float) -> float:
	return float(section(z,tables)[1])*body_width

func strip(z:float,side:float) -> PackedVector3Array:
	var row:=section(z,tables)
	var half:float=row[1]*body_width
	var shoulder:float=row[2]
	var bonnet:float=row[3]
	var d:=wing(z)
	var base:=sills+.021
	if d<=crown:base=radius+sqrt(maxf(.0,crown*crown-d*d))
	base=minf(base,shoulder-.026)
	var flare:=smoothstep(.07,.28,crown+.064-d)
	var swell:=.012 if not truck else .025
	var edge:=half+swell*flare
	var over:=maxf(shoulder+.024,bonnet-.02)
	# The front wings clear the rotating tyre and inner lining even on the low V8.
	var rim_over:=radius+sqrt(maxf(0.,pow(crown+.016,2)-d*d))+.032 if d<crown+.016 else .0
	var upper_a:=maxf(lerpf(bonnet,over,.58)-.013,rim_over)
	if code=="agni":
		over=maxf(over,rim_over+.006)
		shoulder=maxf(shoulder,rim_over-.013)
	var inner:=bonnet-(.02 if old else .007)
	if sport:inner=maxf(inner,rim_over-.018)
	var border:=maxf(shoulder-.023,base+.006)
	var bevel:=.83 if old else .881
	var x0:=.51 if old else .556
	var seam:=.13 if truck else .059
	return PackedVector3Array([
		at_ground(0,bonnet,z),
		at_ground(half*x0*side,inner,z),
		at_ground(half*(bevel-.121)*side,upper_a,z),
		at_ground(half*bevel*side,over+(flare*.041 if sport else .0),z),
		at_ground(half*.968*side,lerpf(shoulder,over,.56),z),
		at_ground(edge*side,shoulder,z),
		at_ground((edge-.006)*side,border,z),
		at_ground((edge-.012)*side,lerpf(border,base,.262),z),
		at_ground((edge-(.014 if old else .036)+flare*.011)*side,lerpf(border,base,.719),z),
		at_ground((edge-.032+flare*.032)*side,lerpf(border,base,.91),z),
		at_ground((edge-seam*.39+flare*seam*.38)*side,base,z)
	])

func lower_body() -> void:
	var sample:Array[float]=[]
	for j in range(tables.size()-1):
		for k in range(4):
			sample.append(lerpf(tables[j][0],tables[j+1][0],k*.25))
	sample.append(aft)
	for axle:float in [-car.spec.front_arm,car.spec.rear_arm]:
		for j in range(37):
			sample.append(axle-cos(j*PI/36.)*crown*.99985)
		sample.append(axle+crown+.002)
		sample.append(axle-crown-.002)
	sample.sort()
	for side:float in [-1.,1.]:
		var n:=X*side
		var rows:=[]
		for z in sample:
			rows.append(strip(z,side))
		loft(body,rows,Color.WHITE,Vector3(side,.55,.0),true)
		for i in range(rows.size()-1):
			var a:Vector3=rows[i][-1]
			var b:Vector3=rows[i+1][-1]
			var p:=a+n*.004
			var q:=b+n*.004
			trim.patch(p,q,q-n*.283,p-n*.283,DEEP,-Y)
			var size:=.042 if truck else .018
			trim.patch(p,q,q+Y*size,p+Y*size,BLACK,n)
			if old:
				polished.beam(rows[i][6]+n*.004,rows[i+1][6]+n*.004,.011,.016,CHROME)
			if code=="agni" and a.z>.276 and a.z<.807:
				var t1:=smoothstep(.276,.742,a.z)
				var t2:=smoothstep(.276,.742,b.z)
				var left:Vector3=rows[i][7].lerp(rows[i][9],t1)+n*.03
				var right:Vector3=rows[i+1][7].lerp(rows[i+1][9],t2)+n*.03
				var cap_a:Vector3=rows[i][7].lerp(rows[i][6],t1)+n*.03
				var cap_b:Vector3=rows[i+1][7].lerp(rows[i+1][6],t2)+n*.03
				trim.patch(left,right,cap_b,cap_a,DEEP,n)
				body.beam(left+n*.008,right+n*.008,.032,.025,Color.WHITE)
				roof.beam(cap_a+n*.012,cap_b+n*.012,.024,.02,Color.WHITE)
		for axle:float in [-car.spec.front_arm,car.spec.rear_arm]:
			var last:=Vector3.ZERO
			for j in range(36):
				var a:=PI*j/35.
				var z:=axle-crown*cos(a)
				var p:=at_ground(side*(wing_width(z)+.017),radius+crown*sin(a),z)
				if j>0:
					if old:polished.cylinder(last,p,.011,CHROME,7,-1,false)
					elif truck:trim.cylinder(last,p,.041,BLACK,8,-1,false)
					else:body.cylinder(last,p,.013,Color.WHITE,8,-1,false)
				last=p
			var centre:=at_ground(side*(car.spec.track*.5-car.spec.tyre_half_width-.041),radius,axle)
			# Keep the liner behind the tyre and above the undertray.
			var lower:=sills+.017-radius
			for j in range(36):
				var a:=j*TAU/36.
				var b:=(j+1)*TAU/36.
				var depth:=crown-.012
				var start:=centre+Z*cos(a)*depth+Y*maxf(lower,sin(a)*depth)
				var end:=centre+Z*cos(b)*depth+Y*maxf(lower,sin(b)*depth)
				trim.tri(centre,start,end,DEEP,n)
				trim.patch(start,end,end-n*.062,start-n*.062,DEEP,(start+end)*.5-centre)
		var front_z:float=cab_shape.cowl+.198
		var tail_z:float=minf(cab_shape.pillar_c+.111,car.spec.rear_arm-.041)
		var joints:=[front_z,tail_z]
		if not two:joints.insert(1,cab_shape.pillar+.021)
		else:joints[1]=cab_shape.pillar+.227
		for end:float in joints:
			var previous:=Vector3.ZERO
			for k in range(4,11):
				var z:float=end-smoothstep(6.,10.,k)*(.142 if end>0. else -.061)
				var pt:Vector3=strip(z,side)[k]+n*.005
				if k>4:trim.cylinder(previous,pt,.0044,BLACK,7,-1,false)
				previous=pt
		for j in range(1,joints.size()):
			var z:float=joints[j]-.154
			var latch:Vector3=strip(z,side)[7]+Y*.058+n*.012
			trim.box(latch,Vector3(.022,.037,.188),BLACK)
			if old:polished.cylinder(latch-Z*.069+n*.022,latch+Z*.071+n*.022,.015,CHROME,10)
			else:polished.box(latch+Y*.006+n*.016,Vector3(.011,.018,.155),SATIN if sport else CHROME)
		var liner:=at_ground(side*(body_width-.023),sills+.035,(car.spec.rear_arm-car.spec.front_arm)*.5)
		trim.box(liner,Vector3(.064,.066,car.spec.wheel_base()-2.*crown),BLACK)
		if truck:
			steel.box(liner+n*.043,Vector3(.165,.064,1.98),SATIN)
			for i in range(21):trim.box(liner+n*.062+Z*(i-10)*.085+Y*.034,Vector3(.119,.013,.023),BLACK)
		if sport:contrast.box(liner+n*.045-Y*.008,Vector3(.022,.023,1.826),Color("#b22a18"))
		for end:float in [fore,aft]:
			var row:=strip(end,side)
			for j in range(row.size()-1):
				body.tri(row[j],row[j+1],at_ground(0,sills,end),Color.WHITE,Z*signf(end))
	trim.box(at_ground(0,sills+.043,(fore+aft)*.5),Vector3(body_width*1.48,.086,aft-fore-.33),DEEP)

func cabin_row(z:float) -> Array:
	var d:=cab_shape
	var u:float=inverse_lerp(d.cowl,d.deck,z)
	var low:float=lerpf(d.sill_f,d.sill_r,u)
	low=maxf(low,float(section(z,tables)[3])-.015)
	var f:=1.
	if z<d.roof_f:
		var v:float=inverse_lerp(d.cowl,d.roof_f,z)
		f=v+.128*sin(PI*v)
	elif z>d.roof_b:
		var v:float=inverse_lerp(d.deck,d.roof_b,z)
		f=v+.098*sin(PI*v)
	var w:float=body_width*d.roof_w
	var rise:=sin(inverse_lerp(d.cowl,d.deck,z)*PI)
	var top:=height-(.093 if old else .059)*(1.-rise)
	var high:=lerpf(low+.008,top,f)
	var spread:=minf(wing_width(z)*.943,body_width*(.856+.036*rise))
	return [spread,low,lerpf(spread-.026,w*(.95+.059*rise),f),high-.048*f,high,f]

func greenhouse() -> void:
	var d:=cab_shape
	var columns:Array[float]=[d.cowl,d.roof_f,d.pillar,d.pillar_c,d.roof_b,d.deck]
	if code=="agni":columns.append(.686)
	columns.sort()
	var samples:Array[float]=[]
	for i in range(columns.size()-1):
		if columns[i]==columns[i+1]:continue
		for j in range(6):
			samples.append(lerpf(columns[i],columns[i+1],j/6.))
	samples.append(d.deck)
	for side:float in [-1.,1.]:
		var n:=X*side
		var wind:=[]
		var canopy:=[]
		var hatch:=[]
		var last:Array=[]
		for z in samples:
			var a:=cabin_row(z)
			var top:=PackedVector3Array()
			for v:float in [0.,.34,.6,.765,.881,.957,1.]:
				top.append(at_ground(a[2]*side*v,lerpf(a[4],a[3],pow(v,3.2)),z))
			if z<=d.roof_f+.0001:wind.append(top)
			if z>=d.roof_f-.0001 and z<=d.roof_b+.0001:canopy.append(top)
			if z>=d.roof_b-.0001:hatch.append(top)
			var low:=at_ground(a[0]*side,a[1],z)
			var high:=top[-1]
			var edge:Vector3=strip(z,side)[4]
			if not last.is_empty():
				var shell_kit:=glass
				if z>d.pillar_c and not truck:
					shell_kit=body if code!="vayu" else roof
				if z<d.cowl+.084 or z>d.deck-.169:shell_kit=body
				var norm:Vector3=(n*.832+Y*.234+Z*(.228 if z>d.pillar_c else -.034)).normalized()
				shell_kit.patch(last[0],low,high,last[1],Color.WHITE,norm)
				body.patch(last[0],last[2],edge,low,Color.WHITE,(n+Y*.889).normalized())
				var rail:=body if old or truck or z<d.roof_f or z>d.roof_b else roof
				rail.cylinder(last[1],high,.027 if sport else .037,Color.WHITE,10,-1,false)
				trim.cylinder(last[0],low,.023,DEEP,8,-1,false)
				if old or truck or code=="aara":
					polished.cylinder(last[0]+n*.018,low+n*.018,.009,CHROME,8,-1,false)
				if old:
					polished.cylinder(last[1]+n*.021,high+n*.021,.014,CHROME,8,-1,false)
			last=[low,high,edge]
		loft(glass,wind,Color.WHITE,n*.34+Y*.68-Z,true)
		var roof_surface:=roof if truck or sport else body
		loft(roof_surface,canopy,Color.WHITE,n*.3+Y,true)
		loft(glass,hatch,Color.WHITE,n*.35+Y*.65+Z,true)
		for z:float in [d.pillar,d.pillar_c]:
			var row:=cabin_row(z)
			var a:=at_ground((row[0]+.009)*side,row[1],z)
			var b:=at_ground((row[2]+.009)*side,row[3],z-.029)
			if old:
				body.beam(a,b,.052,.052,Color.WHITE,X)
				polished.beam(a+n*.025,b+n*.025,.012,.014,CHROME,X)
			else:
				trim.beam(a,b,.098 if z==d.pillar else .079,.041,DEEP,X)
		var mirror_z:float=d.cowl+.376
		var r:=cabin_row(mirror_z)
		var start:=at_ground(r[0]*side,r[1],mirror_z)
		var mirror:=at_ground(side*(body_width+.105),r[1]+.132,mirror_z-.028)
		if old:
			polished.cylinder(start,mirror,.014,CHROME,12)
			polished.cylinder(mirror-Z*.052,mirror+Z*.031,.039,CHROME,24,.091)
			trim.cylinder(mirror+Z*.032,mirror+Z*.037,.084,BLACK,24)
			steel.cylinder(mirror+Z*.038,mirror+Z*.04,.076,Color("#b3cee0"),24)
		else:
			trim.beam(start,mirror,.057,.066,BLACK)
			var breadth:=.133 if truck else .115
			var width:=.093 if truck else .064
			trim.cylinder(mirror-n*breadth,mirror+n*breadth,width,BLACK,16,width*.875)
			body.box(mirror+Y*.023,Vector3(breadth*1.92,width*.89,width*1.6),Color.WHITE,Basis(Y,side*.197))
			steel.box(mirror+Z*width,Vector3(.17,.08,.011),Color("#a5bccd"),Basis(Y,side*.211))
			lamps.box(mirror-Z*(width+.005),Vector3(.161,.009,.012),Color("#ffd798"))
		trim.cylinder(at_ground(0,section(d.cowl,tables)[3]+.034,d.cowl+.014),at_ground(.681*side,section(d.cowl,tables)[3]+.027,d.cowl+.073),.009,BLACK,6)
		if truck:
			var start_rail:=at_ground(side*.637,height+.046,d.roof_f+.137)
			var end_rail:=at_ground(side*.637,height+.042,d.roof_b-.112)
			polished.beam(start_rail,end_rail,.053,.044,SATIN)
			for f in [.05,.48,.95]:
				var spot:=start_rail.lerp(end_rail,f)
				trim.box(spot-Y*.062,Vector3(.082,.146,.172),BLACK)
	if code=="meher":
		for i in range(12):
			var y:float=.813+.0005*i
			polished.beam(at_ground(.16,y+.168,fore+.085),at_ground(.558,y+.16,fore+.171),.006,.008,CHROME)
	elif truck:
		var back:=at_ground(0,height-.059,d.roof_b+.076)
		roof.box(back,Vector3(1.578,.087,.341),Color.WHITE)
		stop.box(back+Z*.173,Vector3(.686,.03,.014),STRIP)
	elif sport:
		for i in range(5 if code=="agni" else 2):
			var z:float=lerpf(d.roof_b,d.deck,.27+.124*i)
			var r:=cabin_row(z)
			var mid:=at_ground(0,r[4]+.021,z)
			trim.box(mid,Vector3(r[2]*1.932,.022,.068),BLACK,Basis(X,.375))

func plaque(back:bool,h:float,extent:float) -> void:
	var n:=Z if back else -Z
	var centre:=at_ground(0,h,(aft if back else fore)+n.z*extent)
	trim.box(centre,Vector3(.542,.145,.018),DEEP)
	var colour:=BLACK if old else Color("#f0ead4")
	lamps.box(centre+n*.011,Vector3(.512,.119,.01),colour)
	if not old:
		lamps.box(centre+n*.017-X*(.234*n.z),Vector3(.038,.111,.003),Color("#2f4d8b"))
	text_badge(model.plate,centre+n*.021+X*(0. if old else .018*n.z),.046,IVORY if old else BLACK,not back)
	for side:float in [-1.,1.]:
		polished.cylinder(centre+X*side*.263,centre+X*side*.263+n*.014,.005,SATIN,6)

func projector(p:Vector3,r:float,n:Vector3) -> void:
	trim.cylinder(p-n*.079,p,r*1.18,BLACK,24)
	polished.torus(p,n,r*1.04,.012 if old else .006,CHROME,28)
	steel.cylinder(p,p+n*.009,r*.975,SATIN,24)
	lamp_kit.cylinder(p+n*.009,p+n*.015,r*.911,IVORY,22)
	lamp_kit.torus(p+n*.016,n,r*.91,.006,Color("#fff8e9"),28,5)
	if old:
		for i in range(-3,4):
			var x:=i*r*.214
			var y:=sqrt(r*r-x*x)*.79
			var mid:=p+n*.018+X*x
			polished.cylinder(mid+Y*y,mid-Y*y,.002,CHROME,5,-1,false)

func emblem(p:Vector3,n:Vector3) -> void:
	for s:float in [-1.,1.]:
		polished.beam(p+Y*.026+X*(s*.078),p-Y*.039,.016,.016,CHROME,n)
		polished.beam(p+Y*.026+X*(s*.074),p+Y*.018,.011,.016,CHROME,n)

func faces() -> void:
	var front:=at_ground(0,0,fore)
	var tail:=at_ground(0,0,aft)
	var top:float=tables[-1][3]
	var centre_y:=top-.123
	var lamp_y:=float(tables[0][3])-.094
	var height_inset:=sills+.159
	var black_width:=body_width*.884
	if code=="agni":lamp_y=.454
	if code=="tara":lamp_y=.649
	if old:
		classic_face(front,tail,centre_y)
	elif truck:
		utility_face(front,tail,centre_y,lamp_y)
	else:
		modern_face(front,tail,centre_y,lamp_y)
	var plate_height:=height_inset+.035
	if truck:plate_height+=.09
	plaque(false,sills+.117 if sport else plate_height,.085 if old else .081)
	plaque(true,plate_height+.021,.088 if old else .069)
	for s:float in [-1.,1.]:
		var x:=s*body_width*.725
		var lamp:=tail+X*x+Y*(sills+.214)
		backup.box(lamp+Z*.048,Vector3(.112,.036,.015),IVORY)
		var pos:=tail+Y*(sills+.057)+X*(x*.92)+Z*.039
		var tubes:=2 if sport else 1
		for j in range(tubes):
			var a:=pos-X*s*.115*j
			polished.cylinder(a-Z*.192,a+Z*.039,.056 if sport else .044,CHROME,22)
			trim.cylinder(a+Z*.037,a+Z*.044,.048 if sport else .038,DEEP,19)
		if not old:
			var v:=at_ground(s*(black_width-.014),centre_y+.016,aft+.029)
			var w:=at_ground(s*(wing_width(aft-.44)+.012),centre_y+.054,aft-.44)
			var joint:=at_ground(s*(wing_width(aft-.126)+.017),centre_y+.027,aft-.126)
			var points:=[v,joint,w]
			for j in range(2):
				var a:Vector3=points[j]
				var b:Vector3=points[j+1]
				var n1:=Vector3(.87*s,0,.53 if j==0 else .05)
				trim.beam(a,b,.053,.079,BLACK)
				lamps.beam(a+n1*.036,b+n1*.036,.019,.021,STRIP)
				stop.beam(a+n1*.036-Y*.025,b+n1*.036-Y*.025,.022,.022,STRIP)
	var badge:String={"aara":"A A R A     G T","sahyadri":"S A H Y A D R I","vayu":"V A Y U    R S","meher":"M e h e r","tara":"T A R A","agni":"A G N I    V 8"}[code]
	text_badge(badge,tail+Z*.055+Y*(centre_y-.124),.033 if not old else .047,Color("#ecdfc7"))

func classic_face(front:Vector3,tail:Vector3,cy:float) -> void:
	var saloon:=code=="meher"
	var y:=.628 if saloon else .474
	var wide:=.821 if saloon else .764
	var h:=.402 if saloon else .226
	var grille:=front+Y*y-Z*.032
	var w:=.866 if saloon else 1.118
	polished.box(grille,Vector3(w+.034,h+.028,.087),CHROME)
	trim.box(grille-Z*.048,Vector3(w,h,.018),DEEP)
	for i in range(13 if saloon else 7):
		polished.box(grille+Y*(i-(6 if saloon else 3))*.029-Z*.062,Vector3(w-.012,.008,.014),CHROME if saloon else SATIN)
	for s:float in [-1.,1.]:
		if saloon:
			polished.box(grille+X*(s*.186)-Z*.064,Vector3(.014,h,.016),CHROME)
			var p:=front+Y*.683+X*(s*.584)-Z*.015
			body.cylinder(p+Z*.229,p,.156,Color.WHITE,36,.136)
			projector(p-Z*.036,.107,-Z)
			var indicator:=p-Y*.192
			polished.cylinder(indicator+Z*.085,indicator,.066,CHROME,18)
			lamps.cylinder(indicator,indicator-Z*.025,.052,AMBER,18)
			var fin:=tail+Y*.622+X*(s*.601)
			polished.box(fin,Vector3(.154,.345,.124),CHROME)
			trim.box(fin+Z*.061,Vector3(.126,.315,.028),BLACK)
			lamps.box(fin+Z*.076+Y*.075,Vector3(.101,.136,.018),RED)
			stop.box(fin+Z*.089+Y*.075,Vector3(.101,.118,.012),STRIP)
			lamps.box(fin+Z*.082-Y*.089,Vector3(.097,.074,.022),AMBER)
		else:
			var box:=front+Y*.578+X*s*.596+Z*.036
			trim.cylinder(box+Z*.172,box,.164,DEEP,36,.15)
			projector(box-Z*.018,.121,-Z)
			projector(front+Y*.411+X*s*.395-Z*.094,.065,-Z)
			var rear:=tail+Y*(cy-.01)+X*s*.513
			trim.box(rear,Vector3(.506,.177,.104),BLACK)
			for j in range(2):
				var position_lamp:=rear+X*s*(j-.5)*.176+Z*.057
				polished.torus(position_lamp,Z,.074,.009,CHROME,23,6)
				lamps.cylinder(position_lamp,position_lamp+Z*.019,.068,Color("#9e1729"),22)
				lamps.torus(position_lamp+Z*.021,Z,.059,.008,STRIP,22,6)
				stop.cylinder(position_lamp+Z*.023,position_lamp+Z*.028,.05,STRIP,22)
			var blink:=front+Y*.378+X*s*.635-Z*.008
			lamps.box(blink,Vector3(.173,.04,.076),AMBER)
		for side:float in [-1.,1.]:
			var bumper:Vector3=(front if side<0. else tail)+Y*(.314 if saloon else .263)+Z*(side*.023)
			var corner:=bumper+X*(wide*s)-Z*(side*.18)
			polished.beam(bumper,bumper+X*(s*wide*.78),.084,.112,CHROME)
			polished.beam(bumper+X*(s*wide*.78),corner,.089,.11,CHROME)
			polished.beam(corner,corner-Z*(side*.30),.083,.105,CHROME)
			trim.box(bumper+X*(s*.459)+Z*(side*.041),Vector3(.071,.189,.089),BLACK)
	emblem(grille-Z*.078,-Z)
	emblem(tail+Y*cy+Z*.036,Z)

func utility_face(front:Vector3,tail:Vector3,cy:float,ly:float) -> void:
	var centre:=front+Y*(ly-.086)-Z*.029
	trim.box(centre,Vector3(1.246,.444,.079),DEEP)
	for i in range(-4,5):
		polished.box(centre+X*i*.126-Z*.046,Vector3(.032,.378,.022),SATIN)
		steel.box(centre+X*(i*.126+.012)-Z*.057,Vector3(.009,.351,.019),CHROME)
	trim.box(front+Y*.352-Z*.013,Vector3(1.762,.206,.116),BLACK)
	steel.box(front+Y*.25-Z*.065,Vector3(1.057,.067,.098),SATIN)
	trim.box(tail+Y*.339+Z*.01,Vector3(1.745,.226,.107),BLACK)
	steel.box(tail+Y*.253+Z*.054,Vector3(1.209,.092,.081),SATIN)
	trim.box(tail+Y*cy+Z*.022,Vector3(1.662,.195,.044),BLACK)
	for s:float in [-1.,1.]:
		var p:=front+Y*ly+X*s*.696-Z*.027
		trim.box(p,Vector3(.401,.274,.138),BLACK)
		for j in range(2):projector(p+X*s*(j-.5)*.159-Z*.069,.064,-Z)
		lamp_kit.box(p+Y*.118-Z*.073,Vector3(.393,.019,.011),IVORY)
		lamp_kit.box(p+X*s*.187-Z*.075,Vector3(.018,.234,.011),IVORY)
		projector(front+Y*.358+X*s*.718-Z*.084,.054,-Z)
		var back:=tail+Y*cy+X*s*.738+Z*.051
		lamps.box(back,Vector3(.278,.048,.033),STRIP)
		lamps.box(back-X*s*.123-Y*.091,Vector3(.04,.194,.034),RED)
		var corner:=back+X*s*.111-Y*.133-Z*.073
		trim.box(corner,Vector3(.119,.329,.147),BLACK)
		lamps.box(corner+Z*.075,Vector3(.042,.303,.012),RED)
		stop.box(corner+Z*.083,Vector3(.034,.219,.014),STRIP)
		stop.box(back+Y*.048+Z*.012,Vector3(.281,.045,.021),STRIP)
		steel.box(tail+Y*.644+X*(s*.022)+Z*.034,Vector3(.36,.021,.031),CHROME)
	emblem(centre-Z*.078,-Z)
	emblem(tail+Y*cy+Z*.061,Z)

# All front trim is drawn on the same swept section as the bumper.
# u runs across half of the moulding, v from the lower edge to the bonnet.
func bumper_point(side:float,u:float,v:float,depth:=.0) -> Vector3:
	var r:=u*u
	var x:=body_width*(u-.036*pow(u,8.))
	var z:=fore-.055+.048*r+.361*pow(u,12.)+pow(v-.5,2.)*.055
	var high:=float(tables[0][3])-.018
	high+=smoothstep(.304,.782,u)*(.097 if code=="agni" else (.041 if sport else .012))
	high+=pow(u,9.)*(.073 if sport else .084)
	var low:=sills+.018
	var out:=Vector3(side*pow(u,6.),.0,-1.+r).normalized()
	return at_ground(x*side,lerpf(low,high,v),z)+out*depth

func return_panel(p:Vector3,side:float) -> Vector3:
	# Roll the top edge onto the bonnet instead of leaving an open
	# return at the shoulder. The lip ends just inside the shell.
	var z:=p.z+.217
	var row:=strip(z,side)
	var x:=absf(p.x)*.932
	for k in range(4):
		var a:=row[k]
		var b:=row[k+1]
		if x<=absf(b.x):
			var f:=clampf((x-absf(a.x))/maxf(.001,absf(b.x)-absf(a.x)),.0,1.)
			return a.lerp(b,f)-Y*.017
	return row[4]-X*side*.062-Y*.038

func nose_patch(kit:Kit,s:float,u:float,w:float,lower:Vector2,upper:Vector2,depth:float,tint:Color) -> void:
	var a:=bumper_point(s,u,lower.x,depth)
	var b:=bumper_point(s,w,lower.y,depth)
	var c:=bumper_point(s,w,upper.y,depth)
	var d:=bumper_point(s,u,upper.x,depth)
	kit.patch(a,b,c,d,tint,Vector3(s*u*u,.0,-1.+pow(u,4.)))

func air_intake(s:float,one:float,two_:float,base:float,top:float,fin_count:int) -> void:
	var outside:=one>.01
	for j in range(18):
		var p:=float(j)/18.
		var q:=float(j+1)/18.
		var u:=lerpf(one,two_,p)
		var w:=lerpf(one,two_,q)
		var slope:=Vector2(p*p*p,q*q*q)
		var lo:=Vector2.ONE*base+slope*(.174 if outside else .047)
		var hi:=Vector2.ONE*top-slope*(.029 if outside else .096)
		nose_patch(trim,s,u,w,lo,hi,.009,DEEP)
		for i in range(fin_count):
			var fraction:=float(i+1)/float(fin_count+1)
			var edge:=lo.lerp(hi,fraction)
			nose_patch(steel,s,u,w,edge,edge+Vector2.ONE*(.027 if outside else .014),.013,Color("#515866"))
		if not sport and not outside:
			nose_patch(polished,s,u,w,hi,hi+Vector2.ONE*.025,.013,SATIN)

func front_moulding(s:float) -> void:
	var agni:=code=="agni"
	var rows:=[]
	for i in range(41):
		var u:=i/40.
		var rim:=bumper_point(s,u,1.)
		rows.append(PackedVector3Array([bumper_point(s,u,.0),bumper_point(s,u,.23),bumper_point(s,u,.68),rim,return_panel(rim,s)]))
	loft(body,rows,Color.WHITE,Vector3(.6*s,.29,-1.),true)
	var lip:PackedVector3Array=rows[-1]
	for i in range(lip.size()-2):
		var tuck:=Z*.106-X*s*.086
		body.patch(lip[i],lip[i+1],lip[i+1]+tuck,lip[i]+tuck,Color.WHITE,X*s)
	body.tri(lip[3],lip[4],lip[3]+Z*.106-X*s*.086,Color.WHITE,X*s)
	for j in range(29):
		var u:=j/29.
		var w:=(j+1.)/29.
		var a:=bumper_point(s,u,.012,.031)
		var b:=bumper_point(s,w,.012,.031)
		var h:=Y*(.021 if sport else .028)
		var tuck:=Vector3(-.085*s,0.,.153)
		trim.patch(a,b,b+h,a+h,BLACK,Vector3(u*u*s,0.,-1.))
		trim.patch(a+h,b+h,b+h+tuck,a+h+tuck,BLACK,Y)
		trim.patch(a,b,b+tuck,a+tuck,BLACK,-Y)
		if j<25:steel.beam(a+Y*.005,b+Y*.005,.007,.006,Color("#6e7781"))
	air_intake(s,.0,.512 if sport else .472,.123,.677 if sport else .816,5 if sport else 8)
	air_intake(s,.57 if sport else .611,.926,.121,.514 if sport else .444,3)
	# The dark backing and the running light follow the same spline
	# all the way around the side of the car. Projector rings face out.
	var first:=.437 if sport else .497
	for j in range(20):
		var p:=float(j)/20.
		var q:=float(j+1)/20.
		var u:=lerpf(first,.971,p)
		var w:=lerpf(first,.971,q)
		var sweep:=Vector2(pow(p,4.),pow(q,4.))
		var hi:=Vector2.ONE*.931-sweep*.084
		var inset:=Vector2.ONE-Vector2(smoothstep(.0,.24,p),smoothstep(.0,.24,q))
		var lo:=Vector2.ONE*(.583 if sport else .601)+inset*.138+sweep*.167
		nose_patch(trim,s,u,w,lo,hi,.009,BLACK)
		nose_patch(steel,s,u,w,lo,lo+Vector2.ONE*.023,.013,SATIN)
		nose_patch(lamp_kit,s,u,w,hi-Vector2.ONE*.056,hi-Vector2.ONE*.014,.017,IVORY)
		if agni and j<11:
			nose_patch(lamp_kit,s,u,w,lo+Vector2.ONE*.037,lo+Vector2.ONE*.061,.019,IVORY)
		if j>17:nose_patch(lamps,s,u,w,lo,lo+Vector2.ONE*.032,.018,Color("#ffa340"))
	var r:=.023 if agni else (.032 if sport else .043)
	for i in range(3 if agni else 2):
		var u:=(.559+.104*i) if agni else (.589+.132*i)
		var axis:=Vector3(s*pow(u,5.),.0,-1.).normalized()
		projector(bumper_point(s,u,.743,.019),r,axis)

func modern_face(front:Vector3,tail:Vector3,cy:float,ly:float) -> void:
	var agni:=code=="agni"
	trim.box(tail+Y*(sills+.084)+Z*.007,Vector3(1.673,.141,.085),DEEP)
	trim.box(tail+Y*cy+Z*.025,Vector3(body_width*1.774,.159,.046),DEEP)
	for j in range(-4,5):
		trim.box(tail+X*j*.101+Y*(sills+.031)+Z*.011,Vector3(.014,.101,.207),BLACK,Basis(X,-.125))
	for s:float in [-1.,1.]:
		front_moulding(s)
		var centre:=tail+Y*cy+Z*.052
		var end:=centre+X*s*(body_width*.857)
		if agni:
			for j in range(3):
				var q:=end-X*s*(j*.166+.075)
				lamps.box(q,Vector3(.147,.031,.016),STRIP,Basis(Z,s*.294))
				stop.box(q+Y*.035,Vector3(.146,.024,.023),STRIP,Basis(Z,s*.294))
		elif sport:
			lamps.beam(centre+X*s*.116,end,.018,.022,STRIP)
			lamps.beam(end,end-X*s*.183-Y*.064,.018,.021,STRIP)
			stop.beam(end+Y*.047,centre+X*s*.329+Y*.047,.03,.028,STRIP)
		else:
			lamps.beam(centre+X*s*.369-Y*.019,end+Y*.038,.019,.022,STRIP)
			lamps.beam(centre+X*s*.414-Y*.054,end-X*s*.089-Y*.036,.022,.023,RED)
			lamps.beam(end-X*s*.089-Y*.036,end+Y*.038,.023,.024,RED)
			stop.beam(centre+X*s*.346+Y*.016,end-X*s*.059+Y*.058,.029,.033,STRIP)
	emblem(bumper_point(1.,.0,.822,.017),-Z)
	emblem(tail+Y*cy+Z*.061,Z)

func extras() -> void:
	if code=="agni":
		var height_rod:=at_ground(0,1.044,aft-.193)
		for s:float in [-1.,1.]:
			trim.beam(height_rod+X*s*.578-Y*.226-Z*.092,height_rod+X*s*.578,.039,.064,BLACK)
			trim.box(height_rod+X*s*.961,Vector3(.021,.141,.273),BLACK)
			for j in range(4):
				var z:=.627+j*.055
				var face:=strip(z,s)
				var p:Vector3=face[6]+X*s*.043
				var q:Vector3=face[8]+X*s*.056
				steel.beam(q-Z*.012,p,.012,.012,Color("#485363"))
		roof.box(height_rod,Vector3(1.918,.046,.217),Color.WHITE,Basis(X,-.12))
	elif code=="vayu":
		var edge:=at_ground(0,.934,aft-.142)
		roof.box(edge,Vector3(1.628,.044,.157),Color.WHITE,Basis(X,-.209))
		for s:float in [-1.,1.]:
			var vent:=at_ground(.925*s,.522,-.748)
			trim.beam(vent+Y*.079,vent+Z*.293-Y*.138,.049,.042,DEEP,X)
			polished.beam(vent+Y*.031,vent+Z*.198-Y*.119,.022,.015,CHROME,X)
	elif truck:
		var p:=at_ground(.0,1.874,1.159)
		trim.beam(p,p-Y*.092-Z*.179,.049,.042,BLACK)
		trim.box(p,Vector3(.071,.029,.077),BLACK)
		for s:float in [-1.,1.]:
			var foot:=at_ground(.851*s,.69,aft-.113)
			trim.box(foot,Vector3(.084,.581,.118),BLACK)
			lamps.box(foot+Z*.061,Vector3(.041,.414,.024),RED)
	elif code=="meher":
		var crest:=at_ground(0,1.014,fore+.182)
		polished.beam(crest,crest-Y*.091,.019,.018,CHROME)
		polished.beam(crest-Z*.066,crest+Z*.051,.018,.016,CHROME)
		for side:float in [-1.,1.]:
			var c:=at_ground(side*.74,.783,fore+.293)
			polished.beam(c,c+Z*.871+Y*.125,.016,.022,CHROME)
	elif code=="tara":
		for s:float in [-1.,1.]:
			for j in range(8):
				var z:=fore+.797+j*.047
				trim.box(at_ground(.318*s,float(section(z,tables)[3])+.011,z),Vector3(.244,.021,.019),BLACK,Basis(Y,s*.159))
	elif code=="aara":
		var lip:=at_ground(0,.975,aft-.165)
		body.box(lip,Vector3(1.512,.04,.133),Color.WHITE,Basis(X,-.073))
		lamps.box(lip+Z*.067,Vector3(.517,.012,.013),RED)
		stop.box(lip+Z*.075,Vector3(.517,.014,.011),STRIP)
	for side:float in [-1.,1.]:
		var p0:=Vector3.ZERO
		for j in range(23):
			var z:float=lerpf(fore+.171,cab_shape.cowl-.031,j/22.)
			var section_pt:Vector3=strip(z,side)[2]+Y*.003
			if j>0:trim.beam(p0,section_pt,.005,.004,BLACK)
			p0=section_pt

func road_wheel() -> ArrayMesh:
	var k:=Kit.new()
	var r:=radius
	var w:=car.spec.tyre_half_width
	var outer:=.789 if sport else (.593 if old else (.653 if truck else .713))
	var bead:=r*outer
	var profile:=[[-.956,outer],[-1.,outer+.046],[-1.,.872],[-.942,.968],[-.852,.993],[-.713,1.],[-.473,1.],[-.423,.987],[-.381,1.],[-.073,1.],[0.,.982],[.073,1.],[.381,1.],[.423,.987],[.473,1.],[.713,1.],[.852,.993],[.941,.968],[1.,.879],[1.006,outer+.041],[.966,outer]]
	for i in range(48):
		var ang:=TAU*i/48.
		var a:=Vector3(0,sin(ang),cos(ang))
		var b:=Vector3(0,sin(ang+TAU/48.),cos(ang+TAU/48.))
		for j in range(profile.size()-1):
			var p:Array=profile[j]
			var q:Array=profile[j+1]
			var tangent:Vector3=X*(q[0]-p[0])*w+Y*(q[1]-p[1])*r
			var na:Vector3=(a*tangent.x-X*tangent.y).normalized()
			var nb:Vector3=(b*tangent.x-X*tangent.y).normalized()
			k.smooth_patch(X*w*p[0]+a*r*p[1],X*w*q[0]+a*r*q[1],X*w*q[0]+b*r*q[1],X*w*p[0]+b*r*p[1],na,na,nb,nb,sidewall if j%4!=0 else Color("#22232a"))
	k.cylinder(-X*w*.904,X*w*.629,bead,DEEP,42)
	k.torus(X*w*.971,X,bead,.012,CHROME,48,7)
	k.torus(X*w*1.004,X,r*.896,.003,Color("#383b41"),44,5)
	if code=="meher":
		k.torus(X*w*1.008,X,r*.819,.021,Color("#e9e0ca"),44,8)
		k.cylinder(X*w*.746,X*w*.981,bead,Color("#d6cfbd"),40)
		for j in range(18):
			var p:=Y.rotated(X,TAU*j/18.)*bead*.814+X*w*.985
			k.cylinder(p,p+X*.003,.013,BLACK,9)
		k.cylinder(X*w*.979,X*w*1.271,bead*.636,CHROME,32,bead*.522)
		k.cylinder(X*w*1.271,X*w*1.454,bead*.521,CHROME,32,bead*.225)
		k.cylinder(X*w*1.451,X*w*1.478,bead*.225,RED,20)
	else:
		k.cylinder(X*w*.616,X*w*.689,bead*.821,SATIN,30)
		k.torus(X*w*.688,X,bead*.685,.003,Color("#676973"),30,4)
		var spokes:int={"aara":8,"sahyadri":6,"vayu":5,"tara":12,"agni":7}[code]
		for j in range(spokes):
			var a:=Y.rotated(X,TAU*j/spokes)
			var b:=a.rotated(X,.124 if not old else .021)
			if truck:
				k.beam(X*w*.964+a*.041,X*w*.943+b*bead,.082,.041,BLACK,X)
				k.beam(X*w*1.192+a*.057,X*w*1.098+b*bead,.038,.012,CHROME,X)
			else:
				for s:float in [-1.,1.]:
					var tone:=CHROME if s<0. or old else (Color("#404450") if sport else SATIN)
					var dir:=b.rotated(X,(.061 if old else .184)*s)
					k.beam(X*w*1.02+a*.049,X*w*.951+dir*bead,.012 if old else .027,.017 if old else .026,tone,X)
					if sport:
						var p:=X*w*.699+dir*bead*.761
						k.cylinder(p,p+X*.004,.006,BLACK,6)
		k.cylinder(X*w*.74,X*(w+.016),.061 if not truck else .083,BLACK,22)
		for j in range(6 if truck else 5):
			var a:=Y.rotated(X,j*TAU/(6 if truck else 5))*(.062 if truck else .046)
			k.cylinder(X*(w+.014)+a,X*(w+.021)+a,.008,CHROME,7)
		k.cylinder(X*(w+.015),X*(w+.022),.029,RED if sport else SATIN,19)
	return k.build(Kit.solid(.405,.235))
