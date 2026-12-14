extends "res://src/world/site.gd"
## Archetypes are shared by all districts. Each block arrives with its own
## recorded footprint mesh and a compact list of authored detail transforms.
const Archive=preload("res://src/v1/tile_archive.gd")
const Network=preload("res://src/v1/network.gd")
const Grain=preload("res://src/presentation/grain.gd")
const Railside=preload("res://src/v1/railside.gd")
const Facade=preload("res://src/v1/facade.gdshader")
const Nursery=preload("res://src/world/trees.gd")
const PUMPKIN:=Color("#fe7533")
const YELLOW:=Color("#fcba34")
const SANDSTONE:=Color("#daad7e")
const SKY:=Color("#92b7bb")
const SHOP_TONES:=[Color("#197277"),Color("#a23a2f"),Color("#315872"),Color("#795040"),Color("#245c4e"),Color("#834258"),Color("#a74d2f"),Color("#bc732e")]
const SHOPS:=[
	["SUNRISE  BAKERY","सनराईज बेकरी",1],["KONKAN  TIFFINS","कोकण उपाहारगृह",2],
	["SAHIL  MOTORS","साहिल मोटर्स",5],["SEA  VIEW  CAFE","समुद्र कॅफे",6],
	["DARYA  BOOKS","दर्या पुस्तकालय",0],["MALHAR  TEXTILES","मल्हार वस्त्रालय",4],
	["IRIS  STUDIO","आइरिस स्टूडियो",2],["MUMBAI  CHAI","मुंबई की चाय",1],
	["MORNING  STORE","सुबह की दुकान",3],["SAGAR  STORES","सागर भांडार",7],
	["PRISM  OPTICS","प्रिझम चष्माघर",6],["CORNER  CYCLES","सायकल दुरुस्ती",0],
	["LOTUS  FLOWERS","कमल फूल भंडार",5],["AMBER  ELECTRIC","अंबर इलेक्ट्रिक",3],
	["COURTYARD  INN","आँगन निवास",4],["MONSOON  PRESS","मानसून प्रेस",5],
]
var archive:=Archive.new()
var streets:Network
var planted:=Nursery.new()
var plaster:=ShaderMaterial.new()
var roof_material:=Kit.solid(.86,.047,false,true)
var pieces:Dictionary={}
var sky_nodes:Dictionary={}
var sky_rows:Dictionary={}
var sky_res:=BoxMesh.new()
var sky_pool:=PackedFloat32Array()
var sky_members:Dictionary={}
var sky_coverage:Dictionary={}
var sky_instances:=0
var sky_read_us:=0
var sky_build_us:=0
const SKY_TONES:=[Color("#aca399"),Color("#baa28f"),Color("#c4aa96"),Color("#7e858c")]
var graphics:=false
var quality:=1
var extra_lod:=1
var reach:=386.
var lod_reads:=0
var groups:=0
var wells:=0
var collision_faces:=0
var seed2:=0
var ready_for_drive:=false
var sky_key:=Vector2i(-777,-777)
var sky_pending:Array[Vector2i]=[]
var zones:Dictionary={}
var foreground:Dictionary={}
var detail_total:=0
var panels:=0

func setup(net:Network,render:bool) -> bool:
	name="Street fronts"
	streets=net
	graphics=render
	if not archive.setup("blocks",net.meta.region):return false
	add_child(planted)
	if graphics:
		planted.prepare()
		plaster.shader=Facade
		plaster.set_shader_parameter("grain",Grain.get_texture())
		build_kit()
		if not read_skyline():return false
		if net.meta.region=="mumbai" and not horizon():return false
		var simple:=Kit.solid(.94,.0,false,true)
		sky_res.material=simple
	ready_for_drive=true
	return true

func configure(tier:int,distance:int,is_day:bool) -> void:
	quality=tier
	extra_lod=distance
	reach=[242.,389.,512.][extra_lod]
	plaster.set_shader_parameter("dusk",.03 if is_day else 1.)
	sky_key=Vector2i(-777,-777)

