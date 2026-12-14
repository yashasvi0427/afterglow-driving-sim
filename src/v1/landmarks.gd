extends "res://src/world/site.gd"
## Original stylised elevations. Anchors and axes use the OSM outlines in
## blocks.json. Cornices, arches, material colours and massing are estimates.
const Ochre:=Color("#ca915c")
const Amber:=Color("#b16440")
const Sand:=Color("#dab27e")
const Pearl:=Color("#f3dec1")
const Coral:=Color("#b04e39")
const Deep:=Color("#623933")
const Limestone:=Color("#c7bb9f")
const Iron:=Color("#424651")
const Teal:=Color("#245c60")
const Brick:=Color("#8b503f")
const Jade:=Color("#406358")
const Glass:=Color("#244151")
const INK:=Color("#332a2d")
const Gap:=Color("#725643")
const Ebony:=Color("#222632")
const Copper:=Color("#be7f50")
const Gold:=Color("#f6b04e")
var shell:=Kit.new()
var trim:=Kit.new()
var lights:=Kit.new()
var fine:=Kit.new()
var shine:=Kit.new()
var hub:Node3D
var headings:Dictionary={}
var monuments:Dictionary={}
var district_data:Dictionary={}
var detail:=Kit.solid(.754,.027,false,true)

func setup(data:Dictionary) -> void:
	name="Landmark collection"
	random.seed=225806
	district_data=data
	gateway()
	palace()
	station()
	clock_tower()
	court()
	fountain()
	stadium()
	cinema()
	seafront()
	for k in monuments:
		var node:Node3D=monuments[k]
		headings[k]=node.global_transform

func begin(label:String,centre:Vector2,towards:Vector2) -> void:
	hub=Node3D.new()
	hub.name=label
	var forward:=Vector3(towards.x,0.,towards.y).normalized()
	hub.transform=Transform3D(Basis(Y.cross(forward),Y,forward),Vector3(centre.x,.0,centre.y))
	add_child(hub)
	monuments[label]=hub
	shell=Kit.new()
	trim=Kit.new()
	lights=Kit.new()
	fine=Kit.new()
	shine=Kit.new()

func finish(reach:=1510.) -> void:
	for row in [[shell,"Massing",matte,reach,true],[trim,"Stone",detail,513.,true],
			[fine,"Filigree",detail,167.,false],[lights,"Windows",glow,401.,false],[shine,"Bronze",coated,784.,true]]:
		var kit:Kit=row[0]
		if kit.triangles.is_empty():continue
		var p:=kit.bake(hub,row[1],row[2],row[4])
		p.visibility_range_end=row[3]
		p.visibility_range_end_margin=11.

func lettering(position:Vector3,words:String,size:float,tint:Color,face:=0,axis:=Basis.IDENTITY,reach:=107.) -> void:
	billboard(hub,Transform3D(axis,position),words,size,tint,face,reach)

func sphere_bands(kit:Kit,start:Vector3,profile:Array,tint:Color,count:int) -> void:
	for k in range(profile.size()-1):
		var a:Vector2=profile[k]
		var b:Vector2=profile[k+1]
		for i in range(count):
			var l:=normal_at(TAU*i/count)
			var r:=normal_at(TAU*(i+1)/count)
			var p:=start+l*a.x+Y*a.y
			var q:=start+r*a.x+Y*a.y
			var s:=start+l*b.x+Y*b.y
			var t:=start+r*b.x+Y*b.y
			var m:=(l*(b.y-a.y)+Y*(a.x-b.x)).normalized()
			var n:=(r*(b.y-a.y)+Y*(a.x-b.x)).normalized()
			kit.smooth_patch(p,q,t,s,m,n,n,m,tint)

func dome(at:Vector3,r:float,colour:Color,lift:=1.,segments:=18,gilded:=true) -> void:
	var curve:Array=[]
	for k in [Vector2(.935,.0),Vector2(.994,.219),Vector2(.971,.405),Vector2(.905,.59),
			Vector2(.722,.807),Vector2(.511,.976),Vector2(.213,1.148),Vector2(.051,1.288)]:
		curve.append(Vector2(k.x*r,k.y*r*lift))
	sphere_bands(shell,at,curve,colour,segments)
	var base:=at+Y*(1.285*r*lift)
	shine.cylinder(base,base+Y*r*.31,.091*r,Gold if gilded else colour,7,.011*r)
	shine.cylinder(base+Y*r*.046,base+Y*r*.15,.124*r,Copper,8,.049*r)
	if r>2.:
		for k in range(0,segments,2):
			var v:=normal_at(TAU*k/segments)
			for j in range(curve.size()-1):
				var a:Vector2=curve[j]
				var b:Vector2=curve[j+1]
				trim.beam(at+v*a.x+Y*a.y,at+v*b.x+Y*b.y,.072,.067,colour.lightened(.196))

func crown(at:Vector3,r:float,h:float,tone:Color,roof:Color,open:=false) -> void:
	shell.cylinder(at,at+Y*h*.157,r*1.103,tone.lightened(.125),8)
	if not open:shell.cylinder(at+Y*h*.124,at+Y*h*.84,r*.782,Gap,8)
	for i in range(8):
		var v:=normal_at(TAU*i/8.)
		trim.cylinder(at+v*r*.786+Y*h*.126,at+v*r*.786+Y*h*.886,r*.108,tone,7)
	trim.cylinder(at+Y*h*.743,at+Y*h*.893,r*.914,tone,8,r*1.117)
	shell.cylinder(at+Y*h*.893,at+Y*h*.99,r*1.16,tone.lightened(.13),8)
	dome(at+Y*h*.99,r,roof,.879,12)

