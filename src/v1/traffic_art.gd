extends RefCounted
## Low-cost shared Indian street models, with road-level origins.
const Kit=preload("res://src/presentation/mesh_kit.gd")
const X:=Vector3.RIGHT
const Y:=Vector3.UP
const Z:=Vector3.BACK
const D:=Color("#181a23")
const SILVER:=Color("#b7b6ae")
const SMOKE:=Color("#263945")
const SUN:=Color("#ffb623")
const RED:=Color("#bb292c")
const PAINT:=[Color("#d9ccad"),Color("#378283"),Color("#c34f38"),Color("#725576"),Color("#45638d")]
static var cache:Dictionary={}

static func mesh(kind:int) -> ArrayMesh:
	if cache.has(kind):return cache[kind]
	var k:=Kit.new()
	var bus:=kind==1
	var taxi:=kind==0
	var pigment:Color=RED if bus else (D if taxi else PAINT[(kind-2)%PAINT.size()])
	var radius:=.474 if bus else .302
	if bus:
		k.box(Y*1.66,Vector3(2.43,2.61,10.45),pigment)
		k.box(Y*2.17,Vector3(2.441,1.23,10.466),SMOKE)
		k.box(Y*1.15,Vector3(2.45,.14,10.46),Color("#edbd5a"))
		k.box(Y*2.981,Vector3(2.4,.096,10.28),SILVER)
		k.box(Y*3.17+Z*.65,Vector3(1.86,.32,3.4),Color("#eedfc2"))
		k.box(Y*2.626-Z*5.239,Vector3(2.24,.283,.025),D)
		for i in range(15):
			k.box(Vector3(-.92+i*.078,2.62,-5.255),Vector3(.045,.074+(i%3)*.018,.012),SUN)
		for side in [-1.,1.]:
			for i in range(10):
				k.box(Vector3(side*1.226,2.18,-4.99+1.077*i),Vector3(.03,1.27,.072),D)
			for i in [-3.46,2.67]:
				k.box(Vector3(side*1.227,1.514,i),Vector3(.04,2.405,1.14),SMOKE)
				k.box(Vector3(side*1.258,1.514,i),Vector3(.025,2.41,.042),D)
			k.box(Vector3(1.365*side,2.16,-5.08),Vector3(.158,.445,.213),D)
			k.box(Vector3(1.251*side,.72,4.21),Vector3(.048,.49,1.136),Color("#ede8d2"))
	else:
		k.box(Y*.553,Vector3(1.727,.738,3.872),pigment)
		k.box(Y*.516,Vector3(1.634,.486,4.01),pigment)
		k.box(Vector3(0,1.155,.317),Vector3(1.516,.541,2.05),SMOKE)
		k.box(Vector3(0,1.455,.325),Vector3(1.538,.101,2.),SUN if taxi else pigment)
		k.box(Vector3(0,1.172,-.905),Vector3(1.505,.072,.725),SMOKE,Basis(X,-.826))
		k.box(Vector3(0,1.19,1.516),Vector3(1.505,.067,.674),SMOKE,Basis(X,.935))
		k.box(Vector3(0,.45,-2.016),Vector3(.884,.224,.032),D)
		k.box(Vector3(0,.296,-2.011),Vector3(1.45,.044,.032),SILVER)
		for side in [-1.,1.]:
			k.box(Vector3(.767*side,1.16,.26),Vector3(.052,.565,.064),D)
			k.box(Vector3(.907*side,1.044,-.78),Vector3(.215,.126,.182),pigment)
			for z in [-.666,1.26]:
				k.box(Vector3(.781*side,1.13,z),Vector3(.057,.598,.075),SUN if taxi else pigment)
			k.box(Vector3(.867*side,.327,0),Vector3(.041,.043,1.851),SILVER)
		if taxi:k.box(Y*1.591,Vector3(.432,.184,.222),SUN)
	for side in [-1.,1.]:
		var w:=.986 if bus else .593
		var z:=5.244 if bus else 2.013
		k.box(Vector3(side*w,.782,-z),Vector3(.333,.125,.048),Color("#ffedc0"))
		k.box(Vector3(side*w,.782,z),Vector3(.338,.204,.048),Color("#e52721"))
		k.box(Vector3(0,.477,side*z),Vector3(.482,.123,.04),SUN if taxi or bus else Color.WHITE)
		for axle in [-1.,1.]:
			var point:=Vector3(side*(1.09 if bus else .78),radius,axle*(3.13 if bus else 1.198))
			k.cylinder(point-X*side*.142,point+X*side*.124,radius,D,14)
			k.cylinder(point+X*side*.123,point+X*side*.13,radius*.657,SILVER,10)
			k.cylinder(point+X*side*.13,point+X*side*.138,radius*.285,D,10)
	var built:=k.build(Kit.solid(.54,.135))
	cache[kind]=built
	return built

static func beams(bus:bool,braking:bool) -> ArrayMesh:
	var key:=31+int(bus)+2*int(braking)
	if cache.has(key):return cache[key]
	var kit:=Kit.new()
	for side:float in [-1.,1.]:
		var z:=(5.273 if bus else 2.042)*(1. if braking else -1.)
		var p:=Vector3((.985 if bus else .592)*side,.782,z)
		var colour:=Color("#ff3527") if braking else Color("#ffefca")
		kit.box(p,Vector3(.324,.158 if braking else .11,.02),colour)
		if braking:
			kit.box(p+Y*.034,Vector3(.296,.053,.026),Color("#ffb668"))
		else:kit.box(p,Vector3(.213,.072,.027),Color.WHITE)
	if braking:
		kit.box(Vector3(0.,2.801 if bus else 1.31,5.248 if bus else 1.436),Vector3(.529,.063,.034),Color("#ff6544"))
	var built:=kit.build(Kit.solid(.48,.12,true))
	cache[key]=built
	return built
