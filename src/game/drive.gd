extends Node3D
## Shared director. Location, chassis dynamics, driver and view can be replaced
## independently. Only placement, recovery and test restarts teleport a body.
const Car = preload("res://src/vehicle/car.gd")
const Hatch = preload("res://src/vehicle/hatch_art.gd")
const Road = preload("res://src/world/road.gd")
const Course = preload("res://src/world/course.gd")
const Boulevard = preload("res://src/world/boulevard.gd")
const Hills = preload("res://src/world/hills.gd")
const Marine = preload("res://src/world/marine.gd")
const Light = preload("res://src/presentation/light.gd")
const MotorAudio = preload("res://src/presentation/motor_audio.gd")
const Chase = preload("res://src/presentation/chase.gd")
const HUD = preload("res://src/presentation/hud.gd")
const Driver = preload("res://src/game/driver.gd")
const Bindings = preload("res://src/game/controls.gd")
const Study = preload("res://src/locations.tscn")
signal route_loaded(key:String)
signal recovered(station:float, returning:bool)
var graphics := true
var initial_route := "marine"
var player := Car.new()
var motor:MotorAudio
var taxi := Car.new()
var driver := Driver.new()
var chase := Chase.new()
var hud := HUD.new()
var ui := CanvasLayer.new()
var lamps: Light
var course: Course
var road: Road
var area: Node3D
var study: Node2D
var station := 0.0
var lateral := 0.0
var flip_time := 0.0
var challenge := 0
var elapsed := 0.0
var braking_from := Vector3.ZERO
var test_peak := 0.0
var last_stop := 0.0
var hits := 0
var hold_taxi := true
var boundary_toast := false
var on_return := false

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
	area=Node3D.new()
	area.name=key.capitalize()
	add_child(area)
	course = Course.new(key)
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
			var mountains:=Hills.new()
			area.add_child(mountains)
			mountains.setup(road)
	else:
		lamps.free()
	hud.track=course
	set_wet(hud.wet)
	route_loaded.emit(key)

func set_wet(on:bool) -> void:
	hud.wet=on
	player.mu_factor=.605 if on else 1.
	taxi.mu_factor=player.mu_factor
	road.tar.set_shader_parameter("rain",float(on))

func spawn(m:float, back:=false, speed_kmh:=0., extra:=0., reset_other:=true) -> void:
	station=clampf(m,9.,course.length-9.)
	lateral=course.lane(station,back,extra)
	on_return=back
	flip_time=0.
	hits=0
	challenge=0
	elapsed=0.
	last_stop=0.
	test_peak=0.
	boundary_toast=false
	driver.reset()
	driver.still_holding=speed_kmh<.1
	player.place(course.spawn(station,back,extra,player.spec.cg_height),speed_kmh/3.6)
	if driver.still_holding: player.controls(0,1,0)
	if reset_other or taxi.global_position.distance_to(player.global_position)<8.0:
		var s := clampf(station+(-83. if back else 83.),11.,course.length-11.)
		if absf(s-station)<42: s=station+(82. if back else -82.)
		# The cab waits by the opposite kerb, leaving the player's line clear.
		var offset:=0.0
		if not course.mountain:
			var edge := -course.value(course.left,s)+1.32 if back else course.value(course.other,s)+course.value(course.right,s)-1.32
			offset=edge-course.lane(s,not back)
		taxi.place(course.spawn(s,not back,offset,taxi.spec.cg_height))
		taxi.controls(0,1,0)
		hold_taxi=true
	hud.s=station
	hud.lateral=lateral
	hud.temporary=0
	hud.mode="FREE DRIVE"
	hud.challenge=""
	hud.challenge_color=hud.SUN
	if chase.target: chase.snap()
	recovered.emit(station,back)

func set_pause(on:bool) -> void:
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
	if k in [KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6,KEY_R,KEY_T]:
		set_pause(false)
	match k:
		KEY_R,KEY_T:
			var returning := on_return if k==KEY_R else not on_return
			var m := clampf(station,13.,course.length-13.)
			spawn(m,returning,0,0,false)
			hud.display("Turned around" if k==KEY_T else "Back on the road")
		KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6:
			if (k==KEY_3)!=course.mountain: load_road("jibhi" if k==KEY_3 else "marine")
			if k==KEY_1 or k==KEY_3:
				spawn(course.start_at)
			elif k==KEY_2:
				spawn(course.mark(137188112)+83.,true)
			else:
				start_trial(k-KEY_1+1)
			hud.odometer=0.
		KEY_C: hud.display(chase.next_view())
		KEY_H: hud.quiet=not hud.quiet
		KEY_F3: hud.diagnostic=not hud.diagnostic
		KEY_M:
			hud.muted=not hud.muted
			AudioServer.set_bus_mute(0,hud.muted)
			hud.display("Sound off" if hud.muted else "Sound on")
		KEY_P:
			hud.economy=not hud.economy
			if graphics: lamps.economy(hud.economy)
			get_viewport().msaa_3d = Viewport.MSAA_DISABLED if hud.economy else Viewport.MSAA_2X
			get_viewport().scaling_3d_scale=.78 if hud.economy else 1.
			hud.display("Economy graphics" if hud.economy else "Quality graphics")
		KEY_V:
			set_wet(not hud.wet)
			hud.display("Wet grip" if hud.wet else "Dry grip")

