extends SceneTree
## Deterministic gameplay takes for Godot Movie Maker. Each cut starts from
## a documented station. During a take all motion comes from the car model.
const Drive=preload("res://src/game/drive.gd")
const Pilot=preload("res://tests/pilot.gd")
const FPS:=30
# name, seconds, station, inbound, entry km/h, cruise, outside lane, camera.
const CITY:=[
	["Waterfront",5.4,811.,false,33.,48.,true,0],
	["Sunset",5.5,2310.,false,57.,69.,false,0],
	["Nariman",6.8,271.,false,0.,67.,true,0],
	["Churchgate",6.4,1116.,true,41.,47.,false,0],
	["Bay sweep",4.7,2685.,false,52.,63.,false,2],
	["Homeward",4.1,3208.,false,58.,64.,false,1],
	["Pick-up",15.4,1092.6,true,0.,38.,true,0]]
const HILL:=[
	["Jibhi",6.8,29.,false,14.,37.,true,0],
	["Bridge",4.6,132.,false,31.,41.,true,2],
	["Switchback",10.2,6238.,false,27.,36.,true,0],
	["Valley",5.3,7093.,true,25.,37.,true,0]]
const BENCH:=[
	["Contact",4.1,258.,false,0.,0.,true,0],
	["Edge",3.9,258.,false,0.,0.,true,1],
	["Stop",3.6,258.,false,0.,0.,true,0]]
const LENS:=[
	["Sunset",.7,2400.,false,57.,63.,false,0]]
const CUTS:=[
	["Jibhi",.7,44.,false,28.,37.,true,0],
	["Bridge",1.1,146.,false,33.,40.,true,2],
	["Switchback",1.2,6262.,false,15.,36.,true,0],
	["Valley",1.1,7092.,true,27.,37.,true,0]]
const SAMPLE:=[
	["Sunset",1.4,2385.,false,42.,60.,false,0],
	["Contact",2.05,258.,false,0.,0.,true,0]]
var game:Drive
var pilot:=Pilot.new()
var profile:=""
var folder:=""
var plan:Array
var current:=""
var part_index:=-1
var frame:=0
var recorded:=0
var length:=0
var file:FileAccess
var ready:=false
var steer:=false
var fail:=0
var fps:=FPS
var proof:=false

func _initialize() -> void:
	call_deferred("start")

func start() -> void:
	var args:=OS.get_cmdline_user_args()
	if args.size()<2:
		print("Pass city, hill, trials or sample followed by a log directory")
		quit(1)
		return
	root.content_scale_size=Vector2i(1280,720)
	proof=args.has("proof")
	profile=args[0]
	folder=args[1]
	plan={"city":CITY,"hill":HILL,"trials":BENCH,"sample":SAMPLE,"cuts":CUTS,"lens":LENS}[profile]
	DirAccess.make_dir_recursive_absolute(folder)
	file=FileAccess.open(folder.path_join(profile+"_drive.csv"),FileAccess.WRITE)
	file.store_line("clip,frame,take_frame,station_m,lateral_m,kmh,throttle,brake,steer_rad,rpm,cam,impulse_Ns,x,y,z,fl_mm,fr_mm,rl_mm,rr_mm")
	game=Drive.new()
	game.initial_route="jibhi" if profile in ["hill","cuts"] else "marine"
	root.add_child(game)
	game.hud.filming=true
	game.driver.override_inputs=true
	var audio_rate:float=AudioServer.get_mix_rate()
	print("CAPTURE ",profile," ",root.size," ",audio_rate," Hz")
	next_take()
	ready=true

func next_take() -> void:
	part_index+=1
	if part_index>=plan.size():
		ready=false
		file.close()
		print("CAPTURE_DONE ",profile," ",recorded," frames   flags=",fail)
		call_deferred("finish_capture")
		return
	var take:Array=plan[part_index]
	current=take[0]
	length=roundi(take[1]*fps)
	frame=0
	game.hud.odometer=0.
	game.hud.run_age=30.
	game.hud.quiet=false
	game.hud.diagnostic=false
	game.hud.clock_text=""
	game.driver.manual(0,0,0)
	game.chase.mode=take[7]
	steer=current not in ["Contact","Edge","Stop"]
	if current=="Pick-up":
		game.command(KEY_7)
		pilot.outside_lane=true
		pilot.bind(game,true,38.)
		pilot.ending=game.practice.station
	elif steer:
		pilot.outside_lane=take[6]
		pilot.bind(game,take[3],take[5])
		var offset:=pilot.centre(take[2])-game.course.lane(take[2],take[3])
		game.spawn(take[2],take[3],take[4],offset)
	else:
		game.start_trial({"Contact":4,"Edge":6,"Stop":5}[current])
	game.chase.pinned=true
	game.chase.timer=0.
	camera(0.)
	game.chase.tick(0.,true)
	print("TAKE ",current," frame=",recorded," at=",game.station," km/h=",game.player.speed*3.6)

