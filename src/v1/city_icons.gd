extends "res://src/v1/landmarks.gd"
## The Sea Link carriageways come from the traffic graph. The stay spacing,
## tower forms, colours, light fixtures and anchorage elevations are artistic
## estimates. All crossheads are above the marked lanes.
const Network=preload("res://src/v1/network.gd")
const LINK_IDS:=[56683663,289540742]
const Cement:=Color("#ddd8c6")
const Basalt:=Color("#655b5a")
const BridgeGrey:=Color("#95a3aa")
const Ivory:=Color("#f2f1dd")
const GlassBlue:=Color("#325367")
const Lantern:=Color("#ffdd8e")
const Violet:=Color("#443e51")
var spines:Array[PackedVector3Array]=[]
var anchor_count:=0
var lamp_count:=0
var stays:=0

func fill_city(net:Network) -> void:
	if net.meta.region!="mumbai":return
	var samples:=[PackedVector3Array(),PackedVector3Array()]
	# Use actual drive geometry, including any vertical transitions. Both
	# long spans are monotonic in local Z, even at their northern curve.
	for i in net.candidates(Vector2(-522.,-11295.),1777.):
		var which:=LINK_IDS.find(net.way(i))
		if which<0:continue
		var held:PackedVector3Array=samples[which]
		held.append_array(net.line(i))
		samples[which]=held
	for line:PackedVector3Array in samples:
		var unique:Array=Array(line)
		unique.sort_custom(func(a:Vector3,b:Vector3):return a.z<b.z)
		var path:=PackedVector3Array()
		for p:Vector3 in unique:
			if path.is_empty() or p.distance_to(path[-1])>.03:path.append(p)
		if path.size()<2 or path[0].z> -12200. or path[-1].z< -10030.:
			push_error("Sea Link geometry unavailable")
			return
		spines.append(path)
	for i in range(2):
		var guides:=spines[i]
		bridge_kit(guides,i)
		for station:float in [-11804.,-11324.,-10216.]:tower(guides,station,i)
	sanctuary()
	broadcast()
	science()
	old_fort()
	for label in monuments:headings[label]=monuments[label].global_transform

func on_axis(path:PackedVector3Array,z:float) -> Transform3D:
	for i in range(1,path.size()):
		if path[i].z<z and i+1<path.size():continue
		var a:=path[i-1]
		var b:=path[i]
		var f:=(b-a).normalized()
		var x:=Y.cross(f).normalized()
		return Transform3D(Basis(x,f.cross(x),f),a.lerp(b,clampf((z-a.z)/maxf(.0001,b.z-a.z),.0,1.)))
	return Transform3D.IDENTITY

