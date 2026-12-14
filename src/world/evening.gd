extends "res://src/world/site.gd"
## Low-detail groups seated on the seaward edge of the physical parapet.
## The walkway stays open. These figures are scenery, never collision agents.
const Road=preload("res://src/world/road.gd")
const BROWN:=Color("#994e38")
const HAIR:=Color("#241922")
const SHIRT:=["#a24338","#466781","#1a7164","#ebb048","#efe5c7","#c34b60","#69437d","#272836","#e28554"]
const BAG:=Color("#834539")
const JEANS:=["#162e4c","#34526b","#483c3d","#222430","#999281"]
const HEIGHT:=.746
var track:Course
var art:=Kit.new()

func setup(course:Course) -> void:
	name="By the sea"
	track=course
	random.seed=187321
	var d:=67.
	for i in range(55):
		if d>track.length-19.: break
		if i%3==2:
			part(art,"At the parapet",both,185.)
			art=Kit.new()
		if not track.in_gap(d,12.) and not track.crossing(d,true,7.) and absf(d-863.)>18.:
			pair(d,i)
		d+=random.randf_range(42.,103.)
	part(art,"By the bay",both,185.)

func pair(d:float,index:int) -> void:
	var n:=1 if index%6==0 else (3 if index%7==3 else 2)
	var base:=track.basis_at(d)*Basis(Y,-PI*.5)
	for j in range(n):
		var s:=d+(.795*j if index%3 else 1.09*j)
		var x:=-track.value(track.left,s)-Road.PROMENADE+.21
		var p:=track.at(s,x,HEIGHT)
		var yaw:=random.randf_range(-.069,.48)*(1. if j%2==1 else -1.)
		var facing:=base*Basis(Y,yaw)
		var ratio:=random.randf_range(.918,1.076)
		art.frame(Transform3D(facing.scaled(Vector3.ONE*ratio),p))
		person(index*3+j)
		if j==0 and index%4==0:
			var pos:=Vector3(-.374,.185,.0)
			art.box(pos,Vector3(.198,.342,.293),BAG,Basis(Z,-.107))
			art.box(pos-X*.109,Vector3(.08,.16,.246),BROWN)
			art.torus(pos+Y*.174,X,.069,.016,CHARCOAL,7,3)
	art.reset_frame()

func person(index:int) -> void:
	var shirt:=Color(SHIRT[(index*5+index/4)%SHIRT.size()])
	var denim:=Color(JEANS[index%JEANS.size()])
	var skin:=BROWN.lightened(random.randf_range(-.21,.237))
	var seated:=Y*.105
	var waist:=seated+Y*.124
	var lean:=random.randf_range(-.05,.104)
	var shoulder:=Y*.569+Z*lean
	var neck:=shoulder+Y*.056
	var head:=neck+Y*.147+Z*.024
	art.cylinder(seated-Y*.027,waist,.168,denim,7,.156)
	art.cylinder(waist-Y*.073,shoulder,.182,shirt,8,.19)
	art.cylinder(shoulder-Y*.036,neck,.195,shirt,7,.113)
	art.cylinder(neck-Y*.027,head,.068,skin,6,.077)
	art.cylinder(head-Y*.116,head+Y*.041,.077,skin,8,.119)
	art.cylinder(head+Y*.012,head+Y*.107,.132,HAIR,8,.085)
	art.cylinder(head-Z*.031-Y*.042,head-Z*.029+Y*.067,.099,HAIR,8,.113)
	if index%4 in [1,2]:
		art.cylinder(head-Z*.074+Y*.054,head-Z*.086-Y*.102,.087,HAIR,6,.083)
		art.cylinder(head-Z*.101,shoulder-Y*.114-Z*.197,.052,HAIR,7,.037)
	if index%3==2:
		art.cylinder(neck-Y*.075,neck-Y*.026,.165,WHITE,7,.122)
		art.beam(neck-X*.086-Z*.106,waist-X*.12-Z*.14,.078,.018,WHITE,X)
	for side:float in [-1.,1.]:
		var a:=X*side
		var knee:=seated+a*.136+Z*(.384+random.randf_range(-.064,.064))+Y*random.randf_range(-.043,.035)
		var ankle:=knee-Y*.389+Z*random.randf_range(-.092,.074)
		art.cylinder(seated+a*.086,knee,.092,denim,6,.071)
		art.cylinder(knee+Y*.027,ankle,.074,denim,6,.046)
		art.box(ankle+Z*.072-Y*.047,Vector3(.102,.097,.225),CHARCOAL)
		art.box(ankle+Z*.072-Y*.098,Vector3(.106,.021,.232),WHITE)
		var arm:=shoulder+a*.183
		var elbow:=arm+a*.045-Y*.244+Z*.084
		var hand:=knee+Y*.107+Z*.011
		if side<0. and index%4==0:
			elbow=arm+a*.064-Y*.174+Z*.204
			hand=head+a*.124+Z*.114-Y*.056
			art.box(hand+Y*.071,Vector3(.02,.143,.073),CHARCOAL)
		elif side>0. and index%3==0:
			elbow=arm+a*.036-Y*.225-Z*.063
			hand=seated+a*.297-Y*.056-Z*.12
		art.cylinder(arm,elbow,.075,shirt,6,.056)
		art.cylinder(elbow,hand,.052,skin,6,.032)
		art.cylinder(hand-Y*.039,hand+Y*.039,.046,skin,5,.04)
