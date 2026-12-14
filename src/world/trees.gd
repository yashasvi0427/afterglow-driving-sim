extends "res://src/world/site.gd"
## Deterministic plant nursery. Broadleaf sprays are generated once in memory
## and instanced in sections. Nearby silhouettes use geometry down to each frond.
const Leaf = preload("res://src/presentation/foliage.gdshader")
const WOOD := Color("#695449")
const BARK := Color("#665048")
const BRICK := Color("#aa4b36")
const SALT := Color("#dfd9c2")
const FOLIAGE := ["#466238","#748136","#51672a","#637f49","#476048","#555d25","#516d42"]
static var leaf_sheet: ImageTexture
var foliage:=ShaderMaterial.new()
var saplings: Array=[]
var palms: Array=[]
var shrubs: Array=[]
var bark_mat:=Kit.solid(.93)
var inside:=Kit.solid(.96,0.,false,true)

func prepare() -> void:
	random.seed=180652
	if not leaf_sheet:
		var sheet:=Image.create(256,256,false,Image.FORMAT_RGB8)
		for j in range(740):
			var phi:=random.randf()*TAU
			var radial:=pow(random.randf(),.73)
			var length:=random.randf_range(6.,13.7)
			var breadth:=length*random.randf_range(.28,.669)
			var p:=Vector2(128,128)+Vector2.from_angle(phi)*radial*112.
			var along:=Vector2.from_angle(phi+random.randf_range(-1.68,1.68))
			var side:=along.orthogonal()
			var colour:=Color(1.,random.randf_range(.15,.91),radial)
			for u in range(-ceili(length),ceili(length)+1):
				var w:=ceili(breadth*(1.-pow(absf(float(u)/length),1.47)))
				for v in range(-w,w+1):
					var pixel:=p+along*u+side*v
					sheet.set_pixel(int(pixel.x),int(pixel.y),colour)
		sheet.generate_mipmaps()
		leaf_sheet=ImageTexture.create_from_image(sheet)
	# Mesh variation is independent of whether the shared leaf texture was cached.
	random.seed=59693
	foliage.shader=Leaf
	foliage.set_shader_parameter("leaves",leaf_sheet)
	for i in range(6):
		var bark:=Kit.new()
		var leaves:=Kit.new()
		var shape:=Kit.new()
		avenue(bark,leaves,shape,i)
		saplings.append([bark.build(bark_mat),shape.build(inside),leaves.build(foliage)])
	for i in range(4):
		var bark:=Kit.new()
		var fronds:=Kit.new()
		palm(bark,fronds,i)
		palms.append([bark.build(bark_mat),fronds.build(inside)])
	for i in range(3):
		var bloom:=Kit.new()
		var plant:=Kit.new()
		for j in range(5):
			crown(plant,bloom,Vector3((j-2)*.261,.376,0),Vector3(.523,random.randf_range(.33,.541),.432),Color(FOLIAGE[i]).lightened(.022),true)
		shrubs.append([plant.build(inside),bloom.build(foliage)])

func rounded(n:Vector3,scale:Vector3) -> Vector3:
	return n*scale

func crown(core:Kit,sprays:Kit,centre:Vector3,size:Vector3,colour:Color,small:=false) -> void:
	var count:=6 if small else 7
	# Three uneven rings form a solid dark interior to a cloud of brighter leaves.
	var bottom:=centre-Y*size.y*.85
	var top:=centre+Y*size.y*.83
	var base:=colour.darkened(.246)
	for k in range(count):
		var n:=normal_at(k*TAU/count)
		var m:=normal_at((k+1)*TAU/count)
		var a:=centre+(n*.88-Y*.344)*size
		var b:=centre+(m*.88-Y*.344)*size
		var c:=centre+(m*.734+Y*.464)*size
		var d:=centre+(n*.734+Y*.464)*size
		core.tri(bottom,a,b,base.darkened(.178),-Y)
		core.smooth_patch(a,b,c,d,(n-Y*.29).normalized(),(m-Y*.29).normalized(),(m+Y*.59).normalized(),(n+Y*.59).normalized(),base)
		core.tri(top,d,c,base.lightened(.052),Y)
	var bias:=random.randf_range(0.,PI)
	for j in range(9 if small else 16):
		var phi:=j*2.4+bias
		var normal:=(normal_at(phi)+Y*random.randf_range(-.62,1.55)).normalized()
		var p:=centre+normal*size*.706
		var r:=Y.cross(normal).normalized()*size.x*random.randf_range(.52,.917)
		var up:=normal.cross(r).normalized()*size.y*.89
		var shade:=colour.darkened(random.randf_range(-.204,.16))
		sprays.smooth_patch(p-r-up,p+r-up,p+r+up,p-r+up,normal,normal,(normal+Y*.54).normalized(),(normal+Y*.54).normalized(),shade)