static func pose(x:float,z:float,nx:float,nz:float,h:=.0) -> Transform3D:
	var n:=Vector3(nx,0.,nz).normalized()
	if n.is_zero_approx():n=Z
	return Transform3D(Basis(Y.cross(n),Y,n),Vector3(x,h,z))

static func transform_batch(parent:Node3D,mesh:Mesh,ts:Array,title:String,limit:float,shadow:=true) -> MultiMeshInstance3D:
	if ts.is_empty():return null
	var group:=MultiMesh.new()
	group.transform_format=MultiMesh.TRANSFORM_3D
	group.mesh=mesh
	group.instance_count=ts.size()
	for i in range(ts.size()):group.set_instance_transform(i,ts[i])
	var n:=MultiMeshInstance3D.new()
	n.name=title
	n.multimesh=group
	if not shadow:n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.visibility_range_end=limit
	n.visibility_range_end_margin=8.
	parent.add_child(n)
	return n

func fill_group(dict:Dictionary,id:String,t:Transform3D) -> void:
	if not dict.has(id):dict[id]=[]
	dict[id].append(t)

func build_kit() -> void:
	Railside.generate(pieces,roof_material)
	var support:=Kit.new()
	support.cylinder(Vector3(0,-.28,0),Y*1.02,.162,CHARCOAL,8,.107)
	support.cylinder(Y*1.02,Y*7.66,.093,METAL,8,.067)
	support.cylinder(Y*.668,Y*.741,.137,YELLOW,8)
	support.beam(Y*7.56,Y*8.168+Z*1.29,.108,.087,METAL)
	support.beam(Y*8.168+Z*1.29,Y*8.3+Z*2.514,.092,.081,METAL)
	support.box(Y*8.3+Z*2.39,Vector3(.314,.14,1.068),CHARCOAL)
	support.box(Y*8.213+Z*2.409,Vector3(.279,.044,.924),Color("#f7e5ce"))
	pieces["lamp"]=support.build(roof_material)
	var tank:=Kit.new()
	for s:float in [-1.,1.]:
		tank.cylinder(X*s*1.13,Y*1.844+X*s*1.13,.951,CHARCOAL,10,.936)
		for j in range(4):
			tank.cylinder(X*s*1.13+Y*(.39*j+.128),X*s*1.13+Y*(.39*j+.215),.974,METAL,10,-1.,false)
		tank.cylinder(X*s*1.13+Y*1.841,Y*2.033+X*s*1.13,.545,METAL,9)
	tank.box(Z*1.956+Y*1.06,Vector3(3.13,2.14,2.17),SANDSTONE)
	tank.box(Z*1.956+Y*2.201,Vector3(3.32,.162,2.44),PALE)
	pieces["tank"]=tank.build(roof_material)
	var ac:=Kit.new()
	ac.box(Vector3(0,.27,.264),Vector3(.985,.562,.514),PALE)
	for j in range(6):ac.box(Vector3(-.174,.081+j*.077,.529),Vector3(.482,.041,.037),METAL)
	ac.cylinder(Vector3(.252,.28,.52),Vector3(.252,.28,.563),.212,CHARCOAL,10)
	for j in range(5):
		var basis:=Basis(Z,j*PI*.2)
		ac.box(Vector3(.252,.28,.576),Vector3(.407,.013,.018),PALE,basis)
	pieces["cool"]=ac.build(roof_material)
	var bridge:=Kit.new()
	bridge.cylinder(-Y*.22,Y*4.55,.79,PALE,9,.83)
	bridge.box(Y*4.33,Vector3(3.56,.622,1.51),Color("#aeaaa4"))
	bridge.box(Y*4.964,Vector3(7.46,.779,1.77),PALE)
	for sign_x:float in [-1.,1.]:
		bridge.beam(Y*3.42,Y*4.791+X*sign_x*2.74,.633,1.328,PALE)
	pieces["pier"]=bridge.build(matte)
	for k in range(4):
		pieces["front%d"%k]=veranda(k)
		pieces["shop%d"%k]=storefront(k)
	pieces["pump"]=fuel_stop()

