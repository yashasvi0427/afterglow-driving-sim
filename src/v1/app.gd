extends "res://src/game/session.gd"
## Production entry point. The same body is inspected, started and driven.
## Menu movement never drives the chassis or steps physical traffic.
const DriveCam=preload("res://src/v1/camera.gd")
const Cabin=preload("res://src/v1/cockpit.gd")
const Fleet=preload("res://src/v1/fleet.gd")
const Bike=preload("res://src/vehicle/motorcycle.gd")
const Studio=preload("res://src/v1/studio.gd")
const TrafficArt=preload("res://src/v1/traffic_art.gd")
const Ambience=preload("res://src/v1/ambience.gd")
const Picker=preload("res://src/v1/picker.gd")
const Guard=preload("res://src/v1/spawn_guard.gd")
const Shell=preload("res://src/v1/shell.gd")
const Borough=preload("res://src/v1/borough.gd")
const Network=preload("res://src/v1/network.gd")
const Guidance=preload("res://src/v1/guidance.gd")
var guide:=Guidance.new()
var urban:=Borough.new()
var on_streets:=false
var side_clock:=0.
var world_resets:=0
var last_safe:Dictionary={}
const TITLE_STATION:=1516.
const PREFS:="user://mumbai-v1.cfg"
const NAMES:=["Economy","Balanced","High"]
const PAD:={JOY_BUTTON_START:KEY_ESCAPE,JOY_BUTTON_X:KEY_C,JOY_BUTTON_Y:KEY_R,JOY_BUTTON_B:KEY_T,
	JOY_BUTTON_BACK:KEY_G,JOY_BUTTON_DPAD_LEFT:KEY_1,JOY_BUTTON_DPAD_UP:KEY_2,JOY_BUTTON_DPAD_RIGHT:KEY_L,JOY_BUTTON_DPAD_DOWN:KEY_H}
var fleet:=Fleet.new()
var studio:=Studio.new()
var view:=Camera3D.new()
var shell:=Shell.new()
var picker:=Picker.new()
var destination:Dictionary={}
var place_caption:=""
var traffic:=Node3D.new()
var soundscape:Ambience
var body:Node3D
var cabin:Node3D
var fuel_litres:=40.
var current_record:Dictionary
var beam:SpotLight3D
var page:="boot"
var testing:=false
var from_settings:="title"
var from_controls:="pause"
var from_locations:="city"
var paused_game:=false
var quality:=1
var density:=2
var range_level:=1
var day:=false
var headlights:=true
var assists:=true
var display_rider:=false
var choice:={"car":0,"bike":7}
var alerted:=false
var volume:=8
var rev_time:=0.
var start_time:=0.
var angle_time:=0.
var launch_index:=0
var launch_back:=false
var descent_time:=0.
var locations:=[["Nariman Point",276.7],["Churchgate",979.5],["Marine Lines",2473.],["Back Bay",3145.],["Girgaon Chowpatty",3828.],["Wankhede Stadium",1593.],["Marine Drive",378.]]
var was_trial:=false

func _init() -> void:
	chase.free()
	chase=DriveCam.new()

func _ready() -> void:
	process_mode=PROCESS_MODE_ALWAYS
	read_options()
	area=Node3D.new()
	area.name="Mumbai"
	area.process_mode=PROCESS_MODE_PAUSABLE
	add_child(area)
	course=Course.new("marine")
	area.add_child(urban)
	if not urban.setup(self,graphics):
		push_error("Mumbai world data unavailable")
		get_tree().quit(1)
		return
	guide.setup(urban.streets,hud)
	road=Road.new()
	area.add_child(road)
	road.generate(course,graphics)
	hud.track=course
	if graphics:
		lamps=Light.new()
		area.add_child(lamps)
		lamps.setup(false,true)
		var city:=Marine.new()
		area.add_child(city)
		city.generate(course)
		var boulevard:=Boulevard.new()
		area.add_child(boulevard)
		boulevard.setup(road)
		twilight()
	apply_quality()
	add_child(studio)
	add_child(traffic)
	traffic.name="Title traffic"
	if graphics:
		for i in range(12):
			var actor:=MeshInstance3D.new()
			actor.mesh=TrafficArt.mesh([0,3,2,1,4,0,6,1,4,0,0,5][i])
			traffic.add_child(actor)
		if DisplayServer.get_name()!="headless":
			soundscape=Ambience.new()
			add_child(soundscape)
	add_child(chase)
	chase.process_mode=PROCESS_MODE_PAUSABLE
	view.name="Director"
	view.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(view)
	taxi.freeze=true
	taxi.visible=false
	taxi.name="Kaali Peeli"
	taxi.process_mode=PROCESS_MODE_PAUSABLE
	add_child(taxi)
	taxi.global_position=Vector3(0,-250.,0)
	if graphics:Hatch.new().attach(taxi,true)
	configure_player()
	add_child(ui)
	ui.add_child(hud)
	ui.add_child(shell)
	shell.build(self)
	picker.setup(self)
	apply_sound()
	Input.joy_connection_changed.connect(refresh_pad)
	refresh_pad(0,false)
	route_loaded.emit("marine")
	open_title()
	print("AFTERGLOW_V1_READY ",ProjectSettings.get_setting("application/config/version")," ",course.route_name," ",fleet.records.size()," vehicles")

