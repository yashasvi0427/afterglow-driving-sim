extends SceneTree
## Diagnostic only. Count estimated visible triangles grouped by mesh and
## compare with the real driver counters. Includes no shadow pass in estimates.
const Drive=preload("res://src/game/drive.gd")
var game:Drive
var seen:Dictionary={}
var counts:Dictionary={}
var look:Vector3
var planes:Array[Plane]

func _initialize() -> void:
	call_deferred("run")

func inspect(item:Node) -> void:
	if item is MeshInstance3D or item is MultiMeshInstance3D:
		if not item.is_visible_in_tree(): return
		var box:AABB=item.global_transform*item.get_aabb()
		var cent:=box.get_center()
		var reach:=cent.distance_to(look)
		if reach<item.visibility_range_begin: return
		if item.visibility_range_end>0. and reach>item.visibility_range_end: return
		for plane in planes:
			if plane.distance_to(cent)>absf(plane.normal.dot(Vector3(box.size.x*signf(plane.normal.x),box.size.y*signf(plane.normal.y),box.size.z*signf(plane.normal.z))))*.5: return
		var mesh:Mesh=item.mesh if item is MeshInstance3D else item.multimesh.mesh
		if mesh is ArrayMesh:
			if not seen.has(mesh):
				var size:=0
				for k in range(mesh.get_surface_count()):
					size+=maxi(mesh.surface_get_array_index_len(k),mesh.surface_get_array_len(k))
				seen[mesh]=roundi(size/3.)
			var key:=String(item.name).rstrip("1234567890")
			if item is MultiMeshInstance3D: key+=" × "+str(seen[mesh])
			if not counts.has(key): counts[key]=[0,0]
			var n:int=item.multimesh.instance_count if item is MultiMeshInstance3D else 1
			counts[key][0]+=n*seen[mesh]
			counts[key][1]+=1
	for child in item.get_children(): inspect(child)

func scan(d:float) -> void:
	counts={}
	game.spawn(d)
	for i in range(4): await process_frame
	look=game.chase.global_position
	planes=game.chase.get_frustum()
	inspect(game)
	var list:=counts.keys()
	list.sort_custom(func(a,b): return counts[a][0]>counts[b][0])
	var lines:=[]
	var sum:=0
	for entry in list:
		sum+=counts[entry][0]
		if lines.size()<13: lines.append([entry,counts[entry]])
	print("VISIBLE ",game.course.route_name," ",d," ",sum," ",JSON.stringify(lines))

func timing(label:String) -> void:
	for i in range(3): await RenderingServer.frame_post_draw
	var t:=Time.get_ticks_usec()
	for i in range(4): await RenderingServer.frame_post_draw
	print("COST ",label," ms=",snappedf(.00025*(Time.get_ticks_usec()-t),.1)," tris=",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)," calls=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))

func split() -> void:
	var hills:=game.area.get_node("Kullu hills")
	var forest:=hills.get_node("Deodar forest")
	await timing("initial")
	game.lamps.sun.shadow_enabled=false
	await timing("unshadowed")
	root.msaa_3d=Viewport.MSAA_DISABLED
	await timing("single")
	var groups:=forest.get_children()
	for node in groups:
		if node.visibility_range_begin==0. and node.visibility_range_end<200.: node.hide()
	await timing("simple")
	forest.hide()
	await timing("bare")
	hills.hide()
	await timing("road")
	game.area.hide()
	await timing("sky")

func run() -> void:
	game=Drive.new()
	root.add_child(game)
	if OS.get_cmdline_user_args().has("split"):
		game.command(KEY_3)
		await scan(2774.)
		await split()
		quit()
		return
	await scan(813.)
	await scan(276.)
	game.command(KEY_3)
	await scan(2774.)
	await scan(48.)
	await scan(7034.)
	quit()