func veranda(variant:int) -> ArrayMesh:
	# Front module 12 m wide and one upper storey high. This is repeated
	# with varying intervals on the most visible face of a block.
	var frame:=Kit.new()
	var tone:Color=[Color("#f6ecd6"),Color("#d6ad7e"),Color("#ffe6c5"),Color("#bac4c7")][variant]
	var rail:Color=[Color("#536063"),Color("#473832"),Color("#21837b"),Color("#355268")][variant]
	frame.box(Vector3(0,.098,.47),Vector3(12.,.199,1.26),tone)
	if variant==2:
		frame.box(Vector3(0,.51,.978),Vector3(11.92,.668,.127),tone)
		frame.box(Vector3(0,.677,1.044),Vector3(11.97,.115,.067),rail)
	if variant==3:
		frame.box(Vector3(0,.53,1.07),Vector3(12.,.84,.097),Color("#5d7b86"))
	else:
		for j in range(15):
			frame.box(Vector3(j*.827-5.793,.59,1.079),Vector3(.047,.914,.054),rail)
		for j in range(3):
			frame.box(Vector3(0,.434+.331*j,1.077),Vector3(11.88,.069,.073),rail)
	for j in range(3):
		var x:float= j*3.96-3.96
		var front:=Vector3(x,1.594,.019)
		panel(frame,front,2.165,2.27,GLASS)
		frame.box(front+Z*.039,Vector3(.099,2.268,.064),tone)
		frame.box(front+Y*.476+Z*.06,Vector3(2.211,.068,.061),rail)
		frame.box(front+Y*1.253+Z*.189,Vector3(2.646,.141,.704),tone)
		if variant==1:
			frame.box(Vector3(x-1.882,1.57,.821),Vector3(.214,3.14,.233),tone)
			frame.box(Vector3(x-1.882,2.747,.821),Vector3(.471,.211,.425),PALE)
	return frame.build(roof_material)

func storefront(k:int) -> ArrayMesh:
	var m:=Kit.new()
	var colour:Color=[Color("#972e25"),Color("#246569"),Color("#c89355"),Color("#2a4860")][k]
	var metal:=Color("#3c4147")
	var pane:=Color("#27394a")
	var stone:=Color("#817770")
	# A playable block can have entrances, grid windows and working shutters
	# as visual detail. Enterable shops are outside the driving scope.
	m.box(Vector3(0,.072,.39),Vector3(12.,.224,.99),stone)
	m.box(Vector3(0,1.562,.126),Vector3(11.95,2.88,.281),pane)
	for j in range(4):
		var x:float=-4.51+j*3.
		if (j+k)%4==0:
			m.box(Vector3(x,1.522,.28),Vector3(2.809,2.63,.158),metal)
			for slat in range(10):
				m.box(Vector3(x,.384+slat*.248,.371),Vector3(2.74,.059,.037),stone)
		else:
			m.box(Vector3(x,1.365,.291),Vector3(2.63,2.61,.096),GLASS.lightened(j*.036))
			m.box(Vector3(x,2.131,.373),Vector3(2.84,.067,.077),PALE)
			m.box(Vector3(x,1.381,.381),Vector3(.068,2.41,.08),METAL)
			m.box(Vector3(x,.527,.354),Vector3(2.79,.476,.074),colour.darkened(.28))
		m.box(Vector3(x-1.439,1.424,.34),Vector3(.181,2.765,.565),PALE)
		m.box(Vector3(x-1.439,.514,.354),Vector3(.22,.821,.581),metal)
	m.box(Vector3(5.851,1.42,.361),Vector3(.194,2.79,.56),PALE)
	m.box(Vector3(0,3.422,.348),Vector3(11.978,1.103,.62),colour)
	m.box(Vector3(0,3.979,.363),Vector3(12.,.072,.684),WHITE)
	for j in range(24):
		var x:float=-5.75+.5*j
		var tint:=colour if j%2==0 else WHITE
		m.box(Vector3(x,2.732,.886),Vector3(.501,.061,1.362),tint,Basis(X,.243))
		m.box(Vector3(x,2.497,1.539),Vector3(.499,.179,.051),tint)
	return m.build(roof_material)

