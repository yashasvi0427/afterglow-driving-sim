extends SceneTree
## Simulate launch selection and collision queries in the production world.
const Game=preload("res://src/v1/app.gd")
const Chart=preload("res://src/v1/chart.gd")
const Guard=preload("res://src/v1/spawn_guard.gd")
var game:Game
var results:String
var cases:=0
var failed:=0
var traces:FileAccess
var report:Dictionary={}
var pins_checked:=0
var max_delta:=0.
var sampled:=0

func _initialize() -> void:
	run.call_deferred()

func frames(n:int) -> void:
	for j in range(n):await process_frame

func expect(ok:bool,description:String) -> void:
	cases+=1
	if not ok:
		failed+=1
		if failed<12:printerr("FAIL ",description)

func keyboard(code:Key,ch:=0) -> void:
	var ev:=InputEventKey.new()
	ev.keycode=code
	ev.physical_keycode=code
	ev.unicode=ch
	ev.pressed=true
	game._input(ev)
	ev.pressed=false
	game._input(ev)

func press(button:JoyButton) -> void:
	var ev:=InputEventJoypadButton.new()
	ev.button_index=button
	ev.pressed=true
	game._input(ev)

func mouse(where:Vector2,button:MouseButton,down:=true) -> void:
	var ev:=InputEventMouseButton.new()
	ev.position=where
	ev.button_index=button
	ev.pressed=down
	game._input(ev)

func identify(name_:String) -> int:
	for i in range(game.picker.dests.size()):
		if game.picker.dests[i].title==name_:return i
	return -1