func finish_capture() -> void:
	# Let the offline audio driver consume its last mix and release the stream.
	# record.sh trims these unlogged tail frames from the delivered clip.
	if game.motor:
		game.motor.silence()
		for i in range(8): await process_frame
	quit(int(fail>0))

func camera(t:float) -> void:
	var c:=game.chase
	var u:=smoothstep(0.,1.,t)
	match current:
		"Waterfront":
			game.hud.quiet=true
			c.orbit=lerpf(1.498,.652,u)
			c.elevation=-.722+u*.65
			c.zoom=.93+u*.13
		"Sunset":
			c.orbit=lerpf(.227,0.,smoothstep(.0,.67,t))
		"Nariman": c.orbit=lerpf(-.308,-.048,u)
		"Churchgate":
			c.orbit=lerpf(.123,.76,smoothstep(.415,.983,t))
			c.elevation=lerpf(.048,-.49,u)
			c.zoom=1.06
		"Homeward":
			c.orbit=lerpf(2.614,2.034,u)
			c.elevation=-.298+.229*u
			c.zoom=1.035
			game.hud.quiet=true
		"Pick-up":
			c.elevation=.44
			c.orbit=lerpf(0.,.142,smoothstep(.26,.56,t))-.692*smoothstep(.597,.969,t)
			c.zoom=1.057
		"Jibhi":
			c.orbit=lerpf(-.568,.109,u)
			c.elevation=lerpf(.492,.008,u)
		"Switchback":
			c.zoom=.957
			c.elevation=.864+1.6*sin(u*PI)
		"Valley":
			c.elevation=.37
			c.orbit=lerpf(.319,0.,u)
		"Contact":
			c.orbit=-.44-.35*u
			c.elevation=.64
			c.zoom=1.18
		"Edge":
			c.orbit=-.64
			c.zoom=1.145
			game.hud.diagnostic=true
		"Stop": game.hud.diagnostic=true

func _physics_process(_delta:float) -> bool:
	if ready and frame>=length:
		end_take()
	if ready and steer:
		if current=="Pick-up" and pilot.finished: game.driver.manual(0,0,0,1.)
		else: pilot.follow()
	return false

func end_take() -> void:
	if current!="":
		var hit:=game.player.impact_peak
		print("END_TAKE ",current," at=",snappedf(game.station,.01)," km/h=",snappedf(game.player.speed*3.6,.01)," peak=",snappedf(hit,.1))
		if current=="Pick-up":
			if game.hits or not game.practice or not game.practice.done: fail+=1
		elif current=="Contact":
			var a:=game.player
			var b:=game.taxi
			var residual:=(a.impact_vector+b.impact_vector).length()
			var pair:={"a_Ns":hit,"b_Ns":b.impact_peak,"pair_error_Ns":residual,
				"a_events":a.impact_count,"b_events":b.impact_count,"a_zone":a.impact_zone,"b_zone":b.impact_zone,
				"estimates":[a.impact_estimated,b.impact_estimated],"indication":game.hud.challenge,
				"reported_points":[a.car_contacts,b.car_contacts]}
			print("PAIR ",JSON.stringify(pair))
			if a.impact_count!=1 or b.impact_count!=1 or game.hits!=1 or hit<4900. or hit>6200.: fail+=1
			if residual>1. or not a.impact_zone.begins_with("front") or not b.impact_zone.begins_with("rear"): fail+=1
			if a.impact_estimated!=game.hud.challenge.begins_with("~") or not game.hud.challenge.contains(a.impact_text()): fail+=1
			if a.impact_estimated!=b.impact_estimated: fail+=1
		elif steer and (game.hits>0 or game.player.speed<1.): fail+=1
		next_take()

func _process(_delta:float) -> bool:
	if not ready: return false
	camera(frame/float(length))
	var c:=game.player
	file.store_line("%s,%d,%d,%.3f,%.3f,%.3f,%.3f,%.3f,%.4f,%.1f,%d,%.1f,%.3f,%.3f,%.3f,%.2f,%.2f,%.2f,%.2f"%[
		current,recorded,frame,game.station,game.lateral,c.speed*3.6,c.throttle,c.brake,c.steer,c.rpm,game.chase.mode,c.impact_peak,
		c.global_position.x,c.global_position.y,c.global_position.z,c.wheels[0].compression*1000.,c.wheels[1].compression*1000.,
		c.wheels[2].compression*1000.,c.wheels[3].compression*1000.])
	if proof:
		if frame in [3,roundi(length*.29),roundi(length*.52),roundi(length*.765),length-3]:
			call_deferred("preview",profile+"_%02d_%04d"%[part_index,frame])
	recorded+=1
	frame+=1
	return false

func preview(label:String) -> void:
	RenderingServer.force_draw(false,1./30.)
	var img:=root.get_texture().get_image()
	var err:=img.save_jpg(folder.path_join(label+".jpg"),.94)
	if err: fail+=1
