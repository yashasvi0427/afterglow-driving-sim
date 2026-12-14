extends RefCounted
## Lightweight traffic-only models. These share the lane planner with cars.
## No assumptions about player motorcycle springs or the car powertrains.
const Kit=preload("res://src/presentation/mesh_kit.gd")
const Form=preload("res://src/v1/forms.gd")
const X:=Vector3.RIGHT
const Y:=Vector3.UP
const Z:=Vector3.BACK
const BLACK:=Color("#191b24")
const HOOD:=Color("#33313a")
const SUN:=Color("#ffb51c")
const GLASS:=Color("#385261")
const CHROME:=Color("#cec5ac")
const IRON:=Color("#73727a")
const SKIN:=Color("#995538")
const LIGHT:=Color("#ffebbf")
const RED:=Color("#c9252e")
const DENIM:=Color("#243044")
const TEAL:=Color("#30757e")
const PAINT:=Color("#9e3225")
const TRIKE:=7
const SCOOTER:=8

static func commuter_wheel(k:Kit,p:Vector3,axle:float=.081,r:float=.226) -> void:
	k.cylinder(p-X*axle,p+X*axle,r,BLACK,15)
	k.cylinder(p-X*(axle+.008),p+X*(axle+.008),.665*r,IRON,12)
	k.cylinder(p-X*(axle+.012),p+X*(axle+.012),.541*r,BLACK,12)
	k.cylinder(p-X*(axle+.019),p+X*(axle+.019),.268*r,CHROME,10)

static func autorickshaw(k:Kit) -> void:
	# Black and yellow three-wheeler with open sides, a single front
	# fork and a separate canvas canopy slung over the passenger bench.
	commuter_wheel(k,Vector3(.0,.226,-.966))
	k.cylinder(Y*.33-Z*.935,Y*.777-Z*.859,.063,IRON,7)
	k.box(Vector3(0.,.29,.015),Vector3(1.154,.128,2.137),BLACK)
	k.box(Vector3(0.,.559,.797),Vector3(1.236,.527,.818),HOOD)
	k.box(Vector3(0.,.948,1.162),Vector3(1.197,.426,.133),BLACK)
	k.box(Vector3(.0,.672,.713),Vector3(1.093,.156,.583),Color("#854635"))
	k.box(Vector3(.0,.869,.994),Vector3(1.093,.433,.114),Color("#854635"),Basis(X,.114))
	k.box(Vector3(.0,.77,.048),Vector3(1.019,.698,.097),BLACK)
	k.box(Vector3(.0,.589,-.23),Vector3(.621,.191,.525),HOOD)
	Form.loft(k,[[-1.231,.784,.312,.138],[-1.172,.755,.49,.219],[-.958,.793,.563,.309],[-.779,.778,.577,.297]],BLACK,.486,12)
	k.box(Vector3(0.,1.052,-.913),Vector3(1.071,.128,.253),SUN,Basis(X,.084))
	k.box(Vector3(.0,1.333,-.907),Vector3(1.029,.499,.047),GLASS,Basis(X,.218))
	k.beam(Vector3(.0,1.057,-.996),Vector3(.0,1.576,-.858),.041,.041,HOOD)
	Form.loft(k,[[-.966,1.603,.501,.056],[-.868,1.633,.589,.117],[-.61,1.664,.627,.145],[.714,1.669,.634,.147],[1.099,1.627,.627,.146],[1.204,1.563,.511,.074]],SUN,.563,16)
	k.box(Vector3(.0,1.329,1.154),Vector3(1.111,.519,.096),SUN)
	k.box(Vector3(.0,1.362,1.211),Vector3(.708,.261,.032),BLACK)
	k.box(Vector3(.0,1.357,1.232),Vector3(.633,.223,.021),GLASS)
	k.box(Vector3(.0,1.069,1.239),Vector3(1.097,.096,.059),SUN)
	for s:float in [-1.,1.]:
		var side:=X*s
		commuter_wheel(k,side*.543+Vector3(.0,.226,.772))
		k.box(side*.587+Y*.484+Z*.796,Vector3(.162,.133,.682),BLACK)
		k.box(side*.592+Y*.396-Z*.28,Vector3(.092,.112,1.344),SUN)
		for z in [-.02,1.027]:
			k.beam(side*.541+Y*.417+Z*z,side*.59+Y*1.629+Z*z,.062,.066,BLACK)
			k.beam(side*.532+Y*.446+Z*z,side*.559+Y*1.527+Z*z,.067,.049,CHROME)
		k.beam(side*.52+Y*1.041-Z*.977,side*.542+Y*1.589-Z*.866,.078,.091,SUN)
		k.beam(side*.512+Y*1.063-Z*.939,side*.686+Y*1.28-Z*.943,.027,.026,CHROME)
		k.box(side*.693+Y*1.287-Z*.939,Vector3(.112,.123,.086),BLACK)
		k.box(side*.602+Y*.818+Z*.485,Vector3(.047,.054,1.089),CHROME)
		k.box(side*.608+Y*1.536+Z*.076,Vector3(.036,.068,1.916),HOOD)
		k.cylinder(side*.317+Y*.795-Z*1.174,side*.317+Y*.795-Z*1.242,.119,IRON,10)
		k.cylinder(side*.317+Y*.795-Z*1.243,side*.317+Y*.795-Z*1.251,.092,LIGHT,10)
		k.box(side*.472+Y*.676+Z*1.213,Vector3(.151,.203,.026),RED)
		k.box(side*.472+Y*.744+Z*1.229,Vector3(.12,.047,.014),SUN)
		k.beam(side*.142+Y*1.187-Z*.21,side*.227+Y*.995-Z*.423,.123,.116,Color("#c69d6a"))
		k.beam(side*.227+Y*.995-Z*.423,side*.218+Y*.994-Z*.668,.087,.085,SKIN)
	for i in range(4):
		k.box(Vector3(.0,.644+i*.039,1.221),Vector3(.641,.015,.024),BLACK)
	k.box(Vector3(.0,.501,1.236),Vector3(.435,.129,.036),SUN)
	k.box(Vector3(.0,.874,-1.229),Vector3(.342,.092,.036),SUN)
	k.box(Y*.978-Z*.237,Vector3(.325,.506,.235),Color("#c69d6a"))
	Form.ellipsoid(k,Y*1.352-Z*.272,Vector3(.104,.137,.108),SKIN,Basis.IDENTITY,8,5)
	Form.ellipsoid(k,Y*1.432-Z*.258,Vector3(.112,.078,.122),BLACK,Basis.IDENTITY,8,4)

