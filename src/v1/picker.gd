extends RefCounted
## Start map, also available as a pause overlay. Panning never changes the
## previewed launch pose. A new pin always requires an explicit confirmation.
const Chart=preload("res://src/v1/chart.gd")
const Guard=preload("res://src/v1/spawn_guard.gd")
const Type=preload("res://src/presentation/type.gd")
const MID:=Vector2(844,339)
const SHEET:=Rect2(405,0,875,720)
const Z_MIN:=.0078
const Z_MAX:=6.25
const INK:=Color("#0c1722")
const DARK:=Color("#172735")
const PAPER:=Color("#fff6e7")
const GOLD:=Color("#ffbf70")
const CORAL:=Color("#ff7955")
const SUB:=Color("#bfccd1")
const MINT:=Color("#83e1cd")
const DIM:=Color("#8ca2ad")
const EDGE:=Color(.872,.91,.905,.238)
const ROWS:=6
var game
var chart:=Chart.new()
var guard:=Guard.new()
var dests:Array[Dictionary]=[]
var num_sites:=0
var open_sites:=0
var names_done:=0
var roads_cache:Array[Dictionary]=[]
var word_mode:=0
var matches:Array[int]=[]
var current:Dictionary={}
var selected:=-1
var map_only:=-1
var start_name:=""
var previous:=Vector2.ZERO
var pointer:=Vector2.ZERO
var press:=Vector2.ZERO
var dragging:=false
var panned:=false
var live:=false
var reset_pending:=false
var changed:=false
var searching:=false
var text_query:=""
var status:=""
var modal_time:=0.
var scroll:=0
var centre:=Vector2.ZERO
var zoom:=.164
var last_position:=Vector2.ZERO
var focus_key:=""
var joy:=Vector2.ZERO
var joy_zoom:=.0
var held_keys:Dictionary={}
var last_frame:=-1
var pick_at:=Vector2.ZERO
var draw_guides:=true
var frame:SubViewport
var eye:Camera3D
var photo_dirty:=0
var chart_dirty:=true
var base:Control
var font:Font
var scale_label:=""
var button_label:="Start Here"

func setup(session) -> void:
	game=session
	guard.setup(session)
	font=Type.face()
	base=Control.new()
	base.name="Map underlay"
	base.mouse_filter=Control.MOUSE_FILTER_IGNORE
	base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	base.visible=false
	game.ui.add_child(base)
	game.ui.move_child(base,0)
	base.draw.connect(underlay)
	if DisplayServer.get_name()!="headless":
		frame=SubViewport.new()
		frame.name="Start preview"
		frame.size=Vector2i(440,244)
		frame.render_target_update_mode=SubViewport.UPDATE_DISABLED
		frame.world_3d=game.get_viewport().world_3d
		frame.positional_shadow_atlas_size=0
		game.add_child(frame)
		eye=Camera3D.new()
		eye.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
		eye.current=true
		eye.near=.064
		eye.far=1080.
		frame.add_child(eye)

func underlay() -> void:
	if not chart.loaded or not base.visible:return
	chart.background(base,SHEET,origin(),zoom)
	chart.corridor(base,origin(),zoom,GOLD)

func origin() -> Vector2:
	return MID-centre*zoom

func point(p:Vector2) -> Vector2:
	return MID+(p-centre)*zoom

func world(p:Vector2) -> Vector2:
	return centre+(p-MID)/zoom

func invalidate() -> void:
	base.queue_redraw()
	game.shell.queue_redraw()

func center_limit() -> void:
	centre=centre.clamp(chart.ground_bounds.position,chart.ground_bounds.end)
	invalidate()

func zoom_at(amount:float,screen:=MID) -> void:
	var saved:=world(screen)
	zoom=clampf(zoom*pow(1.38,amount),Z_MIN,Z_MAX)
	centre+=saved-world(screen)
	center_limit()

