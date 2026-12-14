extends "res://src/world/site.gd"
## Spatially grouped, instanced deodars. The distant tree shares the same
## silhouette, height and orientation as the detailed one that replaces it.
const BARK:=Color("#594239")
var cones: ArrayMesh
var spruces: ArrayMesh
var near_tiles:Array[MultiMesh]=[]
var medium_tiles:Array[MultiMesh]=[]
var distant: ArrayMesh
var cedar: ArrayMesh
var sprite:=Kit.solid(.86,.0,false,true)

func far_tree(three:bool) -> ArrayMesh:
	var kit:=Kit.new()
	# One triangle per face on a pointed crown. No degenerate top faces.
	var depth:=5 if three else 4
	if three:
		kit.cylinder(-Y*.93,Y*4.01,.189,BARK,3,.126,false)
	for i in range(3 if three else 1):
		var start:=Y*(2.85+3.08*i if three else 0.)
		var col:=Color("#1b3833").lightened(.041*i)
		var tip:=Y*(10.7+i*2.38 if three else 15.82)
		for j in range(depth):
			var n:=normal_at(TAU*j/depth+float(i))
			var m:=normal_at(TAU*(j+1)/depth+float(i))
			var radius:=3.34-i*.76
			kit.tri(start+n*radius,start+m*radius,tip,col,(n+m+Y*.54).normalized())
	return kit.build(sprite)

func spruce() -> ArrayMesh:
	# A light middle distance mesh with an uneven skirt. Keeping the silhouette
	# and trunk in the transition band avoids abrupt jumps into a cone.
	var kit:=Kit.new()
	kit.cylinder(-Y*.82,Y*4.28,.253,BARK,4,.123,false)
	for i in range(6):
		var height:=2.76+i*1.86
		var colour:=Color("#133431").lerp(Color("#486445"),i*.158)
		var ring:=2.97-i*.351
		var tip:=Y*minf(15.89,height+5.1)
		for j in range(7):
			var a:=TAU*j/7.+i*1.26
			var b:=a+TAU/7.
			var p:=Y*(height+.281*sin(a*3.))+normal_at(a)*(ring+.166*sin(a*4.))
			var q:=Y*(height+.281*sin(b*3.))+normal_at(b)*(ring+.166*sin(b*4.))
			var end:=(p+q)*.5-Y*.528+normal_at((a+b)*.5)*.51
			var n:=(normal_at(a)+Y*.468).normalized()
			kit.tri(p,end,tip,colour,n)
			kit.tri(end,q,tip,colour.darkened(.102),n)
	return kit.build(sprite)

func close_tree() -> ArrayMesh:
	var kit:=Kit.new()
	kit.cylinder(-Y*.74,Y*14.67,.298,BARK,7,.059)
	kit.cylinder(-Y*.59,Y*2.12,.423,BARK,7,.246)
	for tier in range(10):
		var height:=4.27+tier*1.113
		var depth:=random.randf_range(1.75,2.69)
		var radius:=3.24-pow(tier/9.0,1.36)*2.23
		var n:=8 if tier<7 else 6
		var off:=tier*.862
		var green:=Color("#173732").lerp(Color("#52734b"),tier/10.)
		for j in range(n):
			var a:=TAU*j/n+off
			var dir:=normal_at(a)
			var p:=Y*(height+random.randf_range(-.28,.25))
			var length:=radius*random.randf_range(.81,1.277)
			var tip:=p+dir*length-Y*random.randf_range(.367,1.36)
			var side:=Y.cross(dir)*length*.313
			var ridge:=p.lerp(tip,.49)+Y*depth*.237
			var left:=p.lerp(tip,.731)-side-Y*.345
			var right:=p.lerp(tip,.731)+side-Y*.245
			var peak:=p+Y*(depth*.771)
			var tint:=green.darkened(random.randf_range(-.099,.271))
			var norm:=(dir*.714+Y*.634).normalized()
			kit.tri(peak,ridge,left,tint,norm)
			kit.tri(peak,right,ridge,tint.lightened(.016),norm)
			kit.tri(ridge,tip,left,tint.lightened(.037),norm)
			kit.tri(ridge,right,tip,tint.lightened(.024),norm)
			if tier<4: kit.tri(left,right,tip,tint.darkened(.214),-Y)
			if tier<2 and j%4==0: kit.cylinder(p-Y*.433,tip.lerp(p,.182),.064,BARK,3,.021,false)
			var x:=tier%2
			for s:float in [-1.,1.]:
				for i in range(1 if tier<5 else 0):
					var mid:=p.lerp(tip,.388+.26*i)
					var end:=mid+dir*.694+side*s*(1.-.15*i)-Y*(.446+x*.2)
					kit.tri(mid+Y*.117,mid+dir*.54+Y*.052,end,tint.lightened(random.randf()*.06),norm)
	kit.cylinder(Y*12.36,Y*15.851,1.129,Color("#486843"),8,.018,false)
	return kit.build(sprite)

