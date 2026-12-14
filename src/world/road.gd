extends Node3D
## Centrelines, paint, pavements and tyre-contact surfaces all use Course.
## Simple collision ribbons omit the joints and other sub-centimetre decoration.
const Course = preload("res://src/world/course.gd")
const Kit = preload("res://src/presentation/mesh_kit.gd")
const Grain = preload("res://src/presentation/grain.gd")
const Tar = preload("res://src/presentation/asphalt.gdshader")
const Paving = preload("res://src/presentation/paver.gdshader")
const UP := Vector3.UP
const KERB := .127
const MEDIAN := .164
const PROMENADE := 8.6
const PALE := Color("#dfdccb")
const WALL := Color("#b2a695")
const DARK := Color("#34333c")
const STRIPE := Color("#f6ebcf")
var track: Course
var tar := ShaderMaterial.new()
var pavers := ShaderMaterial.new()
var solid := Kit.solid(.85,0,false,true)
var bright := Kit.solid(.52,.02,false,true)
var collision_root: Node3D

func generate(route:Course, geometry:=true) -> void:
	track = route
	name = "Road"
	if geometry:
		tar.shader = Tar
		tar.set_shader_parameter("grain",Grain.get_texture())
		tar.set_shader_parameter("mountain",route.mountain)
		pavers.shader = Paving
		pavers.set_shader_parameter("grain",Grain.get_texture())
	collision_root = Node3D.new()
	collision_root.name = "Contact surfaces"
	add_child(collision_root)
	if not track.mountain and not track.network_active:
		var ground := StaticBody3D.new()
		var col := CollisionShape3D.new()
		var plane := BoxShape3D.new()
		plane.size = Vector3(5200,1.0,6800)
		col.position = Vector3(0,-.5,-1800)
		col.shape = plane
		ground.add_child(col)
		collision_root.add_child(ground)
	for i in range(0,route.points.size()-1,65):
		section(i,mini(i+65,route.points.size()-1),geometry)
	var bars := Kit.new()
	for end in [0.0,track.length]:
		if track.network_active and end>0.:continue
		var s := int(track.points.size()-1 if end > 0 else 0)
		var a := -track.left[s]-(1.2 if track.mountain else PROMENADE)
		var b := track.other[s]+track.right[s]+(1.2 if track.mountain else 5.8)
		var axis := track.basis_at(end)
		# A single box keeps a persistent manifold across the striped
		# panels. A thin triangle mesh stopped the car but could report
		# zero impulse for every point on a particular closure strike.
		var stop_body:=StaticBody3D.new()
		stop_body.name="Terminal"
		stop_body.collision_layer=4
		stop_body.collision_mask=2
		var col:=CollisionShape3D.new()
		var shape:=BoxShape3D.new()
		shape.size=Vector3(b-a,.71,.47)
		col.shape=shape
		col.transform=Transform3D(axis,track.at(end,(a+b)*.5,.36))
		stop_body.add_child(col)
		collision_root.add_child(stop_body)
		var amount := ceili((b-a)/1.6)
		for i in range(amount):
			var p := track.at(end,lerpf(a,b,(i+.5)/amount))
			bars.box(p+UP*.36,Vector3((b-a)/amount,.71,.47),Color("#b4a99c"),axis)
			bars.box(p+UP*.566,Vector3((b-a)/amount,.192,.483),Color("#c74a28") if i%2==0 else STRIPE,axis)
	bars.bake(self,"End barriers",solid)

func hit_mesh(batch: Kit, layer: int, label: String, coefficient:=1.0) -> void:
	if batch.triangles.is_empty(): return
	var shape := ConcavePolygonShape3D.new()
	var vertices := PackedVector3Array()
	vertices.resize(batch.triangles.size())
	for i in range(vertices.size()):
		vertices[i]=batch.positions[batch.triangles[i]]
	shape.set_faces(vertices)
	shape.backface_collision=true
	var collider := CollisionShape3D.new()
	collider.shape = shape
	var object := StaticBody3D.new()
	object.name = label
	object.collision_layer = layer
	object.collision_mask = 2
	object.set_meta(&"grip",coefficient)
	object.add_child(collider)
	collision_root.add_child(object)

