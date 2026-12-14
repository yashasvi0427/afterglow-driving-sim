extends SceneTree
## Headless interaction replay. Change process cadence without changing
## the 120 Hz schedule of key presses or the four-wheel solver.
const Drive=preload("res://src/game/drive.gd")
var g:Drive
var failures:Array[String]=[]
var checks:=0
var metrics:={}
var resets:=0
var trace:Array=[]
var cadence:=0

func _initialize() -> void:
	call_deferred("exercise")

func verify(ok:bool,rule:String) -> void:
	checks+=1
	if not ok:
		printerr("FAIL ",rule)
		failures.append(rule)

func key(code:Key,down:bool) -> void:
	var input:=InputEventKey.new()
	input.keycode=code
	input.physical_keycode=code
	input.pressed=down
	Input.parse_input_event(input)
	Input.flush_buffered_events()

func press(code:Key) -> void:
	key(code,true)
	key(code,false)

func pad(code:JoyButton) -> void:
	var input:=InputEventJoypadButton.new()
	input.button_index=code
	input.pressed=true
	Input.parse_input_event(input)
	Input.flush_buffered_events()
	input=input.duplicate()
	input.pressed=false
	Input.parse_input_event(input)
	Input.flush_buffered_events()

func steering() -> void:
	# Arrow-key lane correction followed by a full stop. The front wheels
	# should build angle, swap lock, return to centre and stay released.
	var right:=0.
	var left:=0.
	var lateral:=0.
	var peak:=0.
	var slip:=0.
	var rack_rate:=0.
	var car:=g.player
	var previous:=0.
	for i in range(804):
		match i:
			0:key(KEY_UP,true)
			348:key(KEY_RIGHT,true)
			368:key(KEY_RIGHT,false)
			386:key(KEY_LEFT,true)
			406:key(KEY_LEFT,false)
			452:
				key(KEY_UP,false)
				key(KEY_DOWN,true)
			615:key(KEY_SPACE,true)
			710:key(KEY_DOWN,false)
		await physics_frame
		right=maxf(right,car.steer)
		left=minf(left,car.steer)
		peak=maxf(peak,car.speed)
		lateral=maxf(lateral,absf(g.lateral))
		rack_rate=maxf(rack_rate,absf(car.steer-previous)*120.)
		previous=car.steer
		for w in car.wheels:
			slip=maxf(slip,absf(w.side_slip))
		if i%12==11:
			trace.append([i+1,g.station,g.lateral,car.speed,car.steer,car.global_position.y,
				car.angular_velocity.y,car.load_front,car.load_rear])
	key(KEY_SPACE,false)
	verify(peak>11.0 and peak<18.0,"arrow launch")
	verify(left<-.045 and right>.045 and absf(car.steer)<.001,"rack crosses centre")
	verify(rack_rate<=3.31,"rack slew")
	verify(slip<.31 and lateral<3.4 and g.hits==0,"lane correction control")
	verify(car.speed<.12 and car.direction==1,"stop and hold")
	metrics["correction"]={"peak_kmh":peak*3.6,"max_offset_m":lateral,"max_slip_rad":slip,
		"min_steer_rad":left,"max_steer_rad":right,"max_slew_radps":rack_rate,
		"final_kmh":car.speed*3.6,"hits":g.hits}

func operator() -> void:
	press(KEY_R)
	var modes:Array=[]
	for i in range(4):
		press(KEY_C)
		await process_frame
		modes.append(g.chase.mode)
		var gap:=g.chase.global_position.distance_to(g.player.global_position)
		verify(gap>.5 and gap<10. and g.chase.global_basis.is_finite(),"camera distance "+str(i))
	verify(modes==[1,2,3,0],"all views")
	key(KEY_Q,true)
	for i in range(2): await physics_frame
	# process_frame precedes Camera3D._process. Wait through a full draw
	# after the physics pass that latches Q, even at four ticks per draw.
	for i in range(2): await process_frame
	verify(g.chase.rear_view and g.chase.global_basis.z.dot(g.player.global_basis.z)<-.5,"look back")
	key(KEY_Q,false)
	press(KEY_G)
	await process_frame
	press(KEY_TAB)
	await process_frame
	verify(paused and g.study!=null and g.study.mountain,"switch location study")
	press(KEY_G)
	await process_frame
	verify(not paused and g.study==null,"resume from study")
	pad(JOY_BUTTON_START)
	await process_frame
	verify(paused and g.hud.pause_card,"synthetic gamepad pause")
	pad(JOY_BUTTON_DPAD_UP)
	await process_frame
	verify(not paused and g.on_return and g.station>1050.,"gamepad return approach")
	pad(JOY_BUTTON_X)
	verify(g.chase.mode==1,"gamepad camera")
	press(KEY_C)
	press(KEY_C)
	press(KEY_C)
	press(KEY_5)
	key(KEY_UP,true)
	for i in range(10): await physics_frame
	key(KEY_UP,false)
	verify(g.challenge==0 and g.player.throttle>.04,"take over demo")
	press(KEY_7)
	press(KEY_6)
	verify(g.practice==null and g.challenge==6,"switch from practice to trial")
	press(KEY_R)
	verify(g.challenge==0 and g.player.speed<.01 and not g.hud.pickup,"recover cancels trial")
	press(KEY_V)
	press(KEY_M)
	press(KEY_P)
	press(KEY_3)
	for i in range(3): await process_frame
	verify(g.hud.wet and g.hud.economy and g.hud.muted and is_equal_approx(g.taxi.mu_factor,.605) and is_equal_approx(g.player.mu_factor,.605),"settings survive region load")
	verify(g.course.mountain and g.road.track==g.course and g.hud.track==g.course,"scene references swap")
	press(KEY_M)
	press(KEY_P)
	press(KEY_V)
	await guardrail()
	press(KEY_1)
	metrics["camera_cycle"]=modes

