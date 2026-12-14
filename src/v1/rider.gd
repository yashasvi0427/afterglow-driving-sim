extends Node3D
## Five linked chains follow the saddle, moving bars and foot pegs. The
## head looks through the turn. Body roll is inherited from the chassis.
const Kit=preload("res://src/presentation/mesh_kit.gd")
const F=preload("res://src/v1/forms.gd")
const Bike=preload("res://src/vehicle/motorcycle.gd")
const X:=Vector3.RIGHT
const Y:=Vector3.UP
const Z:=Vector3.BACK
const BLACK:=Color("#131725")
const RUBBER:=Color("#13151b")
const SEAM:=Color("#323e4b")
const STRIPE:=Color("#e5dcbc")
const OCHRE:=Color("#f9974b")
var bike:Bike
var jacket:=Node3D.new()
var helmet:=Node3D.new()
var trousers:=Node3D.new()
var chest:=Vector3.ZERO
var hips:=Vector3.ZERO
var arms:Array[Dictionary]=[]
var legs:Array[Dictionary]=[]
var saddle:float
var sport:=false
var adventure:=false
var tour:=false
var stripe:=Color.WHITE
var reach:=.0
var seat_z:=.128
var resting:=1.
var suit:=Color("#283248")
var boot_z:=0.
var head_centre:=Vector3.ZERO
var boot_left:=Vector3.ZERO
var boot_right:=Vector3.ZERO
var gloves:Array[Vector3]=[Vector3.ZERO,Vector3.ZERO]
var elbow_gap:=.0
var knees:Array[Vector3]=[Vector3.ZERO,Vector3.ZERO]

func build(vehicle:Bike) -> void:
	bike=vehicle
	var data:=bike.record
	saddle=data.cycle.seat
	name="Rider"
	sport=data.id in ["vega","kaze"]
	adventure=data.id=="ghat"
	tour=data.id=="riva"
	suit=Color("#302322") if tour else (Color("#383d3d") if adventure else Color("#202638"))
	stripe=Color("#68d6ad") if data.id=="kaze" else (Color("#fba153") if adventure else (Color("#e44532") if sport else STRIPE))
	seat_z=.197 if sport else .128
	boot_z=.196 if sport else (-.062 if tour else .025)
	add_child(trousers)
	add_child(jacket)
	add_child(helmet)
	build_jacket()
	headgear()
	for s:float in [-1.,1.]:limbs(s)
	for visual in find_children("*","VisualInstance3D",true,false):visual.layers=4
	# Keep gauntlets and gloves in both first-person perspectives.
	for arm in arms:
		arm.lower.layers=8
		arm.glove.layers=8

func build_jacket() -> void:
	var lining:=Kit.new()
	var hide:=Kit.new()
	var details:=Kit.new()
	var pants:=Kit.new()
	F.ellipsoid(pants,Vector3(.0,-.012,.0),Vector3(.175,.123,.145),SEAM)
	pants.bake(trousers,"Saddle panel",Kit.solid(.865),false)
	F.ellipsoid(hide,Y*.224,Vector3(.184,.276,.121),suit)
	F.ellipsoid(hide,Y*.38,Vector3(.229,.131,.131),suit)
	F.ellipsoid(hide,Y*.076,Vector3(.163,.125,.128),suit)
	hide.cylinder(Y*.12,Y*.383,.149,suit,18,.183)
	lining.cylinder(Y*.014,Y*.052,.159,BLACK,24,.154)
	lining.cylinder(Y*.41,Y*.519,.099,BLACK,24,.082)
	lining.cylinder(Y*.476,Y*.551,.076,SEAM,18,.069)
	lining.box(Vector3(0,.286,.118),Vector3(.188,.228,.029),BLACK)
	for i in range(6):
		lining.box(Vector3(0,.202+.027*i,.137),Vector3(.125+.004*i,.019,.007),SEAM)
	for side:float in [-1.,1.]:
		F.ellipsoid(lining,Vector3(.193*side,.398,.004),Vector3(.081,.093,.095),BLACK)
		F.ellipsoid(details,Vector3(.19*side,.411,.003),Vector3(.085,.068,.097),stripe)
		for x in [-1.,1.]:
			var p:=Vector3(side*.193,.421,x*.083)
			var q:=Vector3(side*.077,.389,x*.147)
			details.beam(p,q,.036,.013,stripe,Z)
			details.beam(q,Vector3(0,.356,x*.151),.024,.012,stripe,Z)
		lining.beam(Vector3(.138*side,.10,.044),Vector3(.161*side,.354,.068),.039,.02,BLACK)
		details.beam(Vector3(.144*side,.083,.072),Vector3(.169*side,.361,.082),.012,.013,STRIPE)
	if adventure:
		for side:float in [-1.,1.]:
			lining.box(Vector3(.089*side,.294,.152),Vector3(.089,.157,.05),Color("#6b6454"))
			details.box(Vector3(.089*side,.337,.18),Vector3(.078,.023,.007),STRIPE)
	details.box(Vector3(0,.261,.143),Vector3(.034,.019,.011),OCHRE)
	lining.bake(jacket,"Back protector",Kit.solid(.68))
	hide.bake(jacket,"Riding jacket",Kit.solid(.769,.039))
	details.bake(jacket,"Reflective tape",Kit.solid(.43,.113))