func arch(kit:Kit,p:Vector3,axis:Basis,w:float,h:float,band:float,depth:float,tone:Color,fill:Color,steps:=10,peak:=0.) -> void:
	# A real opening through the spandrel. The vertical uprights end at
	# the spring line and the voussoirs follow the curved silhouette.
	var radius:=w*.5
	var rise:=minf(radius*(1.+peak),h*.696)
	var sill:=h-rise
	var right:=axis.x
	var normal:=axis.z
	var centre:=p+Y*sill
	var behind:=normal*depth
	if fill.a>.01:
		panel(kit,p+Y*sill*.5-normal*.012,w,sill,fill,axis)
	for s:float in [-1.,1.]:
		var point:=centre+right*s*(radius+band*.5)
		kit.box(point-Y*sill*.5-behind*.5,Vector3(band,sill,depth),tone,axis)
		kit.box(point-Y*band*.3-behind*.44,Vector3(band*1.292,band*.54,depth*1.24),tone.lightened(.114),axis)
	var u:=centre+right*radius
	var outer:=centre+right*(radius+band)
	for k in range(steps):
		var angle:=PI*(k+1)/steps
		var dx:=cos(angle)
		var dy:=sin(angle)*(1.-absf(dx)*peak*.19)
		var v:=centre+right*radius*dx+Y*rise*dy
		var top:=centre+right*(radius+band)*dx+Y*(rise+band)*dy
		var t:=tone if k%2==0 else tone.lightened(.088)
		kit.patch(u,v,top,outer,t,normal)
		kit.patch(outer-behind,top-behind,v-behind,u-behind,t,-normal)
		kit.patch(u,u-behind,v-behind,v,t.darkened(.211))
		kit.patch(top,top-behind,outer-behind,outer,t)
		if fill.a>.01:kit.tri(centre-normal*.012,u-normal*.012,v-normal*.012,fill,normal)
		u=v
		outer=top

func flag(at:Vector3,length:float) -> void:
	trim.cylinder(at,at+Y*length,.061,PALE,7,.035)
	var origin:=at+Y*(length-.145)
	var span:=length*.567
	for j in range(3):
		var tone:Color=[Color("#ee8b39"),WHITE,Color("#308d51")][j]
		for i in range(7):
			var u:=i/7.
			var v:=(i+1)/7.
			var a:=origin-X*span*u+Z*(sin(u*5.29)*span*.067)-Y*(span*(.208*j+u*.098))
			var b:=origin-X*span*v+Z*(sin(v*5.29)*span*.067)-Y*(span*(.208*j+v*.098))
			trim.patch(a,b,b-Y*span*.209,a-Y*span*.209,tone,Z)
	var chakra:=origin-X*span*.5-Y*span*.361+Z*span*.044
	fine.torus(chakra,Z,span*.077,span*.006,Color("#273969"),18,3)
	for i in range(24):
		var v:=Vector3(cos(TAU*i/24.),sin(TAU*i/24.),0.)
		fine.beam(chakra,chakra+v*.077*span,.012,.014,Color("#273969"),Z)

