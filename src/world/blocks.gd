extends "res://src/world/site.gd"
## Reusable walk-up residential buildings with climate screens, verandas,
## tinted louvres and balconies. Meshes are shared by like-sized instances.
const STUCCO := ["#f2d5a6","#edbd91","#b8cec5","#ddb09f","#f4dfbb","#c9bba8","#c8cbbe","#dbcca2","#edd6bd","#cecca9","#d3b8ab","#c1b7a6"]
const EDGES := ["#b15839","#9c4939","#388484","#884338","#dac098","#855638","#446463","#aa7568","#bc8a68","#ab7054","#ddc7aa","#667983"]
const TONES := ["#192836","#374853","#4a5154","#323540","#7e735b","#515665","#272c39"]
var catalogue:Dictionary={}
var structures := 0

func add_block(place:Transform3D,width:float,depth:float,levels:int,variant:int) -> void:
	var key:=str(variant)+"_"+str(levels)
	if not catalogue.has(key):
		catalogue[key]=prototype(variant,levels)
	var art:Array=catalogue[key]
	var pose:=place.scaled_local(Vector3(width/32.,1.,depth/26.))
	instance(self,art[0],pose,"Residential",1030.)
	instance(self,art[1],pose,"Windows",633.,false)
	instance(self,art[2],pose,"Shading",281.)
	instance(self,art[3],pose,"Details",118.,false)
	if art[4]: instance(self,art[4],pose,"Interiors",385.,false)
	structures+=1