func headgear() -> void:
	var mould:=Kit.new()
	var glass:=Kit.new()
	var edge:=Kit.new()
	var paint:=Kit.new()
	var cap:=Color("#e5e7de") if tour or adventure else (Color("#e54a28") if not sport else Color("#121725"))
	F.ellipsoid(mould,Y*.022,Vector3(.145,.166,.161),cap,Basis.IDENTITY,32,19)
	F.ellipsoid(mould,Vector3(0,-.069,-.059),Vector3(.136,.088,.134),cap,Basis.IDENTITY,26,13)
	F.ellipsoid(edge,Vector3(0,.014,-.087),Vector3(.151,.106,.126),RUBBER,Basis.IDENTITY,30,13)
	F.ellipsoid(glass,Vector3(0,.013,-.097),Vector3(.149,.092,.127),Color("#161f2a"),Basis.IDENTITY,32,18)
	edge.box(Vector3(0,-.09,-.183),Vector3(.089,.018,.021),RUBBER)
	edge.cylinder(-Y*.118,-Y*.133,.094,RUBBER,24,.092)
	for s:float in [-1.,1.]:
		var pivot:=Vector3(s*.146,.018,-.043)
		edge.cylinder(pivot-X*s*.012,pivot+X*s*.01,.028,SEAM,16)
		paint.cylinder(pivot+X*s*.01,pivot+X*s*.012,.012,stripe,16)
		var prev:=Vector3.ZERO
		for i in range(26):
			var phi:float=lerpf(-.634,2.404,i/25.)
			var p:=Vector3(s*.057,.023+.158*sin(phi),.152*cos(phi))
			if i>0:paint.beam(prev,p,.024,.009,stripe,Y)
			prev=p
		paint.beam(Vector3(.03*s,.012,.169),Vector3(.125*s,.029,.087),.017,.008,stripe,Z)
		if adventure:edge.beam(Vector3(.122*s,.079,-.061),Vector3(.117*s,.102,-.256),.047,.021,SEAM)
	edge.box(Vector3(0,.061,.154),Vector3(.114,.025,.012),BLACK)
	paint.box(Vector3(0,-.031,.156),Vector3(.061,.021,.007),STRIPE)
	if adventure:edge.box(Vector3(0,.097,-.187),Vector3(.234,.019,.134),BLACK,Basis(X,-.106))
	mould.bake(helmet,"Full face helmet",Kit.solid(.223,.169))
	glass.bake(helmet,"Visor",preload("res://src/vehicle/hatch_art.gd").finish(Color("#173344"),.96,true))
	edge.bake(helmet,"Vents",Kit.solid(.749))
	paint.bake(helmet,"Helmet graphics",Kit.solid(.398,.088))

