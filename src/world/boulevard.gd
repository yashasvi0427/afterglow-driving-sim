extends "res://src/world/site.gd"
## Road furniture is interpretive. Each lot and each direction use the same
## road basis as the physical surfaces. Bold lettering uses original signs.
const Trees=preload("res://src/world/trees.gd")
const Road=preload("res://src/world/road.gd")
const Halo=preload("res://src/presentation/halo.gdshader")
const POLE:=Color("#595454")
const POLE_TOP:=Color("#87817a")
const AMBER:=Color("#ffac31")
const FIRE:=Color("#ffd389")
const DARK:=Color("#1a2530")
const STONE:=Color("#c0ad95")
const BROWN:=Color("#9f6446")
const PINK:=Color("#e43f71")
const LEAF:=Color("#62722e")
const SIGN:=Color("#126e68")
const HEAD:=Color("#344351")
const PAINT:=Color("#e1d5b7")
var track:Course
var asphalt:Road
var grove:=Trees.new()
var glow_air:=ShaderMaterial.new()
var props:=Kit.new()
var bulbs:=Kit.new()
var detail:=Kit.new()
var signs:=Kit.new()
var collisions:=Kit.new()
var halo:=Kit.new()
var hedges:=Kit.new()
var sprigs:=Kit.new()
var id:=0

func setup(road: Road) -> void:
	name="Queen's Necklace"
	track=road.track
	asphalt=road
	random.seed=41117
	glow_air.shader=Halo
	grove.name="Canopy"
	add_child(grove)
	grove.prepare()
	lining()
	var s:=26.4
	while s<track.length-12.:
		var edge:=-track.value(track.left,s)
		var left:=-edge
		var right:=track.value(track.other,s)-track.value(track.right,s)
		var outer:=track.value(track.other,s)+track.value(track.right,s)
		if not track.in_gap(s,3.15):
			streetlight(s,(left+right)*.5)
			if minf(median_width(s-8.),minf(median_width(s),median_width(s+8.)))>1.735 and not track.in_gap(s,13.):
				bed(s-11.,s-1.)
				bed(s+1.,s+11.)
		if not track.in_gap(s,8.5) and not track.crossing(s,false,6.) and not track.crossing(s,true,6.):
			if id%2==0: seat(s,edge-6.42)
			else: seat(s,outer+2.98,true)
			if id%4==1: bin_at(s+2.9,edge-6.97)
			if id%3==0: drain(s,edge+.335)
		if id%4==3: flush()
		id+=1
		s+=31.35
	junctions()
	flush()

func median_width(d:float) -> float:
	return track.value(track.other,d)-track.value(track.right,d)-track.value(track.left,d)

func flush() -> void:
	part(props,"Steel and stone",matte,540.)
	part(detail,"Trim",matte,158.,false)
	part(halo,"Light spill",glow_air,365.,false)
	part(bulbs,"LEDs",glow,680.,false)
	part(hedges,"Median garden",both,283.)
	part(sprigs,"Bougainvillea",grove.foliage,138.,false)
	part(signs,"Enamel",matte,304.)
	asphalt.hit_mesh(collisions,4,"Promenade furniture")
	props=Kit.new()
	bulbs=Kit.new()
	detail=Kit.new()
	signs=Kit.new()
	collisions=Kit.new()
	halo=Kit.new()
	hedges=Kit.new()
	sprigs=Kit.new()

func lining() -> void:
	var s:=9.
	var i:=0
	while s<track.length-9.:
		var outer:=track.value(track.other,s)+track.value(track.right,s)
		var edge:=-track.value(track.left,s)
		var land:=outer+random.randf_range(1.58,3.06)
		var side:=edge-random.randf_range(.876,1.596)
		if not track.in_gap(s,4.8) and not track.crossing(s,false,8.2) and absf(s-1023.)>61. and absf(s-350.)>12.:
			plant(s,land,1 if i%5==2 else 0)
			if i%5==3: plant(s+5.64,outer+7.4,0)
		# Keep long, open views across the bay and clear the scripted kerb run.
		if not track.in_gap(s,8.82) and not track.crossing(s,true,6.) and (s<201. or s>301.) and absf(s-1004.)>40.:
			if i%6==0 or i%6==3:
				plant(s,side,0 if i%4!=0 else 1,.93)
			elif i%9==2 and s<2000.:
				plant(s,side,1)
		if i%5==2 and not track.in_gap(s,5.5) and not track.crossing(s,false,7.):
			var p:=track.at(s,outer+3.87,.126)
			var basis:=track.basis_at(s)
			for dx in range(-2,3):
				grove.tree(Transform3D(Basis(Y,PI*.5)*basis,p+basis.z*dx*1.16),i+dx,2)
		if i%15==0 and not collisions.triangles.is_empty():
			asphalt.hit_mesh(collisions,4,"Painted trunks")
			collisions=Kit.new()
		s+=random.randf_range(10.47,14.9)
		i+=1