static func scooter(k:Kit) -> void:
	for z in [-.67,.638]:commuter_wheel(k,Vector3(.0,.256,z),.071,.256)
	k.box(Y*.224+Z*.143,Vector3(.44,.127,1.157),BLACK)
	k.box(Y*.341+Z*.34,Vector3(.403,.176,.526),IRON)
	Form.loft(k,[[-.08,.513,.152,.17],[.176,.54,.259,.215],[.674,.581,.248,.159],[.873,.612,.169,.077]],PAINT,.716,12)
	Form.loft(k,[[-.129,.716,.161,.053],[.217,.733,.231,.071],[.754,.773,.177,.072]],BLACK,.638,12)
	k.box(Vector3(.0,.79,-.537),Vector3(.418,.814,.167),PAINT,Basis(X,.259))
	k.box(Vector3(.0,.538,-.665),Vector3(.216,.122,.492),PAINT)
	k.box(Vector3(.0,1.12,-.498),Vector3(.396,.162,.214),PAINT)
	k.box(Vector3(.0,1.118,-.615),Vector3(.187,.117,.043),LIGHT)
	k.box(Vector3(.0,.659,.873),Vector3(.292,.122,.064),RED)
	k.box(Y*.511+Z*.862,Vector3(.234,.122,.04),CHROME)
	k.cylinder(-X*.356+Y*1.118-Z*.478,X*.356+Y*1.118-Z*.478,.037,BLACK,8)
	k.cylinder(Y*.786+Z*.082,Y*1.255-Z*.041,.19,TEAL,10,.222)
	Form.ellipsoid(k,Y*1.524-Z*.085,Vector3(.171,.181,.204),BLACK,Basis.IDENTITY,10,6)
	Form.ellipsoid(k,Y*1.529-Z*.147,Vector3(.168,.111,.175),GLASS,Basis.IDENTITY,10,5)
	for s:float in [-1.,1.]:
		var side:=X*s
		k.cylinder(side*.198+Y*1.259-Z*.042,side*.266+Y*1.049-Z*.181,.088,TEAL,7,.072)
		k.cylinder(side*.266+Y*1.049-Z*.181,side*.301+Y*1.118-Z*.477,.063,TEAL,7,.036)
		k.cylinder(side*.156+Y*.791+Z*.071,side*.203+Y*.624-Z*.271,.117,DENIM,7,.092)
		k.cylinder(side*.203+Y*.624-Z*.271,side*.211+Y*.303-Z*.163,.094,DENIM,7,.066)
		k.box(side*.211+Y*.287-Z*.207,Vector3(.128,.096,.228),BLACK)
		k.beam(side*.247+Y*1.131-Z*.515,side*.363+Y*1.309-Z*.511,.019,.024,CHROME)
		k.box(side*.363+Y*1.314-Z*.523,Vector3(.124,.078,.074),BLACK)