func fuel_stop() -> ArrayMesh:
	var m:=Kit.new()
	var navy:=Color("#24405c")
	var aqua:=Color("#219087")
	m.box(Y*.022,Vector3(14.95,.08,10.8),Color("#80797a"))
	for s:float in [-1.,1.]:
		m.box(X*s*4.16+Y*2.4,Vector3(.343,4.8,.424),navy)
		m.box(X*s*4.16+Y*.121,Vector3(1.32,.313,4.073),PALE)
		for t:float in [-1.,1.]:
			var pivot:=X*s*4.16+Z*t*1.162
			m.box(pivot+Y*.804,Vector3(.811,1.243,.595),aqua)
			m.box(pivot+Y*1.652,Vector3(.885,.666,.617),WHITE)
			m.box(pivot+Y*1.687,Vector3(.741,.365,.627),CHARCOAL)
			m.box(pivot+Y*1.751,Vector3(.526,.202,.641),SKY)
			m.cylinder(pivot+X*.484+Y*.357,pivot+X*.484+Y*1.466,.052,CHARCOAL,5)
			m.box(pivot+Y*.386,Vector3(.889,.071,.64),YELLOW)
	m.box(Y*4.61,Vector3(14.234,.729,10.1),navy)
	m.box(Y*4.354,Vector3(14.27,.155,10.161),YELLOW)
	m.box(Y*4.864,Vector3(14.28,.282,10.178),aqua)
	for i in range(6):
		m.box(Vector3((i%3-1)*4.49,4.191,(i/3-.5)*5.0),Vector3(1.36,.135,.522),WHITE)
	return m.build(roof_material)

func mass(parent:Node3D,shapes:Dictionary) -> void:
	var vertices:=PackedVector3Array()
	var coords:=PackedVector2Array()
	for k:int in shapes:
		if k==99:continue
		var pts:PackedVector3Array=shapes[k]
		var uv:=PackedVector2Array()
		uv.resize(pts.size())
		uv.fill(Vector2(k,0.))
		if k!=64:
			# Every wall is a pair of triangles in the cell codec. Seed
			# the material with the fixed eave height, at all six corners.
			for start in range(0,pts.size()-5,6):
				var tag:=Vector2(k,pts[start+1].y)
				for j in range(start,start+6):uv[j]=tag
		vertices.append_array(pts)
		coords.append_array(uv)
	if vertices.is_empty():return
	var data:=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=vertices
	data[Mesh.ARRAY_TEX_UV]=coords
	var m:=ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	m.surface_set_material(0,plaster)
	var block:=MeshInstance3D.new()
	block.mesh=m
	block.name="District"
	block.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	parent.add_child(block)

func barrier_faces(geometry:Dictionary,details:Dictionary) -> PackedVector3Array:
	var faces:=PackedVector3Array()
	for k:int in geometry:
		if k==64 or k==65:continue
		faces.append_array(geometry[k])
	var trunks:=Kit.new()
	Railside.barriers(details,trunks)
	for tag in ["tree","lamp","pump","pier"]:
		if not details.has(tag):continue
		for row:Array in details[tag]:
			var p:=Vector3(row[0],0.,row[1])
			if tag=="pump":
				var m:=pose(row[0],row[1],row[2],row[3])
				for s:float in [-1.,1.]:
					trunks.box(m*Vector3(s*4.16,.888,0.),Vector3(.968,1.814,3.431),WHITE,m.basis)
			elif tag=="pier":
				trunks.box(p+Y*1.56,Vector3(1.24,3.2,1.24),WHITE)
			else:
				var w:=.204 if tag=="lamp" else .352
				trunks.box(p+Y*1.17,Vector3(w,2.66,w),WHITE)
	for k in trunks.triangles:faces.append(trunks.positions[k])
	collision_faces+=faces.size()/3
	return faces

