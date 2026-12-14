extends Control
## A single focus list drives every input method. Hit zones use the same
## coordinates as the artwork in a 1280 × 720 design space.
const Type=preload("res://src/presentation/type.gd")
const PAPER:=Color("#fff6e7")
const GOLD:=Color("#ffbf70")
const CORAL:=Color("#ff7955")
const INK:=Color("#101924")
const MINT:=Color("#83e1cd")
const VEIL:=Color(.026,.054,.083,.94)
const SUB:=Color("#c5ced0")
const HAIR:=Color(1.,.968,.898,.24)
var app
var actions:Array=[]
var index:=0
var hits:Array=[]
var hot:=""
var held:=false
var elapsed:=0.
var age:=0.
var pad:=false
var pitch_axis:=0.
var spin_axis:=0.
var previous_axis:=Vector2.ZERO
var repeat:=.0
var pointer:=Vector2.ZERO
var fonts:Array[Font]=[]

func build(parent) -> void:
	app=parent
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	process_mode=PROCESS_MODE_ALWAYS
	fonts=[Type.face(),Type.face(1)]
	name="Afterglow UI"

func page(keys:Array,start:String="") -> void:
	actions=keys.duplicate()
	index=maxi(0,actions.find(start))
	age=0.
	hits.clear()
	held=false
	hot=""
	spin_axis=0.
	pitch_axis=0.
	previous_axis=Vector2.ZERO
	queue_redraw()

func focus() -> String:
	return "" if actions.is_empty() else str(actions[index])

func advance(step:int) -> void:
	if not actions.is_empty(): index=posmod(index+step,actions.size())

func pick(token:String) -> void:
	if actions.has(token):index=actions.find(token)

func under(p:Vector2) -> String:
	for i in range(hits.size()-1,-1,-1):
		if hits[i][0].has_point(p):return hits[i][1]
	return ""

func handle(event:InputEvent) -> bool:
	var name_now:String=app.page
	if name_now=="drive" or name_now=="descent":return false
	if event is InputEventMouse:
		pad=false
		pointer=event.position
		var token:=under(pointer)
		if event is InputEventMouseMotion:
			if name_now=="studio" and held:
				app.studio.turn(-event.relative.x*.009,event.relative.y*.005)
				return true
			hot=token
			pick(token)
			Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if token!="" else Input.CURSOR_ARROW)
		if event is InputEventMouseButton:
			if not event.pressed:
				held=false
				return true
			if event.button_index==MOUSE_BUTTON_RIGHT: app.back()
			elif event.button_index==MOUSE_BUTTON_LEFT:
				if token!="":
					pick(token)
					app.action(token)
				elif name_now=="studio":held=true
			elif event.button_index in [MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_UP]:
				var amount:=1 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1
				if name_now=="studio":app.studio.closer(amount*.066)
				else:advance(amount)
		return true
	var code:=0
	if event is InputEventKey and event.pressed:
		pad=false
		code=event.keycode if event.keycode!=0 else event.physical_keycode
		if event.echo and code not in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN,KEY_MINUS,KEY_EQUAL,KEY_A,KEY_D]:return true
	elif event is InputEventJoypadButton and event.pressed:
		pad=true
		code={JOY_BUTTON_A:KEY_ENTER,JOY_BUTTON_B:KEY_ESCAPE,JOY_BUTTON_START:KEY_ENTER,
			JOY_BUTTON_X:KEY_L,JOY_BUTTON_Y:KEY_R,JOY_BUTTON_DPAD_UP:KEY_UP,JOY_BUTTON_DPAD_DOWN:KEY_DOWN,
			JOY_BUTTON_DPAD_LEFT:KEY_LEFT,JOY_BUTTON_DPAD_RIGHT:KEY_RIGHT,JOY_BUTTON_LEFT_SHOULDER:KEY_BRACKETLEFT,JOY_BUTTON_RIGHT_SHOULDER:KEY_BRACKETRIGHT}.get(event.button_index,0)
	elif event is InputEventJoypadMotion:
		var v:float=event.axis_value if absf(event.axis_value)>.18 else 0.
		if v!=0.:pad=true
		match event.axis:
			JOY_AXIS_RIGHT_X:spin_axis=v
			JOY_AXIS_RIGHT_Y:pitch_axis=v
			JOY_AXIS_LEFT_Y:
				if absf(v)>.55 and absf(previous_axis.y)<.55: advance(1 if v>0 else -1)
				previous_axis.y=v
			JOY_AXIS_LEFT_X:
				if absf(v)>.55 and absf(previous_axis.x)<.55:app.adjust(focus(),1 if v>0 else -1)
				previous_axis.x=v
		return true
	if code==0:return true
	match code:
		KEY_ENTER,KEY_KP_ENTER,KEY_SPACE:app.action(focus())
		KEY_TAB,KEY_DOWN:advance(1)
		KEY_UP:advance(-1)
		KEY_LEFT,KEY_RIGHT:app.adjust(focus(),1 if code==KEY_RIGHT else -1)
		KEY_ESCAPE,KEY_BACKSPACE:app.back()
		KEY_F:app.fullscreen()
		KEY_M:app.action("sound")
		_:
			if name_now=="studio":
				match code:
					KEY_BRACKETLEFT:app.adjust("model",-1)
					KEY_BRACKETRIGHT:app.adjust("model",1)
					KEY_A,KEY_D:app.studio.turn(.09 if code==KEY_A else -.09,0.)
					KEY_EQUAL,KEY_PLUS:app.studio.closer(-.06)
					KEY_MINUS:app.studio.closer(.06)
					KEY_R:app.action("rev")
					KEY_L:app.action("lamp")
					KEY_Z:app.studio.home()
					KEY_X:app.action("compare")
					KEY_U:if app.fleet.filter_kind=="bike":app.action("rider")
					KEY_P:app.adjust("colour",1)
	return true

