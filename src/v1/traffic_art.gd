extends RefCounted
## A single cached batch per livery. Lighting, traffic and impact dynamics
## stay separate from the body mesh. Origins are on the road, -Z forward.
const Kit=preload("res://src/presentation/mesh_kit.gd")
const Commuter=preload("res://src/v1/commuters.gd")
const Shape=preload("res://src/v1/forms.gd")
const X:=Vector3.RIGHT
const Y:=Vector3.UP
const Z:=Vector3.BACK
const D:=Color("#181a23")
const RUBBER:=Color("#191920")
const METAL:=Color("#555562")
const SILVER:=Color("#b7b6ae")
const SMOKE:=Color("#253340")
const SKY:=Color("#465969")
const SHINE:=Color("#ddd2c2")
const SUN:=Color("#ffb623")
const RED:=Color("#bb292c")
const TAIL:=Color("#d92c25")
const LOW:=Color("#9e151b")
const LENS:=Color("#ffedc0")
const PAINT:=[Color("#d9ccad"),Color("#378283"),Color("#c34f38"),Color("#725576"),Color("#45638d")]
static var cache:Dictionary={}

static func mesh(kind:int) -> ArrayMesh:
	if cache.has(kind):return cache[kind]
	var k:=Kit.new()
	if kind==Commuter.TRIKE:Commuter.autorickshaw(k)
	elif kind==Commuter.SCOOTER:Commuter.scooter(k)
	elif kind==1:coach(k)
	else:passenger_car(k,kind)
	var built:=k.build(Kit.solid(.372,.226))
	cache[kind]=built
	return built

static func wheels(k:Kit,bus:bool) -> void:
	var r:=.474 if bus else .303
	for s:float in [-1.,1.]:
		var side:=X*s
		for i:float in [-1.,1.]:
			var point:=side*(1.101 if bus else .782)+Y*r+Z*i*(3.13 if bus else 1.218)
			var outer:=.157 if bus else .121
			var out:=point+side*outer
			k.cylinder(point-side*outer,out,r,RUBBER,16)
			k.cylinder(out,out+side*.008,r*.695,METAL,14)
			k.cylinder(out+side*.009,out+side*.013,r*.647,SHINE,14)
			k.cylinder(out+side*.014,out+side*.018,r*.539,D,12)
			if bus:
				k.cylinder(out+side*.017,out+side*.031,r*.394,METAL,10)
			else:
				for j in range(4):
					k.box(out+side*.019,Vector3(.014,.328,.038),SILVER,Basis(X,PI*j/4.))
			k.cylinder(out+side*.018,out+side*.032,r*.169,SILVER,9)

static func plate(k:Kit,z:float,h:float,commercial:bool) -> void:
	var s:=signf(z)
	k.box(Vector3(0.,h,z),Vector3(.509,.151,.021),D)
	k.box(Vector3(0.,h,z+s*.016),Vector3(.476,.119,.015),SUN if commercial else SHINE)
	for j in range(10):
		var x:=(j-4.5)*.044
		k.box(Vector3(x,h,z+s*.025),Vector3(.014+float(j%2)*.005,.051,.008),D)

static func panel(k:Kit,a:Vector3,b:Vector3,c:Vector3,d:Vector3,s:float) -> void:
	k.gradient(a,b,c,d,SMOKE,SKY,X*s)