func bridge_kit(path:PackedVector3Array,number:int) -> void:
	# A thin underside continues beyond the streamed collision ring. Lamp
	# positions are measured by arc length so they stay on the outside of
	# each carriageway at the Bandra curve.
	var i:=0
	var next_pole:=5.8
	var next_pier:=14.
	for j in range(1,path.size()):
		var a:=path[j-1]
		var b:=path[j]
		var d:=b-a
		var unit:=d.normalized()
		var side:=Y.cross(unit).normalized()
		var axes:=Basis(side,unit.cross(side),unit)
		var length:=d.length()
		begin("Sea Link %d-%02d"%[number+1,j],Vector2(a.x,a.z),Vector2(0.,1.))
		var p:=Y*a.y
		shell.beam(p-Y*.866-unit*.216,p+d-Y*.866+unit*.216,13.478,.517,BridgeGrey)
		for sign_:float in [-1.,1.]:
			var lip:=p+side*6.584*sign_
			shell.beam(lip-Y*.692,lip+d-Y*.692,.391,.525,Cement)
			var rail:=lip+side*.377*sign_+Y*1.077
			trim.beam(rail,rail+d,.087,.081,BridgeGrey)
			var steps:=maxi(1,roundi(length/3.94))
			for n in range(steps):
				var at:=rail+d*n/steps
				trim.beam(at-Y*.243,at,.071,.082,Iron,X)
				if n%2==1:
					fine.box(at+side*sign_*.055-Y*.062,Vector3(.146,.085,.119),Gold,axes)
		while next_pole<length:
			var side_sign:=1. if number==0 else -1.
			var pos:=p+unit*next_pole+side*(6.973*side_sign)
			var high:=pos+Y*8.691
			var end:=high+Y*.812-side*(3.671*side_sign)
			shell.cylinder(pos+Y*.472,high,.116,Iron,7,.063)
			shell.beam(high,end,.129,.098,Iron)
			shell.box(end,Vector3(1.289,.18,.457),Iron,axes)
			lights.box(end-Y*.095,Vector3(1.215,.039,.367),Lantern,axes)
			trim.cylinder(pos+Y*.922,pos+Y*1.779,.169,Cement,7,.149)
			if i%4==2:
				var plate:=pos+Y*4.277
				trim.box(plate,Vector3(.646,.726,.113),Teal,axes)
				var face:=axes if number==1 else axes*Basis(Y,PI)
				lettering(plate+face.z*.064,"%d"%i,.302,WHITE,1,face,76.)
			i+=1
			next_pole+=34.53
		while next_pier<length:
			var pivot:=p+unit*next_pier
			var z:=pivot.z+a.z
			if not (-11791.<z and z< -11331. or -10359.<z and z< -10072.):
				var bottom:=pivot-Y*(pivot.y+3.68)
				var top:=pivot-Y*1.037
				shell.box(bottom+Y*.549,Vector3(12.12,2.092,6.624),Basalt,axes)
				shell.box((bottom+top)*.5,Vector3(5.408,top.y-bottom.y,2.887),BridgeGrey,axes)
				shell.box(top-Y*.483,Vector3(13.,1.036,2.987),Cement,axes)
				for s:float in [-1.,1.]:
					shell.beam(top-Y*3.626+side*s*1.928,top-Y*.398+side*s*5.736,1.04,2.646,BridgeGrey,unit)
			next_pier+=48.11
		next_pole-=length
		next_pier-=length
		finish(3010.)
	lamp_count+=i

func tower(path:PackedVector3Array,station:float,direction:int) -> void:
	var main:=station< -10800.
	var top:=121. if main else 48.5
	var long_span:=236.3 if main else 135.2
	var anchors:=18 if main else 10
	var pose:=on_axis(path,station)
	var origin:=pose.origin
	var axis:=pose.basis
	var dx:=axis.x
	var dz:=axis.z
	begin("Stay tower %d-%d"%[direction,-station],Vector2(origin.x,origin.z),Vector2(0.,1.))
	var p:=Y*origin.y
	var foundation:=p-Y*(origin.y+3.13)
	shell.box(foundation+Y*1.12,Vector3(20.32,2.931,12.17),Basalt,axis)
	shell.box(foundation+Y*2.47,Vector3(19.634,.425,11.82),Cement,axis)
	shell.box(p-Y*1.44,Vector3(17.716,1.111,13.91),BridgeGrey,axis)
	for s:float in [-1.,1.]:
		var shoe:=p+dx*s*8.923
		shell.box(shoe-Y*3.114,Vector3(3.301,13.876,12.913),Cement,axis)
		for f:float in [-1.,1.]:
			var base:=shoe+dz*f*4.719+Y*1.663
			var lower:=p+dx*s*8.297+dz*f*4.037+Y*top*.216
			var knot:=p+dx*s*1.104+dz*f*1.559+Y*top*.705
			var tip:=p+dx*s*1.022+dz*f*1.072+Y*top
			shell.beam(base,lower,2.805,2.716,Cement,dz)
			shell.beam(lower,knot,2.554,2.76,Cement,dz)
			shell.beam(knot,tip,2.32,2.56,Ivory,dz)
			trim.beam(lower+dz*f*1.421,knot+dz*f*1.446,.386,.089,BridgeGrey,dz)
			shell.beam(lower-dz*f*4.139,lower,.736,2.268,Cement,dx)
			for j in range(anchors):
				var u:=float(j)/(anchors-1)
				var dist:=lerpf(31.79,long_span,u)
				var line:=on_axis(path,station+f*dist*dz.z)
				var edge:=line.origin-Vector3(origin.x,0.,origin.z)+line.basis.x*(7.185*s)+Y*1.261
				var high:=p+Y*top*(.66+u*.318)+dx*s*1.339+dz*f*2.17
				shell.cylinder(edge,high,.115 if main else .093,Ivory,5,-1.,false)
				trim.cylinder(edge-Y*1.676,edge+Y*.192,.336,Cement,6,.231)
				trim.cylinder(edge,edge+(high-edge).normalized()*1.787,.176,Iron,6,.152)
				stays+=1
			for k in range(7):
				var mid:=p+Y*top*(.71+.043*k)+dx*s*1.234+dz*f*2.337
				trim.box(mid,Vector3(1.694,.34,.321),BridgeGrey,axis)
	anchor_count+=1
	var mast:=p+Y*top
	shell.box(mast,Vector3(4.482,1.22,4.57),Ivory,axis)
	shine.cylinder(mast+Y*.336,mast+Y*3.57,.158,Iron,7)
	lights.cylinder(mast+Y*3.57,mast+Y*4.46,.546,Color("#ff6038"),7)
	finish(3680.)