func plant(s:float,x:float,kind:int,multiplier:=1.) -> void:
	var p:=track.at(s,x,.124)
	var size:=random.randf_range(.846,1.213)*multiplier
	var axis:=Basis(Y,random.randf_range(-PI,PI)).scaled(Vector3.ONE*size)
	grove.tree(Transform3D(axis,p),random.randi()%320,kind)
	collisions.box(p+Y*1.33,Vector3(.405,2.663,.417),DARK)

func streetlight(s:float,x:float) -> void:
	var v:=track.at(s,x,.164)
	var frame:=track.basis_at(s)
	var centre:=v+Y*9.56
	props.cylinder(v,centre,.127,POLE_TOP,8,.078)
	props.cylinder(v,v+Y*1.438,.185,CHARCOAL,8,.145)
	props.cylinder(v+Y*.26,v+Y*.45,.19,AMBER,8,.18)
	props.cylinder(v+Y*1.233,v+Y*1.394,.171,WHITE,8,.166)
	props.box(v+Y*.127,Vector3(.544,.261,.524),STONE,frame)
	collisions.box(v+Y*1.79,Vector3(.32,3.58,.314),POLE,frame)
	for side:float in [-1.,1.]:
		var dx:=frame.x*side
		var elbow:=centre+dx*.76+Y*.35
		var end:=elbow+dx*2.689+Y*.731
		var lamp:=end+dx*.384
		props.cylinder(centre-Y*.72,elbow,.079,POLE_TOP,6)
		props.cylinder(elbow,end,.074,POLE_TOP,6,.052)
		props.cylinder(centre-Y*1.23,elbow+dx*1.78+Y*.47,.034,POLE_TOP,5)
		props.box(lamp,Vector3(1.14,.198,.397),HEAD,frame)
		bulbs.box(lamp-Y*.126,Vector3(.936,.116,.337),Color("#ffefbb"),frame)
		panel(halo,lamp-Y*.19,3.25,2.86,FIRE,frame)

func bed(start:float,end:float) -> void:
	var s:=start
	var tone:=Color("#526629")
	while s<end:
		var m:=minf(s+1.,end)
		var x:=track.value(track.left,s)+median_width(s)*.5
		var p:=track.at((s+m)*.5,x,.169)
		var axis:=track.basis_at((s+m)*.5)
		var w:=clampf(median_width(s)-.76,.625,1.423)
		var h:=random.randf_range(.452,.656)
		hedges.box(p+Y*.119,Vector3(w+.025,.251,m-s+.041),Color("#8c7a66"),axis,false)
		hedges.box(p+Y*.236,Vector3(w+.107,.081,m-s+.032),Color("#bca68b"),axis,false)
		for j:float in [-1.,1.]:
			var shade:=tone.lerp(LEAF,random.randf()).darkened(random.randf_range(-.042,.227))
			var q:=p+axis.x*w*.226*j+axis.z*j*.169+Y*(.415+.097*random.randf())
			grove.crown(hedges,sprigs,q,Vector3(.59*w,h*.592,.763),shade,true)
			if id%3==1 or id%7==0:
				var flower:=PINK if id%3==1 else Color("#ffb11e")
				for k in range(5):
					var u:=q+Y*random.randf_range(.138,.299)+axis.x*j*random.randf_range(.042,.29)+axis.z*random.randf_range(-.276,.276)
					var a:=axis.x*j*.086
					var b:=axis.z*.083
					var c:=Y*random.randf_range(.071,.147)
					var hue:=flower.lightened(.237*random.randf())
					sprigs.patch(u-b-a,u+b-a,u+b+c,u-b+c,hue,Y)
					sprigs.patch(u-a-b,u+a-b,u+a+c,u-a+c,hue,Y)
		s=m

