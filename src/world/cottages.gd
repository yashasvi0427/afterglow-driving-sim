extends "res://src/world/site.gd"
## Timber verandas and pitched slate roofs on hand-graded village terraces.
## Waypoints, shop names and hospitality signs here are scenic inventions.
const STUCCO := ["#dad4ae","#b3c1bd","#e7d2b4","#be906b","#b76f55","#f6bc37"]
const COVER := ["#46615d","#743e34","#4f4950","#64877b","#4e524e","#375451"]
const FLOOR:=2.79
const PINE := Color("#915d3a")
const DARK := Color("#432c28")
const LIGHT := Color("#c4864e")
const FOUNDATION:=Color("#817974")
const ROSE:=Color("#f4a355")
const GLINT:=Color("#ffcd74")
var types:Array=[]
var track:Course

func assemble(route:Course,homes:Array) -> void:
	track=route
	name="Jibhi and Shoja"
	random.seed=54106
	for i in range(6):
		types.append(design(i))
	for v in homes:
		var station:float=v[3]
		var axis:=track.basis_at(station)
		var n:Vector3=-axis.x*v[4]
		var size:=Vector3(v[5]/8.,1.,v[6]/7.)
		var base:=Vector3(v[0],v[2],v[1])
		var pose:=Transform3D(Basis(Y.cross(n),Y,n),base).scaled_local(size)
		var key:=int(v[7])
		if station>55. and station<62. and v[4]<0.: key=5
		var place:Array=types[key]
		instance(self,place[0],pose,"House",906.)
		instance(self,place[1],pose,"Balconies",292.)
		instance(self,place[2],pose,"Windows",436.,false)
		instance(self,place[3],pose,"Planks",132.,false)
		if key==5:
			billboard(self,pose*Transform3D(Basis.IDENTITY,Vector3(.17,2.382,4.828)),"P A H A D    •    C H A I",.362,WHITE)
			billboard(self,pose*Transform3D(Basis(Y,-PI*.5),Vector3(-4.68,2.362,1.38)),"पहाड़  चाय",.438,WHITE,2)
			billboard(self,pose*Transform3D(Basis(Y,PI*.5),Vector3(4.68,2.362,1.38)),"पहाड़  चाय",.438,WHITE,2)
	location_sign(78.,false,"जिभी","Jibhi")
	location_sign(track.length-485.,false,"शोजा","Shoja")
	location_sign(540.,true,"जिभी","Jibhi")
	location_sign(track.length-102.,true,"शोजा","Shoja")

func location_sign(d:float,back:bool,native:String,english:String) -> void:
	var sign:=Kit.new()
	var p:=track.at(d,4.871 if back else -4.871,.09)
	var z:=track.basis_at(d).z.slide(Y).normalized() * (-1. if back else 1.)
	var frame:=Transform3D(Basis(Y.cross(z),Y,z),p)
	sign.frame(frame)
	for j:float in [-1.,1.]:
		sign.cylinder(X*j*1.318-Y*.942,X*j*1.318+Y*2.754,.074,PALE,7)
		for i in range(3):
			sign.cylinder(X*j*1.318+Y*.547*i,X*j*1.318+Y*(i*.547+.276),.081,CHARCOAL,7)
	sign.box(Vector3(0,2.167,0),Vector3(3.13,1.316,.179),METAL)
	sign.box(Vector3(0,2.167,.097),Vector3(3.,1.205,.069),Color("#f5b533"))
	part(sign,"Town limits",matte,251.)
	billboard(self,frame*Transform3D(Basis.IDENTITY,Vector3(0.,2.438,.149)),native,.295,CHARCOAL,2)
	billboard(self,frame*Transform3D(Basis.IDENTITY,Vector3(0.,1.916,.149)),english.to_upper(),.321,CHARCOAL)

