extends "res://src/world/site.gd"
## This mesh is visual only. Wheel probes see the road and gravel ribbons.
const Cottages = preload("res://src/world/cottages.gd")
const Forest = preload("res://src/world/forest.gd")
const Road = preload("res://src/world/road.gd")
const Grain = preload("res://src/presentation/grain.gd")
const GroundShader = preload("res://src/presentation/hills.gdshader")
const RockShader = preload("res://src/presentation/slate.gdshader")
const STONE := Color("#938578")
const GOLD := Color("#ffbe28")
const BITUMEN := Color("#26212a")
var track:Course
var info:Dictionary
var ground:=ShaderMaterial.new()
var rock:=ShaderMaterial.new()
var forest:=Forest.new()
var banks:PackedFloat32Array

func setup(road:Road) -> void:
	track=road.track
	name="Kullu hills"
	random.seed=1780
	info=JSON.parse_string(FileAccess.get_file_as_string("res://data/roads/hills.json"))
	banks=PackedFloat32Array(info.slope)
	ground.shader=GroundShader
	ground.set_shader_parameter("grain",Grain.get_texture())
	rock.shader=RockShader
	rock.set_shader_parameter("grain",Grain.get_texture())
	add_child(forest)
	terrain()
	for i in range(0,track.points.size()-1,84):
		roadside(road,i,mini(i+84,track.points.size()-1))
	bridge()
	var homes:=Cottages.new()
	add_child(homes)
	homes.assemble(track,info.buildings)

func terrain() -> void:
	var packed:=FileAccess.get_file_as_bytes("res://data/roads/hills.bin")
	var buffer:=packed.decompress_dynamic(20000000,FileAccess.COMPRESSION_DEFLATE)
	if buffer.size()<8 or buffer.slice(0,4).get_string_from_ascii()!="AGH1":
		push_error("Invalid or missing mountain layer")
		return
	var count:=buffer.decode_u32(4)
	var offset:=8
	for j in range(count):
		var nv:=buffer.decode_u32(offset)
		var ni:=buffer.decode_u32(offset+4)
		offset+=8
		var channels:=[]
		channels.resize(Mesh.ARRAY_MAX)
		channels[Mesh.ARRAY_VERTEX]=buffer.slice(offset,offset+nv*12).to_vector3_array()
		offset+=nv*12
		channels[Mesh.ARRAY_NORMAL]=buffer.slice(offset,offset+nv*12).to_vector3_array()
		offset+=nv*12
		channels[Mesh.ARRAY_COLOR]=buffer.slice(offset,offset+nv*16).to_color_array()
		offset+=nv*16
		channels[Mesh.ARRAY_INDEX]=buffer.slice(offset,offset+ni*4).to_int32_array()
		offset+=ni*4
		var mesh:=ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,channels)
		mesh.surface_set_material(0,ground)
		instance(self,mesh,Transform3D.IDENTITY,"Land",5570.,true)
	var trees:=buffer.decode_u32(offset)
	offset+=4
	forest.populate(buffer.slice(offset,offset+trees*20).to_float32_array())
	forest.name="Deodar forest"

func wall_height(i:int,side:float) -> float:
	var slope:=banks[i]*side
	var s:=track.metre[i]
	var h:=clampf(slope*3.8,0.,3.47)
	h*=.904+.096*sin(s*.037)
	h*=1.-smoothstep(6840.,7470.,s)*.604
	h*=.43+.57*smoothstep(265.,510.,s)
	h*=smoothstep(16.,27.,absf(s-156.))
	return h