func refresh_pad(_id:int,_v:bool) -> void:
	var devices:=Input.get_connected_joypads()
	driver.joystick=devices[0] if devices.size()>0 else -1

func configure_player() -> void:
	if is_instance_valid(motor):
		motor.silence()
		motor.free()
		motor=null
	if is_instance_valid(player):
		chase.target=null
		player.free()
	body=null
	cabin=null
	beam=null
	current_record=fleet.selected()
	urban.streets.mode=Network.MOTO if current_record.kind=="bike" else Network.AUTO
	fuel_litres=current_record.tank
	hud.fuel_ratio=1.
	hud.redline_rpm=0.
	choice[current_record.kind]=fleet.index
	player=fleet.create_vehicle()
	if player is Bike:(player as Bike).assist=assists
	player.process_mode=PROCESS_MODE_PAUSABLE
	player.name=fleet.selected().id
	player.freeze=true
	add_child(player)
	player.struck.connect(_on_struck)
	if graphics:
		body=fleet.body(player)
		fleet.recolour(body)
		beam=SpotLight3D.new()
		beam.name="Dipped beam"
		player.add_child(beam)
		beam.position=Vector3(0,.16,-player.spec.dimensions.z-.045)
		if player is Bike:
			beam.position.y=current_record.cycle.bar-.052-player.spec.cg_height
		beam.rotation.x=-.115
		beam.spot_angle=31.
		beam.spot_range=26.
		beam.light_color=Color("#fff1d0")
		beam.light_energy=3.8
		set_lamps(headlights)
		if DisplayServer.get_name()!="headless":
			motor=MotorAudio.new()
			add_child(motor)
			motor.configure(fleet.selected())
			motor.start(player)
	hud.car=player
	set_wet(hud.wet)
	var head:=Vector3(.36,.692,.04)
	if graphics and current_record.kind=="car":
		var dash:=Cabin.new()
		cabin=dash
		head=dash.build(player,current_record)
		dash.quality=quality
		dash.paint(fleet.paint())
		for m in body.find_children("*","VisualInstance3D",true,false):
			m.layers=2
	if player is Bike:
		head=Vector3(0,current_record.cycle.seat+.603-player.spec.cg_height,.142)
		if current_record.cycle.style in ["sport","super"]:head.z=.083
	hud.redline_rpm=player.spec.redline
	(chase as DriveCam).setup(player,head,current_record.kind=="bike")
	apply_quality()

func set_lamps(value:bool) -> void:
	headlights=value
	if is_instance_valid(beam):beam.visible=value
	if is_instance_valid(body):body.set("lamps_on",value)

func staged() -> void:
	if guide.active():guide.clear()
	urban.traffic_flow.clear()
	cancel_test()
	paused_game=false
	get_tree().paused=false
	if is_instance_valid(practice):practice.free()
	practice=null
	player.freeze=true
	player.controls(0,0,0)
	taxi.freeze=true
	taxi.visible=false
	taxi.global_position=Vector3(0,-250.,0)
	driver.reset()
	was_trial=false
	chase.dragging=false
	view.current=true
	start_time=0.
	rev_time=0.