func catalogue() -> void:
	dests.clear()
	for i in range(game.locations.size()):
		var row:Array=game.locations[i]
		var mat:Transform3D=game.course.spawn(row[1])
		var title:String=row[0]
		var keywords:="marine drive coast beach south"
		for k in chart.places:
			if k.label==title:keywords+=" "+k.aliases
		dests.append({"title":title,"keywords":keywords,"zone":"Coast","id":i,"pos":Guard.xz(mat.origin),"open":true})
	for site in chart.places:
		if dests.any(func(d):return d.title==site.label):continue
		var playable:=false
		if chart.network:
			playable=site.zone=="South" or chart.network.meta.region=="mumbai"
			if site.label.contains("Sea Link") and chart.network.mode==2:playable=false
		dests.append({"title":site.label,"keywords":site.aliases+" "+site.osm+" "+site.zone,"zone":site.zone,"id":-1,"pos":Vector2(site.x,site.z),"open":playable})
	num_sites=dests.size()
	open_sites=0
	for d in dests:
		if d.open:open_sites+=1
	if not chart.network:return
	if word_mode!=chart.network.mode:
		roads_cache.clear()
		word_mode=chart.network.mode
		for mark:Array in chart.network.meta.bookmarks:
			var edge:=int(mark[1])
			if not chart.network.permits(edge)&word_mode or chart.network.flags(edge)&chart.network.COAST:continue
			var alias:String=chart.network.meta.native.get(str(int(mark[0])),"")
			roads_cache.append({"title":chart.network.title(edge),"keywords":alias,"zone":"Road","id":-2,"edge":edge,"open":true})
	dests.append_array(roads_cache)

func open(retain_drive:bool) -> void:
	chart.prepare(game.course)
	catalogue()
	current={}
	changed=false
	live=retain_drive
	searching=false
	dragging=false
	joy=Vector2.ZERO
	joy_zoom=0.
	held_keys.clear()
	status=""
	text_query=""
	scroll=0
	selected=-1
	map_only=-1
	base.visible=true
	reset_pending=false
	zoom=.151
	if live:
		centre=Guard.xz(game.player.global_position)
		zoom=.65
		current=guard.nearest(centre,game.on_return,game.player,-game.player.global_basis.z,game.player.global_position.y-game.player.spec.cg_height)
		start_name=game.course.place_name(game.station) if current.is_empty() else current.area
		pick_at=centre
		if not game.guide.plan.is_empty():fit_trip()
	else:
		favourite(game.launch_index,false)
		centre=Vector2(-73.,-1552.)
	filter_list(false)
	game.enter("locations",keys(),"begin")
	reframe()
	invalidate()

func fit_trip() -> void:
	# Include the driver and remaining bends when reopening the map.
	# R remains the quick way back to an exact street-level view.
	var line:PackedVector2Array=game.guide.plan.chart
	var index:=int(game.guide.plan.offsets[game.guide.cursor])
	var area:=Rect2(centre,Vector2.ZERO)
	for j in range(index,line.size()):area=area.expand(line[j])
	# Leave room for the car preview, top buttons and right-side compass.
	zoom=clampf(minf(576./maxf(1.,area.size.x),345./maxf(1.,area.size.y)),Z_MIN,.693)
	centre=area.get_center()+Vector2(14.,41.)/zoom

func leave() -> void:
	base.visible=false
	if frame:frame.render_target_update_mode=SubViewport.UPDATE_DISABLED
	searching=false
	held_keys.clear()
	joy=Vector2.ZERO
	joy_zoom=.0

func keys() -> Array:
	var out:=["begin","search"]
	if live:out.insert(1,"guide")
	for i in matches:out.append("site:%d"%i)
	out.append_array(["direction","drop","recentre","city_view","minus","plus"])
	return out

func filter_list(reset:=true) -> void:
	var key:=text_query.to_lower().strip_edges()
	matches.clear()
	for i in range(num_sites if key.length()<2 else dests.size()):
		var item:=dests[i]
		var phrase:String=(item.title+" "+item.keywords).to_lower()
		if key.is_empty() or phrase.contains(key):matches.append(i)
	scroll=0
	if reset:game.shell.page(keys(),"search")
	game.shell.queue_redraw()

func reframe() -> void:
	if not eye:return
	var tr:Transform3D=game.player.global_transform
	var small:bool=game.player.wheels.size()==2
	eye.fov=41.
	eye.global_position=tr*(Vector3(-2.64,1.48,3.11) if small else Vector3(-4.17,2.07,5.16))
	eye.look_at(tr*Vector3(0,.235,-.144))
	photo_dirty=3
	frame.render_target_update_mode=SubViewport.UPDATE_ONCE

func notify_player(s:String) -> void:
	status=s
	modal_time=5.4

