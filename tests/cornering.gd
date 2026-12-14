extends SceneTree
## Separate level skidpad for analysing this game's cornering response.
## Initial speed is set once. A proportional controller operates the pedals
## and never writes a wheel speed or a body transform during a run.
const Car=preload("res://src/vehicle/car.gd")
const RATE:=120
const TARGET_MPS:=40./3.6
var log_file:FileAccess
var rig:Node3D

func _initialize() -> void:
	call_deferred("run")

func new_car(wet:bool,start:float) -> Car:
	if rig!=null: rig.free()
	rig=Node3D.new()
	root.add_child(rig)
	var floor_body:=StaticBody3D.new()
	var surface:=CollisionShape3D.new()
	var box:=BoxShape3D.new()
	box.size=Vector3(450.,1.,450.)
	surface.shape=box
	floor_body.add_child(surface)
	floor_body.position=Vector3(0.,-.5,0.)
	rig.add_child(floor_body)
	var c:=Car.new()
	rig.add_child(c)
	c.place(Transform3D(Basis.IDENTITY,Vector3.UP*c.spec.cg_height),start)
	c.mu_factor=.605 if wet else 1.
	return c

func sample(label:String,tick:int,c:Car) -> void:
	var a:=PackedStringArray([label,str(tick)])
	for v in [c.global_position.x,c.global_position.y,c.global_position.z,c.linear_velocity.x,
			c.linear_velocity.z,c.angular_velocity.y,c.global_basis.x.y,c.global_basis.y.y,
			c.pedal,c.brake,c.handbrake,c.steer_target,c.steer,c.gear,c.rpm,c.mu_factor]:
		a.append("%.7f"%v)
	for w in c.wheels:
		for v in [w.compression,w.load,w.omega,w.slip,w.side_slip,w.tyre_force.length(),
				float(w.drive_limited),float(w.abs_active),float(w.touching)]:
			a.append("%.7f"%v)
	log_file.store_csv_line(a)

func pull_away(label:String,wet:bool) -> void:
	var c:=new_car(wet,0.)
	c.controls(1.,0.,0.)
	for i in range(1200):
		await physics_frame
		sample(label,i+1,c)
	print("LAUNCH_DONE ",label," at ",snappedf(c.speed*3.6,.01)," km/h")

func circle(label:String,wet:bool,request:float,parking:bool=false) -> void:
	var c:=new_car(wet,TARGET_MPS)
	for i in range(1200):
		var seconds:=float(i)/RATE
		var pedal:=.072+(TARGET_MPS-c.speed)*.66
		var steer:=request*smoothstep(1.,1.5,seconds)
		var rear:=1. if parking and i>=840 and i<906 else 0.
		# Last three seconds of each pulse comparison use the same
		# throttle lift. Only one case operates the rear brake.
		if label.begins_with("lift") and i>=840: pedal=0.
		c.controls(maxf(pedal,0.),maxf(-pedal,0.),steer,rear)
		await physics_frame
		sample(label,i+1,c)
	print("CIRCLE_DONE ",label," at ",snappedf(c.speed*3.6,.01)," km/h")

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	if args.is_empty() or Engine.physics_ticks_per_second!=RATE:
		quit(2)
		return
	log_file=FileAccess.open(args[0].path_join("cornering.csv"),FileAccess.WRITE)
	if log_file==null:
		quit(2)
		return
	var header:="case,tick,x_m,y_m,z_m,vx_mps,vz_mps,yaw_rate_rad_s,right_y,up_y,pedal,brake,handbrake,request,steer_rad,gear,rpm,mu_factor"
	for corner in ["fl","fr","rl","rr"]:
		for suffix in ["stroke_m","load_N","rad_s","slip","slip_angle_rad","force_N","limited","abs","touching"]:
			header+=","+corner+"_"+suffix
	log_file.store_line(header)
	await pull_away("dry_launch",false)
	await pull_away("wet_launch",true)
	await circle("dry_left",false,-.28)
	await circle("dry_right",false,.28)
	await circle("wet_right",true,.28)
	await circle("dry_tight",false,.80)
	await circle("wet_tight",true,.80)
	await circle("lift_only",false,.34)
	await circle("lift_park",false,.34,true)
	log_file.close()
	print("CORNERING_CAPTURE_OK")
	quit()