func barrier(back:bool) -> void:
	var direction:="south" if back else "north"
	g.spawn(18. if back else g.course.length-18.,back,40.)
	resets=0
	var smallest:=100.
	var strongest_change:=0.
	var max_contacts:=0
	var initial:=g.player.forward_speed
	var prior:=initial
	for i in range(300):
		await physics_frame
		var change:=prior-g.player.forward_speed
		if change>1.:
			print("BARRIER_RESPONSE ",direction," tick ",i," change ",change," from ",prior," contacts ",g.player.contact_count," peak ",g.player.impact_peak)
		prior=g.player.forward_speed
		strongest_change=maxf(strongest_change,change)
		max_contacts=maxi(max_contacts,g.player.contact_count)
		var remaining:=g.station if back else g.course.length-g.station
		smallest=minf(smallest,remaining)
	verify(g.hits==1 and g.player.impact_peak>1500.,"solid closure "+direction)
	var momentum_change:=strongest_change*g.player.mass
	verify(absf(g.player.impact_peak-momentum_change)<.1*momentum_change,"closure momentum "+direction)
	verify(smallest>.65 and resets==0 and g.player.global_basis.y.y>.70,"contained at "+direction)
	metrics[direction]={"min_distance_to_end_m":smallest,"peak_Ns":g.player.impact_peak,
		"hits":g.hits,"automatic_resets":resets,"max_contacts":max_contacts,"max_speed_step_mps":strongest_change,
		"initial_mps":initial,"final_mps":g.player.forward_speed}
	press(KEY_T)
	for i in range(4): await physics_frame
	verify(g.on_return!=back and g.player.speed<.4,"manual return "+direction)

func guardrail() -> void:
	g.spawn(39.,false,35.)
	var pose:=g.player.global_transform
	pose.basis=pose.basis.rotated(pose.basis.y,deg_to_rad(22.))
	g.player.place(pose,35./3.6)
	resets=0
	var outward:=0.
	var changes:=0.
	var prior:=g.player.linear_velocity
	var touched:=0
	for i in range(254):
		await physics_frame
		var now:=g.player.linear_velocity
		changes=maxf(changes,(now-prior).length())
		prior=now
		outward=maxf(outward,-g.lateral)
		touched=maxi(touched,g.player.contact_count)
	verify(touched>0 and changes>.75,"oblique rail contact")
	verify(outward<4.1 and g.player.global_basis.y.y>.6 and resets==0,"rail containment")
	metrics["guardrail"]={"peak_Ns":g.player.impact_peak,"events":g.hits,
		"max_change_mps":changes,"max_offset_m":outward,"max_contacts":touched,"resets":resets}

func recovery() -> void:
	g.spawn(352.)
	for i in range(8): await physics_frame
	resets=0
	var tr:=g.player.global_transform
	tr.origin.y-=18.
	g.player.place(tr)
	for i in range(28): await physics_frame
	verify(resets==1 and absf(g.player.global_position.y-.535)<.08,"single automatic recovery")
	verify(g.player.wheels.all(func(w): return w.touching),"resting after recovery")
	metrics["fall_recoveries"]=resets

func exercise() -> void:
	var args:=OS.get_cmdline_user_args()
	cadence=int(args[1])
	g=Drive.new()
	g.graphics=true
	root.add_child(g)
	g.recovered.connect(func(_m:float,_back:bool): resets+=1)
	for i in range(48): await physics_frame
	await steering()
	await operator()
	await barrier(false)
	await barrier(true)
	await recovery()
	var output:={"physics_hz":Engine.physics_ticks_per_second,"version":Engine.get_version_info().string,
		"fixed_fps":cadence,"checks":checks,"failures":failures,"observations":metrics,
		"columns":"tick,station_m,lateral_m,mps,rack_rad,cg_y_m,yaw_rate_radps,front_N,rear_N","samples":trace}
	var file:=FileAccess.open(args[0].path_join("session%d.json"%cadence),FileAccess.WRITE)
	file.store_line(JSON.stringify(output,"  ",true,false))
	file.close()
	print("SESSION ",cadence," ",checks," checks ",JSON.stringify(metrics))
	if failures.is_empty(): print("SESSION_OK")
	quit(int(not failures.is_empty()))
