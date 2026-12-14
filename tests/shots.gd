extends SceneTree
## Run under a real display and supply an output directory followed by shot IDs.
const Drive = preload("res://src/game/drive.gd")
var game: Drive
var folder: String
var shots := ["launch","deco","bay","hill"]
var count := 0

func _initialize() -> void:
	call_deferred("run")

func pin(s:float,x:float,y:float,to_s:float,to_x:float,to_y:float,fov:float) -> void:
	var w:=game.course
	var tr:=Transform3D(Basis.IDENTITY,w.at(s,x,y))
	game.chase.fixed=true
	game.chase.fixed_pose=tr.looking_at(w.at(to_s,to_x,to_y),Vector3.UP)
	game.chase.fixed_fov=fov

func shot(key:String) -> void:
	# Leave the study view before using the driving shortcuts. The study
	# consumes other keys while open. Check state before every capture.
	game.set_pause(false)
	var hill_shot:=key.begins_with("hill") or key.begins_with("ridge")
	if game.course.mountain!=hill_shot:
		game.command(KEY_3 if hill_shot else KEY_1)
	if game.course.mountain!=hill_shot:
		printerr("FAIL wrong region for ",key)
		quit(1)
		await process_frame
		return
	game.hud.run_age=15.
	game.hud.diagnostic=false
	game.hud.quiet=false
	game.chase.mode=0
	game.spawn(game.course.start_at)
	var w:=game.course
	match key:
		"launch": game.hud.run_age=0.
		"nose","rim":
			game.spawn(1075.,true)
			var x:=w.lane(1075.,true)
			if key=="nose":
				pin(1069.8,x-3.55,1.01,1075.3,x+.03,.84,25.1)
			else:
				pin(1072.5,x-2.64,.50,1073.9,x-.66,.44,22.6)
			game.hud.quiet=true
		"rear":
			game.spawn(862.,false,0.,-3.15)
			var x:=w.lane(862.,false,-3.15)
			pin(857.4,x+4.1,1.14,861.82,x,.81,26.1)
			game.hud.quiet=true
		"shore":
			game.spawn(2319.)
			pin(2327.,-3.,1.53,2417.,-26.,4.,61.)
			game.hud.quiet=true
		"ridgeview":
			game.spawn(92.)
			pin(100.,-1.53,1.53,153.,-4.2,5.4,56.)
			game.hud.quiet=true
		"hillpair":
			game.spawn(42.,false,16.)
			game.taxi.place(w.spawn(53.,true),4.5)
			pin(35.,.45,2.05,52.,.35,1.38,41.)
			game.hud.quiet=true
		"hotel":
			pin(242.,-3.3,1.53,334.,50.,40.,61.)
			game.hud.quiet=true
		"deco": game.command(KEY_2)
		"soona":
			game.spawn(1037.,true)
			pin(1036.,-6.4,1.53,993.,34.,13.65,46.)
			game.hud.quiet=true
		"book": game.set_pause(true)
		"telemetry": game.hud.diagnostic=true
		"study": game.command(KEY_G)
		"seaside":
			game.spawn(1475.)
			game.chase.pinned=true
			game.chase.orbit=.88
		"bay": game.spawn(2358.)
		"sun": game.spawn(3310.)
		"water":
			game.spawn(862.,false,0.,-3.15)
			game.chase.pinned=true
			game.chase.orbit=1.17
			game.chase.elevation=-.8
			game.hud.quiet=true
		"hill": game.spawn(35.)
		"hillcafe":
			game.spawn(30.)
			pin(34.,-1.31,1.53,59.,-7.65,3.85,49.)
			game.hud.quiet=true
		"hillalm":
			game.spawn(w.length-455.,true)
			pin(w.length-489.,1.47,1.53,w.length-541.,4.,2.6,60.)
			game.hud.quiet=true
		"hillturn": game.spawn(w.slots[2])
		"hillhigh": game.spawn(w.length-546.,true)
		"hilltop": game.spawn(w.length-125.)
		"hillbridge": game.spawn(126.)
		"hillroad": game.spawn(2577.)
		"pickup": game.command(KEY_7)
		"bonnet":
			game.chase.mode=2
			game.spawn(2700.,false,57.)
		"hillhood":
			game.chase.mode=2
			game.spawn(150.,false,32.)
		"pickupclose":
			game.command(KEY_7)
			var d:=game.practice.station+20.
			var tr:=w.spawn(d,true,game.practice.lane(d)-w.lane(d,true))
			game.player.place(tr,6.)
			game.chase.snap()
		"impact": game.command(KEY_4)
		"kerb": game.command(KEY_6)
		"brake": game.command(KEY_5)
		_:
			printerr("FAIL unknown shot ",key)
			quit(1)
			await process_frame
			return
	for i in range(4): await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := folder.path_join(key+".jpg")
	var err := image.save_jpg(path,.96)
	print("SHOT ",key," ",image.get_size()," ",err," primitives=",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)," calls=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	if err: quit(1); return
	count+=1

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or DisplayServer.get_name()=="headless":
		print("Pass an output directory and run with a display")
		quit(2)
		return
	folder=args[0]
	DirAccess.make_dir_recursive_absolute(folder)
	if args.size()>1: shots=Array(args.slice(1))
	game = Drive.new()
	game.initial_route="jibhi" if shots[0].begins_with("hill") else "marine"
	root.add_child(game)
	for key in shots:
		await shot(key)
	print("SHOTS_READY ",count)
	quit()
