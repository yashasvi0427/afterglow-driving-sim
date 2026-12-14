extends RefCounted
## Shared street-side parts for the OSM rail and construction geometry.
## Everything is instanced. Local Z runs along the rail or perimeter.
const Kit=preload("res://src/presentation/mesh_kit.gd")
const X:=Vector3.RIGHT
const Y:=Vector3.UP
const Z:=Vector3.BACK
const DARK:=Color("#242736")
const GREY:=Color("#675c55")
const CREAM:=Color("#f2e0be")
const INK:=Color("#283746")
const JADE:=Color("#327571")
const SAFETY:=Color("#eca43b")
const CARMINE:=Color("#a03863")
const BRIGHT:=Color("#ddd4be")
const CONCRETE:=Color("#afa28d")
const STEEL:=Color("#4b5961")
const METAL:=Color("#adaeb0")
const TILE:=Color("#498192")
const TYPES:=["rail","platform","mast","local","site","fence","crane","shed"]

static func generate(meshes:Dictionary,material:Material) -> void:
	var route:=Kit.new()
	# Ballast and rails stay below asphalt at the occasional crossing.
	route.box(-Y*.082,Vector3(3.782,.032,12.015),GREY)
	for i in range(13):
		route.box(Vector3(0.,-.051,(i-6)*.926),Vector3(2.665,.025,.248),CONCRETE)
	for s:float in [-1.,1.]:
		route.box(X*s*.837-Y*.027,Vector3(.105,.047,12.012),METAL)
	meshes["rail"]=route.build(material)
	var mast:=Kit.new()
	mast.box(Y*3.719,Vector3(.242,7.76,.194),STEEL)
	mast.box(Y*6.217-X*1.2,Vector3(2.61,.124,.121),STEEL)
	mast.beam(Y*7.46,Y*6.218-X*2.386,.073,.073,STEEL)
	mast.box(Y*5.972-X*2.237,Vector3(.128,.488,.087),DARK)
	mast.box(Y*2.018,Vector3(.268,.322,.258),SAFETY)
	meshes["mast"]=mast.build(material)
	for roof:bool in [false,true]:
		var platform:=Kit.new()
		platform.box(Y*.392,Vector3(6.,1.023,16.014),CONCRETE)
		platform.box(Y*.886,Vector3(6.125,.162,16.014),CREAM)
		for s:float in [-1.,1.]:
			platform.box(X*2.67*s+Y*.972,Vector3(.105,.017,16.),SAFETY)
			platform.box(X*3.071*s+Y*.722,Vector3(.051,.23,16.),Color("#ac4a34"))
			if roof:
				var post:=Z*s*4.
				platform.box(Y*2.768+post,Vector3(.303,3.986,.265),STEEL)
				for w:float in [-1.,1.]:
					platform.beam(post+Y*3.83,post+Y*4.549+X*w*2.489,.114,.124,STEEL)
					platform.box(Y*4.818+X*w*1.55,Vector3(3.147,.172,16.015),TILE,Basis(Z,-w*.126))
				platform.box(X*s*3.095+Y*4.52,Vector3(.137,.287,16.),BRIGHT)
				platform.box(Y*4.22+post,Vector3(.174,.603,1.231),JADE)
		meshes["platform" if not roof else "covered"]=platform.build(material)
	meshes["local"]=suburban().build(material)
	for site:bool in [false,true]:
		var k:=Kit.new()
		k.box(Y*.149,Vector3(.23,.584,10.04),CONCRETE)
		if site:
			k.box(Y*1.371,Vector3(.138,2.78,10.036),Color("#467683"))
			k.box(Y*2.42,Vector3(.167,.17,10.04),CREAM)
			k.box(Y*.517,Vector3(.16,.261,10.04),SAFETY)
			for i in range(10):k.box(Y*1.382+Z*(i-4.5),Vector3(.16,2.76,.052),STEEL)
		else:
			for i in range(26):k.box(Y*1.214+Z*((i-12.5)*.3846),Vector3(.057,1.675,.054),JADE)
			for h in [.754,1.676,2.046]:k.box(Y*h,Vector3(.127,.085,10.036),STEEL)
		k.box(Y*1.366+Z*4.93,Vector3(.237,3.07 if site else 2.218,.175),CONCRETE)
		meshes["site" if site else "fence"]=k.build(material)
	var port:=Kit.new()
	port.box(Y*1.197,Vector3(2.924,2.612,8.),Color("#a54935"))
	port.box(Y*2.479,Vector3(2.971,.124,8.057),BRIGHT)
	for i in range(14):port.box(Y*1.108+Z*(i-6.5)*.568,Vector3(2.978,2.373,.079),Color("#be7050"))
	meshes["shed"]=port.build(material)
	meshes["crane"]=crane().build(material)