func _process(dt:float) -> void:
	if not app:return
	age+=dt
	elapsed+=dt
	if app.page=="studio":
		if absf(spin_axis)+absf(pitch_axis)>.01:app.studio.turn(-spin_axis*dt*2.6,pitch_axis*dt*1.4)
		if pad and app.driver.joystick>=0:
			var z:=Input.get_joy_axis(app.driver.joystick,JOY_AXIS_TRIGGER_LEFT)-Input.get_joy_axis(app.driver.joystick,JOY_AXIS_TRIGGER_RIGHT)
			if absf(z)>.14:app.studio.closer(z*dt)
	if app.page!="drive":queue_redraw()

func t(x:float,y:float,value:String,px:int=17,c:Color=PAPER,display:=false,align:=0,span:=0.) -> void:
	var f:=fonts[1 if display else 0]
	if span>0:
		while px>10 and f.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>span:px-=1
	if align!=0:x-=f.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x*(.5 if align==1 else 1.)
	draw_string(f,Vector2(roundf(x),roundf(y)),value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,c)

func fill(x:float,y:float,w:float,h:float,c:Color) -> void:
	draw_rect(Rect2(x,y,w,h),c)

func rule(x:float,y:float,w:float,c:=HAIR) -> void:
	draw_line(Vector2(x,y),Vector2(x+w,y),c,1.)

func shade(x:float,y:float,w:float,h:float,a:Color,b:Color,vertical:=false) -> void:
	var p:=PackedVector2Array([Vector2(x,y),Vector2(x+w,y),Vector2(x+w,y+h),Vector2(x,y+h)])
	draw_polygon(p,PackedColorArray([a,a if vertical else b,b,b if vertical else a]))

func target(key:String,x:float,y:float,w:float,h:float) -> void:
	hits.append([Rect2(x,y,w,h),key])

func arrow(x:float,y:float,c:Color,side:=1.,r:=8.) -> void:
	var p:=Vector2(x,y)
	draw_polyline(PackedVector2Array([p+Vector2(-.5*side,-1)*r,p+Vector2(.5*side,0)*r,p+Vector2(-.5*side,1)*r]),c,2.,true)

func mark(x:float,y:float,s:float=1.) -> void:
	for i in range(8):
		var dy:=i*2.94
		var half:=sqrt(22.4*22.4-dy*dy)
		draw_line(Vector2(x-half*s,y-dy*s),Vector2(x+half*s,y-dy*s),CORAL.lerp(GOLD,i/7.),2.2*s,true)
	for i in range(4):
		var w:=(20.-i*4.23)*s
		draw_line(Vector2(x-w,y+(4+i*4)*s),Vector2(x+w,y+(4+i*4)*s),Color(1,.85,.59,.94-.175*i),1.96*s,true)

