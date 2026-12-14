extends Control
const Type = preload("res://src/presentation/type.gd")
const Car = preload("res://src/vehicle/car.gd")
const Course = preload("res://src/world/course.gd")
const INK := Color("#101824")
const PANEL := Color(.033,.055,.098,.84)
const BRIGHT := Color("#fff8e9")
const SUN := Color("#ffb757")
const SALMON := Color("#ff6653")
const MINT := Color("#73efcf")
const SUB := Color("#bec9d5")
const MAP_C := Vector2(121,592)
const GAUGE_C := Vector2(1156,592)
var car: Car
var track: Course
var s := 0.0
var lateral := 0.0
var odometer := 0.0
var message := ""
var temporary := 0.0
var pause_card := false
var quiet := false
var economy := false
var wet := false
var muted := false
var diagnostic := false
var mode := "FREE DRIVE"
var challenge := ""
var challenge_color := SUN
var clock_text := ""
var steer_input := 0.0
var fonts: Array[Font]
var run_age := 0.0
var fade_in := 0.0
var popup := ""
var hud_mask := false
var pickup := false
var goal := Vector3.ZERO
var filming := false
var mini_zoom:=1.
var map_centre:=Vector2.INF
var map_scale:=0.
var map_roads:Array[Dictionary]=[]
var traffic_icons:=PackedVector3Array()
var gps_path:=PackedVector3Array()
var gps_distance:=-1.
var gps_name:=""
var gps_turn:=0
var gps_next:=-1.
var gps_instruction:=""
var seated:=false
var fuel_ratio:=-1.
var redline_rpm:=0.
var timing := ""

func _ready() -> void:
	name = "Instruments"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	fonts = [Type.face(), Type.face(1)]
	process_mode = PROCESS_MODE_ALWAYS

func display(text:String,seconds:=2.1) -> void:
	message = text
	temporary = seconds

func _process(dt:float) -> void:
	if not pause_card:
		run_age += dt
		temporary = maxf(temporary-dt,0)
	queue_redraw()

func text(p:Vector2, words:String, size_px:int, col:=BRIGHT, face:=0, just:=0, shadow:=true) -> void:
	var f := fonts[face]
	if just!=0: p.x -= f.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,size_px).x * (0.5 if just==1 else 1.0)
	if shadow:
		draw_string_outline(f,p,words,HORIZONTAL_ALIGNMENT_LEFT,-1,size_px,4,Color(.02,.03,.09,col.a*.28))
	draw_string(f,p,words,HORIZONTAL_ALIGNMENT_LEFT,-1,size_px,col)

func box(rect:Rect2, shade:Color, radius:=9.0) -> void:
	var points := PackedVector2Array()
	for k in range(4):
		var center := rect.position+Vector2(rect.size.x-radius if k==1 or k==2 else radius,rect.size.y-radius if k>=2 else radius)
		for j in range(7):
			points.append(center+Vector2.from_angle(-PI+(k+j/6.0)*PI*.5)*radius)
	draw_colored_polygon(points,shade)

func dial_point(t:float,r:float) -> Vector2:
	return GAUGE_C+Vector2.from_angle(PI*(.797+t*1.407))*r