func seat(s:float,x:float,city:=false) -> void:
	var p:=track.at(s,x,.126)
	var axis:=track.basis_at(s)*Basis(Y,-PI*.5 if city else PI*.5)
	for kit in [props,detail,collisions]:
		kit.frame(Transform3D(axis,p))
	for side:float in [-1.,1.]:
		var foot:=X*side*.82
		props.box(foot+Y*.196,Vector3(.179,.402,.523),STONE)
		props.box(foot+Y*.436-Z*.214,Vector3(.081,.797,.077),METAL,Basis(X,-.168))
		detail.box(foot+Y*.634,Vector3(.057,.069,.518),METAL)
		detail.box(foot+Y*.506+Z*.219,Vector3(.057,.265,.061),METAL)
	for k in range(4):
		props.box(Vector3(0,.424,.189-.121*k),Vector3(2.041,.073,.108),BROWN)
		if k<3: props.box(Vector3(0,.57+k*.131,-.242-k*.019),Vector3(2.05,.107,.06),BROWN,Basis(X,-.172))
	collisions.box(Y*.376,Vector3(2.06,.771,.587),METAL)
	for kit in [props,detail,collisions]: kit.reset_frame()

func bin_at(s:float,x:float) -> void:
	var p:=track.at(s,x,.13)
	props.cylinder(p,p+Y*.91,.263,GREEN,10,.331)
	props.cylinder(p+Y*.91,p+Y*.985,.35,DARK,10)
	props.cylinder(p+Y*.59,p+Y*.676,.312,STONE,10,.32)
	collisions.box(p+Y*.493,Vector3(.54,.99,.54),METAL)

func drain(s:float,x:float) -> void:
	var p:=track.at(s,x,.008)
	var tr:=track.basis_at(s)
	detail.box(p,Vector3(.403,.014,.853),CHARCOAL,tr)
	for k in range(-4,5):
		detail.box(p+tr.z*k*.086+Y*.01,Vector3(.39,.013,.041),POLE_TOP,tr)

func junctions() -> void:
	for slot in range(1,track.gaps.size()-1):
		if track.network_active:break
		var bounds:=track.gaps[slot]
		var s:=(bounds.x+bounds.y)*.5
		var lateral:=track.value(track.other,s)+track.value(track.right,s)
		var left:=-track.value(track.left,s)
		var axis:=track.basis_at(s)
		var mouth:=bounds.y-bounds.x-3.
		# Side streets are backdrop only. The bollards close their entrances.
		var centre:=track.at(s,lateral+43.,.132)
		props.box(centre,Vector3(86.,.019,mouth),Color("#59545a"),axis)
		var count:=ceili(mouth/.95)
		for k in range(count):
			var p:=track.at(s,lateral+4.64,.134)+axis.z*(k-count*.5)*.955
			props.cylinder(p,p+Y*.845,.086,DARK,7,.073)
			bulbs.cylinder(p+Y*.62,p+Y*.739,.092,AMBER,7)
		for dir:float in [-1.,1.]:
			var x:=left-.944 if dir>0 else lateral+1.248
			var a:=s-dir*(.5*mouth+3.04)
			var traffic:=track.basis_at(a)
			if dir<0: traffic=traffic.rotated(Y,PI)
			var p:=track.at(a,x,.136)
			signal_post(Transform3D(traffic,p))
			# Crosswalk ends align with the outside edge of each lane.
			var width:=track.value(track.left,a) if dir>0 else track.value(track.right,a)
			var mid:=0. if dir>0 else track.value(track.other,a)
			var n:=floori(width*2./.907)
			var pos:=track.at(a,mid,.019)
			for j in range(n):
				var v:=pos+traffic.x*((j+.5)/n-.5)*(width*2.-.463)
				props.box(v,Vector3(.419,.012,3.18),PAINT,traffic)
			props.box(pos+traffic.z*3.431,Vector3(width*2.-.565,.012,.328),PAINT,traffic)
			for k in range(5):
				var q:=p+traffic.z*(1.8+k*1.851)
				detail.cylinder(q,q+Y*.847,.064,DARK,8)
				detail.cylinder(q+Y*.641,q+Y*.715,.072,AMBER,8)
		flush()
	for item in [[157.,false,"मरीन ड्राइव्ह","Marine Drive"],[321.,false,"चर्चगेट","Churchgate"],[751.,false,"चर्चगेट","Churchgate"],[1144.,false,"मरीन लाईन्स","Marine Lines"],[1950.,false,"गिरगाव","Girgaon"],[3204.,false,"चौपाटी","Chowpatty"],[2524.,true,"मरीन लाईन्स","Marine Lines"],[1123.,true,"नरिमन पॉईंट","Nariman Point"],[618.,true,"नरिमन पॉईंट","Nariman Point"]]:
		var d:float=item[0]
		var back:bool=item[1]
		if track.crossing(d,not back,4.):continue
		var axis:=track.basis_at(d)
		var edge:=-track.value(track.left,d)-1.017
		if back:
			axis=axis.rotated(Y,PI)
			edge=track.value(track.other,d)+track.value(track.right,d)+1.17
		var t:=Transform3D(axis,track.at(d,edge,.13))
		direction_sign(t,item[2],item[3])
		flush()