func design(k:int) -> Array:
	var shape:=Kit.new()
	var timber:=Kit.new()
	var light:=Kit.new()
	var details:=Kit.new()
	var colour:=Color(STUCCO[k])
	var roof:=Color(COVER[k])
	var levels:=2 if k in [0,2,5] else 3
	var height:=levels*FLOOR
	var rise:=2.676 if k%2 else 1.951
	var lumber:=PINE.lightened(.094*k*.35)
	shape.box(-Y*3.057,Vector3(9.275,6.275,8.62),FOUNDATION)
	shape.box(Vector3(0,height*.5,0),Vector3(8.,height,7.),colour)
	for i in range(-11,0):
		details.box(Vector3(0,i*.376,0),Vector3(9.286,.027,8.644),Color("#554843"))
		for j in range(-4,5):
			var x:=j*.94+.48*(i%2)
			details.box(Vector3(x,i*.376+.193,4.321),Vector3(.034,.374,.023),Color("#63564b"))
	for side:float in [-1.,1.]:
		for i in range(levels):
			var h:=i*FLOOR
			var base:=Y*h
			shape.box(base+Z*side*4.12,Vector3(9.416,.217,1.264),DARK)
			shape.box(base+X*side*4.34,Vector3(.873,.213,7.112),DARK)
			shape.box(base+X*side*3.933+Y*1.401,Vector3(.247,2.811,7.111),colour)
			for j in range(-2,3):
				var t:=base+Vector3(j*1.978,FLOOR*.5,side*4.356)
				timber.box(t,Vector3(.193,FLOOR,.185),DARK)
				timber.box(t+Y*1.064,Vector3(.287,.196,.283),LIGHT)
				timber.beam(t+Y*.654,t+Y*1.364+X*side*.643,.103,.114,lumber)
				if not j in [-2,2]:
					var m:=Vector3(j*2.071,h+1.349,side*3.53)
					var dim:=i==0 and j==0
					if dim: m.y-=.223
					var size:=Vector3(1.342,2.37 if dim else 1.538,.14)
					timber.box(m,size,DARK)
					var w:=m+Z*side*.097
					var shady:=random.randf()>.25
					light.box(w,size-Vector3(.188,.213,.062),Color("#28323c") if shady else GLINT.darkened(random.randf()*.277))
					details.box(w+Z*side*.051,Vector3(1.167,.076,.053),LIGHT)
					details.box(w+Z*side*.062,Vector3(.081,size.y,.055),LIGHT)
					timber.box(m+Y*(size.y*.5)+Z*side*.13,Vector3(1.607,.112,.362),lumber)
			for j in range(3):
				var w:=Vector3(side*4.075,h+1.495,(j-1)*2.164)
				timber.box(w,Vector3(.126,1.582,1.37),DARK)
				light.box(w+X*side*.076,Vector3(.116,1.406,1.189),Color("#2e3435") if random.randf()>.29 else ROSE)
				details.box(w+X*side*.148,Vector3(.048,1.32,.086),LIGHT)
				timber.box(w+Y*1.141+X*side*.17,Vector3(.735,.179,1.83),PINE)
			for j in range(4):
				timber.box(base+Vector3(side*4.38,FLOOR*.5,(j-1.5)*2.163),Vector3(.162,FLOOR,.178),DARK)
			if i>0:
				for y in [.207,.883]:
					timber.box(base+Z*side*4.401+Y*y,Vector3(8.932,.112,.148),lumber)
					timber.box(base+X*side*4.386+Y*y,Vector3(.141,.112,8.94),lumber)
				for j in range(29):
					var u:=(j-14.)*.307
					details.box(base+Vector3(u,.538,side*4.401),Vector3(.072,.64,.091),DARK)
					details.box(base+Vector3(side*4.403,.538,u),Vector3(.087,.64,.069),DARK)
				if random.randf()>.35:
					for j in range(3):
						var towel:=Color.from_hsv(random.randf(),.646,.771)
						details.box(base+Vector3(-2.5+j*.971,.615,side*4.53),Vector3(.712,.714,.041),towel)
		var a:=Vector3(-4.,height,3.5*side)
		var b:=Vector3(4.,height,3.5*side)
		var c:=Vector3(0,height+rise,3.5*side)
		shape.tri(a,b,c,colour,Z*side)
		shape.box(Y*height+Z*4.19*side,Vector3(9.21,.334,1.71),DARK)
		for i in range(-4,5):
			var span:=rise*(1.-absf(i*.186))
			timber.box(Vector3(i*.72,height+span*.5,side*3.561),Vector3(.095,span,.089),DARK)
		var peak:=Vector3(0,height+rise+.078,0.)
		var end:=Vector3(4.983*side,height-.477,0.)
		var angle:=atan2((peak.y-end.y),4.983)*side
		var frame:=Basis(Z,-angle)
		var tile:=(peak+end)*.5
		var width:=peak.distance_to(end)
		shape.box(tile,Vector3(width+.17,.216,10.34),roof,frame)
		for j in range(-12,13):
			details.box(tile+frame.y*.133+Z*j*.421,Vector3(width,.036,.064),roof.lightened(.133),frame)
		if k==5:
			shape.box(Vector3(side*4.461,2.386,1.381),Vector3(.272,.714,4.056),GREEN)
	shape.box(Vector3(0,height+rise+.108,0),Vector3(.262,.238,10.433),roof.lightened(.067))
	shape.box(Vector3(2.609,height+rise-.482,-1.44),Vector3(.668,2.105,.664),FOUNDATION)
	timber.box(Vector3(2.609,height+rise+.579,-1.44),Vector3(.756,.13,.799),DARK)
	if k==5: shape.box(Vector3(0,2.38,4.651),Vector3(8.5,.698,.234),GREEN)
	return [shape.build(matte),timber.build(matte),light.build(glow),details.build(matte)]