func roadside(road:Road,first:int,last:int) -> void:
	var wall:=Kit.new()
	var caps:=Kit.new()
	var chevrons:=Kit.new()
	var collision:=Kit.new()
	var stones:=Kit.new()
	var signs:=Kit.new()
	for i in range(first,last):
		var d:=track.metre[i]
		var e:=track.metre[i+1]
		var p:=track.points[i]
		var q:=track.points[i+1]
		var f:=track.basis_at(d)
		var bend:=(track.rights[i+1]-track.rights[i]).dot(f.z)
		for side:float in [-1.,1.]:
			var a:=wall_height(i,side)
			var b:=wall_height(i+1,side)
			var u:=p+track.rights[i]*side*4.67
			var v:=q+track.rights[i+1]*side*4.67
			if maxf(a,b)>.16:
				var x:=u+Y*a+track.rights[i]*.112*side
				var y:=v+Y*b+track.rights[i+1]*.112*side
				var towards:=-track.rights[i]*side
				wall.patch(u-Y*.71,v-Y*.71,y,x,WHITE,towards,Vector2(d,-.71),Vector2(e,-.71),Vector2(e,b),Vector2(d,a))
				collision.patch(u-Y*.71,v-Y*.71,y,x,WHITE,towards)
				wall.patch(x,y,y-towards*.626,x-towards*.626,WHITE,Y,Vector2(d,0),Vector2(e,0),Vector2(e,.62),Vector2(d,.62))
				if a>.452 or b>.452: caps.beam(x,y,.313,.141,STONE)
			if absf(d-156.)<14.: continue
			if i%2==0 and random.randf()>.48:
				var root:=u+f.x*side*random.randf_range(.117,.352)-Y*.39
				var scale_factor:=random.randf_range(.55,1.21)
				stones.box(root,Vector3(.752,1.48,.617)*scale_factor,Color("#89766b").darkened(random.randf()*.266),f*Basis.from_euler(Vector3(random.randf(),random.randf(),random.randf())))
			if -side*bend>.079 and (i%3==0 or absf(bend)>.172):
				var pole:=u-track.rights[i]*side*.46
				var dir:=track.rights[i]*side
				var up:=Y
				var aim:=(f.z.slide(up).normalized()-dir*.548).normalized()
				var board:=Basis(Y.cross(aim),Y,aim)
				caps.cylinder(pole,pole+Y*1.79,.045,CHARCOAL,6)
				caps.box(pole+Y*1.746,Vector3(.658,.923,.065),METAL,board)
				for turn:float in [-1.,1.]:
					var n:=board.z*turn
					var origin:=pole+Y*1.75+n*.049
					panel(signs,origin,.621,.872,GOLD,board)
					var apex:=origin-board.x*.17*side+n*.008
					for dy:float in [-1.,1.]:
						var tail:=origin+board.x*.153*side+Y*.372*dy+n*.008
						chevrons.patch(apex,tail,tail+board.x*.131*side,apex+board.x*.131*side,BITUMEN,n)
	part(wall,"Dry stone revetment",rock,630.)
	part(caps,"Coping",matte,326.)
	part(signs,"Curve warnings",glow,336.,false)
	part(chevrons,"Chevrons",glow,313.,false)
	part(stones,"Rockfall",matte,181.)
	road.hit_mesh(collision,4,"Cut walls")

func bridge() -> void:
	var deck:=Kit.new()
	var rail:=Kit.new()
	var water:=Kit.new()
	var a:float=track.info.bridge[0]
	var b:float=track.info.bridge[1]
	var middle:=(a+b)*.5
	var m:=track.basis_at(middle)
	for dir:float in [-1.,1.]:
		var first:=track.at(a,dir*4.19)
		var last:=track.at(b,dir*4.19)
		deck.beam(first-Y*.451,last-Y*.451,.79,.881,STONE)
		for j in range(17):
			var t:=j/16.
			var p:=first.lerp(last,t)
			if j==0 or j==16: deck.box(p-Y*3.492,Vector3(1.68,7.07,1.881),STONE,m)
			if j>0:
				var v:=first.lerp(last,t-.0625)
				rail.beam(p+Y*.927,v+Y*.927,.199,.222,PALE if j%2==0 else CHARCOAL)
			rail.box(p+Y*.397,Vector3(.196,1.05,.173),Color("#dad6c9"),m)
	for i in range(-54,54):
		var u:=track.at(middle,i,-4.71-absf(float(i))*.067)
		var v:=track.at(middle,i+1,-4.71-absf(float(i+1))*.067)
		var dz:=m.z*4.14
		water.patch(u+dz,v+dz,v-dz,u-dz,Color("#376369").lightened(random.randf()*.085),Y)
		for j in range(4):
			var p:=u+m.z*random.randf_range(-5.,5.)+Y*.023
			deck.box(p,Vector3(.633,.478,.56),Color("#6c6963"),m*Basis(Y,random.randf()*PI))
	part(deck,"Bridge piers",matte,620.)
	part(rail,"Bridge guard",matte,350.)
	part(water,"Stream",coated,485.,false)