func strip(batch:Kit,i:int,l0:float,l1:float,r0:float,r1:float,h0:float,h1:float,tone:Color,uv_l:=0.0,uv_r:=1.0) -> void:
	var p := track.points[i]
	var q := track.points[i+1]
	var a := track.rights[i]
	var b := track.rights[i+1]
	var d := track.metre[i]
	var e := track.metre[i+1]
	var normal := (b*(r1-l1) + UP*(h1-h0)).cross(q-p).normalized()
	if normal.length_squared()<.01: normal=UP
	batch.patch(p+a*l0+UP*h0,p+a*r0+UP*h1,q+b*r1+UP*h1,q+b*l1+UP*h0,tone,normal,
		Vector2(uv_l,d),Vector2(uv_r,d),Vector2(uv_r,e),Vector2(uv_l,e))

func ridge(batch:Kit,i:int,a:float,b:float,c:float,d:float,h:float,col:Color,bottom:float=0.0) -> void:
	strip(batch,i,a,b,c,d,h,h,col)
	strip(batch,i,a,b,a,b,bottom,h,col.darkened(.25))
	strip(batch,i,c,d,c,d,h,bottom,col.darkened(.16))

func cross_end(batch:Kit,i:int,l:float,r:float,h:float,tone:Color) -> void:
	var p := track.points[i]+track.rights[i]*l
	var q := track.points[i]+track.rights[i]*r
	batch.patch(p,q,q+UP*h,p+UP*h,tone)

func kerb_paint(batch:Kit,i:int,a:float,b:float,side:float,h:float) -> void:
	var p := track.points[i]+track.rights[i]*a
	var q := track.points[i+1]+track.rights[i+1]*b
	var d := track.metre[i]
	var total := track.metre[i+1]-d
	var segments := maxi(1,roundi(total/1.0))
	var n := (-side)*(track.rights[i]+track.rights[i+1]).normalized()
	var x := p+n*.006
	for j in range(segments):
		var y := p.lerp(q,float(j+1)/segments)+n*.006
		var col := PALE if (i*3+j)%2==0 else DARK
		batch.patch(x,y,y+UP*(h+.004),x+UP*(h+.004),col,n)
		batch.patch(x+UP*(h+.004),y+UP*(h+.004),y+UP*(h+.004)-n*.225,x+UP*(h+.004)-n*.225,col,UP)
		x = y