func install(parent:Node3D,key:Vector2i,builder) -> void:
	if not archive.sections.has(key):return
	var data:=archive.read(key)
	if data.is_empty():return
	# Do not put a tree, lamp or invisible collider through a hand-built
	# square. Apply the same exclusion on the headless physics path.
	for tag in ["tree","lamp","sign"]:
		if not data.detail.has(tag):continue
		var filtered:=[]
		for entry:Array in data.detail[tag]:
			var loc:=Vector2(entry[0],entry[1])
			if loc.distance_squared_to(Vector2(1102.88,-537.))<12.96*12.96:continue
			var regal:=loc-Vector2(1209.2,337.1)
			if regal.length_squared()<22.4*22.4:continue
			var frontage:=regal.dot(Vector2(.772,-.636))
			if tag=="tree" and frontage>0. and frontage<46. and absf(regal.dot(Vector2(.636,.772)))<10.4:continue
			filtered.append(entry)
		data.detail[tag]=filtered
	var walls:=barrier_faces(data.geometry,data.detail)
	if not walls.is_empty():builder.collision(parent,walls,4,1.,"Building")
	if not graphics:return
	mass(parent,data.geometry)
	if not data.detail.is_empty():
		zones[key]=data.detail

func remove(key:Vector2i) -> void:
	zones.erase(key)
	foreground.erase(key)