func start_trial(test:int) -> void:
	var at:=258.0
	if test==4:
		spawn(at,false,40.)
		taxi.place(course.spawn(at+16.,false,0.,taxi.spec.cg_height),10./3.6)
		hold_taxi=false
		hud.mode="CONTACT    /    40 + 10 KM/H"
		hud.challenge="Coasting to impact"
	elif test==5:
		spawn(at,false,60.)
		braking_from=player.global_position
		player.controls(0,1,0)
		hud.mode="BRAKING    /    60 KM/H"
		hud.challenge="Full pedal"
	else:
		spawn(at,false,30.,-.62)
		var tr:=player.global_transform
		tr.basis=tr.basis.rotated(Vector3.UP,deg_to_rad(7.))
		player.place(tr,30./3.6)
		chase.snap()
		hud.mode="KERB    /    127 MM"
		hud.challenge="Approaching at 7°"
	challenge=test

func _on_struck(_body:Object,_zone:String,impulse:float,_at:Vector3) -> void:
	chase.jolt=clampf(impulse/3800.,.07,1.)
	hits+=1

func trial_step() -> void:
	if challenge==4:
		if hits:
			hud.challenge="%d N·s   ·   %s"%[roundi(player.impact_peak),player.impact_zone]
			hud.challenge_color=hud.MINT
		player.controls(0,float(elapsed>2.35),0)
		taxi.controls(0,float(elapsed>2.35),0)
	elif challenge==5:
		player.controls(0,1,0)
		if last_stop==0. and elapsed>.1 and player.speed<.1:
			last_stop=elapsed
			hud.challenge_color=hud.MINT
		if last_stop==0. or last_stop==elapsed:
			var m := player.global_position.distance_to(braking_from)
			hud.challenge="%.2f m    /    %.2f s    ·    %s"%[m,elapsed,"Wet" if hud.wet else "Dry"]
	else:
		player.controls(0,float(elapsed>1.65),0)
		var wheel := player.wheels[0]
		test_peak=maxf(test_peak,wheel.compression-player.spec.droop(true))
		if test_peak>.008:
			hud.challenge="Left front   +%d mm   ·   peak bump"%roundi(test_peak*1000.)
			hud.challenge_color=hud.MINT
	if elapsed>5.5 or driver.gas>.1 or driver.slow>.1 or absf(driver.steer)>.1 or driver.park>0:
		challenge=0
		driver.still_holding=player.speed<.4
		hold_taxi=true
		hud.mode="FREE DRIVE"

func _physics_process(dt:float) -> void:
	elapsed+=dt
	if motor:
		motor.hill=course.mountain
		motor.bonnet=chase.mode==2
	driver.read()
	if hold_taxi: taxi.controls(0,1,0)
	if challenge!=0:
		trial_step()
	else:
		driver.apply(player,dt)
	var near := course.nearest(player.global_position,station)
	station=near.x
	lateral=near.y
	var axis := course.basis_at(station)
	var dot_z := axis.z.dot(player.global_basis.z)
	if absf(dot_z)>.42: on_return=dot_z<0
	hud.s=station
	hud.lateral=lateral
	hud.odometer+=player.speed*dt
	var remaining := station if on_return else course.length-station
	if remaining<90 and not boundary_toast:
		hud.display("End of section ahead    ·    T    Turn around",4.)
		boundary_toast=true
	elif remaining>125:
		boundary_toast=false
	var difference := absf(player.global_position.y-course.at(station).y)
	if player.global_basis.y.y<.17 or difference>6. or absf(lateral)>42:
		flip_time+=dt
		if flip_time>2.1 or difference>15.: command(KEY_R)
	else:
		flip_time=0.
	chase.rear_view=Input.is_physical_key_pressed(KEY_Q) or (driver.joystick>=0 and Input.is_joy_button_pressed(driver.joystick,JOY_BUTTON_RIGHT_SHOULDER))