func enter(next:String,keys:Array,first:="") -> void:
	if page=="locations" and next!="locations":picker.leave()
	page=next
	if player is Bike and body:
		body.show_rider=display_rider if page in ["studio","compare"] else true
	studio.visible=page=="studio" or page=="compare"
	traffic.visible=(page in ["title","settings","controls","kind"]) and not paused_game
	hud.visible=page=="drive"
	if cabin:cabin.visible=(page=="drive" or paused_game) and chase.mode==4 and not chase.rear_view
	shell.visible=not hud.visible
	shell.page(keys,first)
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	if motor:
		motor.volume_db=-34. if traffic.visible else (-13. if paused_game else -1.)
		motor.stream_paused=paused_game
	if soundscape:soundscape.volume_db=-8. if traffic.visible else (-16. if page=="studio" else -27.)

func open_title(first:="start") -> void:
	staged()
	player.visible=true
	player.place(course.spawn(TITLE_STATION,true,2.73,player.spec.cg_height))
	angle_time=0.
	urban.focus(player.global_position,true)
	enter("title",["start","settings","garage","quit"],first)
	title_frame()

func open_kind() -> void:
	open_title()
	enter("kind",["car","bike"],fleet.filter_kind)

func pick_kind(kind:String) -> void:
	var entries:=fleet.entries(kind)
	var selected:int=choice.get(kind,-1)
	if not entries.has(selected):selected=entries[0]
	if selected!=fleet.index:
		fleet.index=selected
		fleet.filter_kind=kind
		configure_player()
		write_options()
	open_studio()

func open_studio(first:="select",reset:=true) -> void:
	staged()
	player.visible=true
	if reset:studio.home()
	player.place(Transform3D(Basis.IDENTITY,studio.ORIGIN+Vector3.UP*player.spec.cg_height))
	view.current=true
	var options:=["select","colour","lamp","rev"]
	if fleet.entries(fleet.filter_kind).size()>1:
		options.insert(1,"model")
		options.append("compare")
	if player is Bike:options.append("rider")
	enter("studio",options,first)
	studio.frame(view,0.,fleet.filter_kind=="bike",fleet.index>0 and fleet.filter_kind=="car")
	start_time=1.13
	if motor:motor.ignite()

func open_city() -> void:
	staged()
	player.visible=false
	urban.focus(course.at(734.),true)
	enter("city",["city","light","wet"])
	city_frame()

func open_locations() -> void:
	var retain:=page=="drive" or page=="pause"
	from_locations=page
	if retain:
		cancel_test()
		paused_game=true
		get_tree().paused=true
		chase.dragging=false
	else:
		staged()
	player.visible=true
	picker.open(retain)

func close_map() -> void:
	if picker.live:
		if from_locations=="pause":
			open_pause()
			shell.pick("relocate")
		else:resume()
	else:open_city()

func preview() -> void:
	picker.favourite(launch_index)

func change_model(i:int,first:="model") -> void:
	if i==fleet.index and page=="studio":return
	fleet.index=i
	fleet.filter_kind=fleet.selected().kind
	configure_player()
	open_studio(first,false)
	write_options()

func open_compare() -> void:
	var keys:=[]
	for i in fleet.entries(fleet.filter_kind):
		keys.append("compare:%d"%i)
	if keys.size()>1:enter("compare",keys,"compare:%d"%fleet.index)

func choose_colour(i:int) -> void:
	var spec:=fleet.selected()
	fleet.colours[spec.id]=posmod(i,spec.colours.size())
	if body:fleet.recolour(body)
	if cabin:cabin.paint(fleet.paint())
	shell.pick("colour")
	write_options()

func position_cab(enabled:bool) -> void:
	taxi.visible=enabled
	taxi.freeze=not enabled or player.freeze
	if not enabled:
		taxi.global_position=Vector3(0,-250,0)
		hold_taxi=true
		cab_active=false

func spawn(m:float,back:=false,speed_kmh:=0.,extra:=0.,reset_other:=true) -> void:
	on_streets=false
	urban.teleport(course.at(m))
	super.spawn(m,back,speed_kmh,extra,reset_other)
	position_cab(density>0 or was_trial)

func start_drive(pose:Dictionary={}) -> void:
	if pose.is_empty():
		pose=picker.guard.station(locations[launch_index][1],launch_back,player)
		if pose.is_empty():return
		place_caption=locations[launch_index][0]
	else:
		if not picker.guard.recheck(pose,player):return
		place_caption=picker.start_name
	destination=pose.duplicate()
	staged()
	player.visible=true
	taxi.visible=density>0
	chase.mode=0
	move_to(pose)
	urban.traffic_flow.demand=urban.traffic_flow.LIMIT[density]
	urban.traffic_flow.time=urban.tick_clock
	urban.traffic_flow.prime(player.global_position,11)
	hud.odometer=0.
	descent_time=0.
	enter("descent",[])
	fly_in()