func entry_scene() -> void:
	var m:=game.picker
	game.action("start")
	game.action("car")
	game.action("select")
	game.action("city")
	await frames(3)
	expect(game.page=="locations" and m.chart.loaded and m.base.visible,"chart screen")
	expect(m.chart.places.size()>=33 and m.chart.total_vertices>570000 and m.chart.groups.size()>2300,"verified geographic inputs loaded")
	expect(m.chart.metadata.meta.sha256==game.course.info.sha256,"same snapshot as course")
	expect(m.chart.metadata.projection==game.course.info.projection,"identical projection")
	for place in ["Nariman Point","Marine Drive","Girgaon Chowpatty","Churchgate","Fort","Kala Ghoda","Gateway of India","Colaba","Haji Ali","Lower Parel","Dadar","Worli","Bandra–Worli Sea Link","Bandra","BKC","Juhu","Andheri","Borivali","Mulund","Powai","Chembur"]:
		expect(identify(place)>=0,"searchable "+place)
	var before:=m.current.duplicate()
	var focus:=Vector2(931,240)
	var anchor:=m.world(focus)
	mouse(focus,MOUSE_BUTTON_WHEEL_UP)
	expect(m.world(focus).distance_to(anchor)<.003 and m.zoom>.17,"zoom about cursor")
	var initial:=m.centre
	mouse(focus,MOUSE_BUTTON_LEFT)
	var drag:=InputEventMouseMotion.new()
	drag.position=focus+Vector2(115,73)
	drag.relative=Vector2(115,73)
	game._input(drag)
	mouse(drag.position,MOUSE_BUTTON_LEFT,false)
	expect(initial.distance_to(m.centre)>121. and m.current==before,"panning preserves pin")
	keyboard(KEY_0)
	expect(m.zoom<.018,"overview")
	press(JOY_BUTTON_RIGHT_SHOULDER)
	expect(m.zoom>.018,"pad zoom")
	keyboard(KEY_SLASH)
	for letter in "GaTeWaY":keyboard(KEY_NONE,letter.unicode_at(0))
	expect(m.searching and m.matches.size()>=1 and m.matches.front()==identify("Gateway of India"),"case insensitive search")
	keyboard(KEY_ENTER)
	expect(m.map_only<0 and m.current.kind=="street" and m.current.moved<204. and m.guard.recheck(m.current,game.player),"Gateway street preview")
	m.close_search()
	if game.urban.streets.meta.region=="south":
		before=m.current.duplicate()
		m.landmark(identify("Powai"))
		expect(m.map_only==identify("Powai") and game.page=="locations" and m.current==before,"mapped landmark distinct from start")
		keyboard(KEY_ENTER)
		expect(m.map_only<0 and game.page=="locations" and m.current.moved>12000.,"mapped selection requires preview before confirmation")
	m.drop(Vector2(-1764,-1122))
	expect(m.current.moved>402. and m.guard.recheck(m.current,game.player),"offshore point adjusted inland")
	m.favourite(1)
	var target:Vector2=m.current.point
	var first:Transform3D=m.current.transform
	press(JOY_BUTTON_Y)
	expect(first.basis.z.dot(m.current.transform.basis.z)<-.999 and target.distance_to(m.current.point)>7.,"heading uses opposite lane")
	press(JOY_BUTTON_Y)
	expect(first.is_equal_approx(m.current.transform),"double flip")
	var road:Vector2=Guard.xz(game.course.at(1221.,0.))
	m.zoom=.41
	m.centre=road+Vector2(317,-63)
	var pos:=m.point(road)
	mouse(pos,MOUSE_BUTTON_LEFT)
	mouse(pos,MOUSE_BUTTON_LEFT,false)
	expect(m.current.kind=="marine" and absf(m.current.metre-1221.)<.2,"click to pin")
	expect(m.current.transform.is_equal_approx(game.player.global_transform),"actual body preview")
	var marker:=m.point(m.current.point)
	expect(marker.distance_to(m.MID)<.01,"pin recentred")
	var barrier:=StaticBody3D.new()
	barrier.collision_layer=2
	barrier.collision_mask=1|2|4
	var shape:=CollisionShape3D.new()
	var size_:=BoxShape3D.new()
	size_.size=Vector3(2.83,2.14,5.56)
	shape.shape=size_
	barrier.add_child(shape)
	root.add_child(barrier)
	barrier.global_transform=m.current.transform
	await frames(2)
	var old:Dictionary=m.current.duplicate()
	expect(not m.guard.recheck(old,game.player),"vehicle-sized occupied start rejected")
	game.action("begin")
	expect(game.page=="locations" and m.current.point.distance_to(old.point)>4.,"late blocker moves preview before launch")
	barrier.collision_layer=4
	await frames(2)
	expect(not m.guard.recheck(old,game.player),"building-sized obstruction rejected")
	barrier.queue_free()
	await frames(3)
	m.drop(Guard.xz(game.course.at(800.)))
	expect(not game.course.in_gap(m.current.metre,5.) and absf(m.current.metre-800.)>9.,"clear junction before launch")
	m.favourite(2)
	var captured:Transform3D=m.current.transform
	game.action("begin")
	expect(not m.base.visible and game.page=="descent" and game.player.freeze,"transition initiated")
	var y0:=game.view.global_position.y
	await frames(26)
	expect(game.view.global_position.y<y0-42. and game.view.global_position.y>game.player.global_position.y+.65,"overhead camera descends")
	await frames(53)
	expect(game.page=="drive" and game.chase.current and game.hud.visible,"HUD handoff")
	expect(game.player.global_position.distance_to(captured.origin)<.072,"matches preview")
	game.driver.manual(.8,0,0)
	await frames(21)
	var z0:=game.hud.mini_zoom
	mouse(game.hud.MAP_C,MOUSE_BUTTON_WHEEL_UP)
	expect(game.hud.mini_zoom>z0,"zoom minimap")
	mouse(game.hud.MAP_C,MOUSE_BUTTON_LEFT)
	expect(game.page=="locations" and paused and not m.changed,"open from minimap")
	var held:=game.player.global_position
	await frames(8)
	expect(game.player.global_position.is_equal_approx(held),"hold player")
	press(JOY_BUTTON_B)
	expect(game.page=="drive" and not paused,"controller resume")
	keyboard(KEY_G)
	expect(game.page=="locations" and m.live,"keyboard reopens")
	m.favourite(4)
	expect(game.player.global_position.is_equal_approx(held),"live map preview does not relocate")
	keyboard(KEY_ENTER)
	expect(game.page=="descent" and not paused,"relocation starts fly-in")
	game.descent_time=2.46
	game.fly_in()
	expect(game.page=="drive" and absf(game.station-game.locations[4][1])<.01,"new location")
	game.open_pause()
	game.action("relocate")
	keyboard(KEY_ESCAPE)
	expect(game.page=="pause" and paused,"relocation back to pause")
	game.action("garage")
	game.action("car")
	game.action("select")
	game.action("city")