func group(mesh:Mesh,poses:Array,near:float,far:float,shadows:bool) -> void:
	if poses.is_empty(): return
	var multimesh:=MultiMesh.new()
	multimesh.transform_format=MultiMesh.TRANSFORM_3D
	multimesh.use_colors=true
	multimesh.mesh=mesh
	multimesh.instance_count=poses.size()
	for i in range(poses.size()):
		multimesh.set_instance_transform(i,poses[i])
		var grey:=.83+fmod(absf(poses[i].origin.x)*.062, .17)
		multimesh.set_instance_color(i,Color(grey,grey,grey))
	var instance_node:=MultiMeshInstance3D.new()
	if mesh==cedar: near_tiles.append(multimesh)
	if mesh==spruces: medium_tiles.append(multimesh)
	instance_node.name="Ridge grove"
	instance_node.multimesh=multimesh
	instance_node.visibility_range_begin=near
	instance_node.visibility_range_end=far
	if not shadows: instance_node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance_node)

func populate(buffer:PackedFloat32Array) -> void:
	random.seed=910454
	distant=far_tree(false)
	cones=far_tree(true)
	spruces=spruce()
	cedar=close_tree()
	var close: Dictionary={}
	var mid: Dictionary={}
	var far: Dictionary={}
	for i in range(0,buffer.size(),5):
		var p:=Vector3(buffer[i],buffer[i+1],buffer[i+2])
		var scale_factor:=buffer[i+3]
		var distance:=buffer[i+4]
		var model:=Basis(Y,random.randf_range(-PI,PI)).scaled(Vector3(random.randf_range(.773,1.083),1.,random.randf_range(.835,1.19))*scale_factor)
		var t:=Transform3D(model,p)
		var size:=48. if distance<41. else (162. if distance<156. else 415.)
		var key:=Vector2i(floori(p.x/size),floori(p.z/size))
		var tiles:Dictionary=close if distance<41. else (mid if distance<156. else far)
		if not tiles.has(key): tiles[key]=[]
		tiles[key].append(t)
	for grouping in close.values():
		group(cedar,grouping,0.,71.,false)
		# Keep a separate light occluder in the two sun cascades. It casts the
		# same crown and trunk scale without re-drawing every needle twice.
		group(cones,grouping,0.,109.,true)
		var shadow:MultiMeshInstance3D=get_child(-1)
		shadow.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		group(spruces,grouping,71.,181.,false)
		group(cones,grouping,181.,833.,false)
	for grouping in mid.values(): group(cones,grouping,0.,983.,false)
	for grouping in far.values(): group(distant,grouping,0.,1200.,false)

func economy(low:bool) -> void:
	for mm in near_tiles: mm.mesh=spruces if low else cedar
	for mm in medium_tiles: mm.mesh=cones if low else spruces