func install(item:Dictionary,word:String,i:=-1,focus:=true) -> void:
	if item.is_empty():
		current={}
		start_name="Road unavailable"
		notify_player(guard.blocked)
		return
	current=item
	current.explicit_heading=false
	selected=i
	map_only=-1
	changed=true
	game.launch_back=item.back
	start_name=word if word!="" else item.area
	if not live:
		if guard.city:guard.city.focus(item.transform.origin)
		game.player.place(item.transform)
		game.preview_frame()
		reframe()
	if focus:
		centre=item.point
		if zoom<.094:zoom=.287
		game.shell.pick("begin")
	if item.moved>2.5:notify_player("Nearest clear lane   ·   "+length_word(item.moved)+" from pin")
	else:status=""
	invalidate()

func favourite(index:int,focus:=true) -> void:
	if index<0 or index>=game.locations.size():return
	game.launch_index=index
	var d:float=game.locations[index][1]
	var item:=guard.station(d,game.launch_back,game.player)
	if not item.is_empty():pick_at=item.point
	install(item,game.locations[index][0],index,focus)

func landmark(index:int) -> void:
	if index<0 or index>=dests.size():return
	var dst:=dests[index]
	searching=false
	if dst.open:
		if dst.id>=0:favourite(dst.id)
		elif dst.id==-2:
			var edge:=int(dst.edge)
			var d:float=chart.network.length_of(edge)*.5
			var choice:=guard.nearest_on(edge,d,game.player)
			pick_at=Guard.xz(chart.network.sample(edge,d).origin)
			zoom=maxf(.55,zoom)
			if choice.is_empty():
				drop(pick_at)
				notify_player("Street obstructed   ·   Review nearby lane")
			else:install(choice,choice.area,index)
		else:
			pick_at=dst.pos
			var selected_place:=guard.nearest(pick_at,game.launch_back,game.player)
			zoom=clampf(zoom,.423,1.31)
			install(selected_place,dst.title,index)
	else:
		map_only=index
		centre=dst.pos
		pick_at=dst.pos
		zoom=clampf(zoom,.113,.621)
		notify_player(dst.title+"    ·    Mapped only")
		game.shell.pick("begin")
		invalidate()

func drop(p:Vector2) -> void:
	pick_at=p
	searching=false
	var item:=guard.nearest(p,game.launch_back,game.player)
	if not item.is_empty() and item.moved>350.:zoom=.232
	install(item,"")

func flip() -> void:
	if current.is_empty() or map_only!=-1:return
	if not current.can_flip:
		notify_player("One-way street")
		return
	var candidate:=guard.reverse(current,game.player)
	if candidate.is_empty():
		notify_player("Opposite lane unavailable")
		return
	install(candidate,start_name,selected,false)
	current.explicit_heading=true
	if not SHEET.has_point(point(current.point)) or zoom>.71:centre=candidate.point
	pick_at=candidate.point
	invalidate()

func go() -> void:
	if map_only!=-1:
		drop(pick_at)
		return
	if live and not changed:
		game.close_map()
		return
	if current.is_empty():
		drop(centre)
		return
	if not guard.recheck(current,game.player):
		drop(current.point)
		notify_player("Position changed   ·   Confirm the new preview")
		return
	game.start_drive(current)

func close_search() -> void:
	searching=false
	if not text_query.is_empty():
		text_query=""
		filter_list()
	game.shell.pick("begin")

func submit_search() -> void:
	searching=false
	if not matches.is_empty():landmark(matches[0])
	else:notify_player("No locations found")

func guidance() -> void:
	if not live:return
	if not changed and game.guide.active():
		game.guide.clear()
		notify_player("Route cleared")
		game.shell.pick("begin")
		game.shell.queue_redraw()
		return
	if not changed or current.is_empty() or map_only!=-1:
		notify_player("Choose a destination on a playable road")
		return
	var label:String=dests[selected].title if selected>=0 else current.street
	if label in ["Local street","Service lane","Connecting road","Unnamed road"]:label=start_name
	var dest:Dictionary=game.guide.pin(current,label)
	var ready:bool=game.guide.from_here(game.player.global_transform,dest,chart.network.mode)
	if ready:
		game.resume()
		game.hud.run_age=12.
		game.hud.temporary=0.
	else:notify_player("Return to a permitted road to start guidance")