func progress() -> float:
	return clampf(descent_time/2.38,0.,1.)

func location_title() -> String:
	return place_caption

func fly_in() -> void:
	var u:=progress()
	var s:=1.-smoothstep(0.,1.,u)
	var pos:=chase.global_position
	var tr:=player.global_transform
	view.fov=lerpf(chase.fov,52.,s)
	view.h_offset=0.
	var above:=pow(s,3.)*112.+s*4.
	var site:=pos+Vector3.UP*above+tr.basis*Vector3(-s*6.,.0,s*18.)
	var focus:=tr.origin+Vector3.UP*.387
	if on_streets and s>.005:
		# In narrow lanes keep the sightline close to the same road.
		# A roof over the player calls for a short local descent.
		var state:=player.get_world_3d().direct_space_state
		var up:=PhysicsRayQueryParameters3D.create(focus,focus+Vector3.UP*117.,1|4)
		var roof:=state.intersect_ray(up)
		if not roof.is_empty():
			site=pos.lerp(focus+Vector3.UP*maxf(1.03,roof.position.y-focus.y-.37)+tr.basis.z*2.94,s)
		else:
			site=site.lerp(focus+Vector3.UP*above,smoothstep(.0,.56,s)*.757)
		var ray:=PhysicsRayQueryParameters3D.create(focus,site,1|4)
		var hit:=state.intersect_ray(ray)
		if not hit.is_empty():
			site=hit.position+hit.normal*.52
			if site.distance_squared_to(focus)<3.:site=pos
	view.global_position=site
	var aim:=tr.origin-tr.basis.z*3.+Vector3.UP*.5
	view.look_at(aim,Vector3.UP)
	view.quaternion=view.quaternion.slerp(chase.quaternion,smoothstep(.71,1.,u))
	if u>.65 and start_time<=0.:
		start_time=1.2
		if motor:motor.ignite()
	if u>=1.:
		start_time=0.
		player.freeze=false
		taxi.freeze=density==0 or not taxi.visible
		player.rpm=player.spec.idle_rpm
		chase.snap()
		chase.current=true
		hud.run_age=0.
		hud.quiet=false
		hud.diagnostic=false
		enter("drive",[])

func open_pause() -> void:
	paused_game=true
	cancel_test()
	get_tree().paused=true
	chase.dragging=false
	enter("pause",["resume","garage","relocate","settings","controls","title","quit"])

func resume() -> void:
	paused_game=false
	get_tree().paused=false
	enter("drive",[])

func open_settings() -> void:
	var options:=["quality","range","density","light","wet","assists","sound","volume","fullscreen","controls"]
	enter("settings",options)

func setting(key:String) -> Array:
	match key:
		"quality":return ["Graphics",NAMES[quality]]
		"range":return ["View distance",["Near","Medium","Far"][range_level]]
		"density":return ["Traffic",["Off","Light","Regular","Busy"][density]]
		"light":return ["Lighting","Day" if day else "Sunset"]
		"wet":return ["Road surface","Wet" if hud.wet else "Dry"]
		"assists":return ["Bike assists","On" if assists else "Off"]
		"sound":return ["Sound","Off" if hud.muted else "On"]
		"volume":return ["Master volume","%d%%"%(volume*10)]
		"fullscreen":return ["Display","Full screen" if full() else "Windowed"]
		"controls":return ["Controls","View"]
	return ["",""]

