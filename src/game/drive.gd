extends "res://src/game/session.gd"
## Original two-region development and comparison scene.
const Hills = preload("res://src/world/hills.gd")
const Study = preload("res://src/locations.tscn")
var initial_route := "marine"
var mountains: Hills
var study: Node2D

func _init() -> void:
	hud.free()
	hud=preload("res://src/game/study_hud.gd").new()

func _ready() -> void:
	load_road(initial_route)
	player.name = "Kiran"
	taxi.name = "Kaali Peeli"
	add_child(player)
	add_child(taxi)
	if graphics:
		Hatch.new().attach(player)
		Hatch.new().attach(taxi,true)
		if DisplayServer.get_name()!="headless":
			motor=MotorAudio.new()
			add_child(motor)
			motor.start(player)
	add_child(chase)
	hud.car=player
	add_child(ui)
	ui.add_child(hud)
	player.struck.connect(_on_struck)
	var keys := Bindings.new()
	keys.shortcut.connect(command)
	keys.drag.connect(pointer)
	keys.gamepad.connect(func(id:int): driver.joystick=id)
	add_child(keys)
	spawn(course.start_at)
	chase.bind(player)
	print("AFTERGLOW_DRIVE_READY ",course.route_name," ",snappedf(course.length,.01)," m")

func load_road(key:String) -> void:
	if area: area.free()
	mountains=null
	area=Node3D.new()
	area.name=key.capitalize()
	add_child(area)
	course = Course.new(key)
	if course.mountain:
		course.city="HIMACHAL PRADESH"
		course.route_name="NH 305"
		course.lower_place="Jibhi"
		course.upper_place="Shoja"
		course.slope_name="Jalori climb"
	road = Road.new()
	area.add_child(road)
	road.generate(course,graphics)
	lamps=Light.new()
	if graphics:
		area.add_child(lamps)
		lamps.setup(course.mountain)
		lamps.economy(hud.economy)
		if not course.mountain:
			var city:=Marine.new()
			area.add_child(city)
			city.generate(course)
			var boulevard:=Boulevard.new()
			area.add_child(boulevard)
			boulevard.setup(road)
		else:
			mountains=Hills.new()
			area.add_child(mountains)
			mountains.setup(road)
			mountains.forest.economy(hud.economy)
	else:
		lamps.free()
	hud.track=course
	set_wet(hud.wet)
	route_loaded.emit(key)

func set_pause(on:bool) -> void:
	if on: cancel_test()
	if study:
		study.queue_free()
		study=null
		hud.hud_mask=false
	hud.pause_card=on
	get_tree().paused=on
	chase.dragging=false

func study_view() -> void:
	if study:
		set_pause(false)
		return
	set_pause(true)
	study=Study.instantiate()
	study.process_mode=PROCESS_MODE_ALWAYS
	study.mountain=course.mountain
	hud.hud_mask=true
	ui.add_child(study)

func pointer(event:InputEvent) -> void:
	if not get_tree().paused: chase.pointer(event)

func command(k:Key) -> void:
	if k==KEY_G:
		study_view()
		return
	if k in [KEY_ESCAPE,KEY_F1]:
		set_pause(not get_tree().paused)
		return
	if study: return
	if k in [KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6,KEY_7,KEY_R,KEY_T]:
		set_pause(false)
	match k:
		KEY_R,KEY_T:
			var returning := on_return if k==KEY_R else not on_return
			var m := clampf(station,13.,course.length-13.)
			spawn(m,returning,0,0,false)
			hud.display("Turned around" if k==KEY_T else "Back on the road")
		KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6,KEY_7:
			if (k==KEY_3)!=course.mountain: load_road("jibhi" if k==KEY_3 else "marine")
			if k==KEY_1 or k==KEY_3:
				spawn(course.start_at)
			elif k==KEY_7:
				start_pickup()
			elif k==KEY_2:
				spawn(course.mark(137188112)+83.,true)
			else:
				start_trial(k-KEY_1+1)
			hud.odometer=0.
		KEY_B:
			set_pause(false)
			hud.quiet=false
			if recorder.on:
				hud.display(recorder.end(station),6.)
				hud.timing=""
			else:
				recorder.begin(get_viewport(),course.route_name,station,hud.economy)
		KEY_F:
			cancel_test()
			if DisplayServer.get_name()!="headless":
				var current_mode:=DisplayServer.window_get_mode()
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if current_mode in [DisplayServer.WINDOW_MODE_FULLSCREEN,DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN] else DisplayServer.WINDOW_MODE_FULLSCREEN)
		KEY_C: hud.display(chase.next_view())
		KEY_H: hud.quiet=not hud.quiet
		KEY_F3: hud.diagnostic=not hud.diagnostic
		KEY_M:
			hud.muted=not hud.muted
			AudioServer.set_bus_mute(0,hud.muted)
			hud.display("Sound off" if hud.muted else "Sound on")
		KEY_P:
			cancel_test()
			hud.economy=not hud.economy
			if graphics: lamps.economy(hud.economy)
			if mountains: mountains.forest.economy(hud.economy)
			get_viewport().msaa_3d = Viewport.MSAA_DISABLED if hud.economy else Viewport.MSAA_2X
			get_viewport().scaling_3d_scale=.78 if hud.economy else 1.
			hud.display("Economy graphics" if hud.economy else "Quality graphics")
		KEY_V:
			set_wet(not hud.wet)
			hud.display("Wet grip" if hud.wet else "Dry grip")
