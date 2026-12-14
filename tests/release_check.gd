extends SceneTree
## Standalone integration harness. Run the release engine in an isolated
## directory with --main-pack and this external script. No test code is
## included in either game data pack. No source fallback is allowed.
var game
var failed:=false
var folder:=""
var label:=""

func _initialize() -> void:
	call_deferred("run")

func verify(value:bool,what:String) -> void:
	if not value:
		failed=true
		printerr("FAIL ",what)
	else: print("RELEASE_TEST ",what)

func key(k:Key,down:bool) -> void:
	var event:=InputEventKey.new()
	event.keycode=k
	event.physical_keycode=k
	event.pressed=down
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func press(k:Key) -> void:
	key(k,true)
	key(k,false)

func capture(slug:String) -> void:
	for i in range(3): await process_frame
	if DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	var pic:=root.get_texture().get_image()
	var target:=folder.path_join(label+"_"+slug+".jpg")
	verify(pic.get_width()>639 and pic.save_jpg(target,.93)==OK,"image "+slug)

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	folder=args[0]
	label=args[1]
	DirAccess.make_dir_recursive_absolute(folder)
	print("RELEASE ",label," ",Engine.get_version_info().string," ",DisplayServer.get_name()," ",root.size)
	verify(Engine.physics_ticks_per_second==120,"120 Hz project settings")
	verify(not FileAccess.file_exists("res://tests/roadcheck.gd") and not FileAccess.file_exists("res://tests/roadcheck.gd.remap"),"no editor tests in export")
	for path in ["data/Afterglow-Locations.geojson","data/roads/marine.json","data/roads/jibhi.json","data/roads/hills.bin","assets/notices/GODOT-LICENSE.txt"]:
		verify(FileAccess.file_exists("res://"+path),"pack "+path)
	var scene=load(ProjectSettings.get_setting("application/run/main_scene"))
	if not scene:
		printerr("FAIL scene")
		quit(1)
		return
	game=scene.instantiate()
	root.add_child(game)
	await capture("launch")
	verify(game.player.mass==1200 and game.course.length>3900.,"main scene and vehicle")
	verify(game.hud.fonts[0].get_string_size("Marine Drive").x>0.,"HUD font")
	key(KEY_W,true)
	for i in range(16): await process_frame
	key(KEY_W,false)
	verify(game.player.speed>.45 and game.station>game.course.start_at,"physical W accelerates")
	press(KEY_2)
	await capture("corner")
	verify(game.on_return and game.station>1050.,"Churchgate")
	press(KEY_3)
	await capture("valley")
	verify(game.course.mountain and game.course.length>7600.,"Jibhi")
	press(KEY_G)
	await capture("study")
	verify(game.study and game.study.points.size()==9,"nine point study")
	press(KEY_G)
	press(KEY_4)
	await capture("trial")
	verify(not paused and not game.course.mountain and game.challenge==4,"resume and two cars")
	press(KEY_7)
	await capture("pickup")
	verify(game.practice and game.hud.pickup,"pickup")
	if not failed: print("PACK_TEST_OK ",label)
	quit(int(failed))