func adjust(key:String,n:int) -> void:
	match key:
		"model":change_model(fleet.next_index(n))
		"colour":choose_colour(fleet.swatch()+n)
		"quality":
			quality=posmod(quality+n,3)
			apply_quality()
		"range":
			range_level=posmod(range_level+n,3)
			apply_quality()
		"density":
			density=posmod(density+n,4)
			if density==0:urban.traffic_flow.clear()
			if paused_game and challenge==0:
				if density==0:
					cab_active=false
					hold_taxi=true
					taxi.visible=false
					taxi.freeze=true
					taxi.global_position=Vector3(0,-250,0)
				elif not taxi.visible and not on_streets:
					taxi.place(course.spawn(clampf(station+95.*(-1 if on_return else 1),13.,course.length-13.),not on_return,0.,taxi.spec.cg_height))
					taxi.freeze=false
					taxi.visible=true
					hold_taxi=true
		"light":
			day=not day
			twilight()
		"assists":
			assists=not assists
			if player is Bike:(player as Bike).assist=assists
		"rider":
			display_rider=not display_rider
			if player is Bike and body:body.show_rider=display_rider
		"wet":set_wet(not hud.wet)
		"sound":
			hud.muted=not hud.muted
			apply_sound()
		"volume":
			volume=posmod(volume+n,11)
			if volume>0:hud.muted=false
			apply_sound()
		"lamp":set_lamps(not headlights)
		"fullscreen":fullscreen()
		"direction":picker.flip()
		_:
			if page=="studio" and key=="select":change_model(fleet.next_index(n),"select")
			else:shell.advance(n)
	write_options()

func action(key:String) -> void:
	if page=="locations" and picker.action(key):return
	if key.begins_with("paint:"):
		choose_colour(int(key.get_slice(":",1)))
		return
	if key.begins_with("point:"):
		launch_index=int(key.get_slice(":",1))
		preview()
		shell.pick("begin")
		return
	if key.begins_with("compare:"):
		change_model(int(key.get_slice(":",1)),"select")
		return
	match key:
		"start","garage":open_kind()
		"car","bike":pick_kind(key)
		"select":open_city()
		"city","relocate":
			from_locations=page
			open_locations()
		"begin":start_drive()
		"resume":resume()
		"settings":
			from_settings=page
			open_settings()
		"controls":
			from_controls=page
			enter("controls",["back"])
		"compare":open_compare()
		"prev","next":adjust("model",-1 if key=="prev" else 1)
		"rev":rev_time=1.81
		"title":open_title()
		"back":back()
		"quit":
			if not testing:
				write_options()
				get_tree().quit()
		_:adjust(key,1)

func back() -> void:
	match page:
		"title":shell.pick("quit")
		"studio":open_kind()
		"kind":open_title("garage")
		"compare":open_studio("compare",false)
		"city":open_studio()
		"locations":close_map()
		"controls":
			if from_controls=="settings":
				open_settings()
				shell.pick("controls")
			else:open_pause()
		"settings":
			if from_settings=="pause":
				open_pause()
				shell.pick("settings")
			else:open_title("settings")
		"pause":resume()
		"drive":open_pause()

func apply_quality() -> void:
	hud.economy=quality==0
	urban.configure(quality,range_level,hud.wet)
	if cabin:cabin.quality=quality
	if player is Bike and body:body.quality=quality
	if not graphics:return
	lamps.economy(hud.economy)
	var vp:=get_viewport()
	vp.msaa_3d=[Viewport.MSAA_DISABLED,Viewport.MSAA_2X,Viewport.MSAA_4X][quality]
	vp.scaling_3d_scale=[.78,1.,1.][quality]
	lamps.sun.directional_shadow_max_distance=[51.,93.,143.][quality]
	chase.far=[760.,1760.,4900.][range_level]
	vp.mesh_lod_threshold=[2.65,1.46,.97][range_level]
	lamps.world.environment.fog_density=[.00198,.00116,.00091][range_level]

func twilight() -> void:
	if not graphics:return
	urban.city_blocks.configure(quality,range_level,day)
	var sun_pos:=Vector3(-.812,.883,-.34).normalized() if day else lamps.towards_sun
	lamps.sky_material.set_shader_parameter("gold",0. if day else 1.)
	lamps.sky_material.set_shader_parameter("sun_position",sun_pos)
	lamps.sea_material.set_shader_parameter("sun_position",sun_pos)
	var env:=lamps.world.environment
	env.ambient_light_energy=.75 if day else .626
	env.ambient_light_color=Color("#c1d6ee") if day else Color("#adb6da")
	env.fog_light_color=Color("#accfe3") if day else Color("#efb497")
	lamps.sun.light_color=Color("#fff0de") if day else Color("#ffb672")
	lamps.sun.light_energy=1.02 if day else .965
	sun_pos.y=.785 if day else .325
	lamps.sun.look_at(-sun_pos,Vector3.UP)