static func passenger_car(k:Kit,number:int) -> void:
	var taxi:=number==0
	var estate:=number in [3,5]
	var sedan:=number in [2,6]
	var pigment:Color=Color("#23242a") if taxi else PAINT[(number-2)%PAINT.size()]
	var top:=SUN if taxi else pigment
	var high:=1.534 if taxi or estate else (1.394 if sedan else 1.448)
	var tail:=1.467 if estate else (1.265 if not sedan else .92)
	var rear:=1.811 if estate else (1.679 if not sedan else 1.582)
	var shoulder:=.944 if estate else .914
	var glass_top:=high-.059
	var nose:=-.715 if estate else (-.448 if sedan else -.535)
	var dash:=-1.165 if estate else (-.977 if sedan else -1.128)
	Shape.loft(k,[[-2.006,.503,.678,.242],[-1.961,.51,.787,.295],[-1.823,.551,.858,.326],
		[-1.154,.586,.869,.347],[-.677,.601,.866,.363],[.689,.602,.864,.372],
		[1.385,.614,.867,.381],[1.799,.605,.843,.357],[1.965,.601,.781,.309],[2.006,.558,.677,.257]],pigment,.33,16)
	Shape.loft(k,[[-1.966,.288,.745,.068],[-1.763,.273,.811,.082],[1.703,.269,.835,.092],[1.973,.313,.714,.088]],D,.32,12)
	# The pillars follow the same tapered glasshouse as the windscreen.
	Shape.loft(k,[[dash,.93,.769,.027],[nose,(shoulder+glass_top)*.5,.74,(glass_top-shoulder)*.5],
		[tail,(shoulder+glass_top)*.5,.741,(glass_top-shoulder)*.5],[rear,.952,.746,.039]],SMOKE,.28,16)
	Shape.loft(k,[[nose-.078,glass_top,.622,.026],[nose+.031,glass_top+.027,.699,.049],
		[tail-.037,glass_top+.029,.703,.052],[tail+.066,glass_top+.012,.641,.028]],top,.4,12)
	for s:float in [-1.,1.]:
		var side:=X*s
		var edge:=Vector3(s*.791,shoulder,dash)
		var corner:=Vector3(s*.703,glass_top,nose)
		var tail_edge:=Vector3(s*.79,.971,rear)
		var tail_corner:=Vector3(s*.703,glass_top,tail)
		var b:=Vector3(s*.768,shoulder,.32)
		var head:=Vector3(s*.715,glass_top,.339)
		panel(k,edge,b,head,corner,s)
		panel(k,b,tail_edge,tail_corner,head,s)
		k.beam(edge,corner,.067,.078,top)
		k.beam(tail_edge,tail_corner,.117,.13,top)
		k.beam(b,head,.119,.095,D)
		k.beam(corner,tail_corner,.046,.047,top)
		k.beam(edge,tail_edge,.046,.025,SILVER)
		k.box(side*.869+Y*.337+Z*.008,Vector3(.051,.091,1.702),D if estate else pigment)
		k.box(side*.868+Y*.829+Z*.092,Vector3(.019,.028,1.84),SUN if taxi else pigment.lightened(.13))
		for z in [.119,1.021]:
			k.box(Vector3(s*.862,.796,z),Vector3(.041,.043,.179),SILVER)
		k.box(Vector3(s*.866,.594,.262),Vector3(.014,.503,.016),pigment.darkened(.49))
		k.beam(edge+Y*.096,edge+side*.17+Y*.106,.034,.055,D)
		k.box(edge+side*.163+Y*.128,Vector3(.172,.109,.128),top)
		k.box(edge+side*.163+Y*.128+Z*.068,Vector3(.147,.081,.014),SKY)
		# Headlamps wrap around the corners, red lens plus amber signal.
		k.box(side*.58+Y*.757-Z*1.985,Vector3(.369,.129,.059),LENS,Basis(Y,-s*.141))
		k.box(side*.775+Y*.765-Z*1.872,Vector3(.097,.12,.245),SUN,Basis(Y,-s*.363))
		k.box(side*.536+Y*.423-Z*1.981,Vector3(.184,.123,.056),D)
		k.box(side*.536+Y*.433-Z*2.013,Vector3(.107,.059,.023),SHINE)
		k.box(side*.597+Y*.771+Z*1.979,Vector3(.374,.193,.057),LOW,Basis(Y,s*.126))
		k.box(side*.737+Y*.786+Z*1.937,Vector3(.147,.184,.112),TAIL,Basis(Y,s*.388))
		k.box(side*.573+Y*.797+Z*2.01,Vector3(.27,.045,.021),TAIL)
		k.box(side*.482+Y*.714+Z*2.019,Vector3(.126,.051,.015),SHINE)
		k.box(side*.602+Y*.38+Z*1.986,Vector3(.156,.046,.027),LOW)
		if estate:
			k.box(side*.564+Y*(high+.029)+Z*(tail+nose)*.5,Vector3(.064,.076,tail-nose-.187),D)
	for z1:float in [-1.,1.]:
		var lower:=Vector3(.0,.941,dash if z1<0. else rear)
		var upper:=Vector3(.0,glass_top,nose if z1<0. else tail)
		var norm:=Vector3(.0,absf(lower.z-upper.z),z1*(glass_top-.941)).normalized()
		k.gradient(lower-X*.768,lower+X*.768,upper+X*.672,upper-X*.672,SMOKE,SKY,norm)
	k.box(-Z*2.014+Y*.614,Vector3(.829,.297,.037),D)
	for h in [.572,.638,.718]:
		k.box(-Z*2.038+Y*h,Vector3(.787,.021,.018),METAL if h<.685 else SILVER)
	k.box(-Z*2.054+Y*.704,Vector3(.082,.082,.022),SHINE,Basis(Z,.785))
	k.box(Z*2.014+Y*.673,Vector3(.695,.027,.027),SILVER)
	k.box(Z*2.014+Y*.796,Vector3(.089,.073,.028),SHINE)
	k.cylinder(X*.474+Y*.226+Z*1.835,X*.474+Y*.226+Z*1.984,.051,METAL,8)
	if taxi:
		k.box(Y*(high+.133)+Z*.03,Vector3(.437,.184,.222),SUN)
		k.box(Y*(high+.057)+Z*.03,Vector3(.495,.056,.264),D)
		for i in range(4):k.box(Y*(high+.142)+Z*.146+X*(i-1.5)*.078,Vector3(.038,.081,.013),D)
		for side:float in [-1.,1.]:
			k.box(Vector3(.875*side,.657,-.389),Vector3(.017,.154,.338),SUN)
			for i in range(3):k.box(Vector3(.887*side,.67,-.472+.078*i),Vector3(.012,.063,.067),D)
	plate(k,2.017,.553,taxi)
	plate(k,-2.044,.437,taxi)
	wheels(k,false)