func gateway() -> void:
	begin("Apollo Bunder",Vector2(1425.45,628.38),Vector2(-.615,-.789))
	var basalt:=Color("#c5a06d")
	var plinth:=Color("#98866e")
	shell.box(Vector3(0,.021,0),Vector3(54.,.258,31.9),plinth)
	for i in range(4):
		shell.box(Y*(.117+i*.083),Vector3(45.11-i*.63,.166,21.2-i*.65),Sand.darkened(.16))
	for s:float in [-1.,1.]:
		var x:=s*7.33
		shell.box(Vector3(x,7.21,0),Vector3(3.77,13.92,14.7),basalt)
		shell.box(Vector3(x,1.18,0),Vector3(4.08,1.833,15.329),Ochre)
		shell.box(Vector3(x,14.516,0.),Vector3(4.03,2.31,15.12),basalt)
		shell.box(Vector3(s*18.33,4.71,0.),Vector3(3.833,8.94,11.76),basalt)
		shell.box(Vector3(s*13.25,10.213,0.),Vector3(8.62,4.69,11.76),basalt)
		shell.box(Vector3(s*13.25,12.054,0.),Vector3(9.15,.424,12.59),Pearl)
		for j in range(13):
			var h:=j*.695+.723
			trim.box(Vector3(s*18.33,h,0.),Vector3(3.95,.073,11.89),plinth)
		for f:float in [-1.,1.]:
			var p:=Vector3(x,0.,6.41*f)
			shell.cylinder(p,p+Y*17.1,1.19,Ochre,8,.877)
			for y:float in [.584,1.087,7.441,10.02,13.12,14.93,16.57]:
				trim.cylinder(p+Y*y,p+Y*(y+.21),1.252-.012*y,Pearl,8)
			crown(p+Y*16.92,1.539,2.872,basalt,basalt.lightened(.075),true)
			var corner:=Vector3(s*18.822,.0,f*5.22)
			shell.cylinder(corner,corner+Y*11.941,1.179,basalt,8,.986)
			crown(corner+Y*11.724,1.398,1.859,Sand,basalt,true)
		var side_axis:=Basis(Y,s*PI*.5)
		for j in range(3):
			arch(trim,Vector3(20.26*s,1.876,(j-1)*2.063),side_axis,1.248,4.669,.184,.215,Sand,Gap,6,.34)
	for zsign:float in [1.,-1.]:
		var m:=Basis.IDENTITY if zsign>0 else Basis(Y,PI)
		var front:=Z*zsign
		arch(trim,front*7.498+Y*.396,m,10.121,13.067,.663,7.562,Sand,Color.TRANSPARENT,22,.369)
		arch(fine,front*7.582+Y*.402,m,10.724,13.461,.228,.204,Pearl,Color.TRANSPARENT,22,.369)
		for s:float in [-1.,1.]:
			arch(trim,X*s*12.978+front*5.968+Y*.299,m,5.86,7.338,.687,6.026,Sand,Color.TRANSPARENT,12,.292)
			for j in range(4):
				var x:=s*(10.836+j*1.459)
				arch(trim,Vector3(x,8.784,zsign*5.978),m,.86,1.651,.109,.184,Pearl,Gap,6,.273)
			for j in range(12):
				var x:=s*(9.544+j*.833)
				trim.box(Vector3(x,12.691,zsign*5.793),Vector3(.434,.939,.312),Pearl)
				trim.cylinder(Vector3(x,13.112,zsign*5.793),Vector3(x,13.59,zsign*5.793),.257,basalt,5,.0)
		var cap:=front*7.632+Y*15.4
		panel(trim,cap,13.14,1.886,Sand,m)
		for row in range(3):
			for j in range(28):
				if (j+2*row)%7==0:continue
				fine.box(cap+X*(j-13.5)*.276+Y*(.38-row*.18)+front*.036,Vector3(.191,.035,.039),Gap)
		for j in range(14):
			var x:=(j-6.5)*.931
			arch(trim,Vector3(x,16.54,7.51*zsign),m,.656,1.17,.091,.298,basalt,Gap,6,.18)
			fine.box(Vector3(x,18.641,7.493*zsign),Vector3(.368,.822,.331),Pearl)
	shell.box(Y*15.73,Vector3(18.46,4.05,14.87),basalt)
	shell.box(Y*14.328,Vector3(18.852,.433,15.441),Pearl)
	shell.box(Y*18.07,Vector3(19.3,.546,15.633),Sand)
	shell.cylinder(Y*17.944,Y*19.512,6.36,basalt,20)
	dome(Y*19.11,5.294,basalt,.643,22,false)
	flag(Vector3(-23.29,.14,9.79),10.4)
	for k in range(23):
		var x:=(k-11)*2.234
		trim.cylinder(Vector3(x,.16,12.921),Vector3(x,.79,12.921),.114,CHARCOAL,7,.086)
	finish()

func palace() -> void:
	begin("Taj Mahal Palace",Vector2(1275.2,637.7),Vector2(.916,.402))
	var plaster:=Color("#d68a6e")
	var white:=Color("#ecdabc")
	var ruby:=Color("#b64734")
	shell.box(Vector3(0,10.99,-2.1),Vector3(132.68,22.64,40.1),plaster)
	shell.box(Vector3(0,2.93,17.),Vector3(132.9,5.918,3.71),Sand)
	shell.box(Vector3(0,21.82,-1.7),Vector3(134.34,.86,41.17),white)
	for side:float in [1.,-1.]:
		var m:=Basis.IDENTITY if side>0. else Basis(Y,PI)
		var z:=18.18 if side>0 else -22.39
		for k in range(31):
			var x:=(k-15)*4.21
			var p:=Vector3(x,.207,z)
			arch(trim,p+Z*side*1.086,m,3.132,4.996,.331,.59,white,Glass,7,.14)
			for j in range(4):
				var win:=p+Y*(5.34+j*4.076)
				arch(trim,win,m,2.453,3.289,.195,.24,white,Glass if (j+k)%7!=0 else LIT,6)
				fine.box(win+Y*1.411+Z*side*.07,Vector3(.092,2.826,.156),white)
				fine.box(win+Y*1.82+Z*.057*side,Vector3(2.44,.087,.122),white)
			if k%2==0:
				trim.box(p+Y*21.91,Vector3(1.066,1.267,.94),white)
				trim.cylinder(p+Y*22.411,p+Y*23.13,.516,white,6,.08)
		for i in range(5):
			trim.box(Vector3(0,5.319+i*4.07,z),Vector3(132.3,.348,1.11),white)
		for x:float in [-53.83,-31.43,0.,31.43,53.83]:
			var tower:=Vector3(x,0,z)
			shell.box(tower+Y*11.53,Vector3(9.96,23.424,4.736),plaster)
			shell.box(tower+Y*22.36,Vector3(10.4,.855,5.074),white)
			for j in range(5):
				for q in range(3):
					var origin:=tower+Vector3((q-1)*2.676,1.247+4.133*j,2.482*side)
					arch(trim,origin,m,1.692,3.224,.17,.26,white,Glass,6,.12)
				trim.box(tower+Y*(4.898+4.133*j)+Z*side*2.61,Vector3(9.947,.302,1.183),white)
			crown(tower+Y*23.053,2.323,2.298,white,ruby)
	for s:float in [-1.,1.]:
		var p:=X*s*62.478+Z*15.
		shell.cylinder(p,p+Y*22.921,5.91,plaster,12)
		for j in range(6):
			trim.cylinder(p+Y*(1.+4.204*j),p+Y*(1.48+4.204*j),6.047,white,12)
		crown(p+Y*22.716,5.743,4.32,white,ruby)
	shell.box(Vector3(0,23.903,6.),Vector3(17.,8.167,23.),plaster)
	shell.cylinder(Vector3(0,26.94,6),Vector3(0,33.6,6),8.04,white,16)
	for j in range(18):
		var n:=normal_at(j*TAU/18.)
		var m:=Basis(Y.cross(n),Y,n)
		arch(trim,Vector3(0,28.28,6)+n*8.084,m,1.441,3.316,.231,.64,white,Gap,6)
	shell.cylinder(Vector3(0,32.611,6),Vector3(0,33.613,6),8.624,Sand,18)
	dome(Vector3(0,33.413,6),8.842,ruby,1.061,28)
	for s:float in [-1.,1.]:
		for z:float in [-2.,14.]:crown(Vector3(s*7.865,27.262,z),1.429,2.91,white,ruby)
	finish(1710.)