func action(key:String) -> bool:
	if key.begins_with("site:"):
		landmark(int(key.get_slice(":",1)))
		return true
	match key:
		"begin":go()
		"guide":guidance()
		"direction":flip()
		"drop":drop(centre)
		"search":
			searching=true
			held_keys.clear()
			game.shell.pick("search")
		"clear":close_search()
		"recentre":
			if not current.is_empty():
				map_only=-1
				centre=current.point
				zoom=.734
				invalidate()
		"city_view":
			zoom=.0144
			centre=Vector2(3300,-17655)
			invalidate()
		"plus":zoom_at(1.)
		"minus":zoom_at(-1.)
		"more":step_rows(1)
		"less":step_rows(-1)
		_:return false
	return true

func step_rows(n:int) -> void:
	scroll=clampi(scroll+n,0,maxi(0,matches.size()-ROWS))
	if not matches.is_empty():game.shell.pick("site:%d"%matches[scroll if n<0 else mini(scroll+ROWS-1,matches.size()-1)])

func update(dt:float) -> void:
	modal_time=maxf(0.,modal_time-dt)
	if photo_dirty>0 and frame:
		photo_dirty-=1
		frame.render_target_update_mode=SubViewport.UPDATE_ONCE
	var dir:=joy
	if not searching:
		dir+=Vector2(float(held_keys.has(KEY_D))-float(held_keys.has(KEY_A)),float(held_keys.has(KEY_S))-float(held_keys.has(KEY_W)))
	if dir.length_squared()>.006:
		centre+=dir.limit_length()*dt*427./zoom
		center_limit()
	if absf(joy_zoom)>.165:zoom_at(joy_zoom*dt*3.1)
	var token:String=game.shell.focus()
	if token.begins_with("site:") and token!=focus_key:
		var selected_row:=matches.find(int(token.get_slice(":",1)))
		if selected_row>=0:
			if selected_row<scroll:scroll=selected_row
			elif selected_row>=scroll+ROWS:scroll=selected_row-ROWS+1
	focus_key=token

static func length_word(m:float) -> String:
	return "%d m"%roundi(m) if m<1000. else "%.1f km"%(m*.001)

func handle(event:InputEvent) -> bool:
	var ui=game.shell
	if event is InputEventMouse:
		ui.pad=false
		pointer=event.position
		var token:String=ui.under(pointer)
		if event is InputEventMouseMotion:
			if dragging:
				var by:=pointer-previous
				if (pointer-press).length()>4.:panned=true
				if panned:
					centre-=by/zoom
					center_limit()
				previous=pointer
				return true
			if token=="" and SHEET.has_point(pointer):
				ui.hot=""
				Input.set_default_cursor_shape(Input.CURSOR_CROSS)
				return true
			return false
		if event is InputEventMouseButton:
			if not event.pressed and dragging and event.button_index==MOUSE_BUTTON_LEFT:
				dragging=false
				if not panned and SHEET.has_point(pointer):drop(world(pointer))
				return true
			if not event.pressed:return false
			if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
				var delta:float=maxf(event.factor,.05)*(1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else -1)
				if SHEET.has_point(pointer):zoom_at(delta,pointer)
				else:step_rows(-1 if delta>0. else 1)
				return true
			if event.button_index==MOUSE_BUTTON_LEFT:
				if token!="search":searching=false
				if token!="" or not SHEET.has_point(pointer):return false
				press=pointer
				previous=pointer
				dragging=true
				panned=false
				return true
		return false
	if event is InputEventJoypadMotion:
		var v:float=event.axis_value if absf(event.axis_value)>.166 else 0.
		if v!=0.:ui.pad=true
		match event.axis:
			JOY_AXIS_LEFT_X:joy.x=v
			JOY_AXIS_LEFT_Y:joy.y=v
			JOY_AXIS_RIGHT_Y:joy_zoom=-v
		return true
	if event is InputEventJoypadButton and event.pressed:
		ui.pad=true
		match event.button_index:
			JOY_BUTTON_X:drop(centre)
			JOY_BUTTON_Y:flip()
			JOY_BUTTON_LEFT_SHOULDER:zoom_at(-1.)
			JOY_BUTTON_RIGHT_SHOULDER:zoom_at(1.)
			JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_RIGHT:flip()
			JOY_BUTTON_B:
				if searching:close_search()
				else:game.close_map()
			JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_DOWN:
				searching=false
				ui.advance(-1 if event.button_index==JOY_BUTTON_DPAD_UP else 1)
			JOY_BUTTON_A,JOY_BUTTON_START:
				if searching:submit_search()
				else:game.action(ui.focus())
			_:return true
		return true
	if not (event is InputEventKey):return false
	var k:Key=event.keycode if event.keycode else event.physical_keycode
	if not event.pressed:
		held_keys.erase(k)
		return true
	ui.pad=false
	if searching:
		match k:
			KEY_ESCAPE:close_search()
			KEY_BACKSPACE,KEY_DELETE:
				text_query=text_query.left(maxi(0,text_query.length()-1))
				filter_list()
			KEY_ENTER,KEY_KP_ENTER:submit_search()
			KEY_DOWN,KEY_TAB:
				searching=false
				if not matches.is_empty():ui.pick("site:%d"%matches[0])
			_:
				if event.unicode>=32 and event.unicode<0x110000 and text_query.length()<31 and not (event.ctrl_pressed or event.meta_pressed):
					text_query+=String.chr(event.unicode)
					filter_list()
		return true
	match k:
		KEY_A,KEY_D,KEY_W,KEY_S:held_keys[k]=true
		KEY_PLUS,KEY_EQUAL,KEY_KP_ADD:zoom_at(1.)
		KEY_MINUS,KEY_KP_SUBTRACT:zoom_at(-1.)
		KEY_LEFT,KEY_RIGHT:flip()
		KEY_N:guidance()
		KEY_P:drop(centre)
		KEY_R:action("recentre")
		KEY_SLASH,KEY_F:action("search")
		KEY_0:action("city_view")
		KEY_G,KEY_ESCAPE,KEY_BACKSPACE:game.close_map()
		_:return false
	return true