func add_objects(parent:Node3D,key:Vector2i,d:Dictionary) -> void:
	if foreground.has(key):return
	var items:=Node3D.new()
	items.name="Details"
	parent.add_child(items)
	foreground[key]=items
	var batches:={}
	Railside.batches(d,batches)
	for row:Array in d.get("tree",[]):
		var yaw:=fposmod(float(row[0]+row[1]),TAU)
		var t:=Transform3D(Basis(Y,yaw).scaled(Vector3.ONE*float(row[3])),Vector3(row[0],-.03,row[1]))
		var id:=int(row[2])
		fill_group(batches,"palm" if id==0 else ("tree%d"%(id%2)),t)
	for row:Array in d.get("lamp",[]):
		fill_group(batches,"lamp",pose(row[0],row[1],row[2],row[3],.07))
	for row:Array in d.get("roof",[]):
		if quality==0 and int(row[3])%3!=0:continue
		fill_group(batches,"tank",Transform3D(Basis(Y,float(row[3])*.72),Vector3(row[0],row[2],row[1])))
	for row:Array in d.get("pier",[]):
		var t:=pose(row[0],row[1],row[2],row[3],-.12).scaled_local(Vector3(1.,(row[4]-.43)/5.32,1.))
		fill_group(batches,"pier",t)
	for row:Array in d.get("pump",[]):
		var t:=pose(row[0],row[1],row[2],row[3])
		fill_group(batches,"pump",t)
		billboard(items,t.translated_local(Vector3(0.,4.543,5.101)),"S A A G A R     •     F U E L",.227,WHITE,1,83.)
	for row:Array in d.get("sign",[]):
		var t:=pose(row[0],row[1],row[2],row[3])
		var label:=streets.title(int(row[4]))
		if label.length()>27:label=label.left(25)+"…"
		var board:=Kit.new()
		board.frame(t)
		board.cylinder(-Y*.15,Y*3.71,.051,CHARCOAL,7)
		board.box(Y*3.371,Vector3(2.76,.589,.095),Color("#1c6576"))
		board.box(Y*3.059,Vector3(2.824,.044,.122),WHITE)
		board.box(Y*3.686,Vector3(2.824,.044,.122),WHITE)
		var node:=board.bake(items,"Directions",matte,false)
		node.visibility_range_end=112.
		billboard(items,t.translated_local(Vector3(0.,3.405,.063)),label,minf(.207,3.22/maxi(1,label.length())),WHITE,0,64.)
	for row:Array in d.get("front",[]):
		var style:=int(row[7])
		var h:=float(row[6])
		var variant:=int(row[8])
		var span:=float(row[4])
		var base:=pose(row[0],row[1],row[2],row[3])
		var modules:=clampi(roundi(span/12.),1,3)
		var width:=span/modules
		var stretch:=width/12.
		var strip:=variant%4
		var retail:=h>4.38 and style!=3 and variant%7!=1 and streets.rank_of(int(row[5]))>=7
		for j in range(modules):
			var p:=base.translated_local(X*(j-(modules-1)*.5)*width)
			if retail:
				var group:=posmod(strip+j,4)
				fill_group(batches,"shop%d"%group,p.scaled_local(Vector3(stretch,1.,1.)))
				if j==0 or (quality>0 and j==1):
					var brand:Array=SHOPS[(variant+j*5)%SHOPS.size()]
					var lang_height:=minf(.412,width/(str(brand[1]).length()*.96))
					billboard(items,p.translated_local(Vector3(-width*.225,3.419,.687)),brand[1],lang_height,WHITE,2,65.)
					billboard(items,p.translated_local(Vector3(width*.234,3.422,.69)),brand[0],minf(.458,width/(str(brand[0]).length()*1.057)),WHITE,1,74.)
			if quality==0 and variant%3!=0:continue
			if style!=3 and variant%6!=2:
				var count:=clampi(floori((h-4.)/3.24),0,4 if quality<2 else 7)
				for k in range(count):
					if style==0 and k%2!=0 and variant%2==0:continue
					var at:=p.translated_local(Y*(4.12+k*3.24))
					fill_group(batches,"front%d"%style,at.scaled_local(Vector3(stretch,1.,1.)))
			if quality>0 and j<=1 and h>6.:
				for k in range(1+variant%2):
					fill_group(batches,"cool",p.translated_local(X*(width*.381)+Y*(4.391+3.24*k)+Z*.098))
	for part:String in batches:
		var transforms:Array=batches[part]
		if part.begins_with("tree") or part=="palm":
			var palm:=part=="palm"
			var nursery:Array=planted.palms[2] if palm else planted.saplings[2+int(part[-1])]
			for i in range(nursery.size()):
				if i==2 and quality==0:continue
				transform_batch(items,nursery[i],transforms,"Street tree",reach if i<2 else 145.,i!=2)
				groups+=1
		elif pieces.has(part):
			var far:=reach
			if part=="cool":far=89.
			if part.begins_with("shop"):far=183.
			if part.begins_with("front"):far=139. if quality<2 else 209.
			if part=="tank":far=229.
			if part in ["crane","local","platform","covered"]:far=reach*1.36
			transform_batch(items,pieces[part],transforms,part,far,not part in ["cool","rail","mast"])
			groups+=1
	detail_total+=1

func foreground_step(region:Dictionary,target:Vector3,eager:bool) -> void:
	if not graphics:return
	var p:=Network.xz(target)
	var deadline:=Time.get_ticks_usec()+1230
	var far:float=[201.,297.,347.][extra_lod]
	var keys:=zones.keys()
	keys.sort_custom(func(a:Vector2i,b:Vector2i):return p.distance_squared_to((Vector2(a)+Vector2(.5,.5))*Network.CELL)<p.distance_squared_to((Vector2(b)+Vector2(.5,.5))*Network.CELL))
	for k:Vector2i in keys:
		var centre:=(Vector2(k)+Vector2(.5,.5))*Network.CELL
		var diff:=p.distance_to(centre)
		if foreground.has(k):
			if diff>far+169.:
				foreground[k].queue_free()
				foreground.erase(k)
			continue
		if diff>far+98. or not region.has(k):continue
		add_objects(region[k],k,zones[k])
		if not eager and Time.get_ticks_usec()>deadline:return

