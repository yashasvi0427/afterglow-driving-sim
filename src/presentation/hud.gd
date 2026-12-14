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
	draw_arc(c,82,1.984*PI,2.204*PI,36,SALMON,5,true)
	var amount := clampf(car.rpm/7500.0,.006,1.0)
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
	if car.handbrake>0.1:
		text(c+Vector2(0,-112),"PARKING BRAKE",15,SALMON,0,1)
	elif car.abs_active:
		text(c+Vector2(0,-112),"ABS",15,SUN,0,1)

func mini_point(pos:Vector3) -> Vector2:
	var v := pos-car.global_position
	var z := car.global_basis.z.slide(Vector3.UP).normalized()
	var x := Vector3.UP.cross(z)
	return MAP_C + Vector2(v.dot(x),v.dot(z))*(.72 if track.mountain else .43)

func path(points: PackedVector2Array,shade: Color,width: float) -> void:
	if points.size()>1: draw_polyline(points,shade,width,true)

func local_map() -> void:
	var c := MAP_C
	var radius := 85.0
	draw_circle(c,93,Color(.02,.031,.057,.45),true,-1,true)
	draw_circle(c,89,Color(.055,.10,.13,.92),true,-1,true)
	var range_m := 145.0 if track.mountain else 226.0
	var lo := track.index_at(s-range_m)
	var hi := track.index_at(s+range_m)
	# Draw narrow strips of clipped coastline. The marker follows the actual rigid body.
	var seaward := Color("#245468")
	var road := Color("#77818b")
	var centreline := PackedVector2Array()
	var return_line := PackedVector2Array()
	if not track.mountain:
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

func top() -> void:
	box(Rect2(28,26,248,64),Color(.025,.046,.079,.76),12.0)
	emblem(Vector2(62,61))
	draw_line(Vector2(94,39),Vector2(94,77),Color(1,1,1,.24),1.)
	text(Vector2(110,50),track.city,12,SUN,0,0,false)
	text(Vector2(109,76),track.route_name,24,BRIGHT,0,0,false)
	var label := track.place_name(s).to_upper()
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
	if temporary>0:
		var w := fonts[0].get_string_size(message,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x+40.
		box(Rect2(640-w*.5,601,w,42),PANEL,11)
		text(Vector2(640,628),message,18,BRIGHT,0,1,false)
	if run_age<12 and mode=="FREE DRIVE":
		box(Rect2(346,654,588,39),PANEL,10)
		text(Vector2(640,679),"W A S D    Drive       SPACE    Handbrake       C    Camera       ESC    Roadbook",16,BRIGHT,0,1,false)

func debug_draw() -> void:
	box(Rect2(935,25,318,244),PANEL,11)
	text(Vector2(954,55),"VEHICLE  /  120 HZ",15,SUN)
	var live:="Drive log" if filming else "%.1f fps"%Engine.get_frames_per_second()
	text(Vector2(954,82),"%.1f km/h     %4d rpm     %s"%[car.speed*3.6,car.rpm,live],16)
	text(Vector2(954,107),"Station %d m    %+.1f m     %.2f g"%[s,lateral,car.forward_accel/9.81],15,SUB)
	for i in range(4):
		var wheel := car.wheels[i]
		var y := 140+i*25
		text(Vector2(954,y),["FL","FR","RL","RR"][i],14,BRIGHT)
		draw_line(Vector2(986,y-5),Vector2(1071,y-5),Color(.7,.73,.8,.3),6)
		draw_line(Vector2(986,y-5),Vector2(986+85*wheel.compression/wheel.max_travel,y-5),MINT if wheel.touching else SALMON,6)
		text(Vector2(1082,y),"%3d mm    %4d N"%[wheel.compression*1000,wheel.load],14,BRIGHT)
	text(Vector2(954,249),"Impact   %d N·s   %s"%[car.impact_peak,car.impact_zone],14,SUB)

func book() -> void:
	draw_rect(Rect2(0,0,1280,720),Color(.021,.035,.06,.57))
	box(Rect2(185,75,910,570),Color(.034,.055,.086,.966),20)
	emblem(Vector2(249,139))
	text(Vector2(293,151),"AFTERGLOW",39,BRIGHT,1)
	text(Vector2(1042,143),"MILESTONE  01     /     PAUSED",15,SUN,0,2)
	draw_line(Vector2(235,181),Vector2(1044,181),Color(1,1,1,.15),1)
	text(Vector2(236,221),"DRIVING",15,SUN)
	text(Vector2(670,221),"ROADBOOK",15,SUN)
	var controls := [["W   S","Accelerate  /  brake, hold to reverse"],["A   D","Steer, or use the arrow keys"],["SPACE","Handbrake"],["C   Q","Cycle camera  /  look back"],["DRAG","Orbit  ·  scroll to zoom"],["R   T","Recover on road  /  turn around"],["H   F3","Hide HUD  /  inspect suspension"],["F   B","Full screen  /  15 s frame test"],["M   P","Sound %s  /  %s"%["off" if muted else "on","economy" if economy else "quality"]]]
	var roads := [["1","Nariman Point  ·  free drive"],["2","Soona Mahal  ·  Churchgate"],["3","Jibhi to Shoja  ·  hill road"],["4","Two-car impact  ·  repeatable"],["5","60 km/h brake test"],["6","Kerb crossing  ·  left wheels"],["7","Pickup practice  ·  Soona Mahal"],["V   G","Grip %s  /  location study"%["wet" if wet else "dry"]],["ESC","Return to the road"]]
	for i in range(controls.size()):
		for pair in [[236,controls[i]],[670,roads[i]]]:
			var x:float=pair[0]
			var y:=254+i*31
			box(Rect2(x,y-19,67,26),Color("#273648"),5)
			text(Vector2(x+33,y),pair[1][0],14,MINT,0,1,false)
			text(Vector2(x+83,y),pair[1][1],17,BRIGHT,0,0,false)
	draw_line(Vector2(235,528),Vector2(1044,528),Color(1,1,1,.15),1)
	text(Vector2(235,558),"Closed driving sections. Road widths, elevations, buildings and turnaround areas are interpreted.",15,SUB)
	text(Vector2(235,584),"© OpenStreetMap contributors   ·   ODbL 1.0   ·   openstreetmap.org/copyright",14,SUB)
	text(Vector2(235,608),"Terrain from Copernicus DEM GLO-30   ·   Barlow and Noto Sans Devanagari   ·   See data credits with the game.",13,SUB)

func _draw() -> void:
	if not is_instance_valid(car): return
	if hud_mask: return
	if pause_card:
		book()
		return
	if not quiet:
		top()
		local_map()
		meter()
	if diagnostic: debug_draw()