func tag(ui,key:String,x:float,y:float,w:float,h:float,caption:String,px:=14) -> void:
	var on:bool=ui.focus()==key or ui.hot==key
	ui.fill(x,y,w,h,GOLD if on else Color("#101f2ced"))
	ui.draw_rect(Rect2(x,y,w,h),GOLD if on else EDGE,false,1.)
	ui.t(x+w*.5,y+h*.5+px*.333,caption,px,INK if on else PAPER,false,1,w-9.)
	ui.target(key,x,y,w,h)

func road_labels(ui) -> void:
	var busy:Array[Rect2]=[Rect2(418,12,409,92),Rect2(1082,0,198,104),Rect2(1170,172,91,213),Rect2(1002,506,278,214),Rect2(405,643,615,77)]
	if not current.is_empty():
		var car_pos:=point(current.point)
		busy.append(Rect2(car_pos-Vector2(51,45),Vector2(102,90)))
	var destination:=""
	if live and not changed and not game.guide.plan.is_empty():
		var endpoint:Vector2=point(game.guide.plan.chart[-1])
		var name1:String=game.guide.target.name
		if endpoint.x>455. and endpoint.x<1140. and endpoint.y>113. and endpoint.y<477.:
			destination=name1
			var caption:=name1 if name1.length()<26 else name1.left(24)+"…"
			var size:=minf(252.,font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x+27.)
			var right:=endpoint.x+size<1134.
			var badge:=Rect2(endpoint.x+(12. if right else -12.-size),endpoint.y-15.,size,30.)
			if not current.is_empty() and point(current.point).distance_to(endpoint)<99.:badge.position.y-=35.
			ui.draw_rect(badge,MINT)
			ui.t(badge.position.x+12.,badge.position.y+20.,caption,15,INK,false,0,size-20.)
			busy.append(badge.grow(7.))
			busy.append(Rect2(endpoint-Vector2(13.,13.),Vector2(26.,26.)))
	var order:=[]
	if map_only>=0:order.append(map_only)
	for i in range(num_sites):
		if i!=map_only:order.append(i)
	for i:int in order:
		var dest:=dests[i]
		var p:=point(dest.pos)
		if p.x<421. or p.x>1247. or p.y<98 or p.y>626:continue
		var on:bool=dest.open
		var picked:bool=(i==selected and map_only<0) or i==map_only
		if dest.title==destination:continue
		if zoom<.046 and dest.zone=="Coast" and dest.title!="Marine Drive" and not picked:continue
		var title:String=dest.title
		var w:=font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x+21.
		var rect:=Rect2()
		var reverse:bool=on and i%2==0
		for dir:float in ([-1.,1.] if reverse else [1.,-1.]):
			var shape:=Rect2(p.x+(11 if dir>0 else -11-w),p.y-14,w,28)
			if shape.position.x<414 or shape.end.x>1264:continue
			var ok:=true
			for limit in busy:
				if shape.grow(5).intersects(limit):
					ok=false
					break
			if ok:
				rect=shape
				break
		if rect.size.x==0.:continue
		busy.append(rect)
		var token:="site:%d"%i
		var col:Color=GOLD if on else SUB
		if picked or ui.hot==token or ui.focus()==token:col=PAPER
		ui.draw_circle(p,6.,INK,true,-1,true)
		ui.draw_circle(p,4.3 if on else 3.,col,on,-1. if on else 1.72,true)
		ui.draw_rect(rect,Color(INK,.86 if on else .67))
		if on:ui.fill(rect.position.x,rect.position.y,2.,28.,col)
		ui.t(rect.position.x+10.,p.y+5.,title,15,col)
		ui.target(token,minf(rect.position.x,p.x-7),rect.position.y,w+18.,28.)