func fleet() -> void:
	var m:=game.picker
	var g:=m.guard
	for i in range(game.fleet.records.size()):
		game.fleet.index=i
		game.fleet.filter_kind=game.fleet.selected().kind
		game.configure_player()
		await frames(1)
		for back in [false,true]:
			for j in range(59):
				var d:=game.course.length*j/58.
				var spot:=g.station(d,back,game.player)
				pins_checked+=1
				expect(not spot.is_empty(),"lane sample %d %d"%[i,j])
				if spot.is_empty():continue
				var place:Transform3D=spot.transform
				var offset:=absf(spot.metre-d)
				max_delta=maxf(max_delta,offset)
				expect(g.recheck(spot,game.player),"independent body recheck")
				expect(offset<46. and not game.course.in_gap(spot.metre,5.3),"minimal adjustment")
				expect(absf(place.origin.y-game.player.spec.cg_height-.008)<.0007,"ground height")
				var tampered:=spot.duplicate()
				var shift:=place
				shift.origin+=Vector3(150,0,-420)
				tampered.transform=shift
				expect(not g.recheck(tampered,game.player),"invalid pose not trusted")
				traces.store_csv_line([str(game.fleet.selected().id),str(back),str(d),str(spot.metre),str(offset),str(place.origin.x),str(place.origin.z),str(spot.heading)])
			for j in range(game.locations.size()):
				var spot:=g.station(game.locations[j][1],back,game.player)
				expect(not spot.is_empty() and absf(spot.metre-game.locations[j][1])<.01,"unblocked named start %d"%j)
				game.player.place(spot.transform)
				game.player.freeze=false
				game.player.controls(0,1,0)
				await frames(3)
				expect(game.player.speed<.28 and game.player.wheels.all(func(w):return w.touching) and game.player.impact_peak<.1,"settled at "+str(game.locations[j][0]))
				game.player.freeze=true
				sampled+=1
	report={"vehicles":game.fleet.records.size(),"lane_samples":pins_checked,"physical_rest_tests":sampled,
		"max_snap_m":max_delta,"chart_vertices":m.chart.total_vertices,"chart_groups":m.chart.groups.size(),"chart_load_us":m.chart.timings.prepare_us,
		"chart_bytes":m.chart.asset_size,"catalogue":m.dests.size(),"body_queries":g.space_checks}

func run() -> void:
	results=OS.get_cmdline_user_args()[0]
	traces=FileAccess.open(results.path_join("map-lanes.csv"),FileAccess.WRITE)
	traces.store_csv_line(["id","return","requested_m","safe_m","delta_m","east_m","south_m","heading"])
	game=Game.new()
	game.testing=true
	root.add_child(game)
	game.driver.override_inputs=true
	await frames(3)
	await entry_scene()
	await fleet()
	traces.close()
	report.checks=cases
	report.failed=failed
	var info:=FileAccess.open(results.path_join("start-map.json"),FileAccess.WRITE)
	info.store_string(JSON.stringify(report,"\t")+"\n")
	info.close()
	print("START_SAMPLES ",JSON.stringify(report))
	print("START_MAP_",("OK" if failed==0 else "FAIL")," checks=",cases," failed=",failed)
	quit(int(failed!=0))