func mini_logo() -> void:
	mark(72,54,.72)
	t(99,64,"AFTERGLOW",29,PAPER,true)

func primary(key:String,x:float,y:float,w:float,word:String) -> void:
	var on:=key==focus() or key==hot
	var dark:=Color("#19222a")
	fill(x,y,w,53,PAPER if on else GOLD)
	draw_line(Vector2(x,y),Vector2(x,y+53),CORAL,4)
	t(x+22,y+34,word,21,dark)
	draw_line(Vector2(x+w-51,y+26.5),Vector2(x+w-23,y+26.5),dark,2)
	arrow(x+w-27,y+26.5,dark,1.,8.)
	target(key,x,y,w,53)

func back_btn() -> void:
	var col:=GOLD if hot=="back" else PAPER
	arrow(1119,53,col,-1.,6.)
	t(1137,59,"Back",18,col)
	fill(1193,41,43,25,Color(1,1,1,.14))
	t(1215,59,"B" if pad else "ESC",12,col,false,1)
	target("back",1106,29,136,50)

func rail(title:String,caption:String,wide:=505.) -> void:
	shade(0,0,1280,118,Color(.02,.034,.07,.78),Color(.02,.03,.07,0.),true)
	shade(0,575,1280,145,Color(.02,.034,.06,0.),Color(.015,.03,.045,.79),true)
	fill(0,0,wide-128,720,Color(.026,.055,.081,.92))
	shade(wide-128,0,225,720,Color(.026,.055,.081,.92),Color(.026,.055,.081,0.))
	mini_logo()
	back_btn()
	t(56,128,caption,13,GOLD)
	t(53,192,title,65,PAPER,true,0,387.)

func item(key:String,name_word:String,y:float,value:String="",width:float=329.,h:=53.) -> void:
	var on:=focus()==key
	if on:
		shade(55,y,width,h,Color(.995,.72,.445,.156),Color(.995,.72,.445,.025))
		fill(55,y,3,h,GOLD)
	else:rule(56,y,width,Color(1.,1.,1.,.112))
	t(73,y+h*.5+7,name_word,19,GOLD if on else PAPER)
	if value!="":
		t(55+width-34,y+h*.5+6,value,16,MINT if on else SUB,false,2,width*.52)
		arrow(55+width-14,y+h*.5,PAPER,1.,4.)
	elif on:arrow(55+width-15,y+h*.5,GOLD,1.,6.)
	target(key,55,y,width,h)

func titles() -> void:
	shade(0,0,579,720,Color(.02,.052,.087,.934),Color(.023,.05,.08,.0))
	shade(0,417,1280,303,Color(.015,.025,.05,0.),Color(.011,.028,.042,.77),true)
	shade(0,0,1280,115,Color(.04,.035,.052,.37),Color(.01,.024,.03,0.),true)
	mark(85,77,1.25)
	t(137,75,"M U M B A I    /    I N D I A",14,PAPER)
	t(137,96,"MARINE DRIVE",12,GOLD)
	t(50,236,"AFTERGLOW",117,PAPER,true)
	rule(58,256,59,GOLD)
	t(130,262,"T H E   C I T Y   A T   D U S K",13,PAPER)
	var words:=["Start","Settings","Garage","Exit"]
	for i in range(4):
		var key:String=["start","settings","garage","quit"][i]
		var y:=340.+61.*i
		var selected:=focus()==key
		if selected:
			fill(58,y,3,51,GOLD)
			shade(61,y,282,51,Color(.94,.66,.4,.20),Color(.94,.66,.4,0.))
			draw_line(Vector2(271,y+26),Vector2(295,y+26),GOLD,2.,true)
			arrow(291,y+26,GOLD,1.,7.)
		t(83,y+35,words[i],30 if selected else 24,GOLD if selected else PAPER)
		target(key,57,y,290,56)
	t(58,665,"D-pad    Navigate       A    Select" if pad else "↑  ↓    Navigate        ENTER    Select",15,PAPER)
	t(58,693,"© OpenStreetMap contributors",12,SUB)
	t(1226,665,app.fleet.selected().name,24,PAPER,true,2)
	t(1226,690,"S O U T H   M U M B A I",12,GOLD,false,2)