func clock(at:Vector3,axis:Basis,radius:float) -> void:
	var n:=axis.z
	shine.cylinder(at-n*.127,at+n*.038,radius*1.14,Gap,20)
	trim.cylinder(at+n*.035,at+n*.054,radius,Color("#ffedb9"),24)
	shine.torus(at+n*.06,n,radius,.054*radius,Copper,24,4)
	for j in range(12):
		var side:=axis*Vector3(sin(j*PI/6.),cos(j*PI/6.),0)
		fine.beam(at+side*radius*.772+n*.068,at+side*radius*.944+n*.068,.054*radius,.071*radius,INK,n)
	for k in range(2):
		var dir:=axis*(Vector3(-.06,-.612,0.) if k==0 else Vector3(.853,.118,0.))
		trim.beam(at+n*.098,at+dir*radius+n*.098,radius*.072,.062,INK,n)

func victorian_wing(origin:Vector3,m:Basis,bays:int,step:float,colour:Color,ht:=3) -> void:
	var width:=bays*step
	var normal:=m.z
	var foot:=origin-normal*6.2
	shell.box(foot+Y*(ht*3.25),Vector3(width,ht*6.5,12.54),colour,m)
	for floor_idx in range(ht):
		var s:=origin+Y*(floor_idx*6.5)
		shell.box(s+Y*.76,Vector3(width+.292,.801,1.103),Sand,m)
		trim.box(s+Y*6.012,Vector3(width+.43,.211,1.014),Pearl,m)
		trim.box(s+Y*6.299,Vector3(width+.61,.301,1.241),Ochre,m)
		var num:=bays if floor_idx<1 else bays*2
		for k in range(num):
			var point:=s+m.x*((k-(num-1)*.5)*width/num)
			var w:=(width/num)*(.659 if floor_idx>0 else .737)
			var start:=point+Y*(1.411 if floor_idx else .13)+normal*.296
			arch(trim,start,m,w,4.13 if floor_idx else 5.612,.256,.444,Pearl,Glass if (k+floor_idx)%9 else LIT,7,.512)
			if floor_idx>0:
				fine.box(start+Y*1.396+normal*.066,Vector3(.091,2.76,.082),Sand,m)
				fine.box(start+Y*2.71+normal*.067,Vector3(w,.123,.102),Sand,m)
			if k%2==0:
				trim.cylinder(point+Y*.61+m.x*width/num*.48+normal*.511,point+Y*5.77+m.x*width/num*.48+normal*.511,.203,Ochre,7,.145)
	var crest:=foot+Y*(ht*6.5)
	for k in range(bays+1):
		var pos:=crest+m.x*((k-bays*.5)*step)+normal*6.4
		shell.box(pos+Y*.505,Vector3(.728,1.345,.827),Sand,m)
		trim.cylinder(pos+Y*.959,pos+Y*2.196,.419,colour,6,.077)
	var left:=crest-m.x*(width*.5)
	var right:=crest+m.x*(width*.5)
	for f:float in [-1.,1.]:
		shell.patch(left+normal*6.76*f,right+normal*6.76*f,right+Y*4.56,left+Y*4.56,Coral.darkened(.21),(normal*f+Y*1.63).normalized())