func apply_sound() -> void:
	AudioServer.set_bus_mute(0,hud.muted or volume==0)
	AudioServer.set_bus_volume_db(0,linear_to_db(maxf(volume*.1,.00001)))

func full() -> bool:
	return DisplayServer.get_name()!="headless" and DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN,DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]

func fullscreen() -> void:
	cancel_test()
	if DisplayServer.get_name()!="headless" and not testing:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full() else DisplayServer.WINDOW_MODE_FULLSCREEN)

func read_options() -> void:
	if testing or DisplayServer.get_name()=="headless":return
	var cfg:=ConfigFile.new()
	if cfg.load(PREFS)!=OK:return
	quality=clampi(int(cfg.get_value("display","preset",1)),0,2)
	range_level=clampi(int(cfg.get_value("display","range",1)),0,2)
	day=bool(cfg.get_value("display","day",false))
	density=clampi(int(cfg.get_value("world","traffic",2)),0,3)
	hud.wet=bool(cfg.get_value("world","wet",false))
	hud.muted=bool(cfg.get_value("audio","mute",false))
	volume=clampi(int(cfg.get_value("audio","gain",8)),0,10)
	headlights=bool(cfg.get_value("garage","lamps",true))
	assists=bool(cfg.get_value("garage","assists",true))
	fleet.index=fleet.by_id.get(cfg.get_value("garage","vehicle","kiran"),0)
	fleet.filter_kind=fleet.selected().kind
	for spec in fleet.records:
		fleet.colours[spec.id]=posmod(int(cfg.get_value("paint",spec.id,0)),spec.colours.size())

func write_options() -> void:
	if testing or DisplayServer.get_name()=="headless":return
	var cfg:=ConfigFile.new()
	cfg.set_value("display","preset",quality)
	cfg.set_value("display","range",range_level)
	cfg.set_value("display","day",day)
	cfg.set_value("world","traffic",density)
	cfg.set_value("world","wet",hud.wet)
	cfg.set_value("audio","mute",hud.muted)
	cfg.set_value("audio","gain",volume)
	cfg.set_value("garage","vehicle",fleet.selected().id)
	cfg.set_value("garage","lamps",headlights)
	cfg.set_value("garage","assists",assists)
	for id in fleet.colours:cfg.set_value("paint",id,fleet.colours[id])
	cfg.save(PREFS)

func _notification(event:int) -> void:
	if event==NOTIFICATION_APPLICATION_FOCUS_OUT and picker:
		picker.held_keys.clear()
		picker.dragging=false
		picker.joy=Vector2.ZERO
		picker.joy_zoom=0.

func _input(event:InputEvent) -> void:
	if page=="boot" or page=="descent":return
	if page=="locations" and picker.handle(event):return
	if shell.handle(event):return
	if page=="drive" and event is InputEventMouseButton and event.pressed and not hud.quiet and hud.near_map(event.position):
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			hud.mini_zoom=clampf(hud.mini_zoom*(1.19 if event.button_index==MOUSE_BUTTON_WHEEL_UP else .84),.64,2.44)
			return
		if event.button_index==MOUSE_BUTTON_LEFT:
			open_locations()
			return
	if event is InputEventKey and event.pressed and not event.echo:
		command(event.physical_keycode if event.physical_keycode else event.keycode)
	elif event is InputEventJoypadButton and event.pressed and PAD.has(event.button_index):
		command(PAD[event.button_index])
	elif event is InputEventMouse:chase.pointer(event)

func command(k:Key) -> void:
	if k in [KEY_ESCAPE,KEY_F1]:
		back()
		return
	if page!="drive":return
	match k:
		KEY_R,KEY_T:
			restart_at_road(k==KEY_T)
		KEY_1,KEY_2,KEY_4,KEY_5,KEY_6,KEY_7:
			guide.clear()
			if k==KEY_1:spawn(course.start_at)
			elif k==KEY_2:spawn(course.mark(137188112)+83.,true)
			elif k==KEY_7:start_pickup()
			else:
				was_trial=true
				start_trial(k-KEY_1+1)
				was_trial=false
			hud.odometer=0.
		KEY_B:
			hud.quiet=false
			if recorder.on:
				hud.display(recorder.end(station),6.)
				hud.timing=""
			else:recorder.begin(get_viewport(),course.route_name,station,hud.economy)
		KEY_G:open_locations()
		KEY_F:fullscreen()
		KEY_C:hud.display(chase.next_view())
		KEY_H:hud.quiet=not hud.quiet
		KEY_F3:hud.diagnostic=not hud.diagnostic
		KEY_M:
			adjust("sound",1)
			hud.display("Sound off" if hud.muted else "Sound on")
		KEY_L:
			adjust("lamp",1)
			hud.display("Headlights on" if headlights else "Headlights off")
		KEY_P:
			cancel_test()
			adjust("quality",1)
			hud.display(NAMES[quality]+" graphics")
		KEY_V:
			adjust("wet",1)
			hud.display("Wet grip" if hud.wet else "Dry grip")