func signal_post(pose:Transform3D) -> void:
	for kit in [props,bulbs,detail,collisions]: kit.frame(pose)
	props.cylinder(Vector3.ZERO,Y*5.41,.089,DARK,9)
	props.cylinder(Vector3.ZERO,Y*2.24,.116,AMBER,9)
	for i in range(4): props.cylinder(Y*(i*.51+.02),Y*(i*.51+.261),.124,DARK,9)
	props.cylinder(Y*4.92,X*1.08+Y*5.96,.102,DARK,8)
	props.cylinder(X*1.08+Y*5.96,X*5.78+Y*6.458,.084,DARK,8)
	for at in [Vector3(.242,3.68,.134),Vector3(5.548,5.71,.053)]:
		props.box(at,Vector3(.466,1.325,.344),DARK)
		detail.box(at-Z*.173,Vector3(.574,1.416,.064),METAL)
		for i in range(3):
			var p:Vector3=at+Y*(1-i)*.422+Z*.178
			bulbs.cylinder(p,p+Z*.034,.159,Color("#76ffbd") if i==2 else (Color("#622126") if i==0 else Color("#61401f")),12)
			props.box(p+Y*.189+Z*.117,Vector3(.397,.052,.265),DARK)
	collisions.box(Y*1.62,Vector3(.286,3.24,.271),DARK)
	for kit in [props,bulbs,detail,collisions]: kit.reset_frame()

func direction_sign(t:Transform3D,local:String,english:String) -> void:
	for kit in [props,signs,bulbs,collisions]: kit.frame(t)
	props.cylinder(Vector3.ZERO,Y*4.33,.106,POLE,8)
	props.cylinder(Vector3.ZERO,Y*1.017,.137,CHARCOAL,8)
	signs.box(Vector3(.17,3.83,0.),Vector3(4.01,1.43,.117),HEAD)
	bulbs.box(Vector3(.17,3.83,.064),Vector3(3.942,1.36,.032),WHITE)
	bulbs.box(Vector3(.17,3.83,.086),Vector3(3.862,1.29,.026),SIGN)
	var p:=Vector3(1.729,3.75,.114)
	bulbs.box(p,Vector3(.093,.741,.013),WHITE)
	bulbs.tri(p+Y*.598,p-X*.219+Y*.192,p+X*.219+Y*.192,WHITE,Z)
	collisions.box(Y*1.62,Vector3(.238,3.24,.246),DARK)
	for kit in [props,signs,bulbs,collisions]: kit.reset_frame()
	billboard(self,t*Transform3D(Basis.IDENTITY,Vector3(-.119,4.087,.144)),local,.273,WHITE,2,142.)
	billboard(self,t*Transform3D(Basis.IDENTITY,Vector3(-.119,3.55,.144)),english,.282,WHITE,0,142.)