func limbs(s:float) -> void:
	var arm:={}
	var leg:={}
	arm.upper=F.rod(self,"Sleeve",.077,suit,.057)
	arm.lower=F.rod(self,"Gauntlet",.063,BLACK,.043)
	leg.upper=F.rod(self,"Thigh",.093,SEAM,.074)
	leg.lower=F.rod(self,"Shin",.078,BLACK,.052)
	var k:=Kit.new()
	F.ellipsoid(k,Vector3.ZERO,Vector3(.064,.063,.061),BLACK)
	k.torus(Vector3.ZERO,Y,.054,.009,stripe,16,5)
	arm.elbow=k.bake(self,"Elbow armour",Kit.solid(.68))
	k=Kit.new()
	F.ellipsoid(k,Vector3.ZERO,Vector3(.084,.079,.085),SEAM)
	F.ellipsoid(k,Vector3(s*.043,.016,-.024),Vector3(.054,.071,.067),RUBBER)
	leg.knee=k.bake(self,"Knee slider",Kit.solid(.71))
	k=Kit.new()
	F.ellipsoid(k,Vector3.ZERO,Vector3(.061,.049,.053),BLACK)
	F.ellipsoid(k,Vector3(0,.032,.003),Vector3(.052,.019,.036),SEAM)
	F.ellipsoid(k,Vector3(0,.045,.002),Vector3(.044,.009,.029),RUBBER)
	for a:float in [-1.,1.]:
		var side:=.038*a
		k.beam(Vector3(side,.044,.022),Vector3(.015*a,.052,.033),.006,.004,stripe)
		k.beam(Vector3(side,.044,.022),Vector3(.041*a,.041,-.018),.006,.004,stripe)
	for j in range(3):
		var p:=Vector3(0,.054,.011-.01*j)
		k.cylinder(p-X*.023,p+X*.023,.0024,SEAM,6)
	for j in range(4):
		var p:=Vector3((j-1.5)*.023,.038,-.028)
		F.ellipsoid(k,p,Vector3(.011,.007,.015),BLACK,Basis.IDENTITY,10,6)
	F.ellipsoid(k,Vector3(-s*.046,-.019,.024),Vector3(.024,.023,.044),RUBBER)
	for j in range(4):
		var knuckle:=Vector3((j-1.5)*.024,.029,-.034)
		F.ellipsoid(k,knuckle,Vector3(.011,.013,.017),SEAM,Basis.IDENTITY,12,6)
		k.cylinder(knuckle,knuckle-Y*.052-Z*.018,.011,BLACK,8)
	arm.glove=k.bake(self,"Glove",Kit.solid(.563))
	k=Kit.new()
	F.ellipsoid(k,Vector3(0,-.026,-.044),Vector3(.063,.055,.128),RUBBER)
	k.box(Vector3(0,-.071,-.041),Vector3(.117,.025,.226),BLACK)
	k.cylinder(-Y*.04,Y*.135,.068,BLACK,15,.065)
	k.box(Vector3(.061*s,.034,.0),Vector3(.012,.028,.061),stripe)
	k.box(Vector3(.062*s,.077,.0),Vector3(.012,.022,.06),SEAM)
	leg.boot=k.bake(self,"Boot",Kit.solid(.713))
	arms.append(arm)
	legs.append(leg)

func pose(grips:Array[Vector3],dt:float,parked:bool) -> void:
	var should_rest:=1.-smoothstep(.42,2.6,bike.speed)
	resting=should_rest if parked else move_toward(resting,should_rest,dt*3.83)
	var tuck:float=(.521 if sport else (.152 if tour else .209))+smoothstep(8.,37.,bike.speed)*(.381 if sport else .231)
	tuck+=bike.rider_forward*1.281
	var x:=bike.rider_side
	hips=Vector3(x*.267,saddle+.093,seat_z-bike.rider_forward*.415)
	trousers.position=hips
	var roll:float=clampf(x*1.541,-.196,.196)
	var b:=Basis(Z,-roll)*Basis(X,-tuck)
	jacket.transform=Transform3D(b,hips)
	head_centre=hips+b*Vector3(0,.618,-.049)-Y*.016
	var look:=clampf(-bike.steer*1.6-bike.bank*.543,-.672,.672)
	helmet.transform=Transform3D(Basis(Z,clampf(bike.bank*.481,-.332,.332))*Basis(Y,look)*Basis(X,-.071-tuck*.143),head_centre)
	for i in range(2):
		var s:float=-1. if i==0 else 1.
		var arm:Dictionary=arms[i]
		var leg:Dictionary=legs[i]
		var shoulder:=hips+b*Vector3(s*.205,.4,.009)
		var wrist:Vector3=grips[i]+Y*.017
		gloves[i]=wrist
		var elbow:=F.bend(shoulder,wrist,.294,.303,Vector3(s*.677,-.891,1.))
		F.strut(arm.upper,shoulder,elbow)
		F.strut(arm.lower,elbow,wrist)
		arm.elbow.position=elbow
		arm.glove.transform=Transform3D(Basis(Y,-bike.bar_angle),wrist)
		var hip:=hips+Vector3(s*.091,-.044,0.)
		var peg:=Vector3(.174*s,.347 if sport else .323,boot_z)
		var foot:=peg.lerp(Vector3(.246*s,.086,.054),resting)
		var knee:=F.bend(hip,foot,.406,.41,Vector3(s*.379,.085,-1.))
		knees[i]=knee
		F.strut(leg.upper,hip,knee,Z)
		F.strut(leg.lower,knee,foot)
		leg.knee.position=knee
		leg.boot.transform=Transform3D(Basis(Y,-.065*s)*Basis(X,-.259*(1.-resting)),foot)
		if i==0:boot_left=foot
		else:boot_right=foot