func chip(key:String,x:float,y:float,w:float,word:String,on:=false) -> void:
	var sel:=focus()==key or hot==key
	fill(x,y,w,40,(GOLD if sel else (Color(.16,.32,.34,.91) if on else Color(.1,.13,.183,.91))))
	if not sel:draw_rect(Rect2(x,y,w,40),MINT if on else HAIR,false,1)
	t(x+w*.5,y+26,word,16,INK if sel else (MINT if on else PAPER),false,1,w-14.)
	target(key,x,y,w,40)

func stamp(x:float,y:float,header:String,body:String,w:=108.) -> void:
	t(x,y,header,13,SUB)
	t(x,y+35,body,32,PAPER,true,0,w)

func categories() -> void:
	rail("Choose a ride","FREE DRIVE      /      GARAGE",546.)
	var bikes:int=app.fleet.entries("bike").size()
	var cars:int=app.fleet.entries("car").size()
	for i in range(2):
		var kind:="bike" if i==1 else "car"
		var selected:=focus()==kind
		var y:=265.+139.*i
		if selected:
			shade(56,y,361,113,Color(.99,.77,.4,.18),Color(.99,.77,.4,.03))
			fill(56,y,3,113,GOLD)
			arrow(381,y+56,GOLD,1.,10.)
		else:rule(56,y,354)
		t(79,y+52,"Motorcycles" if i==1 else "Cars",42,GOLD if selected else PAPER,true)
		t(80,y+86,"%02d models   ·   125 to 900 cc"%bikes if i==1 else "%02d models   ·   Classic to V8"%cars,16,SUB)
		target(kind,55,y,361,119)
	t(56,663,"D-pad    Browse       A    Select" if pad else "↑  ↓    Browse        Enter    Select",15,PAPER)
	t(1226,642,app.fleet.selected().name,41,PAPER,true,2)
	t(1226,675,"C U R R E N T   R I D E",13,GOLD,false,2)

func showroom() -> void:
	var spec:Dictionary=app.fleet.selected()
	var many:bool=app.fleet.entries(spec.kind).size()>1
	var category:String="MOTORCYCLES" if spec.kind=="bike" else "CARS"
	rail(spec.name,"GARAGE     /     "+category+"      ·      "+spec.shape.to_upper(),513.)
	t(56,221,spec.engine+"     ·     "+spec.series,17,SUB,false,0,339)
	rule(56,242,340)
	stamp(56,273,"POWER","%d hp"%spec.hp)
	stamp(178,273,"TORQUE","%d Nm"%spec.nm)
	stamp(299,273,"WITH RIDER" if spec.kind=="bike" else "MASS","%d kg"%spec.kg,104)
	stamp(56,345,"0 – 100 KM/H","%.1f s"%spec.sprint)
	stamp(178,345,"TOP SPEED","%d km/h"%spec.vmax,115)
	stamp(313,345,"DRIVE",spec.layout,82)
	t(56,414,spec.gearbox+"    ·    "+("Runway test" if spec.has("validation") else "Design estimate"),15,SUB,false,0,346)
	rule(56,435,341)
	var active:int=app.fleet.swatch()
	t(56,466,"BODY COLOUR",13,GOLD if focus()=="colour" else SUB)
	t(395,466,spec.colours[active][0],17,PAPER,false,2)
	for i in range(spec.colours.size()):
		var centre:=Vector2(79+i*58,503)
		var key:="paint:%d"%i
		draw_circle(centre,16.5,Color(spec.colours[i][1]),true,-1,true)
		draw_circle(centre,17,Color(1.,1.,1.,.25),false,1.,true)
		if i==active or hot==key:
			draw_circle(centre,21,GOLD if focus()=="colour" or hot==key else PAPER,false,2.5 if i==active else 1.,true)
		target(key,centre.x-25,centre.y-24,50,48)
	chip("lamp",56,547,163,"Headlights  ·  "+("On" if app.headlights else "Off"),app.headlights)
	chip("rev",230,547,166,"Rev engine",app.rev_time>0.)
	primary("select",56,615,340,"Select vehicle")
	if many:
		var n:int=app.fleet.entries(spec.kind).find(app.fleet.index)
		var max_n:int=app.fleet.entries(spec.kind).size()
		var col:=GOLD if focus()=="model" else PAPER
		fill(693,37,283,40,Color(.02,.042,.078,.81))
		t(834,64,"%02d    /    %02d"%[n+1,max_n],19,col,false,1)
		for d in [-1,1]:
			var tag:="prev" if d<0 else "next"
			var x:float=834.+d*110.
			arrow(x,57,GOLD if hot==tag else col,float(d),8.)
			target(tag,x-33,28,66,57)
		chip("compare",1045,612,174,"Compare specs")
	t(495,661,"Right stick    Orbit      Triggers    Zoom      LB / RB    Model" if pad else "Drag    Orbit      Scroll    Zoom      Z    Recenter"+("      [  ]    Model" if many else ""),16,PAPER)
	t(495,690,"X    Lamps      Y    Rev      A    Select" if pad else "L    Lamps      R    Rev      P    Paint      Enter    Select",14,SUB)
	if spec.kind=="bike":
		chip("rider",1045,665,174,("Rider" if pad else "U   Rider")+"  ·  "+("On" if app.display_rider else "Off"),app.display_rider)
	if app.rev_time>0.:
		var level:float=app.player.rpm/app.player.spec.redline
		fill(952,572,262,3,HAIR)
		fill(952,572,262*level,3,GOLD)
		t(1214,562,"%d RPM"%roundi(app.player.rpm),19,GOLD,false,2)