static func coach(k:Kit) -> void:
	var maroon:=Color("#8a2529")
	Shape.loft(k,[[-5.222,1.734,1.115,1.214],[-5.157,1.696,1.21,1.273],[-4.827,1.68,1.218,1.31],[4.98,1.68,1.218,1.31],[5.155,1.7,1.193,1.273],[5.221,1.738,1.084,1.202]],RED,.16,20)
	k.box(Y*1.094,Vector3(2.459,.116,10.232),Color("#edc25b"))
	k.box(Y*2.986,Vector3(2.36,.127,10.124),SILVER)
	k.box(Y*3.152+Z*.619,Vector3(1.933,.286,3.49),Color("#e0d6c4"))
	for i in range(5):
		k.box(Y*3.302+Z*(-.375+i*.359),Vector3(1.308,.032,.197),METAL)
	k.box(Y*2.137-Z*5.225,Vector3(2.241,1.413,.054),D)
	k.gradient(Vector3(-1.046,1.532,-5.26),Vector3(1.046,1.532,-5.26),Vector3(1.046,2.477,-5.26),Vector3(-1.046,2.477,-5.26),SMOKE,SKY,-Z)
	k.box(Y*1.989-Z*5.271,Vector3(.059,.989,.031),D)
	k.box(Y*2.657-Z*5.269,Vector3(2.094,.246,.039),D)
	# Amber dot-matrix route number, drawn as a single mesh.
	for i in range(2):
		var digits:Array=([7,6,5,2,3] if i==0 else [7,2,2,2,7])
		for j in range(5):
			for b in range(3):
				if not (int(digits[j]) & (4>>b)):continue
				k.box(Vector3(-.968+i*.196+b*.054,2.741-j*.041,-5.298),Vector3(.046,.031,.016),SUN)
	for i in range(12):
		k.box(Vector3(-.412+i*.099,2.678,-5.301),Vector3(.046,.054+(i%3)*.039,.022),SUN)
	k.box(Y*2.089+Z*5.228,Vector3(2.064,1.081,.039),D)
	k.box(Y*2.089+Z*5.25,Vector3(1.98,.978,.014),SMOKE)
	k.box(Y*1.41+Z*5.231,Vector3(1.723,.152,.05),Color("#efae56"))
	for i in range(4):
		k.box(Y*(.746+i*.114)-Z*5.24,Vector3(1.427,.062,.027),maroon)
		k.box(Y*(.739+i*.085)+Z*5.245,Vector3(1.286,.047,.039),D)
	for s:float in [-1.,1.]:
		var side:=X*s
		for j in range(10):
			var z:=-4.428+j*.984
			k.box(side*1.219+Y*2.109+Z*z,Vector3(.048,1.217,.978),D)
			k.box(side*1.249+Y*2.151+Z*z,Vector3(.016,1.036,.9),SMOKE if j%3 else SKY)
			k.box(side*1.261+Y*2.313+Z*z,Vector3(.022,.048,.909),METAL)
			k.box(side*1.258+Y*1.837+Z*z,Vector3(.021,.052,.948),METAL)
		if s<0.:
			for i in [-3.713,2.411]:
				k.box(side*1.268+Y*1.482+Z*i,Vector3(.039,2.412,1.164),D)
				k.box(side*1.293+Y*1.68+Z*i,Vector3(.025,1.916,1.044),SMOKE)
				k.box(side*1.316+Y*1.49+Z*i,Vector3(.034,2.382,.067),METAL)
				k.box(side*1.301+Y*.381+Z*i,Vector3(.046,.092,1.186),SUN)
		k.beam(side*1.137+Y*2.699-Z*4.89,side*1.417+Y*2.417-Z*5.163,.078,.078,D)
		k.box(side*1.402+Y*2.249-Z*5.183,Vector3(.148,.434,.188),D)
		k.box(side*1.399+Y*2.26-Z*5.079,Vector3(.133,.381,.024),SKY)
		k.box(side*1.22+Y*.711+Z*4.224,Vector3(.076,.427,1.034),SILVER)
		k.box(side*1.22+Y*.71+Z*.0,Vector3(.054,.429,2.498),maroon)
		k.box(side*.953+Y*.886-Z*5.235,Vector3(.356,.478,.053),D)
		k.box(side*.951+Y*.782-Z*5.269,Vector3(.294,.137,.025),LENS)
		k.box(side*.944+Y*1.029-Z*5.276,Vector3(.309,.067,.018),SUN)
		k.box(side*.978+Y*.95+Z*5.236,Vector3(.321,.559,.044),LOW)
		k.box(side*.978+Y*.788+Z*5.263,Vector3(.302,.154,.031),TAIL)
		k.box(side*.978+Y*1.141+Z*5.268,Vector3(.295,.109,.021),SUN)
		k.box(Y*.418+Z*s*5.17,Vector3(2.308,.241,.26),METAL)
		k.box(Y*.449+Z*s*5.299,Vector3(2.215,.066,.035),D)
		plate(k,s*5.312,.459,true)
	wheels(k,true)