func _physics_process(dt:float) -> void:
	if page!="drive":return
	if player is Bike:
		var machine:=player as Bike
		var front:=Input.is_key_pressed(KEY_SHIFT) or (driver.joystick>=0 and Input.is_joy_button_pressed(driver.joystick,JOY_BUTTON_LEFT_SHOULDER))
		machine.levers(1. if front else 0.,0.)
		if machine.fallen and not alerted:
			hud.display("Bike down     ·     R / Y    Recover",3.5)
			alerted=true
		if not machine.fallen:alerted=false
		elif machine.fall_time>3.73:command(KEY_R)
	if motor:motor.monsoon=hud.wet
	if cabin:cabin.visible=chase.mode==4 and not chase.rear_view
	# Consumption estimate, not a progression or payment mechanic.
	var burn:float=current_record.litres100*player.speed/100000.*(.55+player.throttle*1.31)
	if player.speed<.65:burn=.0002*(.6+current_record.cylinders*.093)
	fuel_litres=maxf(0.,fuel_litres-burn*dt)
	hud.fuel_ratio=fuel_litres/float(current_record.tank)
	var original_trial:=challenge
	super._physics_process(dt)
	if cab_active and density>0 and challenge==0 and not practice and urban.traffic_flow.brake_taxi:
		taxi.controls(.0,1.,cab_controls.steer)
	if original_trial!=0 and challenge==0 and density==0:position_cab(false)
	if driver.joystick>=0:
		var x:=Input.get_joy_axis(driver.joystick,JOY_AXIS_RIGHT_X)
		var y:=Input.get_joy_axis(driver.joystick,JOY_AXIS_RIGHT_Y)
		if absf(x)>.16 or absf(y)>.16:
			chase.orbit=-x*PI
			chase.elevation=y*1.18
			chase.delay=.33

func _exit_tree() -> void:
	guide.finish()

func _process(dt:float) -> void:
	if guide.worker:guide.poll()
	urban.stream()
	if page=="drive":
		if cabin:cabin.visible=chase.mode==4 and not chase.rear_view
		hud.seated=chase.mode in [2,4] and not chase.rear_view
		if body and player is Bike:body.first_person=hud.seated
		if motor:motor.bonnet=chase.mode in [2,4]
		super._process(dt)
		return
	if paused_game:return
	angle_time+=dt
	match page:
		"title","settings","controls","kind":title_frame()
		"studio":studio.frame(view,dt,fleet.filter_kind=="bike",fleet.index>0 and fleet.filter_kind=="car")
		"city":city_frame()
		"locations":preview_frame()
		"descent":
			descent_time+=dt
			fly_in()
	if (page=="studio" or page=="descent") and player.freeze:
		start_time=maxf(0.,start_time-dt)
		rev_time=maxf(0.,rev_time-dt)
		var boost:=smoothstep(.21,.81,rev_time)*(1.-smoothstep(1.22,1.81,rev_time))
		var idle:=player.spec.idle_rpm
		if start_time>.87:idle=254.+41.*sin(angle_time*41.)
		elif start_time>0.:idle*=1.+.75*smoothstep(0.,.84,start_time)
		player.throttle=boost
		player.rpm=lerpf(idle,player.spec.redline*.918,boost)
		if motor and page=="descent":motor.volume_db=-38. if start_time==0. else -1.