func meter() -> void:
	var c := GAUGE_C
	draw_circle(c,97,Color(.028,.046,.08,.24),true,-1,true)
	draw_circle(c,93,Color(.021,.037,.066,.78),true,-1,true)
	draw_arc(c,95,0,TAU,96,Color(.95,.93,.87,.35),1.4,true)
	draw_arc(c,.82*100,.797*PI,2.204*PI,120,Color(.96,.97,1,.19),5,true)
	var rpm_cap:=ceilf(redline_rpm/1000.)*1000.+500. if redline_rpm>0 else 7500.
	var marker:=.797+1.407*(redline_rpm/rpm_cap) if redline_rpm>0. else 1.984
	draw_arc(c,82,marker*PI,2.204*PI,36,SALMON,5,true)
	var amount := clampf(car.rpm/rpm_cap,.006,1.0)
	draw_arc(c,82,.797*PI,PI*(.797+1.407*amount),72,SUN,5,true)
	for i in range(31):
		var t := i/30.0
		var major := i%4==0
		var hue := BRIGHT if t <= amount else Color(.8,.85,.9,.61)
		draw_line(dial_point(t,75),dial_point(t,67 if major else 71),hue,1.85 if major else 1.0,true)
	draw_line(dial_point(amount,78),dial_point(amount,89),BRIGHT,3,true)
	var speed := int(round(car.speed*3.6))
	text(c+Vector2(0,17),str(speed),67,BRIGHT,1,1,false)
	text(c+Vector2(0,36),"K M / H",12,SUB,0,1,false)
	var g := "R" if car.direction<0 else "D"+str(car.gear)
	var tint := SUN if car.direction>0 else SALMON
	box(Rect2(c.x-19,c.y-54,38,22),tint,6)
	text(c+Vector2(0,-38),g,16,INK,0,1,false)
	for i in range(2):
		var value := car.throttle if i==0 else car.brake
		var x := c.x-40 if i==0 else c.x+4
		draw_line(Vector2(x,c.y+54),Vector2(x+36,c.y+54),Color(.8,.85,.9,.29),3)
		if value>.015:
			draw_line(Vector2(x,c.y+54),Vector2(x+value*36,c.y+54),MINT if i==0 else SALMON,3)
	text(c+Vector2(0,77),"%05.1f km"%(odometer*.001),13,SUB,0,1,false)
	if fuel_ratio>=0.:
		box(Rect2(c.x-62,c.y+102,124,23),PANEL,8.)
		text(c+Vector2(-50,118),"FUEL",11,SUB,0,0,false)
		draw_line(c+Vector2(-18,113),c+Vector2(46,113),Color(1,1,1,.21),4.)
		draw_line(c+Vector2(-18,113),c+Vector2(-18+64*fuel_ratio,113),MINT if fuel_ratio>.161 else SALMON,4.)
	if car.handbrake>0.1:
		text(c+Vector2(0,-112),"REAR BRAKE" if car.wheels.size()==2 else "PARKING BRAKE",15,SALMON,0,1)
	elif car.abs_active:
		text(c+Vector2(0,-112),"ABS",15,SUN,0,1)

func near_map(p:Vector2) -> bool:
	if seated:return (p-Vector2(4,193)).distance_to(MAP_C*.72)<64.
	return p.distance_to(MAP_C)<89.

func mini_point(pos:Vector3) -> Vector2:
	var v := pos-car.global_position
	var z := car.global_basis.z.slide(Vector3.UP).normalized()
	var x := Vector3.UP.cross(z)
	return MAP_C + Vector2(v.dot(x),v.dot(z))*(.72 if track.mountain else .43)*mini_zoom

func path(points: PackedVector2Array,shade: Color,width: float) -> void:
	if points.size()>1: draw_polyline(points,shade,width,true)

func local_map() -> void:
	var c := MAP_C
	var radius := 85.0
	draw_circle(c,93,Color(.02,.031,.057,.45),true,-1,true)
	draw_circle(c,89,Color(.055,.10,.13,.92),true,-1,true)
	var range_m := (145.0 if track.mountain else 226.0)/mini_zoom
	var lo := track.index_at(s-range_m)
	var hi := track.index_at(s+range_m)
	# Draw narrow strips of clipped coastline. The marker follows the actual rigid body.
	var seaward := Color("#245468")
	var road := Color("#77818b")
	var centreline := PackedVector2Array()
	var return_line := PackedVector2Array()
	if track.network_active:
		city_map(c)
	elif not track.mountain:
		var middle := mini_point(track.at(s,-12.9))
		var delta := (mini_point(track.at(s+5,-12.9))-middle).normalized()
		var across := Vector2(delta.y,-delta.x)
		var polygon := PackedVector2Array()
		for j in range(100):
			var v := c+Vector2.from_angle(TAU*j/100.)*87
			if (v-middle).dot(across)>0:
				polygon.append(v)
		if polygon.size()>=3: draw_colored_polygon(polygon,seaward)
		for q in track.gaps:
			var pt:=mini_point(track.at((q.x+q.y)*.5,9))
			var dir := (mini_point(track.at((q.x+q.y)*.5,22))-pt).normalized()
			if pt.distance_to(c)<78:
				draw_line(pt,c+(pt+dir*215-c).limit_length(84.),Color("#546272"),3,true)
	else:
		for i in range(3):
			draw_arc(c+Vector2(-15,10),30.+17*i,2.4,5.26,36,Color(.41,.64,.5,.26),1.1,true)
	for i in range(lo,hi+1):
		if track.network_active:break
		var a := mini_point(track.points[i])
		var b := mini_point(track.points[i]+track.rights[i]*track.other[i])
		if a.distance_to(c)<radius-3:
			centreline.append(a)
		elif centreline.size()>1:
			path(centreline,road,7 if track.mountain else 4)
			path(centreline,SUN,2.6)
			centreline.clear()
		if not track.mountain and b.distance_to(c)<radius-3: return_line.append(b)
	path(return_line,road,4)
	path(centreline,road,7 if track.mountain else 4)
	path(centreline,SUN,2.6)
	draw_arc(c,89,0,TAU,96,Color(1.,.96,.92,.53),1.4,true)
	var north := (mini_point(car.global_position+Vector3.FORWARD*16)-c).normalized()
	draw_circle(c+north*75,10,INK,true,-1,true)
	text(c+north*75+Vector2(0,4),"N",12,BRIGHT,0,1,false)
	for i in range(2):
		var w := (1.0 if i==1 else 1.34)
		draw_colored_polygon(PackedVector2Array([c+Vector2(0,-12)*w,c+Vector2(-8,8)*w,c+Vector2(0,5)*w,c+Vector2(8,8)*w]),MINT if i==1 else INK)
	if not track.mountain:
		if pickup:
			var point:=mini_point(goal)
			var dir:=(point-c).limit_length(76.)
			if dir.length()>10:
				draw_arc(c+dir,6,0,TAU,32,SUN,2.5,true)
				draw_circle(c+dir,2.3,SUN)
		for mark_id in ([] if pickup else [137188112,753875938]):
			var pos := mini_point(track.at(track.mark(mark_id),32))
			if pos.distance_to(c)<78:
				draw_circle(pos,4.5,SUN,true,-1,true)
				draw_circle(pos,2.0,INK,true,-1,true)
	text(Vector2(25,707),"© OpenStreetMap contributors",11,Color(1.,.99,.96,.87))