func read_skyline() -> bool:
	var start:=Time.get_ticks_usec()
	var file:="res://data/mumbai/skyline.bin"
	if FileAccess.file_exists(file):
		var f:=FileAccess.open(file,FileAccess.READ)
		if not f or f.get_buffer(4).get_string_from_ascii()!="SK06":return false
		var count:=f.get_32()
		var proxies:=f.get_32()
		var size:=f.get_32()
		if size!=count*12+proxies*28 or size>24000000:return false
		var raw:=f.get_buffer(f.get_length()-16).decompress(size,FileAccess.COMPRESSION_DEFLATE)
		if raw.size()!=size:return false
		for i in range(0,12*count,12):
			var key:=Vector2i(raw.decode_s16(i),raw.decode_s16(i+2))
			var first:=raw.decode_u32(i+4)
			var many:=raw.decode_u32(i+8)
			if first+many>proxies:return false
			sky_rows[key]=Vector2i(7*first,7*(first+many))
		sky_pool=raw.slice(count*12).to_float32_array()
	else:
		# Compatibility with the smaller South archive.
		var sky=JSON.parse_string(FileAccess.get_file_as_string("res://data/mumbai/skyline.json"))
		if not sky is Array:return false
		for item:Array in sky:
			var key:=Network.cell(Vector2(item[1],item[2]))
			var first:int=sky_rows[key].x if sky_rows.has(key) else sky_pool.size()
			sky_pool.append_array(PackedFloat32Array(item))
			sky_rows[key]=Vector2i(first,sky_pool.size())
	for cell:Vector2i in sky_rows:
		var group:=Vector2i(cell.x>>2,cell.y>>2)
		if not sky_members.has(group):sky_members[group]=[]
		sky_members[group].append(cell)
	sky_read_us=Time.get_ticks_usec()-start
	return not sky_pool.is_empty()

func skyline_chunk(group:Vector2i,visible_cells:Array) -> void:
	var size:=0
	for section:Vector2i in visible_cells:
		size+=section.y-section.x
	var clump:MultiMeshInstance3D=sky_nodes.get(group)
	if clump:sky_instances-=clump.multimesh.instance_count
	if not size:
		if clump:
			clump.queue_free()
			sky_nodes.erase(group)
		return
	if not clump:
		clump=MultiMeshInstance3D.new()
		clump.name="Horizon"
		clump.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(clump)
		sky_nodes[group]=clump
	var mesh:=MultiMesh.new()
	mesh.transform_format=MultiMesh.TRANSFORM_3D
	mesh.use_colors=true
	mesh.mesh=sky_res
	mesh.instance_count=size/7
	var i:=0
	for section:Vector2i in visible_cells:
		for j in range(section.x,section.y,7):
			var h:=sky_pool[j]
			var t:=Transform3D(Basis(Y,-sky_pool[j+5]),Vector3(sky_pool[j+1],h*.49,sky_pool[j+2]))
			mesh.set_instance_transform(i,t.scaled_local(Vector3(sky_pool[j+3]*.86,h,sky_pool[j+4]*.86)))
			mesh.set_instance_color(i,SKY_TONES[int(sky_pool[j+6])])
			i+=1
	sky_instances+=i
	clump.multimesh=mesh
	clump.visibility_range_end=[1210.,2360.,3610.][extra_lod]

func skyline(centre:Vector2i,region:Dictionary) -> void:
	if not graphics:return
	var start:=Time.get_ticks_usec()
	var r:int=[6,10,14][extra_lod]
	var keep:={}
	var corner:=Vector2i((centre.x-r)>>2,(centre.y-r)>>2)
	var far:=Vector2i((centre.x+r)>>2,(centre.y+r)>>2)
	for ix in range(corner.x,far.x+1):
		for iy in range(corner.y,far.y+1):
			var group:=Vector2i(ix,iy)
			if not sky_members.has(group):continue
			var mask:=0
			var visible_cells:=[]
			var bit:=1
			for cell:Vector2i in sky_members[group]:
				if cell.distance_squared_to(centre)<=r*r and not region.has(cell):
					mask|=bit
					visible_cells.append(sky_rows[cell])
				bit<<=1
			if not mask:continue
			if mask!=sky_coverage.get(group,0) or sky_key.x== -777:
				skyline_chunk(group,visible_cells)
			keep[group]=mask
	for group:Vector2i in sky_nodes.keys():
		if not keep.has(group):skyline_chunk(group,[])
	sky_coverage=keep
	sky_key=centre
	sky_build_us+=Time.get_ticks_usec()-start