func compare() -> void:
	fill(0,0,1280,720,Color(.018,.042,.070,.975))
	mini_logo()
	back_btn()
	t(54,155,"Side by side",62,PAPER,true)
	t(1220,151,"0 – 100 and top speed measured on a simulated level runway",16,SUB,false,2)
	var fields:=["Body style","Power","Torque","Mass","Drivetrain","0 – 100 km/h","Maximum speed","Transmission","Ground clearance"]
	for j in range(fields.size()):
		t(56,287+j*39,fields[j],17,SUB)
		rule(56,300+j*39,1165)
	var all:Array=app.fleet.entries(app.fleet.filter_kind)
	var w:=952./all.size()
	for i in range(all.size()):
		var entry:Dictionary=app.fleet.records[all[i]]
		var x:=265.+w*i
		var key:="compare:%d"%all[i]
		var selected:=focus()==key
		if selected:
			fill(x-13,190,w-12,461,Color(.99,.79,.51,.08))
			fill(x-13,190,w-12,3,GOLD)
		t(x,234,entry.name,32,GOLD if selected else PAPER,true,0,w-24)
		var vals:=[entry.shape,"%d hp"%entry.hp,"%d Nm"%entry.nm,"%d kg"%entry.kg,entry.layout,"%.1f s"%entry.sprint,"%d km/h"%entry.vmax,entry.gearbox,"%d mm"%entry.clearance]
		for j in range(vals.size()):t(x,287+j*39,vals[j],16 if all.size()>5 else 18,PAPER,false,0,w-18)
		target(key,x-13,189,w-12,469)
	t(56,690,"←  →    Choose a vehicle        Enter    Inspect in garage",16,GOLD)
	if app.fleet.filter_kind=="bike":t(1220,690,"Mass includes a 72 kg rider",15,SUB,false,2)

func cities() -> void:
	rail("Mumbai","FREE DRIVE      /      INDIA")
	t(56,225,"M A H A R A S H T R A",14,SUB)
	rule(56,250,322)
	t(56,306,app.fleet.selected().name,35,PAPER,true)
	t(56,338,"Drive the waterfront at your own pace.",17,SUB,false,0,320)
	item("light","Lighting",375,"Day" if app.day else "Sunset")
	item("wet","Road surface",431,"Wet" if app.hud.wet else "Dry")
	primary("city",56,595,327,"Choose a start")
	t(56,692,"Map data © OpenStreetMap contributors",13,SUB)
	t(1224,636,"Marine Drive",49,PAPER,true,2)
	t(1224,665,"B A C K   B A Y",14,GOLD,false,2)