func station() -> void:
	begin("CSMT",Vector2(1519.5,-1353.6),Vector2(-.995,.101))
	victorian_wing(Vector3(0.,0.,11.8),Basis.IDENTITY,10,5.78,Amber)
	shell.box(Vector3(0,9.66,-13.),Vector3(105.4,19.47,44.4),Amber)
	for sign_x:float in [-1.,1.]:
		victorian_wing(Vector3(sign_x*40.58,0.,36.23),Basis.IDENTITY,5,4.909,Brick,4)
		victorian_wing(Vector3(sign_x*52.77,0.,.109),Basis(Y,sign_x*PI*.5),12,5.46,Amber)
		victorian_wing(Vector3(sign_x*28.46,0.,21.925),Basis(Y,-sign_x*PI*.5),4,5.18,Ochre)
		for v:float in [29.,51.9]:
			var p:=X*v*sign_x+Z*35.66
			shell.cylinder(p,p+Y*25.3,2.081,Sand,8)
			for i in range(4):
				trim.cylinder(p+Y*(i*6.3+.28),p+Y*(i*6.3+.756),2.243,Pearl,8)
			shine.cylinder(p+Y*24.6,p+Y*33.8,2.554,Deep,8,.041)
		var g:=X*sign_x*40.62+Z*36.771
		shell.tri(g+Y*25.31-X*10.673,g+Y*25.31+X*10.673,g+Y*34.646,Sand,Z)
		for v:float in [1.,-1.]:trim.beam(g+Y*25.31+X*10.673*v,g+Y*34.646,.552,.773,Pearl)
		clock(g+Y*28.461+Z*.059,Basis.IDENTITY,1.783)
	var root:=Vector3(0.,0.,12.)
	shell.box(root+Y*13.75,Vector3(19.34,27.66,14.),Ochre)
	arch(trim,root+Z*7.448+Y*.24,Basis.IDENTITY,8.1,11.454,.746,.59,Pearl,Gap,14,.59)
	clock(root+Z*7.325+Y*16.979,Basis.IDENTITY,3.225)
	shell.cylinder(root+Y*23.21,root+Y*32.28,11.1,Sand,8)
	for k in range(8):
		var n:=normal_at(TAU*(k+.5)/8.)
		var m:=Basis(Y.cross(n),Y,n)
		var point:=root+n*10.471+Y*24.88
		for i in range(-1,2):
			arch(trim,point+m.x*i*2.182,m,1.432,5.168,.254,.521,Pearl,Glass,7,.548)
		var tip:=root+normal_at(TAU*k/8.)*10.81
		shell.cylinder(tip+Y*24.1,tip+Y*32.234,1.27,Sand,8)
		shine.cylinder(tip+Y*31.925,tip+Y*37.905,1.495,Brick,8,.028)
	shell.cylinder(root+Y*31.244,root+Y*32.405,11.491,Pearl,16)
	dome(root+Y*32.14,10.838,Coral.darkened(.19),1.139,24)
	shell.cylinder(root+Y*46.1,root+Y*50.83,1.981,Sand,8,1.167)
	shine.cylinder(root+Y*50.73,root+Y*54.31,.598,Jade,8,.152)
	lettering(Vector3(0.,11.391,19.991),"छत्रपती शिवाजी महाराज टर्मिनस",.491,Pearl,2)
	finish(1904.)

func clock_tower() -> void:
	begin("Rajabai",Vector2(948.6,-224.1),Vector2(-.999,.03))
	var stone:=Color("#c39664")
	shell.box(Y*21.29,Vector3(9.971,42.62,9.962),stone)
	for j in range(4):
		var m:=Basis(Y,j*PI*.5)
		var n:=m.z
		var base:=n*5.073
		for x:float in [-4.359,4.359]:
			var p:=base+m.x*x
			shell.cylinder(p,p+Y*42.12,.732,Ochre,8,.488)
			crown(p+Y*42.17,.927,2.49,stone,Limestone)
		for row in range(5):
			var h:=1.17+row*7.94
			for q in range(3):
				arch(trim,base+Y*h+m.x*2.24*(q-1),m,1.499,6.241,.264,.417,Pearl,Gap,8,.63)
			trim.box(base+Y*(h+6.965),Vector3(10.93,.388,1.231),Pearl,m)
	for level in range(2):
		var span:=5.481 if level==0 else 4.284
		var h:=41.363+15.655*level
		shell.cylinder(Y*h,Y*(h+15.763),span,stone,8)
		for k in range(8):
			var normal:=normal_at(TAU*k/8.)
			var mid:=normal_at(TAU*(k+.5)/8.)
			var m:=Basis(Y.cross(mid),Y,mid)
			var p:=Y*h+normal*span
			shell.cylinder(p,p+Y*16.107,.566,Pearl,8,.339)
			shine.cylinder(p+Y*15.941,p+Y*19.104,.615,Limestone,6,.024)
			var front:=mid*span*.954+Y*(h+.988)
			for side:float in [-1.,1.]:
				arch(trim,front+m.x*side*span*.147,m,span*.225,9.425 if level else 7.595,.139,.252,Pearl,INK,8,.586)
			if level==0:
				clock(front+Y*10.82,m,1.849)
			else:
				trim.cylinder(front+Y*11.66,front+Y*11.66+mid*.28,1.21,Pearl,10)
				trim.cylinder(front+Y*11.66+mid*.274,front+Y*11.66+mid*.317,.854,Gap,10)
		for c in [1.,15.161]:
			shell.cylinder(Y*(h+c-.492),Y*(h+c),span+.697,Sand,8)
	shell.cylinder(Y*72.632,Y*79.305,4.693,Limestone,8,1.071)
	shine.cylinder(Y*79.26,Y*83.297,1.099,Copper,8,.099)
	finish(2374.)

