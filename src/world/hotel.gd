extends "res://src/world/site.gd"
## Tall, screened slab and lower terraced waterfront hotel on the two M02 lots.
## Exterior proportions approximate the references. No real hotel branding.
const CREAM := Color("#f1e1bc")
const TAN := Color("#d2b793")
const OAT := Color("#e9d3b0")
const BRONZE := Color("#855643")
const DEEP := Color("#1f2d40")
var shell:=Kit.new()
var accents:=Kit.new()
var glazing:=Kit.new()
var lit:=Kit.new()

func build(tall:bool) -> void:
	var span:=88. if tall else 86.
	var height:=12.6
	name="Tower" if tall else "Terraces"
	random.seed=4306 if tall else 2925
	shell.box(Vector3(0,6.3,-32.),Vector3(span,12.6,60.),TAN)
	# A shaded colonnade and heavy cantilevered slab as seen from the promenade.
	for i in range(17):
		var x:=(i-8.)*(span-3.)/16.
		shell.box(Vector3(x,2.968,-.29),Vector3(.751,5.94,1.77),CREAM)
		accents.box(Vector3(x,.48,-.29),Vector3(.908,.96,1.94),METAL)
		if i<16:
			var p:=Vector3(x+(span-3.)/32.,3.22,-1.95)
			panel(glazing,p,(span-3.)/16.,4.9,GLASS)
			for j in range(3):
				var a:=p+X*(j-1)*1.753
				accents.box(a,Vector3(.121,4.88,.201),BRONZE)
			lit.box(p+Vector3(0,2.38,2.47),Vector3(1.04,.108,.118),LIT)
	shell.box(Vector3(0,5.99,-.117),Vector3(span+1.93,.81,4.46),CREAM)
	shell.box(Vector3(0,9.036,-.755),Vector3(span,5.5,2.7),OAT)
	for j in range(2):
		var y:=7.91+j*2.37
		panel(glazing,Vector3(0,y,.626),span-3.2,1.72,GLASS)
		for k in range(33):
			accents.box(Vector3((k-16)*2.55,y,.747),Vector3(.182,1.78,.256),CREAM)
		shell.box(Vector3(0,y-.92,.42),Vector3(span+.22,.182,1.75),CREAM)
	shell.box(Vector3(0,height-.54,-27.),Vector3(span+1.93,.84,57.),CREAM)
	shell.box(Vector3(0,height+.44,-2.6),Vector3(span+1.,.96,1.88),OAT)
	for k in range(52): accents.box(Vector3((k-25.5)*1.68,height+.37,-1.29),Vector3(.149,.871,.61),CREAM)
	var floors:=24 if tall else 16
	var bays:=18 if tall else 21
	var width:=bays*3.45
	var depth:=23.0 if tall else 32.0
	var floor_h:=3.245 if tall else 3.106
	var upper:=floor_h*floors
	var p:=Vector3(-3.15 if tall else 4.3,height,-16.1 if tall else -10.68)
	shell.box(p+Vector3(0,upper*.5,-depth*.5),Vector3(width,upper,depth),CREAM)
	panel(glazing,p+Vector3(0,upper*.5,.04),width-.2,upper,DEEP)
	for i in range(floors):
		var h:=(i+.5)*floor_h
		var c:=p+Y*h
		for j in range(bays):
			var o:=c+X*((j+.5)*3.45-width*.5)+Z*.083
			var colour:=GLASS.lerp(Color("#948c81"),random.randf()*.69)
			var sunny:=random.randf()<.052
			panel(lit if sunny else glazing,o,3.315,2.027,LIT.darkened(random.randf()*.23) if sunny else colour)
			if i<=8: accents.box(o+Z*.21,Vector3(.096,2.3,.074),PALE)
		if not tall:
			var side:=(-1. if i%6<3 else 1.)
			accents.box(c+Vector3(side*16.,0,.106),Vector3(9.8,2.12,.31),Color("#b69178"))
		var beam:=c-Y*floor_h*.5
		shell.box(beam+Vector3(0,.21,-depth*.5+.65),Vector3(width+.54,1.34,depth+1.36),CREAM if tall else OAT)
		shell.box(beam+Vector3(0,.52,1.42),Vector3(width+.63,.31,.294),CREAM)
		for side in [-1.,1.]:
			for b in [2.22,depth-2.22]:
				var v:=c+Vector3((width*.5+.07)*side,0.,-b)
				panel(glazing,v,3.902,1.906,GLASS,Basis(Y,side*PI*.5))
			accents.box(c+Vector3((width*.5+.19)*side,0,-depth*.5),Vector3(.143,1.411,.778),Color("#9d7960"))
	for i in range(bays+1):
		var step:=1 if tall else 3
		if i%step!=0: continue
		shell.box(p+Vector3(i*3.45-width*.5,upper*.5,1.013),Vector3(.37 if i>0 and i<bays else .58,upper,1.88),CREAM)
	var top:=p+Y*upper-Z*depth*.5
	shell.box(top+Y*1.52,Vector3(width+.48,4.38,depth+.46),OAT)
	shell.box(top+Y*3.58,Vector3(width+.94,.458,depth+.842),CREAM)
	for j in range(11):
		shell.box(top+Vector3((j-5.0)*(width-.41)*.1,2.09,depth*.5+.55),Vector3(.487,4.25,.872),CREAM)
	for side in [-1.,1.]:
		var centre:Vector3=top+X*side*(width*.5+.43)
		for k in range(7):
			panel(glazing,centre+Vector3(0,1.89,(k-3)*.722),.426,2.975,METAL,Basis(Y,side*PI*.5))
	shell.box(top+Y*4.1,Vector3(12.,3.45,9.52),TAN)
	accents.cylinder(top+Y*5.,top+Y*12.,.11,PALE,6)
	lit.box(top+Y*12.,Vector3(.299,.373,.29),Color("#f85c48"))
	if tall:
		var entrance:=Vector3(-5.,4.53,2.06)
		shell.box(entrance,Vector3(18.,1.18,5.94),Color("#2b3540"))
		for side in [-1.,1.]:
			accents.cylinder(entrance+Vector3(8.*side,-4.55,2.44),entrance+Vector3(8.*side,0,2.44),.22,TAN,12)
		billboard(self,Transform3D(Basis.IDENTITY,entrance+Z*3.02),"N A R I M A N    •    P O I N T",.564,LIT)
	part(shell,"Limestone",matte,1400.)
	part(accents,"Screens",matte,310.)
	part(glazing,"Set back windows",coated,1020.,false)
	part(lit,"Hotel lights",glow,740.,false)

