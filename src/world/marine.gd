extends "res://src/world/site.gd"
## Local modelling and secondary scenery are separate from the drivable graph.
const Evening=preload("res://src/world/evening.gd")
const Coast=preload("res://src/world/coast.gd")
const Soona = preload("res://src/world/soona.gd")
const Hotel = preload("res://src/world/hotel.gd")
const Blocks = preload("res://src/world/blocks.gd")
const Haze = preload("res://src/presentation/skyline.gdshader")
const FAR := ["#dac8b7","#bea899","#b7b0b2","#85959d","#a19394","#857c85","#d1b4a6","#d6cdb9"]
var track: Course
var backdrop: Dictionary
var blocks:=Blocks.new()
var occupied: Array[Vector2]=[]
var far_material:=ShaderMaterial.new()

func generate(route:Course) -> void:
	name="Waterfront"
	track=route
	random.seed=421016
	far_material.shader=Haze
	backdrop=JSON.parse_string(FileAccess.get_file_as_string("res://data/roads/bay.json"))
	if not track.network_active:land()
	add_child(blocks)
	landmarks()
	if not track.network_active:
		streets()
		skyline()
	var water:=Coast.new()
	add_child(water)
	water.setup(track)
	var walkers:=Evening.new()
	add_child(walkers)
	walkers.setup(track)

func land() -> void:
	var yard:=Kit.new()
	# Fill lots behind the pavements, including the radius beyond the road ends.
	for i in range(track.points.size()-1):
		var p:=track.points[i]
		var q:=track.points[i+1]
		var r:=track.rights[i]
		var t:=track.rights[i+1]
		var x0:=track.other[i]+track.right[i]+7.7
		var x1:=track.other[i+1]+track.right[i+1]+7.7
		yard.patch(p+r*x0+Y*.091,p+r*690+Y*.091,q+t*690+Y*.091,q+t*x1+Y*.091,Color("#726760"),Y)
	for end in [0.,track.length]:
		var pose:=track.basis_at(end)
		var dz:=137. if end==0 else -137.
		yard.box(track.at(end,213.,-2.03)+pose.z*dz,Vector3(453.,4.09,274.),Color("#645e5f"),pose)
	part(yard,"Landward lots",matte,7200.,false)

func reserve(s:float,width:float) -> void:
	occupied.append(Vector2(s-width*.5,s+width*.5))

func taken(s:float,width:float) -> bool:
	for q in occupied:
		if s+width*.5>q.x and s-width*.5<q.y: return true
	return false

func landmarks() -> void:
	var corner:=Soona.new()
	add_child(corner)
	var f:Array=track.marks["137188112"]
	corner.transform=facade(track,f[0],f[1])
	corner.build()
	reserve(f[0],f[2])
	for key in track.marks:
		if key=="137188112": continue
		var lot:Array=track.marks[key]
		var pose:=facade(track,lot[0],lot[1])
		if key in ["753875938","753875937","358470268"]:
			var hotel:=Hotel.new()
			add_child(hotel)
			hotel.transform=pose
			if key=="358470268": hotel.offices()
			else: hotel.build(key=="753875938")
		else:
			blocks.add_block(pose,lot[2]*.964,lot[3],int(lot[4]),int(key)%12)
		reserve(lot[0],lot[2])
	for gap in track.gaps: reserve((gap.x+gap.y)*.5,gap.y-gap.x+11.)

func streets() -> void:
	# Use mapped envelope stations where available. Lower detail distant blocks
	# retain their actual footprint outline. Fill only the intervening gaps.
	var built:Dictionary={}
	for lot in backdrop.lots:
		var s:=float(lot[1])
		var w:=float(lot[3])
		var x:=float(lot[2])
		if x>49. or w<17. or w>51. or lot[4]>57. or taken(s,w*.83): continue
		var levels:=6 if lot[5]==null else clampi(int(lot[5]),3,11)
		blocks.add_block(facade(track,s,maxf(x,track.value(track.other,s)+track.value(track.right,s)+6.32)),w*.937,lot[4],levels,int(lot[0])%12)
		reserve(s,w+.43)
		built[int(lot[0])]=true
	var massing:=Kit.new()
	for lot in backdrop.lots:
		if built.has(int(lot[0])): continue
		var s:=float(lot[1])
		var w:=float(lot[3])
		var x:=float(lot[2])
		if x<45. and taken(s,w*.95): continue
		var height:=3.29*random.randi_range(4,11)
		if lot[5]!=null: height=3.31*lot[5]
		if lot[6]!=null: height=lot[6]
		if height<4.: height=4.
		footprint(massing,lot[-1],height)
		if x<54.: reserve(s,w+1.83)
	if not massing.triangles.is_empty(): part(massing,"Mapped blocks",far_material,3830.,false)
	# Inferred buildings beyond the checked lots. Keep open views at the beach.
	var d:=25.
	while d<track.length-118.:
		var w:=random.randf_range(24.,37.)
		if taken(d,w+3.) or d<185.:
			d+=5.
			continue
		var front:=track.value(track.other,d)+track.value(track.right,d)+random.randf_range(9.1,14.2)
		if d>2650.:
			front+=random.randf_range(3.,13.)
		var style:=random.randi()%12
		var levels:=6+(1 if style%3==0 else 0)
		if d>1765. and style%4==0: levels=9
		blocks.add_block(facade(track,d,front),w,random.randf_range(22.,36.),levels,style)
		reserve(d,w)
		d+=w+random.randf_range(6.,12.)