func title_frame() -> void:
	var base:=player.global_transform
	var sway:=sin(angle_time*.211)
	view.fov=38.
	view.h_offset=-1.41
	view.far=4900.
	view.near=.044
	view.global_position=base*Vector3(-5.415+.089*sway,.796+.076*sin(angle_time*.32),-3.114-.085*sway)
	if player is Bike:
		view.h_offset=-.94
		view.global_position=base*Vector3(-3.721+.089*sway,.579+.093*sin(angle_time*.32),-2.173-.085*sway)
	view.look_at(base*Vector3(0,.30 if player is Bike else .36,.15))
	for i in range(traffic.get_child_count()):
		var actor:=traffic.get_child(i) as MeshInstance3D
		actor.visible=i<density*4
		if not actor.visible:continue
		var other_lane:=i%2==1
		var d:=TITLE_STATION+wrapf(angle_time*(11. if other_lane else 8.2)+i*24.+(8. if other_lane else -20.),-151.,150.)
		actor.global_transform=course.spawn(d,false,3.22 if other_lane else -.21,0.)

func city_frame() -> void:
	var d:=734.+32.*sin(angle_time*.113)
	view.h_offset=-4.
	view.fov=48.
	view.global_position=course.at(d,-21.,18.)
	view.look_at(course.at(d+86.,13.,4.))
	view.far=4900.

func preview_frame() -> void:
	var base:=player.global_transform
	view.h_offset=-1.78
	view.fov=47.
	view.global_position=base*Vector3(-4.53+sin(angle_time*.23)*.64,3.5,6.41)
	view.look_at(base*Vector3(0,.18,-.62))

func set_wet(on:bool) -> void:
	super.set_wet(on)
	urban.configure(quality,range_level,on)

func move_to(item:Dictionary,speed_kmh:=0.,keep_cab:=false) -> void:
	if item.kind=="marine":
		spawn(item.metre,item.back,speed_kmh,0.,not keep_cab)
	else:
		cancel_test()
		if is_instance_valid(practice):practice.free()
		practice=null
		position_cab(false)
		driver.reset()
		driver.still_holding=speed_kmh<.1
		elapsed=0.
		last_stop=0.
		test_peak=0.
		hits=0
		challenge=0
		hud.pickup=false
		hud.mode="FREE DRIVE"
		hud.challenge=""
		hud.challenge_color=hud.SUN
		hud.temporary=0.
		boundary_toast=false
		station=0.
		lateral=0.
		on_return=bool(item.back)
		flip_time=0.
		on_streets=true
		urban.teleport(item.transform.origin)
		player.place(item.transform,speed_kmh/3.6)
		if driver.still_holding:player.controls(0,1,0)
		if chase.target:chase.snap()
		recovered.emit(station,on_return)
	urban.tick(.0)
	last_safe=item.duplicate()
	side_clock=0.

func restart_at_road(reverse_heading:bool) -> void:
	var guard:=picker.guard
	var clear:Dictionary={}
	if on_streets or not urban.near_coast:
		clear=guard.nearest(Guard.xz(player.global_position),on_return,player,-player.global_basis.z,player.global_position.y-player.spec.cg_height)
		if clear.is_empty() and not last_safe.is_empty() and guard.recheck(last_safe,player):clear=last_safe
		if not clear.is_empty() and reverse_heading:
			if not clear.can_flip:
				hud.display("One way   ·   Use G to choose another road")
				return
			clear=guard.reverse(clear,player)
	else:clear=guard.station(station,not on_return if reverse_heading else on_return,player)
	if clear.is_empty():
		hud.display("Road occupied   ·   G    Change location")
		return
	world_resets+=1
	move_to(clear,0.,true)
	hud.display("Turned around" if reverse_heading else "Back on the road")

func street_position(dt:float) -> bool:
	urban.tick(dt)
	if guide.active():guide.tick(dt,player.global_transform,urban.streets.mode)
	if not urban.near_coast and challenge==0 and not practice:
		on_streets=true
		side_clock+=dt
		hud.odometer+=player.speed*dt
		var local:=urban.sampled
		if not local.is_empty():
			lateral=local.side
			station=local.d
			var edge:=int(local.edge)
			on_return=urban.streets.opposite(edge)>=0 and edge>urban.streets.opposite(edge)
		hud.s=station
		hud.lateral=lateral
		var floor_error:=absf(player.global_position.y)>24.
		var stranded:bool=local.is_empty() or (local.distance>31.)
		if player.global_basis.y.y<.17 or floor_error or stranded:
			flip_time+=dt
			if flip_time>2.5 or floor_error:
				command(KEY_R)
				flip_time=0.
		else:flip_time=0.
		return true
	if on_streets:
		station=course.nearest(player.global_position).x
		on_streets=false
		side_clock=0.
	return false