# A shallow base beneath the high-detail tiles retains the far shore when
# those tiles retire. Its coastline, lakes and tunnel holes come from the
# same geometry. These meshes never supply driving or spawn collisions.
func horizon() -> bool:
	var f:=FileAccess.open("res://data/mumbai/horizon.bin",FileAccess.READ)
	if not f or f.get_buffer(4).get_string_from_ascii()!="BG06":return false
	var count:=f.get_32()
	var trees:=f.get_32()
	if count<3 or count>1500000 or count%3 or trees>30000:return false
	var size:=count*12+trees*16
	var body:=f.get_buffer(f.get_length()-12).decompress(size,FileAccess.COMPRESSION_DEFLATE)
	if body.size()!=size:return false
	var xyz:=body.slice(0,count*12)
	var header:=PackedByteArray()
	header.resize(8)
	header.encode_u32(0,TYPE_PACKED_VECTOR3_ARRAY)
	header.encode_u32(4,count)
	header.append_array(xyz)
	var data:=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=bytes_to_var(header)
	var land:=ArrayMesh.new()
	land.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	var pigment:=ShaderMaterial.new()
	pigment.shader=preload("res://src/v1/horizon.gdshader")
	pigment.set_shader_parameter("grain",Grain.get_texture())
	land.surface_set_material(0,pigment)
	var layer:=MeshInstance3D.new()
	layer.name="Outer shore"
	layer.mesh=land
	layer.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(layer)
	# A clustered MultiMesh avoids one draw per tree. Use just two simple
	# crowns in the distance. Only the nearby groups draw the leaf sprays.
	var core:=Kit.new()
	var leaves:=Kit.new()
	core.cylinder(-Y*.55,Y*6.63,.29,Color("#5b4033"),6,.163,false)
	planted.crown(core,leaves,Y*6.15,Vector3(5.12,4.81,4.2),Color("#436238"))
	planted.crown(core,leaves,Y*4.92+X*2.1,Vector3(3.59,3.6,3.77),Color("#536c32"))
	var plant:=core.build(Kit.solid(.97,.0,false,true))
	var branch:=Kit.new()
	var underside:=Kit.new()
	for j in range(5):
		var angle:=TAU*j/5.
		var shoulder:=Vector3(cos(angle),.0,sin(angle))
		var tip:=Y*(4.95+sin(angle*7.)*1.35)+3.08*shoulder
		branch.cylinder(Y*2.09,tip,.154,Color("#594336"),5,.067,false)
		var accent:=Color("#87a353") if j%2 else Color("#417749")
		planted.crown(underside,leaves,tip,Vector3(2.61,1.954,2.418),accent,true)
	var twigs:=branch.build(Kit.solid(.892))
	var canopy:=leaves.build(planted.foliage)
	var groups:={}
	for k in range(count*12,size,16):
		var p:=Vector3(body.decode_float(k),-.095,body.decode_float(k+4))
		var scale1:=body.decode_float(k+8)
		var rotation:=body.decode_float(k+12)
		var t:=Transform3D(Basis(Y,rotation).scaled(Vector3(1.,1.+.229*cos(rotation*4.),1.)*scale1),p)
		var key:=Vector2i(floori(p.x/384.),floori(p.z/384.))
		if not groups.has(key):groups[key]=[]
		groups[key].append(t)
	for key:Vector2i in groups:
		transform_batch(self,plant,groups[key],"Lake canopy",2780.,false)
		transform_batch(self,twigs,groups[key],"Lake branches",370.,false)
		transform_batch(self,canopy,groups[key],"Leaves",710.,false)
	return true