func sanctuary() -> void:
	# Two mapped prayer halls on the mapped island. The revetment,
	# roof profiles, causeway and minaret are visual approximations.
	begin("Haji Ali",Vector2(-1277.46,-6100.43),Vector2(0.,1.))
	var marble:=Color("#f4ecdd")
	var shade:=Color("#b0cbc0")
	var stone:=Color("#70665e")
	var green:=Color("#326d5f")
	shell.box(-Y*1.32,Vector3(58.13,4.07,81.79),stone)
	shell.box(Y*.611,Vector3(56.79,.991,80.44),Cement)
	for i in range(98):
		var pos:=normal_at(TAU*i/98.)*Vector3(29.57,0.,42.56)
		var size:=random.randf_range(1.491,3.382)
		trim.box(pos-Y*1.478,Vector3(size*1.434,size,size*1.1),stone.lightened(random.randf_range(.0,.167)),
			Basis(Y,i*.421)*Basis(X,.641))
	for s:float in [-1.,1.]:
		var base:=X*(24.613*s)
		shell.box(base+Y*3.572,Vector3(6.477,4.846,71.648),marble)
		shell.box(base+Y*5.881,Vector3(7.625,.527,72.23),shade)
		for j in range(14):
			var m:=Basis(Y,-s*PI*.5)
			arch(trim,base-X*s*3.32+Y*1.21+Z*(j-6.5)*4.997,m,3.892,3.842,.287,.19,marble,green,6,.241)
		for z:float in [-1.,1.]:
			crown(base+Z*z*32.931+Y*5.74,1.892,2.106,marble,shade)
	var count:=0
	for loc:Vector2 in [Vector2(9.37,-6.88),Vector2(10.29,-26.04)]:
		var pt:=Vector3(loc.x,1.1,loc.y)
		shell.box(pt+Y*4.86,Vector3(16.47,9.73,15.49),marble)
		for i in range(4):
			var m:=Basis(Y,PI*.5*i)
			var base:=pt+m.z*(8.28 if i%2 else 7.816)
			for k in range(-1,2):
				arch(trim,base+m.x*k*4.471+Y*.089,m,3.708,5.65,.336,.43,marble,green,9,.384)
			crown(pt+m*Vector3(7.45,9.471,6.9),1.253,2.67,marble,marble)
		shell.box(pt+Y*9.154,Vector3(17.96,.398,16.534),shade)
		shell.cylinder(pt+Y*9.543,pt+Y*12.88,6.126,marble,12)
		dome(pt+Y*12.68,6.414,marble,1.067 if not count else .788,24)
		count+=1
	var minaret:=Vector3(-13.,1.23,-14.)
	shell.cylinder(minaret,minaret+Y*25.7,2.639,marble,12,1.47)
	for i in range(3):
		var p:=minaret+Y*(8.+i*8.542)
		shell.cylinder(p-Y*1.2,p,2.214-i*.121,marble,12,3.388)
		shell.cylinder(p,p+Y*.69,3.448,shade,12)
		trim.cylinder(p+Y*.69,p+Y*.841,3.541,marble,12)
		for j in range(12):
			var side:=normal_at(j*TAU/12.)
			trim.cylinder(p+side*2.793,p+side*2.793+Y*1.402,.088,marble,5)
	crown(minaret+Y*25.214,2.794,4.693,marble,marble)
	shell.box(Vector3(-4.,5.62,34.23),Vector3(12.27,9.147,6.63),marble)
	arch(trim,Vector3(-4.,1.08,37.719),Basis.IDENTITY,6.48,7.45,.611,.882,marble,green,11,.25)
	dome(Vector3(-4.,10.14,34.23),3.376,shade,.73)
	var walk:=[Vector3(-4.,.877,36.),Vector3(12.,-.478,67.),Vector3(41.,-.812,125.),
		Vector3(68.,-.822,186.),Vector3(114.,-.818,238.),Vector3(131.,-.469,282.8)]
	for i in range(1,walk.size()):
		var p:Vector3=walk[i-1]
		var q:Vector3=walk[i]
		var side:Vector3=Y.cross(q-p).normalized()
		shell.beam(p-Y*1.66,q-Y*1.66,5.76,3.12,stone)
		shell.beam(p-Y*.071,q-Y*.071,5.31,.264,Cement)
		for s:float in [-1.,1.]:
			var a:=p+side*s*2.585
			var b:=q+side*s*2.585
			trim.beam(a+Y*.659,b+Y*.659,.171,.178,green)
			var n:=maxi(1,ceili(a.distance_to(b)/2.155))
			for j in range(n):
				var stem:=a.lerp(b,float(j)/n)
				trim.cylinder(stem,stem+Y*.982,.099,marble,5)
				if j%7==3 and s>0.:
					trim.cylinder(stem,stem+Y*3.895,.063,Iron,6)
					lights.cylinder(stem+Y*3.871,stem+Y*4.201,.163,LIT,6)
	finish(2110.)

