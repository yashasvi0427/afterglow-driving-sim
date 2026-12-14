extends "res://src/world/site.gd"
## Marine Drive, M03. Original architecture study from the documented massing,
## twin central fins, curved balcony ends and windowed crown. No photo textures.
const PLASTER := Color("#f0d69d")
const OCHRE := Color("#ddbb7d")
const RUST := Color("#ad4c35")
const FRAME := Color("#eee7d5")
const CROWN := Color("#eac987")
const GLASS_DARK := Color("#202535")
const W := 36.4
const D := 24.5
const R := 5.7
const P := Vector3(-W*.5+R,0,-R)
const G := 4.10
const STOREY := 3.21
const EAVE := G+STOREY*5.
const EXTENT := 1.29
var form:=Kit.new()
var joinery:=Kit.new()
var panes:=Kit.new()
var shop:=Kit.new()
var detail:=Kit.new()
var light:=Kit.new()

func build() -> void:
	name="Soona Mahal"
	random.seed=137188112
	form.box(Vector3(R*.5,EAVE*.5,-D*.5),Vector3(W-R,EAVE,D),PLASTER)
	form.box(Vector3(-W*.5+R*.5,EAVE*.5,-(D+R)*.5),Vector3(R,EAVE,D-R),PLASTER)
	form.cylinder(P,P+Y*(EAVE+2.94),R,PLASTER,64)
	form.box(Vector3(R*.5,EAVE+.5,-D*.5),Vector3(W-R,1.,D),CROWN)
	form.box(Vector3(-W*.5+R*.5,EAVE+.5,-(D+R)*.5),Vector3(R,1.,D-R),CROWN)
	wing(Transform3D(Basis.IDENTITY,Vector3(P.x,0,0)),W-R,true)
	wing(Transform3D(Basis(Y,-PI*.5),Vector3(P.x-R,0,P.z)),D-R,false)
	var exact := -PI*.25
	for level in range(5):
		var h:=G+level*STOREY
		# A curved bay flanked by two shallow semicircular balconies.
		for k in [-1.,0.,1.]:
			var a:float=exact+.18*k
			window(Transform3D(Basis(Y,a),P+normal_at(a)*(R+.025)+Y*(h+1.59)),.886,1.52,1)
		ring(joinery,P+Y*(h+2.405),exact-.32,exact+.32,R-.03,.49,.102,RUST,8)
		ring(joinery,P+Y*(h+2.51),exact-.31,exact+.31,R,.35,.074,OCHRE,8)
		for limits in [[-PI*.5,exact-.36],[exact+.36,0.]]:
			ring(form,P+Y*(h-.11),limits[0],limits[1],R-.038,EXTENT+.09,.19,PLASTER,8)
			ring(form,P+Y*(h+.062),limits[0],limits[1],R+EXTENT-.12,.166,.966,PLASTER,8)
			ring(joinery,P+Y*(h-.125),limits[0],limits[1],R+EXTENT-.04,.103,.077,RUST,8)
			var a:=float(limits[0] if limits[1]==0. else limits[1])
			var n:=normal_at(a)
			var end:=Basis(Y,a)
			form.box(P+n*(R+EXTENT*.5)+Y*(h+.49),Vector3(.128,1.062,EXTENT),PLASTER,end)
			window(Transform3D(Basis(Y,lerpf(limits[0],limits[1],.5)),P+normal_at(lerpf(limits[0],limits[1],.5))*(R+.028)+Y*(h+1.59)),1.39,1.57,2)
	for a in [exact-.091,exact+.091]:
		var n:=normal_at(a)
		var axes:=Basis(Y,a)
		form.box(P+n*(R+.26)+Y*(G+STOREY*2.7),Vector3(.298,STOREY*5.16,.59),RUST,axes)
		joinery.box(P+n*(R+.48)+Y*(G+STOREY*2.78),Vector3(.13,STOREY*5.19,.26),Color("#b36745"),axes)
		joinery.box(P+n*(R+.244)+Y*(EAVE+.74),Vector3(.203,.92,.407),RUST,axes)
	ring(form,P+Y*(G+.23),exact-.39,exact+.39,R-.05,.94,.41,OCHRE,10)
	for i in range(9):
		var a:=exact+(i-4.0)*.072
		var base:=P+normal_at(a)*(R+.6)+Y*(G+.62)
		detail.cylinder(base,base+Y*.34,.15,Color("#a35739"),8,.205)
		for j in range(7):
			var delta:=normal_at(float(j)*2.4)*(.17+random.randf()*.16)
			detail.tri(base+Y*.3,base+Y*.24+delta,base+Y*random.randf_range(.51,1.12)+delta*.82,Color("#638045").darkened(random.randf()*.4))
	turret()
	cafe()
	part(form,"Balcony ribbons and stucco",matte,1050.)
	part(joinery,"Terracotta and frames",matte,375.)
	part(panes,"Shuttered glazing",coated,475.,false)
	part(shop,"Street arcade",matte,315.)
	part(detail,"Planters and condensers",both,125.)
	part(light,"Interior spill",glow,360.,false)