func court() -> void:
	begin("Bombay High Court",Vector2(976.,-382.),Vector2(-.987,-.158))
	var stone:=Color("#916a4b")
	shell.box(Vector3(0.,9.959,1.1),Vector3(158.12,20.061,35.419),stone)
	victorian_wing(Vector3(0,0,23.063),Basis.IDENTITY,29,5.795,stone)
	victorian_wing(Vector3(0,0,-22.7),Basis(Y,PI),22,7.622,Amber)
	for s:float in [-1.,1.]:
		victorian_wing(Vector3(s*84.33,0.,.08),Basis(Y,PI*s*.5),8,5.944,stone)
		for d:float in [-1.,1.]:
			var m:=Basis.IDENTITY if d>0 else Basis(Y,PI)
			for x:float in [11.4,73.97]:
				var p:=Vector3(s*x,0.,d*23.772)
				shell.cylinder(p,p+Y*25.146,3.174,stone,8)
				shell.cylinder(p+Y*25.085,p+Y*35.26,3.653,Deep,8,.128)
				for i in range(4):
					trim.cylinder(p+Y*i*6.09,p+Y*(i*6.09+.593),3.395,Sand,8)
					arch(trim,p+m.z*3.205+Y*(i*6.09+1.195),m,1.85,4.113,.208,.231,Pearl,Glass,7,.582)
				trim.cylinder(p+Y*24.479,p+Y*25.274,3.573,Pearl,8)
		var peak:=Vector3(0.,0.,26.059*s)
		var axis:=Basis.IDENTITY if s>0. else Basis(Y,PI)
		shell.box(peak+Y*11.391-axis.z*3.,Vector3(20.46,22.859,7.66),stone)
		shell.tri(peak-X*10.42+Y*22.81,peak+X*10.42+Y*22.81,peak+Y*34.913,stone,axis.z)
		for dx:float in [-1.,1.]:shell.beam(peak+X*10.166*dx+Y*22.62,peak+Y*35.048,.584,.591,Sand)
		arch(trim,peak+axis.z*.936+Y*.155,axis,6.116,8.124,.731,.955,Pearl,Gap,12,.432)
		for j in range(-2,3):
			arch(trim,peak+Y*10.126+axis.z*.911+X*3.123*j,axis,2.198,9.389,.339,.732,Sand,Glass,8,.729)
		lettering(peak+Y*21.364+axis.z*1.069,"HIGH  COURT",.831,Pearl,0,axis)
		clock(peak+Y*26.563+axis.z*.121,axis,2.491)
	flag(Vector3(0,34.39,26.07),6.5)
	finish(1307.)

func fountain() -> void:
	begin("Flora Fountain",Vector2(1102.88,-537.),Vector2(.079,-.997))
	var stone:=Color("#d1c097")
	var water:=Color("#538783")
	shell.cylinder(-Y*.21,Y*.22,7.813,Limestone,24)
	for i in range(4):
		shell.cylinder(Y*(.19+i*.177),Y*(.4+i*.177),7.337-i*.413,stone,16)
	shell.cylinder(Y*.886,Y*.957,6.029,water,20)
	ring(trim,Y*.916,.0,TAU,5.902,.255,.301,Pearl,20)
	shell.cylinder(Y*.911,Y*1.899,3.332,stone,8,2.751)
	shell.cylinder(Y*1.733,Y*4.951,1.537,Sand,8,1.142)
	for i in range(4):
		var n:=normal_at(TAU*i/4.)
		var m:=Basis(Y.cross(n),Y,n)
		var origin:=n*2.501
		shell.cylinder(origin+Y*1.,origin+Y*2.09,1.223,stone,8,.684)
		trim.cylinder(origin+Y*2.071,origin+Y*2.461,.685,Pearl,12,1.157)
		trim.cylinder(origin+Y*2.456,origin+Y*2.471,1.084,water,12)
		arch(trim,n*1.893+Y*1.91,m,1.144,2.624,.168,.861,Pearl,Gap,7,.506)
		for s:float in [-1.,1.]:
			var pole:=n*1.676+m.x*s*.707
			trim.cylinder(pole+Y*1.86,pole+Y*4.47,.175,Pearl,8,.125)
			trim.cylinder(pole+Y*4.37,pole+Y*4.61,.163,Limestone,8,.269)
			var source:=Y*3.431+n*1.866+X*.02
			var last:=source
			for j in range(9):
				var t:=(j+1)/9.
				var p:=source+n*t*.756+Y*(.486*t-1.518*t*t)+m.x*s*t*.117
				shine.beam(last,p,.034,.034,Color("#a9dedd"))
				last=p
	trim.cylinder(Y*4.491,Y*4.816,2.096,stone,12,1.817)
	trim.cylinder(Y*4.799,Y*5.239,1.305,Pearl,12,.701)
	trim.cylinder(Y*5.233,Y*5.955,.697,stone,10,.518)
	sphere_bands(trim,Y*5.64,[Vector2(.496,0),Vector2(.371,1.2),Vector2(.243,1.436),Vector2(.419,1.906),Vector2(.148,2.063),Vector2(.219,2.355),Vector2(.151,2.556),Vector2(.014,2.626)],Pearl,10)
	for s:float in [-1.,1.]:
		var a:=Y*7.523+X*s*.29
		trim.beam(a,a+X*s*.284-Y*.481,.124,.166,Pearl)
		trim.beam(a+X*s*.284-Y*.481,a+X*s*.479+Z*.086-Y*(.684-s*.294),.092,.119,Pearl)
	finish(478.)

