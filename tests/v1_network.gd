extends SceneTree
## Validate the shipped bytes with the game reader, independently of Python.
const Network=preload("res://src/v1/network.gd")
const Course=preload("res://src/world/course.gd")
var net:=Network.new()
var route:=Course.new("marine")
var checks:=0
var failed:=0
var report:={}
var turns:=0
var high:=0.
var low:=0.
var slope:=0.
var joins:=0
var link_modes:=0

func expect(ok:bool,detail:String) -> void:
	checks+=1
	if not ok:
		failed+=1
		if failed<15:printerr("FAIL ",detail)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var status:=net.read_index(route)
	expect(status,"read network")
	if not status:
		printerr("FAIL index")
		quit(1)
		return
	expect(net.area_at(Vector2(269.23,60.99))=="Nariman Point","area at Nariman Point")
	expect(net.area_at(Vector2(1426.,628.)).length()>1,"neighbourhood near Apollo Bunder")
	expect(net.count>8000 and net.meta.names.size()>700,"South graph")
	expect(net.meta.source.sha256==route.info.sha256,"projection source")
	expect(net.inland.size()>12 and net.coast_ranges.size()>9 and net.seaward.size()>1,"portal groups")
	var strfind:=0
	var cell_count:=0
	var surfaces:=0
	var one:=0
	for i in range(net.count):
		var pts:=net.line(i)
		var l:=net.length_of(i)
		var mask:=net.permits(i)
		var sides:=net.opposite(i)
		var flags:=net.flags(i)
		expect(pts.size()>1 and l>.01 and net.half_width(i)>1.71,"geometry %d"%i)
		expect(net.title(i).length()>0 and net.lane_count(i)>0 and (mask>0 and mask<4),"info %d"%i)
		if net.title(i).contains("Sea Link") and net.way(i)==56683663:
			expect(mask==Network.AUTO,"car-only bridge")
			link_modes+=1
		if sides>=0:
			expect(net.opposite(sides)==i and net.node(sides,false)==net.node(i,true),"opposite %d"%i)
		else:
			one+=1
			expect(bool(flags&Network.ONE_WAY),"one-way %d"%i)
		var length:=.0
		for k in range(1,pts.size()):
			var ab:=pts[k]-pts[k-1]
			length+=ab.length()
			if ab.length()>.20:
				var slope_at:=absf(ab.y)/ab.length()
				slope=maxf(slope,slope_at)
			high=maxf(pts[k].y,high)
			low=minf(pts[k].y,low)
		expect(absf(length-l)<.046,"edge length %d"%i)
		var at:=net.sample(i,l*.50,-net.lane_offset(i))
		var probe:=net.projection(i,at.origin)
		expect(absf(sqrt(probe.x))<=net.lane_offset(i)+.017,"point inside %d"%i)
		if net.surface(i)>0:surfaces+=1
		if net.title(i)=="Marine Drive":strfind+=1
		if i%9==0:
			var c:=net.candidates(net.xz(at.origin),4.5)
			expect(c.has(i),"reachable cell %d"%i)
			cell_count+=1
		for other in net.outgoing(i):
			expect(net.node(other,false)==net.node(i,true) and net.line(other)[0].distance_to(pts[-1])<.03,"joined %d to %d"%[i,other])
			joins+=1
	expect(strfind>24 and one>2900 and surfaces>20,"coverage")
	expect(slope<.083 and high>6. and low<-.18,"estimated profile")
	expect(net.meta.region=="south" or link_modes>0,"Sea Link guard")
	for r:Array in net.meta.blocked:
		for kind in [1,2]:
			if int(r[0])&kind==0:continue
			var earlier:=PackedInt32Array(r.slice(1,r.size()-1))
			expect(not net.can_take(earlier,int(r[-1]),kind),"turn %s"%str(r))
			var last:=earlier[-1]
			expect(net.node(last,true)==net.node(int(r[-1]),false),"restriction spans valid edge")
			turns+=1
	expect(turns>80,"turn coverage")
	var sea:int=net.seaward.size()
	var startup:=net.load_us
	report={"edges":net.count,"joins":joins,"one_way":one,"non_asphalt":surfaces,"index_checks":cell_count,"turn_checks":turns,"known_portal_groups":[net.coast_ranges.size(),net.inland.size(),sea],"highest_m":high,"lowest_m":low,"peak_grade_sine":slope,"load_us":startup,"cells":net.tiles.size(),"bytes":net.records.size(),"checks":checks,"failed":failed}
	print("GRAPH_SAMPLE ",JSON.stringify(report))
	if OS.get_cmdline_user_args().size():
		var folder:=OS.get_cmdline_user_args()[0]
		var f:=FileAccess.open(folder.path_join("network-results.json"),FileAccess.WRITE)
		if f:f.store_string(JSON.stringify(report,"\t"))
	print("NETWORK_OK " if not failed else "NETWORK_FAILED ","checks=",checks," failed=",failed)
	quit(int(failed>0))
