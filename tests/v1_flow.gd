extends SceneTree
## Check real event bindings as well as state changes in the production scene.
const Game=preload("res://src/v1/app.gd")
var game:Game
var count:=0
var failed:=0
var file:FileAccess

func _initialize() -> void:
	go.call_deferred()

func check(ok:bool,label:String) -> void:
	count+=1
	if file:file.store_csv_line([str(count),label,"PASS" if ok else "FAIL"])
	if not ok:
		failed+=1
		print("FAIL ",label," page ",game.page)

func key(k:Key) -> void:
	var e:=InputEventKey.new()
	e.pressed=true
	e.keycode=k
	e.physical_keycode=k
	game._input(e)

func pad(button:JoyButton) -> void:
	var e:=InputEventJoypadButton.new()
	e.pressed=true
	e.button_index=button
	game._input(e)

func click(x:float,y:float,id:=MOUSE_BUTTON_LEFT) -> void:
	var e:=InputEventMouseButton.new()
	e.position=Vector2(x,y)
	e.button_index=id
	e.pressed=true
	game._input(e)
	e.pressed=false
	game._input(e)

func frames(n:int) -> void:
	for i in range(n):await process_frame

func go() -> void:
	var args:=OS.get_cmdline_user_args()
	if not args.is_empty():
		file=FileAccess.open(args[0].path_join("journey.csv"),FileAccess.WRITE)
		file.store_csv_line(["index","condition","result"])
	game=Game.new()
	game.testing=true
	root.add_child(game)
	game.driver.override_inputs=true
	await frames(4)
	check(game.page=="title" and game.shell.focus()=="start" and game.player.freeze,"Launch and focus")
	var before:Vector3=game.traffic.get_child(0).global_position
	await frames(5)
	check(game.traffic.get_child(0).global_position.distance_to(before)>.1,"Moving title traffic")
	pad(JOY_BUTTON_DPAD_DOWN)
	pad(JOY_BUTTON_A)
	check(game.page=="settings","Controller settings")
	var preset:=game.quality
	pad(JOY_BUTTON_DPAD_RIGHT)
	check(game.quality==(preset+1)%3,"Controller adjust graphics")
	key(KEY_LEFT)
	check(game.quality==preset,"Keyboard adjust graphics")
	var prev_far:=game.chase.far
	key(KEY_DOWN)
	key(KEY_LEFT)
	check(game.chase.far<prev_far,"Adjust view distance")
	key(KEY_RIGHT)
	var glow:=game.lamps.sun.light_color
	game.action("light")
	check(game.day and game.lamps.sun.light_color!=glow,"Day light")
	game.action("light")
	game.action("wet")
	check(game.hud.wet and game.player.mu_factor<.9,"Rain grip")
	game.action("wet")
	key(KEY_M)
	check(AudioServer.is_bus_mute(0),"Mute")
	key(KEY_M)
	game.action("controls")
	check(game.page=="controls","Open controls")
	key(KEY_ESCAPE)
	key(KEY_ESCAPE)
	await frames(3)
	check(game.page=="title","Back through settings")
	var rendered:=DisplayServer.get_name()!="headless"
	if rendered:click(148,491)
	else:game.action("garage")
	check(game.page=="kind","Mouse garage" if rendered else "Garage")
	await frames(2)
	if rendered:click(174,325)
	else:key(KEY_ENTER)
	check(game.page=="studio" and game.fleet.filter_kind=="car","Choose cars")
	var angle:=game.studio.angle
	key(KEY_D)
	check(game.studio.touched and game.studio.angle<angle,"Rotate vehicle")
	for i in range(90):key(KEY_D)
	check(absf(game.studio.angle)<PI,"Wrap rotation")
	click(850,366,MOUSE_BUTTON_WHEEL_UP)
	check(game.studio.zoom<1.,"Zoom with scroll")
	key(KEY_Z)
	check(is_equal_approx(game.studio.zoom,1.) and not game.studio.touched,"Home view")
	await frames(3)
	if rendered:click(79+58*3,503)
	else:game.action("paint:3")
	check(game.fleet.swatch()==3,"Pick paint by mouse" if rendered else "Pick paint")
	pad(JOY_BUTTON_X)
	check(not game.body.lamps_on and not game.beam.visible,"Lamp switch off")
	key(KEY_L)
	check(game.body.lamps_on and game.beam.visible,"Lamp switch on")
	pad(JOY_BUTTON_Y)
	await frames(22)
	check(game.rev_time>.1 and game.player.rpm>game.player.spec.idle_rpm*1.4,"Rev animation")
	game.shell.pick("select")
	key(KEY_ENTER)
	check(game.page=="city","Choose current vehicle")
	pad(JOY_BUTTON_A)
	check(game.page=="locations","Select Mumbai")
	await frames(4)
	var sheet:=game.picker
	check(sheet.chart.loaded and sheet.dests.size()>=33 and sheet.base.visible,"Prepared citywide underlay")
	if rendered:
		check(sheet.chart.draw_batches>0 and sheet.frame.get_texture().get_size().x>380,"Chart and camera preview")
		click(806,46)
		check(sheet.zoom<.018,"Whole-city button")
		await frames(3)
		click(171,158)
		for letter in "Churchgate":
			var typed:=InputEventKey.new()
			typed.pressed=true
			typed.unicode=letter.unicode_at(0)
			game._input(typed)
		await frames(2)
		click(177,249)
		check(sheet.selected==1 and sheet.text_query=="Churchgate","Search and click result")
		sheet.close_search()
		await frames(2)
		var backwards:=game.launch_back
		click(293,579)
		check(game.launch_back!=backwards,"Reverse on map")
		click(293,579)
		await frames(2)
		var zoom:=sheet.zoom
		click(1210,226)
		check(sheet.zoom>zoom,"Zoom button")
		var where:=sheet.world(Vector2(616,384))
		click(616,384)
		check(sheet.pick_at.distance_to(where)<.1 and not sheet.current.is_empty(),"Drop pin by mouse")
	pad(JOY_BUTTON_X)
	check(sheet.changed and sheet.guard.recheck(sheet.current,game.player),"Controller drop and safe sample")
	for i in range(game.locations.size()):
		game.action("point:%d"%i)
		for side in range(2):
			game.action("direction")
			var d:float=game.locations[i][1]
			var standard:=game.course.spawn(d,game.launch_back)
			check(game.player.global_position.distance_to(standard.origin)<.02 and game.player.global_basis.z.dot(standard.basis.z)>.99,"Location %d direction %d"%[i,side])
	game.action("point:0")
	key(KEY_ENTER)
	check(game.page=="descent" and not game.hud.visible,"Before handoff")
	await frames(78)
	check(game.page=="drive" and not game.player.freeze and game.chase.current and game.hud.visible,"Camera and HUD handoff")
	check(game.player.speed<.15 and game.player.wheels.all(func(w):return w.touching),"Hold stationary")
	pad(JOY_BUTTON_BACK)
	await frames(2)
	check(game.page=="locations" and game.picker.live and paused,"Controller opens map")
	pad(JOY_BUTTON_B)
	check(game.page=="drive" and not paused and not game.picker.base.visible,"Controller closes map")
	game.driver.manual(1,0,0)
	await frames(52)
	check(game.player.speed>3. and game.station>game.locations[0][1]+1.,"Physical drive")
	key(KEY_C)
	check(game.chase.mode==1,"Cycle camera")
	key(KEY_3)
	check(game.page=="drive" and not game.course.mountain,"Mumbai only")
	pad(JOY_BUTTON_START)
	var parked:=game.player.global_position
	await frames(7)
	check(game.page=="pause" and game.player.global_position.is_equal_approx(parked),"Pause freezes player")
	game.action("settings")
	game.action("controls")
	key(KEY_ESCAPE)
	key(KEY_ESCAPE)
	check(game.page=="pause" and paused,"Return to pause")
	pad(JOY_BUTTON_B)
	check(game.page=="drive" and not paused,"Resume via controller")
	key(KEY_R)
	game.driver.manual(0,0,0)
	await frames(8)
	check(game.player.speed<.4,"Reset to road")
	game.density=0
	key(KEY_1)
	check(not game.taxi.visible and game.taxi.freeze and game.taxi.global_position.y< -200.,"Traffic off persists on road reset")
	key(KEY_4)
	check(not game.taxi.freeze and game.taxi.visible,"Contact test uses second body when traffic off")
	key(KEY_R)
	check(not game.taxi.visible and game.taxi.freeze,"Contact reset respects traffic setting")
	game.density=2
	key(KEY_1)
	check(game.taxi.visible and not game.taxi.freeze,"Traffic restored")
	key(KEY_ESCAPE)
	game.action("garage")
	check(game.page=="kind" and not paused,"Pause to category")
	game.action("car")
	check(game.page=="studio" and not paused and game.player.freeze,"Return to garage")
	game.action("back")
	game.action("back")
	check(game.page=="title" and game.fleet.swatch()==3,"Remember colour")
	await garage_events()
	await riding_events(rendered)
	if file:file.close()
	print("V1_FLOW_",("OK" if failed==0 else "FAIL")," checks=",count," failed=",failed)
	if game.motor:game.motor.silence()
	if game.soundscape:game.soundscape.stop()
	await frames(6)
	quit(int(failed>0))