func vehicle(ui,p:Vector2,tr:Transform3D,demo:=false) -> void:
	var a:=atan2(-tr.basis.z.x,tr.basis.z.z)
	var bike:bool=game.player.wheels.size()==2
	var color:Color=game.fleet.paint()
	ui.draw_set_transform(p,a,Vector2.ONE)
	ui.draw_circle(Vector2.ZERO,28.,Color(INK,.921),true,-1,true)
	ui.draw_circle(Vector2.ZERO,26.,MINT if not demo else GOLD,false,2.,true)
	ui.draw_colored_polygon(PackedVector2Array([Vector2(-9,-23),Vector2(0,-37),Vector2(9,-23)]),MINT if not demo else GOLD)
	if bike:
		ui.fill(-2.1,-19.,4.2,38.,PAPER)
		ui.fill(-9.,-10.,18.,3.,PAPER)
		ui.fill(-5.4,-8.,10.8,22.,color.lightened(.23))
		ui.draw_circle(Vector2(0,3),5.,PAPER)
		ui.fill(-4.,-1.,8.,2.,INK)
		ui.fill(-3.,13.,6.,2.6,CORAL)
	else:
		ui.fill(-8.,-16.,16.,32.,color.lightened(.26))
		ui.fill(-6.5,-11.,13.,20.,INK)
		ui.fill(-6.1,-4.,12.2,9.,color.lightened(.31))
		for s:float in [-1.,1.]:
			ui.fill(s*9.-1.,-6.,2.,3.,PAPER)
			ui.fill(s*5.-1.94,-16.,3.88,2.,PAPER)
			ui.fill(s*5.-1.94,14.,3.88,2.,CORAL)
	ui.draw_set_transform(Vector2.ZERO,0.,Vector2.ONE)