func broadcast() -> void:
	# The OSM outline carries the height tag. Taper, lattice geometry,
	# service floors and dishes are original scenery.
	begin("Worli broadcast tower",Vector2(-87.49,-8828.81),Vector2(.0,1.))
	var sections:=22
	var height:=211.84
	for i in range(sections):
		var u:=float(i)/sections
		var v:=float(i+1)/sections
		var lo:=Y*height*u
		var hi:=Y*height*v
		var r0:=11.772*pow(1.-u,2.03)+2.638
		var r1:=11.772*pow(1.-v,2.03)+2.638
		var tone:=Coral if i%6>2 else Ivory
		for j in range(4):
			var p:=Vector3(1.,0.,1.).rotated(Y,PI*.5*j)
			var q:=Vector3(1.,0.,1.).rotated(Y,PI*.5*(j+1))
			var a:=lo+r0*p
			var b:=lo+r0*q
			var c:=hi+r1*p
			var d:=hi+r1*q
			shell.cylinder(a,c,lerpf(.657,.231,u),tone,5,-1.,false)
			shell.beam(a,b,.244,.237,tone)
			shell.beam(a,d,.193,.183,tone)
			shell.beam(b,c,.193,.183,tone)
		if i%6==5:
			shell.box(lo,Vector3(r0*2.55,1.67,r0*2.55),Iron)
			lights.cylinder(lo+X*r0*1.37,lo+X*r0*1.37+Y,.547,Color("#fa3214"),7)
	for row in [[201.,18.,8.,Iron],[218.,3.,10.,Cement],[221.,15.,5.73,Coral],[235.,7.,6.58,Cement]]:
		shell.cylinder(Y*row[0],Y*(row[0]+row[1]),row[2],row[3],12)
	for i in range(7):
		var begin_y:=242.+8.26*i
		shell.cylinder(Y*begin_y,Y*(begin_y+8.26),1.27-i*.114,Ivory if i%2 else Coral,7)
		if i==6:lights.cylinder(Y*299.74,Y*300.64,.859,Color("#ff562a"),9)
	for i in range(9):
		var dir:=normal_at(i*2.156)
		var p:=dir*7.326+Y*(184.+i*5.198)
		trim.cylinder(p,p+dir*1.15,.766,Ivory,12,2.67)
		trim.cylinder(p+dir*1.15,p+dir*1.3,2.41,BridgeGrey,12)
	finish(3720.)