func footprint(batch:Kit,list:Array,h:float) -> void:
	var polygon:=PackedVector2Array()
	var shade:=Color(FAR[random.randi()%FAR.size()])
	for i in range(list.size()):
		var p:Array=list[i]
		var q:Array=list[(i+1)%list.size()]
		var a:=Vector3(p[0],0.,p[1])
		var b:=Vector3(q[0],0.,q[1])
		if a.distance_squared_to(b)<.01: continue
		polygon.append(Vector2(a.x,a.z))
		batch.patch(a,b,b+Y*h,a+Y*h,shade)
	var t:=Geometry2D.triangulate_polygon(polygon)
	for i in range(0,t.size(),3):
		var a:=polygon[t[i]]
		var b:=polygon[t[i+1]]
		var c:=polygon[t[i+2]]
		batch.tri(Vector3(a.x,h,a.y),Vector3(b.x,h,b.y),Vector3(c.x,h,c.y),shade,Y)

func spire(batch:Kit,start:Vector3,height:float,width:float,m:Basis) -> void:
	var tint:=Color(FAR[random.randi()%FAR.size()])
	batch.box(start+Y*(height*.5),Vector3(width,height,width*1.24),tint,m,false)
	if height>61.:
		var off:=width*random.randf_range(-.18,.18)
		batch.box(start+Y*(height*.59)+m.x*off,Vector3(width*.58,height*.93,width*.79),tint,m,false)
		if random.randf()>.36:
			batch.box(start+Y*(height-.65),Vector3(width*1.12,2.96,width*1.33),Color("#cebcae"),m,false)
		if height>105.:
			batch.box(start+Y*height,Vector3(.78,31.,.743),METAL,m)

func skyline() -> void:
	var towers:=Kit.new()
	var fringe:=Kit.new()
	for j in range(170):
		var s:=j*(track.length/169.)
		var x:=random.randf_range(131.,596.)
		var h:=12.+pow(random.randf(),2.71)*100.
		var w:=random.randf_range(15.,48.)
		spire(towers,track.at(s,x,-2.),h,w,track.basis_at(s))
	for j in range(80):
		var far_s:=random.randf_range(420.,2645.)
		var x:=random.randf_range(560.,1710.)
		var h:=random.randf_range(54.,245.)
		spire(towers,track.at(far_s,x,-3.),h,random.randf_range(21.,53.),track.basis_at(far_s))
	# Malabar Hill shoreline. Model the distant enclosing landform and
	# characteristic mixture of low development and taller apartment towers.
	for source in backdrop.coast:
		if int(source[0])!=625655116: continue
		var shore:Array=source[1]
		for k in range(shore.size()-1):
			var a:=Vector3(shore[k][0],-3.,shore[k][1])
			var b:=Vector3(shore[k+1][0],-3.,shore[k+1][1])
			if b.x> -1280.: break
			var tangent:=(b-a).normalized()
			var landward:=Y.cross(tangent)
			var axes:=Basis(tangent,Y,-landward)
			var centre:=(a+b)*.5+landward*137.
			var hills:=smoothstep(-1390.,-2610.,a.x)
			var side:=random.randf_range(4.,23.)+hills*12.
			fringe.box(centre,Vector3(a.distance_to(b)+51.,side,291.),Color("#737064"),axes)
			var n:=maxi(1,int(a.distance_to(b)/36.))
			for j in range(n):
				var p:=a.lerp(b,j/float(n))
				var near:=p+landward*random.randf_range(18.,60.)
				spire(towers,near,random.randf_range(17.,53.),random.randf_range(19.,40.),axes)
				var above:=p+landward*random.randf_range(68.,238.)
				var h:=38.+pow(random.randf(),2.63)*102.+side
				spire(towers,above,h,random.randf_range(12.,35.),axes)
	# Set the low northern strip behind the end of the course, leaving
	# the sheltered water off Chowpatty free of apartment blocks.
	for j in range(27):
		var u:=j/26.
		var x:=lerpf(-1420.,-814.,u)
		var z:=lerpf(-3095.,-3238.,u)+random.randf_range(-88.,15.)
		fringe.box(Vector3(x,-3.,z),Vector3(82.,18.,167.),Color("#536354"),Basis.IDENTITY)
		spire(towers,Vector3(x,-1.,z),random.randf_range(17.,54.),random.randf_range(16.,41.),Basis.IDENTITY)
		if j%3==0: spire(towers,Vector3(x+8.,-3.,z-162.),random.randf_range(61.,124.),28.,Basis.IDENTITY)
	for j in range(61):
		var s:=random.randf_range(-327.,172.)
		var p:=track.at(s,random.randf_range(58.,179.),-5.)
		spire(towers,p,random.randf_range(23.,107.),random.randf_range(15.,36.),track.basis_at(0))
	part(towers,"Distant skyline",far_material,5800.,false)
	part(fringe,"Far shore",far_material,5700.,false)