func stadium() -> void:
	begin("Wankhede",Vector2(485.,-1256.),Vector2(-.996,.071))
	var blue:=Color("#2a5b87")
	var steps:=40
	shell.cylinder(-Y*.136,Y*.065,70.,Color("#72844b"),steps)
	shell.box(Y*.088,Vector3(3.557,.071,21.14),Limestone)
	for j in range(steps):
		var a:=normal_at(TAU*j/steps)
		var b:=normal_at(TAU*(j+1)/steps)
		var mid:=(a+b).normalized()
		var axis:=Basis(Y.cross(mid),Y,mid)
		var outer:=88.484
		var level:=18.35 if j%20>=3 and j%20<17 else 23.026
		shell.patch(a*outer,b*outer,b*outer+Y*level,a*outer+Y*level,Limestone,mid)
		shell.patch(a*65.33+Y*.076,b*65.33+Y*.076,b*outer+Y*level,a*outer+Y*level,blue if j%4 else Color("#c6a473"),(-mid+Y).normalized())
		for k in range(3):
			var h:=1.668+5.101*k
			trim.box(mid*88.34+Y*h,Vector3(13.65,3.14,1.01),Glass,axis)
			trim.box(mid*88.488+Y*(h+1.946),Vector3(14.127,.561,2.377),Sand,axis)
		var high:=level+4.39
		shell.cylinder(a*89.1,a*89.1+Y*high,.637,PALE,7,.414)
		var left:=a*91.881+Y*high
		var right:=b*91.881+Y*high
		var front:=a*68.811+Y*(high+3.773)
		var end:=b*68.811+Y*(high+3.773)
		shell.patch(left,front,end,right,WHITE,(Y+mid*.16).normalized())
		shell.patch(left,right,end,front,Limestone,-(Y+mid*.16).normalized())
		shell.beam(left,front,.431,.469,PALE)
		shell.beam(front,end,.531,.72,WHITE)
		if j%10==4:
			var p:=a*86.39
			shell.cylinder(p,p+Y*46.9,.952,PALE,8,.489)
			var bank:=Basis(Y.cross(-a),Y,-a)*Basis(X,.364)
			shell.box(p+Y*47.366,Vector3(16.49,6.977,.925),Iron,bank)
			for u in range(12):
				for k in range(5):
					lights.box(p+Y*47.366+bank*Vector3((u-5.5)*1.319,(k-2)*1.336,.556),Vector3(1.111,1.09,.293),WHITE,bank)
	trim.box(Vector3(0.,11.927,89.719),Vector3(47.2,3.871,1.783),blue)
	lettering(Vector3(0.,11.836,90.753),"W A N K H E D E    S T A D I U M",2.37,WHITE,1,Basis.IDENTITY,255.)
	finish(1566.)

func cinema() -> void:
	begin("Regal",Vector2(1209.2,337.1),Vector2(.772,-.636))
	var mint:=Color("#548581")
	shell.box(Y*7.683,Vector3(40.91,15.749,27.17),Limestone)
	shell.box(Y*1.781+Z*13.896,Vector3(33.27,3.562,1.236),Glass)
	for i in range(-6,7):
		trim.box(Vector3(i*2.631,1.808,14.503),Vector3(.227,3.62,.377),Copper)
	for k in range(3):
		shell.box(Y*(3.845+k*.335)+Z*14.563,Vector3(39.827-k*.422,.239,5.164),Pearl if k%2==0 else mint)
	shell.box(Y*9.37+Z*13.541,Vector3(11.261,21.827,2.516),Sand)
	for i in range(-3,4):
		shell.box(Vector3(i*1.4,12.65,14.938),Vector3(.55,15.655-abs(i)*.876,.542),mint if i%2 else Pearl)
	trim.box(Vector3(0,9.74,15.227),Vector3(13.14,3.15,.35),Deep)
	lettering(Vector3(0.,9.784,15.49),"R E G A L",2.16,Gold,1,Basis.IDENTITY,189.)
	for s:float in [-1.,1.]:
		trim.box(Vector3(0.,9.74+s*1.523,15.422),Vector3(13.36,.095,.097),Copper)
		trim.box(Vector3(s*6.602,9.74,15.422),Vector3(.098,3.126,.099),Copper)
		for i in range(24):
			lights.box(Vector3((i-11.5)*.538,9.74+s*1.336,15.457),Vector3(.074,.077,.084),Gold)
	for j in range(-7,8):
		trim.box(Vector3(j*2.61,4.177,17.108),Vector3(.275,.907,.157),Copper)
		lights.box(Vector3(j*2.61,4.177,17.208),Vector3(.064,.582,.097),Gold)
	# A stepped canopy and ticket windows at street level.
	trim.box(Vector3(0.,1.379,15.032),Vector3(6.14,2.759,1.561),Glass)
	trim.box(Vector3(.0,.914,15.842),Vector3(6.41,.138,.375),Copper)
	trim.box(Vector3(.0,2.764,15.741),Vector3(6.587,.395,.881),Pearl)
	for j in range(-2,3):
		trim.box(Vector3(j*1.48,1.373,15.862),Vector3(.067,2.628,.081),Copper)
	lettering(Vector3(.0,2.294,15.911),"B O X   O F F I C E",.429,Pearl,1)
	for s:float in [-1.,1.]:
		for k in range(3):
			shell.box(Vector3(12.61*s,7.89+k*2.94,13.67),Vector3(12.36,1.645,.423),Glass)
			trim.box(Vector3(12.61*s,6.881+k*2.94,13.863),Vector3(13.14,.335,.955),Pearl)
		var poster:=Vector3(10.53*s,2.041,14.877)
		trim.box(poster,Vector3(3.294,3.085,.272),Amber if s<0 else mint)
		lettering(poster+Z*.171,"BAY\nLIGHTS" if s<0 else "शहर\nके सपने",.536,WHITE,2)
	finish(764.)

