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
	check(game.page=="studio","Mouse garage" if rendered else "Garage")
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
	check(game.page=="studio" and not paused and game.player.freeze,"Return to garage")
	game.action("back")
	check(game.page=="title" and game.fleet.swatch()==3,"Remember colour")
	if file:file.close()
	print("V1_FLOW_",("OK" if failed==0 else "FAIL")," checks=",count," failed=",failed)
	if game.motor:game.motor.silence()
	if game.soundscape:game.soundscape.stop()
	await frames(6)
	quit(int(failed>0))
