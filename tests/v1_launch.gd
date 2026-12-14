extends "res://tests/v1_camera.gd"
## Re-run the acceleration experiment inside a real session on the same
## straight. Compare these traces with the independent bench fixture. This
## driver never touches velocity, gear selection or the steering rack.
const Type=preload("res://src/presentation/type.gd")
const QUARTET:=[4,6,10,11]
const START:=189.
const FRAMES:=210
var trace:FileAccess
var list:Array=[]
var picture:=false
var title:Label
var subtitle:Label

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	dest=args[0]
	picture=args.size()>1 and args[1]=="compare"
	game=Game.new()
	game.testing=true
	game.graphics=picture
	root.add_child(game)
	game.density=0
	game.driver.override_inputs=true
	game.set_wet(false)
	if picture:titles()
	await wait_frames(4)
	var stem:="comparison" if picture else "launch"
	trace=FileAccess.open(dest.path_join(stem+".csv"),FileAccess.WRITE)
	trace.store_csv_line(["model","tick","km_h","metres","lateral_m","rpm","gear","impacts","support"])
	for i in range(game.fleet.records.size()):
		if picture and i not in QUARTET:continue
		await sprint(i)
	trace.close()
	var report:=FileAccess.open(dest.path_join(stem+".json"),FileAccess.WRITE)
	report.store_string(JSON.stringify({"drives":list,"failures":flags,"hz":120,"fps":30,"frames":FRAMES},"\t"))
	report.close()
	if game.motor:game.motor.silence()
	if game.soundscape:game.soundscape.stop()
	print("LAUNCH_OK " if not flags else "LAUNCH_ERROR ",list.size()," drives, ",flags," errors / ",frame)
	await wait_frames(5)
	quit(int(flags>0))

func titles() -> void:
	var layer:=CanvasLayer.new()
	layer.layer=10
	root.add_child(layer)
	var panel:=ColorRect.new()
	panel.color=Color("09131dea")
	panel.position=Vector2(939,26)
	panel.size=Vector2(311,89)
	layer.add_child(panel)
	var stroke:=ColorRect.new()
	stroke.color=Color("ffac61")
	stroke.size=Vector2(5,89)
	panel.add_child(stroke)
	title=Label.new()
	title.add_theme_font_override("font",Type.face(1))
	title.add_theme_font_size_override("font_size",39)
	title.position=Vector2(22,2)
	panel.add_child(title)
	subtitle=Label.new()
	subtitle.add_theme_font_override("font",Type.face())
	subtitle.add_theme_font_size_override("font_size",21)
	subtitle.modulate=Color("ffd7ad")
	subtitle.position=Vector2(22,52)
	panel.add_child(subtitle)

func sprint(index:int) -> void:
	game.staged()
	game.fleet.index=index
	var row:=game.fleet.selected()
	game.fleet.filter_kind=row.kind
	game.configure_player()
	game.launch_index=1
	game.launch_back=false
	game.start_drive()
	game.descent_time=2.55
	game.fly_in()
	game.spawn(START,false)
	game.hud.run_age=15.
	game.hud.odometer=0.
	game.driver.manual(0.,0.,0.)
	camera(0)
	if picture:
		title.text=String(row.name).to_upper()
		subtitle.text="%d hp    /    %s    /    %d kg"%[row.hp,row.layout,row.kg]
	await wait_frames(24)
	var car:=game.player
	var zero:=car.speed*3.6
	var start:=car.global_position
	var base:=Engine.get_physics_frames()
	var mark:=frame
	var count:=car.impact_count
	var restarts:=game.world_resets
	var side:=game.lateral
	var peak:=.0
	var lost:=0
	var speed:=.0
	var gap:=.0
	for k in range(FRAMES):
		game.driver.manual(1.,0.,0.)
		await wait_frames(1)
		var touch:=0
		for w in car.wheels:
			if w.touching:touch+=1
		if not touch:lost+=1
		gap=game.lateral-side
		speed=car.speed*3.6
		peak=maxf(peak,absf(gap))
		trace.store_csv_line([row.id,Engine.get_physics_frames()-base,speed,start.distance_to(car.global_position),gap,car.rpm,car.gear,car.impact_count-count,touch])
	var result:={"vehicle":row.id,"frame":mark,"ticks":Engine.get_physics_frames()-base,"km_h":speed,
		"started":zero,"metres":start.distance_to(car.global_position),"peak_offset":peak,"gear":car.gear,
		"impacts":car.impact_count-count,"resets":game.world_resets-restarts,"unsupported_frames":lost}
	print("LAUNCH_RUN ",JSON.stringify(result))
	list.append(result)
	if result.ticks!=FRAMES*4 or zero>.44 or speed<45. or peak>1.35 or lost or result.impacts or result.resets or game.page!="drive":
		flags+=1
		printerr("FAIL launch ",row.id)
	game.driver.manual(.0,.0,.0,1.)
	await wait_frames(4)