func avenue(bark:Kit,leaves:Kit,shape:Kit,variant:int) -> void:
	var tone:=Color(FOLIAGE[variant])
	var tall:=random.randf_range(4.2,6.27)
	var offset:=normal_at(variant*2.)*random.randf_range(.256,.584)
	bark.cylinder(-Y*.17,Y*.65,.314,BRICK,9,.248)
	bark.cylinder(Y*.65,Y*1.38,.25,SALT,9,.211)
	var trunk:=Y*tall*.59+offset
	bark.cylinder(Y*1.38,trunk,.215,WOOD,9,.196)
	bark.cylinder(trunk,trunk+Y*2.17,.175,WOOD,8,.11)
	var radius:=random.randf_range(1.92,2.67)
	for j in range(7):
		var phi:=j*2.4+variant
		var scale:=random.randf_range(.865,1.081)
		var near:=trunk+Y*random.randf_range(0.,.97)
		var tip:=trunk+normal_at(phi)*radius*scale+Y*(tall*.446+random.randf_range(-.51,.98))
		var mid:=near.lerp(tip,.62)-Y*.405
		bark.cylinder(near,mid,.143,WOOD,7,.089,false)
		bark.cylinder(mid,tip,.103,WOOD,7,.046,false)
		bark.cylinder(mid,tip+X*.67+Y*.557,.064,WOOD,6,.034,false)
		var size:=Vector3(2.08,random.randf_range(1.15,1.78),2.12)*scale
		crown(shape,leaves,tip,size,tone.lightened(random.randf_range(-.08,.079)))
	crown(shape,leaves,trunk+Y*(tall*.81),Vector3(2.41,2.12,2.44),tone)

func palm(bark:Kit,fronds:Kit,variant:int) -> void:
	var tilt:=normal_at(variant*2.4)
	var h:=random.randf_range(7.6,10.96)
	var last:=-Y*.18
	var crown_pos:=Vector3.ZERO
	for j in range(17):
		var u:=(j+1)/17.
		var p:=Y*h*u+tilt*(1.-cos(1.41*u))*.989
		var radius:=.194-.067*u+.131*exp(-j*1.33)
		bark.cylinder(last,p,radius,BARK.lightened(.035*(j%3)),8,radius*.956,false)
		bark.cylinder(p-Y*.035,p+Y*.028,radius*.979,Color("#9d7961"),8,-1,false)
		last=p
		crown_pos=p
	for k in range(9):
		var p:=crown_pos+normal_at(k*2.4)*.192
		bark.cylinder(p-Y*.32,p+Y*.054,.159,Color("#796533"),6,.185)
	for j in range(15):
		var angle:=j*2.4
		var axis:=normal_at(angle)
		var side:=Y.cross(axis)
		var length:=random.randf_range(3.16,4.726)
		var lean:=float(j)/15.
		var lift:=lerpf(.346,1.027,lean)
		var shade:=Color("#425225").lerp(Color("#819143"),lean)
		var tip:=crown_pos
		var spine:=crown_pos
		var span:=length*(1.-lean*.528)
		for m in range(16):
			var u:=(m+1.)/16.
			tip=crown_pos+axis*span*u+Y*length*(lift*u-.842*u*u)
			var w:=.033*(1.-u*.68)
			var half:=pow(sin(u*PI*.938),.66)*.678
			var delta:=tip-spine
			fronds.patch(spine-side*w,tip-side*w,tip+side*w,spine+side*w,shade.lightened(.092),Y)
			for direction:float in [-1.,1.]:
				var flap:=tip+side*direction*half+axis*(.32+u*.32)-Y*half*(.64+u*.58)
				var a:=spine+delta*.012
				var b:=tip+delta*.154
				var c:=flap+delta*.366
				var d:=flap-delta*.299
				var n:Vector3=(Y+side*direction*half-axis*(lift-u*1.687)).normalized()
				fronds.patch(a,b,c,d,shade.darkened(random.randf_range(-.16,.162)),n)
			spine=tip

func tree(t:Transform3D,i:int,kind:=0) -> void:
	var set_of_meshes:Array=saplings[i%saplings.size()] if kind==0 else (palms[i%palms.size()] if kind==1 else shrubs[i%shrubs.size()])
	for n in range(set_of_meshes.size()):
		var reach:=391. if kind==1 else (124. if kind==2 else (191. if n==2 else 466.))
		instance(self,set_of_meshes[n],t,"Street trees",reach,n!=2)