static func lamp_plane(kind:int,braking:bool) -> Vector3:
	if kind==1:return Vector3(.955,.785,5.288 if braking else -5.29)
	return Vector3(.582,.772,2.029 if braking else -2.036)

static func beams(kind:int,braking:bool) -> ArrayMesh:
	var key:=31+kind+15*int(braking)
	if cache.has(key):return cache[key]
	var kit:=Kit.new()
	if kind in [Commuter.TRIKE,Commuter.SCOOTER]:
		var colour:=Color("#ff3728") if braking else LENS
		if kind==Commuter.TRIKE:
			for s:float in [-1.,1.]:
				if braking:kit.box(Vector3(s*.472,.646,1.238),Vector3(.137,.091,.015),colour)
				else:
					var at:=Vector3(s*.317,.795,-1.254)
					kit.cylinder(at,at-Z*.01,.092,colour,10)
		else:
			kit.box(Vector3(.0,.659,.912) if braking else Vector3(.0,1.118,-.645),Vector3(.211,.099,.015),colour)
		cache[key]=kit.build(Kit.solid(.414,.056,true))
		return cache[key]
	var bus:=kind==1
	var p:=lamp_plane(kind,braking)
	for side:float in [-1.,1.]:
		var at:=p*Vector3(side,1.,1.)
		var colour:=Color("#ff3527") if braking else Color("#ffefca")
		kit.box(at,Vector3(.291,.139 if braking else .091,.012),colour)
		if braking:
			kit.box(at+Y*.033,Vector3(.266,.047,.018),Color("#ffb668"))
		else:kit.box(at,Vector3(.211,.055,.018),Color.WHITE)
	if braking:
		var bar:=Vector3(.0,2.787,5.245) if bus else Vector3(.0,.844,1.983)
		kit.box(bar,Vector3(.527,.054,.04),Color("#ff6544"))
	var built:=kit.build(Kit.solid(.48,.12,true))
	cache[key]=built
	return built