func ferry(at:Vector3,scale_:float,heading:float,paint:Color) -> void:
	var m:=Basis(Y,heading)
	var t:=Transform3D(m.scaled(Vector3.ONE*scale_),at)
	var sections:=[Vector2(5.726,1.54),Vector2(-2.19,1.83),Vector2(-4.34,1.485),Vector2(-6.54,.031)]
	for s:float in [-1.,1.]:
		for i in range(3):
			var a:Vector2=sections[i]
			var b:Vector2=sections[i+1]
			var lo_a:=t*Vector3(a.y*s*.81,-.609,a.x)
			var lo_b:=t*Vector3(b.y*s*.81,-.609,b.x)
			var mid_a:=t*Vector3(a.y*s,.69,a.x)
			var mid_b:=t*Vector3(b.y*s,.69,b.x)
			var hi_a:=t*Vector3(a.y*s,1.056,a.x)
			var hi_b:=t*Vector3(b.y*s,1.056,b.x)
			shell.patch(lo_a,lo_b,mid_b,mid_a,paint,m.x*s)
			shell.patch(mid_a,mid_b,hi_b,hi_a,WHITE,m.x*s)
			shell.patch(hi_a,hi_b,t*Vector3(0,1.056,b.x),t*Vector3(0,1.056,a.x),Ochre,Y)
		for j in range(-2,3):
			var p:=t*Vector3(1.37*s,1.,j*1.73+.406)
			trim.cylinder(p,p+Y*scale_*2.116,.055*scale_,PALE,5)
			if j%2==0:trim.torus(p+m.x*s*.462*scale_,m.x,.291*scale_,.124*scale_,CHARCOAL,8,4)
	shell.box(t*Vector3(0,3.014,.38),Vector3(3.272,.191,8.147)*scale_,paint,m)
	shell.box(t*Vector3(0,1.84,-2.387),Vector3(2.72,1.669,1.987)*scale_,WHITE,m)
	trim.box(t*Vector3(0,2.29,-2.387),Vector3(2.756,.61,2.016)*scale_,Glass,m)
	var pole:=t*Vector3(0,3.012,-2.414)
	trim.cylinder(pole,pole+Y*scale_*3.679,.058*scale_,METAL,6)
	trim.patch(pole+Y*3.67*scale_,pole+Y*2.708*scale_,pole+(Y*2.731+m.z*1.624)*scale_,pole+(Y*3.317+m.z*1.731)*scale_,Coral,m.x)

func seafront() -> void:
	begin("Ferry landing",Vector2(1400.,600.),Vector2(0.,1.))
	var coast:=[Vector2(1234,863.9),Vector2(1325.3,647.9),Vector2(1330.8,642.2),Vector2(1339.9,637.3),
		Vector2(1379.1,630.3),Vector2(1388.7,633.),Vector2(1413.6,662.8),Vector2(1418.8,663.9),Vector2(1421.4,657.1),
		Vector2(1454.1,632.),Vector2(1462.,629.6),Vector2(1461.9,623.7),Vector2(1436.6,591.6),Vector2(1464.,527.4),
		Vector2(1469.3,521.5),Vector2(1464.7,519.1),Vector2(1461.2,524.3),Vector2(1421.4,524.7),Vector2(1405.6,521.),Vector2(1387.8,499.5),
		Vector2(1467.6,438.8),Vector2(1580.,564.2)]
	for i in range(1,coast.size()):
		var a:=Vector3(coast[i-1].x-1400.,0.,coast[i-1].y-600.)
		var b:=Vector3(coast[i].x-1400.,0.,coast[i].y-600.)
		var d:=b-a
		shell.beam(a-Y*1.347,b-Y*1.347,.7,3.443,Color("#8f7b6c"))
		shell.beam(a+Y*.417,b+Y*.417,.821,.133,Limestone)
		if i==9 or i==14 or i==8:continue
		for h:float in [.847,1.087]:
			trim.beam(a+Y*h,b+Y*h,.052,.066,Iron)
		var count:=maxi(1,roundi(d.length()/2.461))
		for j in range(count):
			var p:=a+d*j/count
			trim.cylinder(p+Y*.462,p+Y*1.178,.049,Iron,5)
			if j%8==1 and i not in [1,2]:
				trim.cylinder(p+Y*.46,p+Y*3.867,.079,Iron,7,.037)
				trim.cylinder(p+Y*3.651,p+Y*3.86,.148,Iron,8,.27)
				lights.cylinder(p+Y*3.86,p+Y*4.226,.27,LIT,8,.184)
				trim.cylinder(p+Y*4.214,p+Y*4.477,.281,Iron,8,.0)
	for j in range(31):
		var pos:=Vector3(random.randf_range(-19.,280.),-2.551,random.randf_range(105.,398.))
		ferry(pos,random.randf_range(.79,1.6),random.randf_range(-1.391,.744),[Coral,Teal,Glass,Amber,WHITE][j%5])
	for i in range(7):
		var p:=Vector3(-41.+i*9.3,0.,-49.778)
		trim.box(p+Y*.198,Vector3(5.02,.517,3.94),Limestone)
		trim.box(p+Y*.492,Vector3(5.33,.128,4.121),Sand)
		trim.box(p+Y*.598,Vector3(4.62,.19,3.497),Jade)
	finish(1553.)