func science() -> void:
	begin("Nehru Planetarium",Vector2(-658.58,-6912.77),Vector2(-.305,-.952))
	var wall:=Color("#bba385")
	shell.cylinder(-Y*.12,Y*8.34,21.723,wall,40)
	shell.cylinder(Y*7.33,Y*9.1,22.187,Ivory,40)
	shell.cylinder(Y*9.1,Y*12.4,18.793,GlassBlue,40)
	for i in range(40):
		var a:=normal_at(TAU*i/40.)
		trim.beam(a*18.876+Y*8.71,a*18.876+Y*12.43,.284,.275,Cement,X)
		trim.beam(a*21.633,a*21.633+Y*7.875,.384,.461,Ivory,X)
	var curve:Array=[]
	for i in range(14):
		curve.append(Vector2(cos(i*1.5698/13.)*18.94,sin(i*1.5698/13.)*13.4))
	sphere_bands(shell,Y*12.225,curve,Cement,36)
	shell.box(Z*20.973+Y*2.43,Vector3(19.37,4.85,3.7),Glass)
	shell.box(Z*21.13+Y*4.967,Vector3(20.71,.735,6.99),Pearl)
	lettering(Z*24.694+Y*4.967,"NEHRU   PLANETARIUM",.441,Teal,1)
	finish(1240.)
	begin("Nehru Centre",Vector2(-588.21,-6717.24),Vector2(-.299,-.954))
	shell.box(Y*27.58,Vector3(53.924,56.15,30.74),wall)
	shell.box(Y*7.04,Vector3(62.41,14.62,32.345),Pearl)
	for s:float in [-1.,1.]:
		for i in range(13):
			var h:=16.01+i*3.056
			shell.box(Y*h+Z*15.443*s,Vector3(51.861,2.398,.29),GlassBlue)
			trim.box(Y*(h-1.321)+Z*15.744*s,Vector3(52.173,.522,1.023),Ivory)
		for j in range(16):
			shell.box(Vector3((j-7.5)*3.306,32.63,s*15.856),Vector3(.61,44.946,1.174),Limestone)
		var m:=Basis(Y,PI if s<0 else .0)
		for i in range(9):
			arch(trim,Z*16.493*s+X*(i-4)*6.433+Y*.12,m,4.874,12.41,.567,.53,wall,Glass,11)
	finish(1680.)

func old_fort() -> void:
	begin("Bandra headland",Vector2(-225.38,-12715.83),Vector2(0.,1.))
	var blocks:=[Vector3(-69.,.0,9.),Vector3(-53.,.0,27.),Vector3(-11.,.0,32.),
		Vector3(14.,.0,29.),Vector3(53.,.0,19.),Vector3(74.,.0,.0)]
	var rock:=Color("#755d51")
	for i in range(1,blocks.size()):
		var p:Vector3=blocks[i-1]
		var q:Vector3=blocks[i]
		shell.beam(p+Y*.568,q+Y*.568,7.47,8.611,rock)
		shell.beam(p+Y*4.939,q+Y*4.939,7.67,.515,Basalt)
		var n:=ceili(p.distance_to(q)/3.396)
		for j in range(n):
			var pos:=p.lerp(q,float(j)/n)
			trim.box(pos+Y*5.635,Vector3(1.733,1.061,2.921),Basalt,Basis.looking_at(q-p))
		shell.cylinder(p-Y*3.98,p+Y*5.578,7.315,rock,16,6.91)
		shell.cylinder(p+Y*5.317,p+Y*5.942,7.494,Basalt,16)
		for j in range(9):
			trim.box(p+normal_at(TAU*j/9.)*6.744+Y*6.345,Vector3(1.628,.986,1.501),rock,Basis(Y,TAU*j/9.))
	finish(1182.)