func garage_events() -> void:
	game.action("garage")
	pad(JOY_BUTTON_A)
	pad(JOY_BUTTON_RIGHT_SHOULDER)
	check(game.fleet.index==1,"Shoulder changes vehicle")
	key(KEY_BRACKETLEFT)
	check(game.fleet.index==0 and game.fleet.swatch()==3,"Paint remembered per body")
	key(KEY_X)
	check(game.page=="compare","Compare")
	key(KEY_RIGHT)
	key(KEY_ENTER)
	check(game.page=="studio" and game.fleet.index==1,"Choose via comparison")
	for id in game.fleet.entries("car"):
		if game.page!="studio":game.open_studio()
		game.change_model(id)
		var spec:=game.fleet.selected()
		var prefix:String=spec.id+" "
		await frames(2)
		check(game.player.spec.code==spec.id and game.player.mass==spec.kg,prefix+"identity and mass")
		check(game.body.hubs.size()==4 and game.player.wheels.size()==4,prefix+"visual and physical wheels")
		key(KEY_P)
		var paint:Color=game.body.get_node("Pressed panels").mesh.surface_get_material(0).get_shader_parameter("pigment")
		check(paint.is_equal_approx(game.fleet.paint()),prefix+"render paint sync")
		var initial:bool=game.body.lamps_on
		key(KEY_L)
		await frames(2)
		check(game.body.night_piece.visible!=initial and game.beam.visible!=initial,prefix+"headlights")
		key(KEY_L)
		game.action("select")
		game.action("city")
		game.action("begin")
		game.descent_time=2.376
		await frames(4)
		check(game.page=="drive" and game.player.wheels[0].touching,prefix+"enters drive")
		for k in range(6):
			key(KEY_C)
			if k==3:await frames(2)
			check(game.chase.mode==(k+1)%6 and game.chase.global_position.is_finite(),prefix+"camera %d"%k)
			if k==3:check(game.cabin.visible and not game.chase.get_cull_mask_value(2),prefix+"interior active")
		await frames(1)
		check(not game.cabin.visible and game.chase.get_cull_mask_value(2),prefix+"exterior restored")
		game.driver.manual(1.,0.,0.)
		await frames(7)
		check(game.player.throttle>.1 and game.hud.fuel_ratio<1.,prefix+"engine response")
		game.driver.manual(0.,0.,0.)
		key(KEY_ESCAPE)
		game.action("garage")
	game.change_model(0)
	pad(JOY_BUTTON_LEFT_SHOULDER)
	check(game.fleet.index==game.fleet.entries("car").back(),"Shoulder wraps cars")
	game.change_model(0)