func window(t:Transform3D,w:float,h:float,columns:int) -> void:
	var p:=t.origin
	var a:=t.basis
	panel(panes,p,w,h,GLASS_DARK,a)
	var paint:=GLASS.lerp(Color("#938272"),random.randf()*.54)
	var lit:=random.randf()<.068
	for i in range(columns):
		var mid:=p+a.x*w*((i+.5)/columns-.5)+a.z*.021
		panel(light if lit else panes,mid,w/columns-.082,h-.16,LIT.darkened(.10) if lit else paint,a)
		panel(joinery,mid+a.x*(w/columns*.5-.041)+a.z*.016,.072,h-.056,FRAME,a)
	joinery.box(p-a.x*(w*.5-.025)+a.z*.022,Vector3(.067,h,.075),PALE,a)
	joinery.box(p+Y*h*.241+a.z*.045,Vector3(w,.062,.09),PALE,a)
	joinery.box(p-Y*h*.5+a.z*.02,Vector3(w+.09,.114,.19),FRAME,a)

func wing(t:Transform3D,width:float,front:bool) -> void:
	var dir:=1. if front else -1.
	var cols:=9 if front else 6
	var bay:=width/cols
	for batch in [form,joinery,detail,shop]:
		batch.frame(t)
	for k in range(6):
		var h:=G+k*STOREY
		form.box(Vector3(width*.5*dir,h-.087,.666),Vector3(width,.189,1.363),PLASTER)
		joinery.box(Vector3(width*.5*dir,h-.126,1.348),Vector3(width,.094,.075),RUST)
		if k==5: break
		for i in range(cols):
			var u:=(i+.5)*bay*dir
			if i%3==0 or (i%3==1 and i>1):
				form.box(Vector3(u,h+.483,1.237),Vector3(bay+.002,1.04,.20),PLASTER)
				joinery.box(Vector3(u,h+.983,1.239),Vector3(bay,.095,.252),CROWN)
				if i==0 or i%3==1:
					form.box(Vector3(u+bay*.491*dir,h+.49,.62),Vector3(.112,1.01,1.22),PLASTER)
			elif random.randf()<.58:
				var m:=Vector3(u+.53*dir,h+.373,.36)
				detail.box(m,Vector3(.87,.568,.48),Color("#c5c0a8"))
				detail.cylinder(m+Z*.24,m+Z*.263,.219,METAL,12)
				for j in range(-2,3):
					panel(detail,m+Y*j*.077+Z*.27,.378,.023,PALE)
			if i==1 or i==cols-2:
				joinery.box(Vector3((i+1)*bay*dir,h+1.52,.13),Vector3(.13,3.05,.23),CROWN)
	# Fin screen on either side of the central turret.
	for i in range(31):
		var u:=float(i)*.423*dir
		form.box(Vector3(u,EAVE+.474,1.145),Vector3(.14,1.322,.324),Color("#ad684d"))
	form.box(Vector3(6.37*dir,EAVE+.36,.543),Vector3(12.82,.885,1.24),PLASTER)
	form.box(Vector3(dir*(width-3.04),EAVE+1.194,-6.58),Vector3(6.1,2.5,7.),OCHRE)
	for batch in [form,joinery,detail,shop]: batch.reset_frame()
	for k in range(5):
		for i in range(cols):
			var u:=(i+.5)*bay*dir
			var pos:=Vector3(u,G+k*STOREY+1.61,.038)
			window(t*Transform3D(Basis.IDENTITY,pos),bay*(.68 if i%3 else .58),1.542,3 if i%3 else 2)
	var n:=15 if front else 10
	var span:=width/n
	var shade:=Color("#e0e0cc") if front else Color("#275379")
	shop.frame(t)
	panes.frame(t)
	light.frame(t)
	shop.box(Vector3(width*.5*dir,G-.63,.365),Vector3(width,.91,.79),shade)
	shop.box(Vector3(width*.5*dir,.23,.42),Vector3(width,.43,.91),Color("#6d6564"))
	for k in range(n):
		var u:=(k+.5)*span*dir
		var p:=Vector3(u,1.755,.443)
		panel(panes,p,span,2.74,Color("#2a3640").lightened(random.randf()*.15))
		shop.box(p+X*span*.5,Vector3(.124,2.884,.205),FRAME)
		for dy in [-.59,.49]:
			shop.box(p+Y*dy,Vector3(span,.103,.181),FRAME)
		shop.box(p+Y*1.326+Z*.25,Vector3(span,.112,.68),Color("#c4c2ae"))
		if k%3==0: light.box(p+Y*1.24+Z*.43,Vector3(.817,.069,.058),LIT)
	shop.reset_frame()
	panes.reset_frame()
	light.reset_frame()
	if front:
		billboard(self,t*Transform3D(Basis.IDENTITY,Vector3(6.,3.48,.805)),"B A Y    W I N D O W",.475,Color("#223344"))
		billboard(self,t*Transform3D(Basis.IDENTITY,Vector3(22.3,3.48,.805)),"KIRAN   •   STUDIO",.415,Color("#943326"))
	else:
		billboard(self,t*Transform3D(Basis.IDENTITY,Vector3(-5.28,3.46,.805)),"सागर   •   पुस्तकालय",.454,WHITE,2)
		billboard(self,t*Transform3D(Basis.IDENTITY,Vector3(-14.36,3.46,.805)),"S A G A R    B O O K S",.398)