func offices() -> void:
	# Mapped lot 358470268. A sculpted rooftop canopy above a banded tower.
	name="Office slab"
	var base:=Vector3(-3.,7.78,-25.)
	shell.box(Vector3(0,3.605,-29.),Vector3(68.,7.34,51.),TAN)
	shell.box(Vector3(0,7.213,-29.),Vector3(73.,1.19,58.),OAT)
	panel(glazing,Vector3(0,3.99,-3.45),63.,5.583,DEEP)
	for j in range(15):
		shell.box(Vector3((j-7.)*4.51,3.618,-1.02),Vector3(1.31,7.227,2.01),CREAM)
	var width:=53.
	var upper:=22*3.31
	shell.box(base+Y*upper*.5,Vector3(width,upper,22.),Color("#a79278"))
	for k in range(22):
		var p:=base+Y*(k+.5)*3.31
		shell.box(p+Y*.876,Vector3(width+2.39,1.543,23.778),CREAM)
		panel(glazing,p+Z*11.052-Y*.78,width,1.989,GLASS)
		for i in range(14):
			var a:=p+Vector3((i-6.5)*3.785,-.69,11.343)
			accents.box(a,Vector3(.423,1.975,.876),OAT)
	for side in [-1.,1.]:
		var p:Vector3=base+X*side*width*.5+Y*upper*.5
		shell.box(p-X*side*.828,Vector3(3.458,upper+1.1,24.475),OAT)
		# Set a dark shaft beside one edge for the characteristic split profile.
		panel(glazing,p+Vector3(side*1.21,0,-5.32),2.27,upper-.86,DEEP,Basis(Y,side*PI*.5))
		shell.box(p+Vector3(side*1.201,0.,-7.911),Vector3(1.61,upper+3.45,3.617),CREAM)
	var top:=base+Y*upper
	shell.box(top+Y*1.21,Vector3(47.,2.93,16.),CREAM)
	panel(glazing,top+Y*2.47+Z*8.061,45.,1.06,GLASS)
	for j in range(9):
		for side in [-1.,1.]:
			shell.box(top+Vector3((j-4.)*6.,2.,side*9.),Vector3(.613,4.29,.689),CREAM)
	shell.box(top+Y*4.27,Vector3(width+7.,.92,28.46),OAT)
	shell.box(top+Y*4.673,Vector3(width+7.65,.424,29.06),CREAM)
	part(shell,"Roof canopy",matte,1490.)
	part(glazing,"Ribbon windows",coated,1190.,false)
	part(accents,"Vertical fins",matte,515.)