func riding_events(rendered:bool) -> void:
	game.open_title()
	key(KEY_ENTER)
	check(game.page=="kind" and game.shell.focus()=="car","Start leads to category choice")
	await frames(3)
	if rendered:click(176,469)
	else:
		pad(JOY_BUTTON_DPAD_DOWN)
		pad(JOY_BUTTON_A)
	var pool:=game.fleet.entries("bike")
	check(game.page=="studio" and game.fleet.filter_kind=="bike" and game.fleet.index==pool.front(),"Motorcycle category")
	pad(JOY_BUTTON_LEFT_SHOULDER)
	check(game.fleet.index==pool.back(),"Wrap bikes separately")
	key(KEY_X)
	check(game.page=="compare" and game.shell.actions.size()==pool.size(),"Only bikes in comparison")
	key(KEY_RIGHT)
	key(KEY_ENTER)
	check(game.fleet.index==pool.front(),"Table wraps to first motorcycle")
	for id in pool:
		game.change_model(id)
		var spec:=game.fleet.selected()
		var prefix:String=spec.id+" "
		var cycle=game.player
		var art=game.body
		await frames(3)
		check(art.hubs.size()==2 and cycle.wheels.size()==2,prefix+"two physical wheels and rims")
		check(cycle.mass==spec.kg and art.bike==cycle,prefix+"mass and matching art")
		check(art.springs.size()==(1 if spec.id in ["vega","ghat","kaze"] else 2),prefix+"damper layout")
		check(not art.rider.visible,prefix+"unobstructed garage")
		key(KEY_U)
		key(KEY_P)
		key(KEY_L)
		await frames(3)
		check(not art.night_piece.visible and not game.beam.visible,prefix+"lamps off")
		check(art.paint_surface.get_shader_parameter("pigment").is_equal_approx(game.fleet.paint()),prefix+"colour")
		check(art.rider.visible and art.rider.boot_left.y<.09 and art.rider.boot_right.y<.09,prefix+"feet down at rest")
		key(KEY_U)
		key(KEY_L)
		game.action("select")
		game.action("city")
		game.action("begin")
		game.descent_time=2.376
		await frames(6)
		check(game.page=="drive" and cycle.wheels.all(func(w):return w.touching) and art.rider.visible,prefix+"launch, balance, rider")
		check(cycle.assist and cycle.spec.electronics,prefix+"aids enabled")
		key(KEY_ESCAPE)
		game.action("settings")
		game.action("assists")
		check(not cycle.assist and not cycle.spec.electronics,prefix+"toggle aids")
		game.action("assists")
		key(KEY_ESCAPE)
		key(KEY_ESCAPE)
		game.spawn(852.,false,48.)
		game.driver.manual(.15,0,.428)
		await frames(17)
		check(not cycle.fallen and cycle.bank>.035 and cycle.rider_side>.01,prefix+"active lean and rider movement")
		if art.mono:
			var lower:Vector3=art.springs[0].transform*Vector3.UP
			var expected:Vector3=art.frame_pin(.0).lerp(art.calipers[1].position,.242)
			check(lower.distance_to(expected)<.001,prefix+"damper follows rear linkage")
		for chain in range(2):
			var end:Vector3=art.drive_rows[chain].transform*Vector3.UP
			var axis:Vector3=art.calipers[1].position+Vector3.RIGHT*art.sprocket.x
			check(absf(end.distance_to(axis)-.106)<.001,prefix+"rear sprocket strand %d"%chain)
		check(art.rider.resting<.03 and art.rider.boot_left.y>.30 and art.rider.boot_right.y>.30,prefix+"boots on pegs in motion")
		for side in range(2):
			check(art.rider.gloves[side].distance_to(art.grips[side])<.021,prefix+"grip %d"%side)
			check(absf(art.calipers[side].position.y+cycle.wheels[side].length-cycle.spec.cg_height)<.016,prefix+"suspension linkage %d"%side)
		check(absf(float(art.speed_text.text)-cycle.speed*3.6)<2.5 and int(art.gear_text.text)==cycle.gear,prefix+"instruments")
		game.driver.manual(0,.62,0)
		await frames(4)
		check(art.brake_piece.visible and cycle.rear_pressure>0. and cycle.front_pressure>0.,prefix+"stop lamps and both brakes")
		for k in range(6):
			pad(JOY_BUTTON_X)
			if k==1 or k==3:
				await frames(3)
				check(art.first_person and game.chase.get_cull_mask_value(4) and art.rider.arms[0].glove.layers==8,prefix+"hand visibility %d"%k)
				if rendered:check(art.mirror_frames>0 and art.mirrors[0].visible and art.mirrors[1].visible,prefix+"live mirrors %d"%k)
			check(game.chase.mode==(k+1)%6 and game.chase.get_cull_mask_value(3)==(game.chase.mode not in [2,4]) and game.chase.global_position.is_finite(),prefix+"camera layer %d"%k)
		cycle.lose_balance("test")
		await frames(2)
		check(game.alerted and cycle.fallen,prefix+"recovery prompt")
		pad(JOY_BUTTON_Y)
		await frames(5)
		check(not cycle.fallen and cycle.speed<.5,prefix+"reset after fall")
		game.driver.manual(0,0,0)
		key(KEY_ESCAPE)
		game.action("garage")
		game.action("bike")
	game.back()
	game.action("car")
	check(game.page=="studio" and game.fleet.index==0 and game.cabin!=null,"Return to previous car")
	game.back()
	game.action("bike")
	check(game.fleet.index==pool.back(),"Remember most recent bike")
	game.open_title()