static func suburban() -> Kit:
	var coach:=Kit.new()
	coach.box(Y*.937,Vector3(2.65,.51,17.95),DARK)
	coach.box(Y*2.48,Vector3(3.122,2.656,18.26),CREAM)
	coach.box(Y*1.554,Vector3(3.14,.744,18.27),CARMINE)
	coach.box(Y*3.8,Vector3(3.027,.187,18.24),CONCRETE)
	coach.box(Y*3.959,Vector3(2.567,.212,18.14),METAL)
	for s:float in [-1.,1.]:
		coach.box(Z*s*5.665+Y*.523,Vector3(2.877,.951,3.231),DARK)
		coach.box(Z*s*9.156+Y*2.672,Vector3(3.082,1.918,.121),SAFETY)
		coach.box(Z*s*9.225+Y*2.876,Vector3(2.811,.878,.095),INK)
		coach.box(Z*s*9.282+Y*2.876,Vector3(.104,.917,.039),GREY)
		coach.box(Z*s*9.282+Y*2.13,Vector3(.37,.341,.132),BRIGHT)
		coach.box(Z*s*9.24+Y*1.167,Vector3(2.5,.304,.16),DARK)
		coach.box(X*s*1.567+Y*2.185,Vector3(.045,.114,18.287),CARMINE)
		coach.box(X*s*1.567+Y*3.553,Vector3(.045,.127,18.266),CARMINE)
		for j in range(16):
			var pos:=X*s*1.571+Z*(j-7.5)*1.122
			if j in [1,5,10,14]:
				coach.box(pos+Y*2.325,Vector3(.08,2.359,1.221),STEEL)
				coach.box(pos+Y*2.812,Vector3(.108,.902,.915),INK)
				coach.box(pos+Y*2.302,Vector3(.139,2.325,.064),CONCRETE)
			else:
				coach.box(pos+Y*2.862,Vector3(.061,.924,.859),INK)
				coach.box(pos+Y*2.722,Vector3(.069,.038,.854),METAL)
	return coach

static func crane() -> Kit:
	var tower:=Kit.new()
	tower.box(Y*.961,Vector3(4.36,2.28,4.36),CONCRETE)
	tower.box(Y*36.53,Vector3(3.13,1.084,3.63),SAFETY)
	tower.box(Y*37.062+X*1.824,Vector3(1.79,2.636,2.464),SAFETY)
	tower.box(Y*37.603+X*1.824,Vector3(1.826,1.124,2.501),INK)
	for side:float in [-1.,1.]:
		var x:=1.059*side
		for g:float in [-1.,1.]:
			tower.box(Vector3(x,18.,g*1.059),Vector3(.208,36.,.208),SAFETY)
		for k in range(12):
			var pos:=Y*3.*k+X*x
			var bias:=1.059 if k%2==0 else -1.059
			tower.beam(pos-Z*bias,pos+Z*bias+Y*3.,.114,.127,SAFETY)
			tower.beam(Y*(3.*k)+Z*x-X*bias,Y*(3.*k+3.)+Z*x+X*bias,.109,.106,SAFETY)
		tower.beam(Vector3(.0,36.3,3.12*side),Y*44.2,.259,.239,SAFETY)
		tower.beam(Y*44.1,Vector3(.0,38.1,14.*side),.076,.076,DARK)
	tower.box(Y*37.36+Z*8.65,Vector3(1.309,.392,48.),SAFETY)
	tower.box(Y*38.532+Z*8.65,Vector3(.221,.17,48.),SAFETY)
	for i in range(24):
		tower.beam(Y*37.42+Z*(-15.35+2.*i),Y*38.55+Z*(-14.35+2.*i),.128,.129,SAFETY)
	tower.box(Y*37.59-Z*13.92,Vector3(2.14,2.737,3.615),CONCRETE)
	tower.beam(Y*44.14,Y*38.572+Z*28.,.068,.068,DARK)
	tower.beam(Y*37.17+Z*24.,Y*21.273+Z*24.,.053,.053,STEEL)
	tower.box(Y*20.72+Z*24.,Vector3(.652,.952,.887),SAFETY)
	return tower

static func frame(row:Array) -> Transform3D:
	var dir:=Vector3(row[2],0.,row[3]).normalized()
	return Transform3D(Basis(Y.cross(dir),Y,dir),Vector3(row[0],.0,row[1]))

static func batches(d:Dictionary,groups:Dictionary) -> void:
	for tag:String in TYPES:
		for row:Array in d.get(tag,[]):
			var scale:=Vector3.ONE
			var id:=tag
			var span:=float(row[4])
			match tag:
				"rail":scale.z=span/12.
				"local":scale.z=span/18.38
				"platform":
					if int(row[6]):id="covered"
					scale=Vector3(float(row[5])/6.,1.,span/16.)
				"site","fence":scale.z=span/10.
				"shed":scale.z=span/8.
				"crane":scale*=float(row[5])
			if not groups.has(id):groups[id]=[]
			groups[id].append(frame(row).scaled_local(scale))

static func barriers(d:Dictionary,pieces:Kit) -> void:
	for tag:String in ["site","fence"]:
		for row:Array in d.get(tag,[]):
			var pose:=frame(row)
			var y:=1.357 if tag=="site" else 1.029
			pieces.box(pose.origin+Y*y,Vector3(.186,2.*y,float(row[4])+.014),CREAM,pose.basis)