func turret() -> void:
	var centre:=P+Y*(EAVE+2.76)
	form.cylinder(centre,centre+Y*3.08,R+.045,PLASTER,64)
	form.cylinder(centre,centre+Y*.268,R+.18,RUST,64)
	form.cylinder(centre+Y*3.06,centre+Y*3.41,R+1.42,PLASTER,64)
	form.cylinder(centre+Y*3.34,centre+Y*3.55,R+1.535,RUST,64)
	form.cylinder(centre+Y*3.54,centre+Y*3.68,R+.6,CROWN,64)
	for j in range(17):
		var a:=TAU*j/17.-PI*.25
		window(Transform3D(Basis(Y,a),centre+Y*1.716+normal_at(a)*(R+.087)),1.21,1.63,2)
	for j in range(-1,2):
		var a:float=-PI*.25+j*.21
		window(Transform3D(Basis(Y,a),P+Y*(EAVE+1.717)+normal_at(a)*(R+.037)),.73,1.093,1)

func cafe() -> void:
	ring(shop,P+Y*3.036,-PI*.5,0,R,.781,.965,FRAME,15)
	ring(shop,P+Y*2.987,-PI*.5,0,R,.913,.152,Color("#b5b4a3"),15)
	ring(shop,P,-PI*.5,0,R,.878,.426,Color("#7b7069"),15)
	for i in range(7):
		var a:float=(float(i)+.5)/7.*PI*.5-PI*.5
		var m:=P+normal_at(a)*(R+.441)+Y*1.729
		var axes:=Basis(Y,a)
		panel(panes,m,1.44,2.716,GLASS_DARK.lightened(.061),axes)
		shop.box(m+axes.x*.702,Vector3(.107,2.736,.16),FRAME,axes)
		for dy in [-.59,.49]: shop.box(m+Y*dy,Vector3(1.44,.086,.119),FRAME,axes)
		light.box(m+Y*1.21+axes.z*.236,Vector3(.986,.042,.045),LIT,axes)
	billboard(self,Transform3D(Basis(Y,-PI*.25),P+normal_at(-PI*.25)*(R+.88)+Y*3.524),"C A F É",.47,Color("#923c32"))