func section(first:int,last:int,geometry:bool) -> void:
	var road := Kit.new()
	var stone := Kit.new()
	var walk := Kit.new()
	var stripes := Kit.new()
	var rails := Kit.new()
	var barriers := Kit.new()
	var hard := Kit.new()
	var curb := Kit.new()
	var median := Kit.new()
	var paint := Kit.new()
	var gravel := Kit.new()
	for i in range(first,last):
		var a := -track.left[i]
		var b := -track.left[i+1]
		var c := track.right[i]+track.other[i]
		var d := track.right[i+1]+track.other[i+1]
		var m := (track.metre[i]+track.metre[i+1])*.5
		if track.mountain:
			strip(road,i,a,b,c,d,0,0,Color(.4,1,0))
			strip(gravel,i,a-1.04,b-1.04,a,b,-.038,0,Color("#978470"))
			strip(gravel,i,c,d,c+1.04,d+1.04,0,-.038,Color("#897662"))
			for s in [-1.0,1.0]:
				var edge:float = (track.left[i]+.955)*s
				var cut:float = edge+s*.215
				ridge(barriers,i,minf(edge,cut),minf(edge,cut),maxf(edge,cut),maxf(edge,cut),.635,Color("#66626a"),-.08)
				if geometry:
					ridge(rails,i,minf(edge,cut),minf(edge,cut),maxf(edge,cut),maxf(edge,cut),.232,Color("#837363"),-.28)
					var r0 := track.points[i]+track.rights[i]*edge
					var r1 := track.points[i+1]+track.rights[i+1]*edge
					rails.beam(r0+UP*.58,r1+UP*.58,.098,.164,Color("#959597"))
					if i%2==0:
						rails.box(r0+UP*.272,Vector3(.083,.703,.117),DARK)
						stripes.box(r0+UP*.644,Vector3(.118,.114,.135),Color("#f7ac3a") if i%4==0 else PALE)
			continue
		var l := track.left[i]
		var ln := track.left[i+1]
		var r := track.other[i]-track.right[i]
		var rn := track.other[i+1]-track.right[i+1]
		var opening := track.in_gap(m)
		var joint := 0.0
		for pair in track.info.asphalt_breaks:
			if m>=pair[0] and m<=pair[1]+2.0:
				joint = 1.0
		var base := Color(track.lanes_a[i]/5.0,0.0 if opening else 1.0,joint)
		strip(road,i,a,b,l,ln,0,0,base)
		strip(road,i,r,rn,c,d,0,0,Color(track.lanes_b[i]/5.0,base.g,0))
		strip(road,i,l,ln,r,rn,0,0,Color(.2,0,0))
		# The real kerb width and elevation are author estimates.
		var sea_open:=track.crossing(m,true,1.5)
		if not sea_open:ridge(curb,i,a-PROMENADE,b-PROMENADE,a,b,KERB,WALL)
		if not track.network_active:ridge(curb,i,c,d,c+7.3,d+7.3,KERB,WALL)
		if not opening:
			ridge(curb,i,l,ln,r,rn,MEDIAN,WALL)
			ridge(median,i,l,ln,r,rn,MEDIAN,Color("#a99c8d"))
			if i==0 or track.in_gap((track.metre[i-1]+track.metre[i])*.5):
				cross_end(curb,i,l,r,MEDIAN,PALE)
				cross_end(median,i,l,r,MEDIAN,PALE)
			if i>=track.points.size()-2 or track.in_gap((track.metre[i+1]+track.metre[i+2])*.5):
				cross_end(curb,i+1,ln,rn,MEDIAN,PALE)
				cross_end(median,i+1,ln,rn,MEDIAN,PALE)
			if geometry:
				kerb_paint(stripes,i,l,ln,1.0,MEDIAN)
				kerb_paint(stripes,i,r,rn,-1.0,MEDIAN)
		if geometry:
			if not sea_open:
				kerb_paint(stripes,i,a,b,-1.,KERB)
				strip(walk,i,a-PROMENADE,b-PROMENADE,a,b,KERB,KERB,Color("#bba697"),0.0,PROMENADE)
				ridge(stone,i,a-PROMENADE,b-PROMENADE,a-PROMENADE+.62,b-PROMENADE+.62,.705,Color("#746e71"),-3.65)
				ridge(stone,i,a-PROMENADE-.055,b-PROMENADE-.055,a-PROMENADE+.68,b-PROMENADE+.68,.746,Color("#b6aca2"),.636)
			if not track.network_active:
				kerb_paint(stripes,i,c,d,1.,KERB)
				strip(walk,i,c,d,c+12.5,d+12.5,KERB,KERB,Color("#998e8a"),0.0,12.5)
				ridge(stone,i,c+4.52,d+4.52,c+4.89,d+4.89,.541,Color("#918281"))
			if i%3==0 and not opening:
				var center := track.points[i]+track.rights[i]*(l+r)*.5
				paint.box(center+UP*.201,Vector3(.13,.075,.134),Color("#ffac34"))
		if not sea_open:ridge(barriers,i,a-PROMENADE,b-PROMENADE,a-PROMENADE+.64,b-PROMENADE+.64,.74,WALL)
		if not track.network_active:ridge(barriers,i,c+4.54,d+4.54,c+4.91,d+4.91,.56,WALL)
	if track.mountain:
		hit_mesh(road,1,"Asphalt")
		hit_mesh(gravel,1,"Shingle",.66)
	else:
		hit_mesh(curb,1,"Kerbs",.82)
	hit_mesh(barriers,4,"Walls")
	if not geometry: return
	var group := Node3D.new()
	group.name = "Station_%05d"%int(track.metre[first])
	add_child(group)
	road.bake(group,"Asphalt",tar,false).visibility_range_end=1160
	if not stripes.triangles.is_empty(): stripes.bake(group,"Edge paint",bright,false).visibility_range_end=420
	if not median.triangles.is_empty(): median.bake(group,"Median",solid).visibility_range_end=840
	if not stone.triangles.is_empty(): stone.bake(group,"Sea wall",solid).visibility_range_end=940
	if not walk.triangles.is_empty(): walk.bake(group,"Paving",pavers,false).visibility_range_end=930
	if not rails.triangles.is_empty(): rails.bake(group,"Guard rails",solid).visibility_range_end=460
	if not gravel.triangles.is_empty(): gravel.bake(group,"Shingle",solid,false).visibility_range_end=730
	if not paint.triangles.is_empty(): paint.bake(group,"Cats eyes",bright,false).visibility_range_end=299