func map_overlay(ui) -> void:
	ui.shade(405,0,875,143,Color(INK,.52),Color(INK,0),true)
	ui.shade(405,610,875,110,Color(INK,0),Color(INK,.81),true)
	# Offline data ends at the crop. Fade the last cells into the frame
	# so an extract boundary cannot be mistaken for a natural coastline.
	var low:=point(chart.ground_bounds.position)
	var high:=point(chart.ground_bounds.end)
	var water:=Color(Chart.OCEAN,.978)
	if high.x<1280:
		ui.shade(high.x-100.,0,100.,720,Color(water,0.),water)
		ui.fill(high.x,0,1280.-high.x,720,water)
	if low.y>0.:
		ui.fill(405,0,875.,low.y,water)
		ui.shade(405,low.y,875.,105.,water,Color(water,0.),true)
	if zoom>.071:
		var bay:=point(Vector2(-1177,-1129))
		if bay.x>545. and bay.x<1112. and bay.y>155 and bay.y<523:
			ui.t(bay.x,bay.y,"B A C K     B A Y",14,Color("#6293a5"),false,1)
	elif zoom<.047:
		ui.t(512,350,"A R A B I A N",13,Color("#5d95a6"),false,1)
		ui.t(512,374,"S E A",13,Color("#5d95a6"),false,1)
	if live and not game.guide.plan.is_empty():
		var chart_path:PackedVector2Array=game.guide.plan.chart
		if chart_path.size()>1:
			var projected:=PackedVector2Array()
			for v in chart_path:projected.append(point(v))
			ui.draw_polyline(projected,INK,8.,true)
			ui.draw_polyline(projected,MINT,4.25,true)
			ui.draw_circle(projected[-1],8.44,MINT,true,-1.,true)
			ui.draw_circle(projected[-1],3.91,INK,true,-1.,true)
	road_labels(ui)
	if not current.is_empty() and map_only<0:
		var p:=point(current.point)
		if current.moved>19. and p.distance_to(point(pick_at))>38. and p.distance_to(point(pick_at))<785.:
			ui.draw_dashed_line(p,point(pick_at),Color(PAPER,.76),1.6,6.)
			ui.draw_circle(point(pick_at),5.,CORAL)
		if p.x>406 and p.x<1280 and p.y>0 and p.y<720:vehicle(ui,p,current.transform)
	if live and changed:
		var actual:Vector2=point(Guard.xz(game.player.global_position))
		if SHEET.has_point(actual) and (current.is_empty() or actual.distance_to(point(current.point))>35.):vehicle(ui,actual,game.player.global_transform,true)
	if map_only>=0:
		ui.draw_circle(point(pick_at),13.,CORAL,false,2.,true)
	if ui.pad or panned or held_keys.size()>0:
		for v:Vector2 in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
			ui.draw_line(MID+v*6.,MID+v*16.,Color(PAPER,.76),2.,true)
	ui.fill(435,30,319,42,Color(INK,.91))
	ui.draw_line(Vector2(449,51),Vector2(476,51),GOLD,4.)
	ui.t(487,56,"Playable",15,PAPER)
	ui.draw_line(Vector2(579,51),Vector2(605,51),DIM,3.)
	ui.t(617,56,"Mapped only",15,SUB)
	tag(ui,"city_view",771,30,118,42,"Whole city",15)
	if live:
		var help:="End route" if game.guide.active() and not changed else "Guide me"
		tag(ui,"guide",903,30,143,42,help if ui.pad else help+"    N",15)
	ui.back_btn()
	var n:=Vector2(1210,135)
	ui.draw_circle(n,28,Color(INK,.93),true,-1,true)
	ui.draw_circle(n,28,EDGE,false,1,true)
	ui.t(n.x,n.y-6,"N",13,PAPER,false,1)
	ui.draw_colored_polygon(PackedVector2Array([n+Vector2(0,-1),n+Vector2(7,16),n+Vector2(0,12),n+Vector2(-7,16)]),CORAL)
	tag(ui,"plus",1187,207,47,46,"+",23)
	tag(ui,"minus",1187,259,47,46,"−",23)
	tag(ui,"recentre",1166,316,85,37,"Recenter")
	tag(ui,"drop",1166,359,85,37,"Drop pin")
	var unit:=pow(10.,floor(log(121./zoom)/log(10.)))
	var distance:float=unit*(5. if unit*5.*zoom<=121 else (2. if unit*2.*zoom<=121 else 1.))
	var bar:float=distance*zoom
	ui.t(441,627,length_word(distance),13,PAPER)
	ui.draw_polyline(PackedVector2Array([Vector2(441,632),Vector2(441,638),Vector2(441+bar,638),Vector2(441+bar,632)]),PAPER,1.7)
	if not current.is_empty() and map_only<0:
		ui.fill(1002,510,242,163,INK)
		if frame:ui.draw_texture_rect(frame.get_texture(),Rect2(1006,514,234,126),false)
		ui.t(1017,662,"CURRENT" if live else "PREVIEW",12,MINT)
		ui.t(1231,662,game.fleet.selected().name,16,PAPER,false,2,141)
	if modal_time>0. and not status.is_empty():
		var w:=minf(506.,font.get_string_size(status,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x+33.)
		ui.fill(438,541,w,40,Color(INK,.96))
		ui.fill(438,541,3,40,CORAL)
		ui.t(455,567,status,16,PAPER,false,0,w-27)
	ui.t(441,671,"Left stick    Pan     LB / RB    Zoom     X    Pin     Y    Direction" if ui.pad else "Drag    Pan      Scroll    Zoom      Click    Pin      R    Recenter",15,PAPER)
	ui.t(441,697,"Map data © OpenStreetMap contributors   ·   ODbL 1.0",12,SUB)

func sidebar(ui) -> void:
	ui.fill(0,0,405,720,INK)
	ui.shade(405,0,22,720,Color(INK,.58),Color(INK,0.))
	ui.mark(56,48,.706)
	ui.t(85,57,"AFTERGLOW",26,PAPER,true)
	ui.t(368,54,"INDIA",14,GOLD,false,2)
	ui.t(34,120,"Mumbai",57,PAPER,true)
	var count:=open_sites
	ui.t(368,115,"FREE DRIVE" if live else "START MAP",13,MINT,false,2)
	var entry:=Rect2(36,142,333,43)
	var writing:bool=searching or ui.focus()=="search"
	ui.draw_rect(entry,DARK)
	ui.draw_rect(entry,GOLD if writing else EDGE,false,1.25)
	ui.draw_circle(Vector2(57,161),6.7,SUB,false,1.73,true)
	ui.draw_line(Vector2(62,166),Vector2(68,172),SUB,2.,true)
	var value:=text_query
	if searching and fmod(ui.elapsed,1.)<.54:value+="|"
	if value=="" and not searching:value="Search places or streets"
	ui.t(78,170,value,17,PAPER if writing or text_query!="" else SUB,false,0,244.)
	ui.target("search",36,142,327,43)
	if not text_query.is_empty():
		ui.t(348,170,"×",23,PAPER,false,1)
		ui.target("clear",329,142,40,42)
	else:ui.t(348,169,"/" if not ui.pad else "A",16,GOLD,false,1)
	var help:="%d PLACES   /   %d STARTS"%[num_sites,count] if text_query.is_empty() else "%d RESULTS"%matches.size()
	ui.t(37,216,help,12,SUB)
	if matches.size()>ROWS:
		ui.t(286,216,"%d – %d"%[scroll+1,mini(scroll+ROWS,matches.size())],13,SUB,false,2)
		for k in range(2):
			var x:=314.+39.*k
			var s:=1. if k==0 else -1.
			var key:="less" if k==0 else "more"
			ui.draw_polyline(PackedVector2Array([Vector2(x-6,212+3*s),Vector2(x,212-3*s),Vector2(x+6,212+3*s)]),GOLD if ui.hot==key else PAPER,1.75,true)
			ui.target(key,x-17,194,32,31)
	if matches.is_empty():ui.t(37,273,"No matching places",18,SUB)
	for j in range(scroll,mini(scroll+ROWS,matches.size())):
		var i:=matches[j]
		var row:=dests[i]
		var y:=233.+40*(j-scroll)
		var key:="site:%d"%i
		var on:bool=ui.focus()==key or ui.hot==key
		var chosen:=map_only==i or (map_only<0 and selected==i)
		var p:=Vector2(49,y+19)
		if on or chosen:
			ui.fill(35,y,334,38,DARK.lightened(.075) if on else DARK)
			if on:ui.fill(35,y,3.,38,GOLD)
		else:ui.rule(35,y,334,Color(EDGE,.38))
		ui.draw_circle(p,4.2,GOLD if row.open else DIM,row.open,-1. if row.open else 1.4,true)
		ui.t(65,y+25,row.title,17,GOLD if chosen else PAPER,false,0,211)
		var note:String=("Selected" if chosen else row.zone) if row.open else "Map only"
		ui.t(360,y+24,note,13,MINT if row.open else DIM,false,2)
		ui.target(key,35,y,334,38)
	ui.rule(35,488,334)
	if map_only>=0:
		ui.t(36,517,"MAPPED ONLY",13,CORAL)
		ui.t(35,551,dests[map_only].title,32,PAPER,true,0,328)
		ui.t(36,585,"Preview the closest playable lane.",16,SUB,false,0,323)
		button_label="Find nearest road"
	elif current.is_empty():
		ui.t(36,525,"PLACE A PIN",13,GOLD)
		ui.t(36,568,"No launch point selected",20,PAPER)
		button_label="Find nearest road"
	else:
		var title:="SELECTED PIN" if live and changed else ("CURRENT LOCATION" if live else "STARTING LOCATION")
		ui.t(36,516,title,13,GOLD)
		ui.t(35,551,start_name,35,PAPER,true,0,332)
		ui.t(36,586,current.street,16,SUB,false,0,162)
		tag(ui,"direction",218,561,151,38,current.heading,15)
		if current.can_flip:
			var c:Color=INK if ui.focus()=="direction" else MINT
			ui.arrow(233,580,c,-1.,4.)
			ui.arrow(354,580,c,1.,4.)
		button_label="Resume" if live and not changed else "Start Here"
	ui.primary("begin",36,623,333,button_label)
	ui.t(36,702,"D-pad    Browse     A    Select     B    Back" if ui.pad else "WASD    Pan     + −    Zoom     P    Pin     ← →    Turn",13,SUB,false,0,339.)

func draw(ui) -> void:
	map_overlay(ui)
	sidebar(ui)