func emblem(at:Vector2) -> void:
	for i in range(6):
		var dy := i*3.2
		var hw := sqrt(19.*19.-dy*dy)
		draw_line(at+Vector2(-hw,-dy),at+Vector2(hw,-dy),SALMON.lerp(SUN,i*.2),2.35,true)
	for i in range(3):
		var size1 := 17.0-i*4.
		draw_line(at+Vector2(-size1,5+i*4),at+Vector2(size1,5+i*4),Color(1.,.84,.57,.91-.16*i),2.0,true)

func distance_text(metres:float) -> String:
	return "%.1f km"%(metres*.001) if metres>=997. else "%d m"%maxi(0,roundi(metres))

func directions() -> void:
	var waiting:=gps_distance<0.
	var arrive:=gps_turn==0
	var p:=Vector2(491,58)
	box(Rect2(457,26,366,64),Color(.025,.046,.079,.88),12.)
	var tag:="ROUTE" if waiting else distance_text(gps_distance)+"  /  "+gps_name.to_upper()
	if arrive and not waiting:tag="DESTINATION    ·    "+distance_text(gps_distance)
	draw_string(fonts[0],Vector2(525,50),tag,HORIZONTAL_ALIGNMENT_LEFT,281.,13,MINT)
	if waiting or arrive:
		draw_circle(p,10.,MINT,false,2.4,true)
		draw_circle(p,4.1,MINT,true,-1.,true)
		if not waiting:draw_line(p+Vector2(0,9.7),p+Vector2(0,17.),MINT,2.4,true)
		draw_string(fonts[0],Vector2(524,76),gps_instruction,HORIZONTAL_ALIGNMENT_LEFT,282.,19,BRIGHT)
		return
	var side:=-1. if gps_turn<0 else 1.
	var delta:=Vector2(side,0.)
	var pts:=PackedVector2Array()
	if gps_turn==2:
		delta=Vector2.DOWN
		pts.append_array(PackedVector2Array([p+Vector2(10,15),p+Vector2(10,-6),p+Vector2(4,-13),p+Vector2(-5,-13),p+Vector2(-10,-6),p+Vector2(-10,4)]))
	else:
		pts.append_array(PackedVector2Array([p+Vector2(-7*side,15),p+Vector2(-7*side,-2),p+Vector2(-2*side,-7),p+Vector2(11*side,-7)]))
	draw_polyline(pts,MINT,3.55,true)
	var at:=pts[-1]
	draw_colored_polygon(PackedVector2Array([at+delta*8.,at-delta*3.5+delta.orthogonal()*7.5,at-delta*3.5-delta.orthogonal()*7.5]),MINT)
	var where:=distance_text(gps_next)
	text(Vector2(524,76),where,19,BRIGHT,1,0,false)
	var width:=fonts[1].get_string_size(where,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x
	draw_string(fonts[0],Vector2(536+width,76),gps_instruction,HORIZONTAL_ALIGNMENT_LEFT,270.-width,17,SUB)

func top() -> void:
	var street:String=track.route_name
	var label := track.place_name(s).to_upper()
	if track.network_active and track.streets.last_edge>=0:
		street=track.streets.road
		label=track.streets.place.to_upper()
		if street=="Marine Drive":
			label=track.place_name(s).to_upper() if s<3510. else "GIRGAON CHOWPATTY"
	var px:=24
	if street.length()>21:px=19
	var width:=fonts[0].get_string_size(street,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	var panel_width:=clampf(106.+width,248.,391.)
	box(Rect2(28,26,panel_width,64),Color(.025,.046,.079,.76),12.0)
	emblem(Vector2(62,61))
	draw_line(Vector2(94,39),Vector2(94,77),Color(1,1,1,.24),1.)
	text(Vector2(110,50),track.city,12,SUN,0,0,false)
	draw_string(fonts[0],Vector2(109,76),street,HORIZONTAL_ALIGNMENT_LEFT,panel_width-98.,px,BRIGHT)
	text(Vector2(32,112),label,14,BRIGHT)
	if wet: text(Vector2(32,134),"LOW GRIP",13,MINT)
	if timing!="":
		box(Rect2(29,144,172,34),PANEL,8)
		text(Vector2(43,167),timing,16,MINT)
	if mode != "FREE DRIVE":
		box(Rect2(432,26,416,62),PANEL,12)
		text(Vector2(640,48),mode,13,SUN,0,1,false)
		text(Vector2(640,75),challenge,21,challenge_color,0,1,false)
	elif clock_text!="":
		text(Vector2(1247,49),clock_text,16,BRIGHT,0,2)
	if gps_name!="" and mode=="FREE DRIVE":directions()
	if temporary>0:
		var w := fonts[0].get_string_size(message,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x+40.
		box(Rect2(640-w*.5,601,w,42),PANEL,11)
		text(Vector2(640,628),message,18,BRIGHT,0,1,false)
	if run_age<9 and mode=="FREE DRIVE" and not seated:
		box(Rect2(346,654,588,39),PANEL,10)
		text(Vector2(640,679),"W A S D    Ride      SHIFT    Front      SPACE    Rear       C    View       ESC    Menu" if car.wheels.size()==2 else "W A S D    Drive       SPACE    Handbrake       C    Camera       ESC    Menu",16,BRIGHT,0,1,false)

func debug_draw() -> void:
	box(Rect2(935,25,318,244),PANEL,11)
	text(Vector2(954,55),"VEHICLE  /  120 HZ",15,SUN)
	var live:="Drive log" if filming else "%.1f fps"%Engine.get_frames_per_second()
	text(Vector2(954,82),"%.1f km/h     %4d rpm     %s"%[car.speed*3.6,car.rpm,live],16)
	text(Vector2(954,107),"Station %d m    %+.1f m     %.2f g"%[s,lateral,car.forward_accel/9.81],15,SUB)
	for i in range(car.wheels.size()):
		var wheel := car.wheels[i]
		var y := 140+i*25
		text(Vector2(954,y),(["F","R"] if car.wheels.size()==2 else ["FL","FR","RL","RR"])[i],14,BRIGHT)
		draw_line(Vector2(986,y-5),Vector2(1071,y-5),Color(.7,.73,.8,.3),6)
		draw_line(Vector2(986,y-5),Vector2(986+85*wheel.compression/wheel.max_travel,y-5),MINT if wheel.touching else SALMON,6)
		text(Vector2(1082,y),"%3d mm    %4d N"%[wheel.compression*1000,wheel.load],14,BRIGHT)
	if car.wheels.size()==2 and car.has_method("levers"):
		text(Vector2(954,195),"Lean   %+.1f°       Bar   %+.2f°"%[rad_to_deg(car.get("bank")),rad_to_deg(car.get("bar_angle"))],14,BRIGHT)
		text(Vector2(954,219),"Brake F / R   %.2f   %.2f     Aids %s"%[car.get("front_pressure"),car.get("rear_pressure"),"on" if car.get("assist") else "off"],14,MINT)
	text(Vector2(954,249),"Impact   %s   %s"%[car.impact_text(),car.impact_zone],14,SUB)

func book() -> void:
	pass

func _draw() -> void:
	if not is_instance_valid(car): return
	if hud_mask: return
	if pause_card:
		book()
		return
	if not quiet:
		top()
		if seated:draw_set_transform(Vector2(4,193),0,Vector2(.72,.72))
		local_map()
		if seated:draw_set_transform(Vector2(349,194),0,Vector2(.72,.72))
		meter()
		if seated:draw_set_transform(Vector2.ZERO)
	if diagnostic: debug_draw()

func radar_line(out:PackedVector2Array,a:Vector2,b:Vector2,r:=83.) -> void:
	# Intersection with the dial, including lines whose endpoints both
	# lie beyond the bezel. Coordinates here are relative to the car.
	var ab:=b-a
	var size:=ab.length_squared()
	if size<.005:return
	var mid:=-ab.dot(a)/size
	var min2:=(a+ab*mid).length_squared()
	if min2>r*r:return
	var half:=sqrt(maxf(0.,(r*r-min2)/size))
	var start:=maxf(0.,mid-half)
	var end:=minf(1.,mid+half)
	if start<end:
		out.append(MAP_C+a+ab*start)
		out.append(MAP_C+a+ab*end)

func city_map(c:Vector2) -> void:
	var net=track.streets
	var p:=car.global_position
	var origin:=Vector2(p.x,p.z)
	var reach:=205./mini_zoom
	if map_centre.distance_squared_to(origin)>29.*29. or mini_zoom!=map_scale:
		map_centre=origin
		map_scale=mini_zoom
		map_roads.clear()
		for i:int in net.candidates(origin,reach+35.):
			var other:int=net.opposite(i)
			if other>=0 and other<i:continue
			var shape:Vector3=net.projection(i,p,false)
			if shape.x>(reach+36.)*(reach+36.):continue
			var points:PackedVector3Array=net.line(i)
			var path2:=PackedVector2Array()
			for point in points:path2.append(Vector2(point.x,point.z))
			map_roads.append({"line":path2,"edge":i,"way":net.way(i),"primary":net.rank_of(i)>=9,"allowed":net.permits(i)})
	var axis:=Vector2(car.global_basis.z.x,car.global_basis.z.z).normalized()
	var transform2:=Transform2D(Vector2(axis.y,axis.x),Vector2(-axis.x,axis.y),Vector2.ZERO)
	var factor:=.43*mini_zoom
	if p.x<495. and p.x> -1080. and p.z> -3170. and p.z<349. and track.at(s).distance_to(p)<reach+22.:
		var edge:=mini_point(track.at(s,-12.9))
		var tangent:=(mini_point(track.at(s+8,-12.9))-edge).normalized()
		var across:=Vector2(tangent.y,-tangent.x)
		var water:=PackedVector2Array()
		for i in range(64):
			var v:=c+Vector2.from_angle(TAU*i/64.)*87
			if (v-edge).dot(across)>0:water.append(v)
		if water.size()>=3:draw_colored_polygon(water,Color("#245468"))
	var batches:=[PackedVector2Array(),PackedVector2Array(),PackedVector2Array(),PackedVector2Array()]
	var current:int=net.way(net.last_edge) if net.last_edge>=0 else -1
	var signals:=PackedVector2Array()
	for item in map_roads:
		var cls:=0
		if int(item.allowed)&net.mode:
			cls=3 if current==int(item.way) else (2 if item.primary else 1)
		var list:PackedVector2Array=batches[cls]
		var pts:PackedVector2Array=item.line
		var prior:=transform2*(pts[0]-origin)*factor
		for j in range(1,pts.size()):
			var q:=transform2*(pts[j]-origin)*factor
			radar_line(list,prior,q)
			prior=q
		if prior.length()<78. and net.flags(item.edge)&net.SIGNAL:
			signals.append(c+prior)
	for i in range(4):
		if not batches[i].is_empty():
			draw_multiline(batches[i],[Color("#953e45"),Color("#637281"),Color("#94a3ab"),SUN][i],[1.4,2.1,3.3,3.7][i],true)
	for pt in signals:
		draw_circle(pt,2.3,INK,true,-1,true)
		draw_circle(pt,1.48,BRIGHT,true,-1,true)
	for actor in traffic_icons:
		var point:=mini_point(actor)
		if point.distance_to(c)<81.:draw_circle(point,2.13,BRIGHT,true,-1,true)
	if gps_path.size()>1:
		var route:=PackedVector2Array()
		var a:=mini_point(gps_path[0])-c
		for j in range(1,gps_path.size()):
			var b:=mini_point(gps_path[j])-c
			radar_line(route,a,b)
			a=b
		if route.size():draw_multiline(route,MINT,3.37,true)