func prototype(variant:int,levels:int) -> Array:
	var g:=Kit.new()
	var panels:=Kit.new()
	var details:=Kit.new()
	var small:=Kit.new()
	var lights:=Kit.new()
	var tone:=Color(STUCCO[variant%STUCCO.size()])
	var edge:=Color(EDGES[variant%EDGES.size()])
	var warm:=tone.lerp(WHITE,.28)
	var h:=3.18 if variant%3 else 3.38
	var ht:=4.+h*(levels-1)
	var cols:=9 if variant%3 else 8
	var bay:=32./cols
	random.seed=variant*123+levels*333
	g.box(Vector3(0.,ht*.5,-13.04),Vector3(32.,ht,26.),tone)
	g.box(Vector3(0,ht+.206,-13.04),Vector3(32.94,.713,26.87),warm)
	g.box(Vector3(random.randf_range(-8,8),ht+1.387,-12.),Vector3(8.33,3.256,8.866),tone.darkened(.12))
	g.box(Vector3(-6.,ht+2.83,-13.),Vector3(8.12,1.31,5.89),tone.darkened(.22))
	for i in range(3):
		g.cylinder(Vector3(i*2.5-8.48,ht+3.27,-13.),Vector3(i*2.5-8.48,ht+4.91,-13.),.969,METAL,8,.88)
	# Secondary frontage. Draw all as rectangles to avoid hundreds of mesh nodes.
	for d in [-1.,1.]:
		var axis:=Basis(Y,d*PI*.5)
		for floor in range(1,levels):
			var y:=4.+h*(floor-.5)
			for k in range(6):
				var p:=Vector3(d*16.05,y,-2.646-4.15*k)
				panel(panels,p,2.25,1.645,Color(TONES[random.randi()%TONES.size()]),axis)
				panel(small,p+axis.z*.035,.127,1.59,warm,axis)
			if variant%2==0: details.box(Vector3(d*16.19,y+1.17,-13),Vector3(.813,.161,24.065),warm)
			if variant%2:
				details.box(Vector3(d*16.186,y+1.03,-2.73),Vector3(.796,.185,4.418),edge)
	for floor in range(1,levels):
		var y:=4.+h*(floor-1.)
		for k in range(cols):
			var centre:=Vector3(-16.+bay*(k+.5),y+1.596,0.)
			var tint:=Color(TONES[random.randi()%TONES.size()])
			var open:=random.randf()<.092
			panel(lights if open else panels,centre,bay*.68,1.775,LIT.darkened(random.randf_range(.08,.33)) if open else tint)
			panel(small,centre+Z*.036,.123,1.783,warm)
			panel(small,centre+Z*.037+Y*.435,bay*.674,.079,warm)
			if random.randf()>.7: panel(small,centre+X*.586+Z*.037,.949,1.748,PALE.darkened(random.randf()*.6))
			if (k+variant)%3==0 or (k==0 or k==cols-1):
				var p:=centre-Y*1.54+Z*.61
				details.box(p,Vector3(bay,.207,1.4),warm)
				details.box(p+Vector3(0,.53,.57),Vector3(bay,.932,.182),tone)
				details.box(p+Vector3(0,.99,.562),Vector3(bay,.109,.255),edge)
				for d in [-1.,1.]:
					details.box(p+Vector3(d*bay*.48,.49,0.),Vector3(.109,.915,1.16),tone)
				if random.randf()<.35:
					var dh:=random.randf_range(.45,.94)
					panel(small,p+Z*.703+Y*(1.08-dh*.5),random.randf_range(.67,1.59),dh,Color.from_hsv(random.randf(),.61,.66))
			elif random.randf()>.56:
				var a:=centre+Vector3(.83,-1.018,.218)
				small.box(a,Vector3(.837,.521,.519),Color("#c4bda8"))
				small.cylinder(a+Z*.263,a+Z*.28,.198,METAL,8)
			elif variant%2:
				details.box(centre+Vector3(0,1.035,.269),Vector3(bay*.87,.198,.643),warm)
		g.box(Vector3(0,y,-.19),Vector3(32.73,.313,1.689),warm)
		details.box(Vector3(0,y-.104,.657),Vector3(32.87,.102,.171),edge)
	if variant%4==0:
		# A vertical stairwell crowned by a stepped parapet.
		g.box(Vector3(0,ht*.5,-.524),Vector3(3.352,ht+2.98,3.337),tone)
		for i in range(3):
			g.box(Vector3(.345*(i-1),ht*.5+1.57,1.196),Vector3(.149,ht+.91,.316),edge)
			g.box(Vector3(0.,ht+1.613+.36*i,-.295),Vector3(3.82-i*.47,.336,3.121),warm)
	elif variant%4==1:
		for d in [-1.,1.]:
			g.cylinder(Vector3(12.66*d,3.821,-1.28),Vector3(12.66*d,ht+1.07,-1.28),2.64,tone,16)
			for i in range(levels):
				var pos:=Vector3(12.66*d,3.892+i*h,-1.28)
				ring(details,pos,-1.31,1.31,2.54,.543,.85,warm,9)
				ring(details,pos,-1.31,1.31,3.072,.099,.122,edge,9)
				if i<levels-1: ring(panels,pos+Y*1.04,-.797,.797,2.693,0.,1.52,GLASS,7)
	else:
		for j in range(9):
			details.box(Vector3((j-4)*.543,ht-.203,.21),Vector3(.183,2.93,1.318),edge)
		g.box(Vector3(0.,ht+.65,-2.78),Vector3(6.35,1.745,6.327),tone)
	# Pavement-level shops. The projecting awning gives them a band of shade.
	for j in range(8):
		var p:=Vector3(j*3.875-13.56,1.622,0.)
		panel(panels,p,3.545,2.836,Color("#28303a").lightened(random.randf()*.18))
		details.box(p-X*1.833,Vector3(.469,3.45,.895),tone)
		var awn:=edge if j<4 else (GREEN if variant%2 else Color("#79482f"))
		details.box(p+Y*1.684+Z*.496,Vector3(3.9,.718,1.795),awn)
		if variant%2 and j>3:
			small.box(p+Y*.944+Z*1.595,Vector3(3.894,.082,2.29),warm,Basis(X,.24))
			for k in range(6):
				small.box(p+Vector3(k*.645-1.598,.958,1.598),Vector3(.308,.079,2.29),awn,Basis(X,.24))
		else:
			for k in range(3): panel(small,p+X*(k-1)*1.154+Z*.04,.073,2.76,PALE)
	return [g.build(matte),panels.build(coated),details.build(matte),small.build(matte),null if lights.triangles.is_empty() else lights.build(glow)]