func starts() -> void:
	rail("Marine Drive","STARTING LOCATION      /      MUMBAI")
	t(56,225,"Select a point on the coastal section.",17,SUB)
	for i in range(app.locations.size()):
		var row:Array=app.locations[i]
		var key:="point:%d"%i
		item(key,row[0],266+i*55,"Selected" if app.launch_index==i else " ",333.,51.)
	item("direction","Direction",496,"Southbound" if app.launch_back else "Northbound",333.,52.)
	primary("begin",56,592,333,"Start here")
	t(1222,635,app.locations[app.launch_index][0],48,PAPER,true,2)
	t(1222,666,app.fleet.selected().name,19,SUB,false,2)
	t(56,692,"Map data © OpenStreetMap contributors",13,SUB)

func preferences() -> void:
	rail("Settings","AFTERGLOW     /     PREFERENCES",628.)
	var i:=0
	for key in actions:
		var part:Array=app.setting(key)
		item(key,part[0],216+i*44,part[1],449.,42.)
		i+=1
	t(56,693,"←  →    Adjust        Esc    Return",15,SUB)

func controls() -> void:
	fill(0,0,1280,720,Color(.018,.042,.070,.967))
	mini_logo()
	back_btn()
	t(55,161,"Behind the wheel",59,PAPER,true)
	var keys:=[
		["Accelerate","W  /  ↑","RT"],["Brake, hold to reverse","S  /  ↓","LT"],["Steer","A   D  /  ←  →","Left stick"],["Handbrake / rear pedal","Space","A"],
		["Cycle camera","C","X"],["Look behind","Hold Q","Hold RB"],["Orbit, zoom","Drag, scroll","Right stick"],
		["Reset vehicle","R","Y"],["Turn around","T","B"],["Hide instruments","H","D-pad down"],["Light switch","L","D-pad right"],
		["Change grip","V","Settings"],["Graphics preset","P","Settings"],["Pause, garage, location","Esc","Menu"]]
	for i in range(keys.size()):
		var x:=56.+604.*floori(i/7.)
		var y:=250.+(i%7)*48.
		if i%7==0:
			t(x,211,"ACTION",14,GOLD)
			t(x+257,211,"KEYBOARD",14,GOLD)
			t(x+412,211,"CONTROLLER",14,GOLD)
		t(x,y,keys[i][0],18,PAPER)
		t(x+257,y,keys[i][1],17,SUB)
		t(x+412,y,keys[i][2],17,MINT)
		rule(x,y+13,555.)
	t(56,578,"Bike front brake     Shift  /  LB         Combined brakes     S  /  LT         Bike assists     Settings",16,GOLD)
	t(56,609,"Driver tests     4    Contact      5    Braking      6    Kerb      7    Stop practice      B    Frame sample      F3    Telemetry",17,SUB)
	chip("back",55,642,156,"Return")
	t(1225,671,"© OpenStreetMap contributors    /    ODbL 1.0",14,SUB,false,2)

func halted() -> void:
	rail("Paused","FREE DRIVE      /      "+app.course.route_name.to_upper())
	var words:=["Resume","Garage","Change location","Settings","Controls","Title screen","Exit"]
	for i in range(actions.size()):item(actions[i],words[i],239+i*55)
	t(55,690,"Esc    Resume",15,SUB)

func _draw() -> void:
	if not app:return
	hits.clear()
	match app.page:
		"title":titles()
		"kind":categories()
		"studio":showroom()
		"city":cities()
		"locations":starts()
		"settings":preferences()
		"controls":controls()
		"pause":halted()
		"compare":compare()
		"descent":
			var u:float=app.progress()
			if u<.29:fill(0,0,1280,720,Color(.023,.047,.079,1.-smoothstep(.02,.29,u)))
			var opacity:=1.-smoothstep(.67,.96,u)
			shade(0,535,1280,185,Color(.029,.05,.071,0),Color(.02,.04,.07,.87*opacity),true)
			t(58,626,app.location_title(),47,Color(PAPER,opacity),true)
			t(60,657,"M U M B A I     /     I N D I A",14,Color(GOLD,opacity))
