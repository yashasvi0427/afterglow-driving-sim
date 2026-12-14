extends SceneTree
## Reproducible, sensor-driven experiments on the same chassis as the game.
## Run without render throttling with --headless --fixed-fps 120.
const Car = preload("res://src/vehicle/car.gd")
var results := {}
var checks := 0
var failures := 0
var lab: Node3D
var tick := 0
var trace: FileAccess
var out_path := ""
var stage := ""
var nth := 0
var started: int
var ticks_run := 0

func _initialize() -> void:
	call_deferred("run")

func require(ok: bool, why: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", why)

func surface(parent: Node, dimensions: Vector3, centre: Vector3, tr := Transform3D.IDENTITY) -> StaticBody3D:
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = dimensions
	col.shape = shape
	body.add_child(col)
	parent.add_child(body)
	body.global_transform = tr * Transform3D(Basis.IDENTITY, centre)
	return body

func spawn(where: Vector3, kmh: float, basis := Basis.IDENTITY) -> Car:
	var body := Car.new()
	lab.add_child(body)
	body.place(Transform3D(basis, where + basis.y * body.spec.cg_height), kmh / 3.6)
	return body

func begin(title: String, basis := Basis.IDENTITY) -> void:
	if lab != null:
		lab.free()
	lab = Node3D.new()
	root.add_child(lab)
	stage = title
	tick = 0
	surface(lab, Vector3(90,1,520), Vector3(0,-0.5,-110), Transform3D(basis,Vector3.ZERO))

func record(c: Car, ident := "A") -> void:
	if trace == null:
		return
	var row := PackedStringArray([stage, ident, str(tick)])
	for v in [c.position.x,c.position.y,c.position.z,c.linear_velocity.x,c.linear_velocity.y,c.linear_velocity.z,c.rotation.x,c.rotation.y,c.rotation.z,c.angular_velocity.y,c.steer,c.steer_kick,c.throttle,c.brake,c.rpm,c.gear,c.contact_count,c.impact_peak]:
		row.append("%.5f"%v)
	for w in c.wheels:
		for v in [w.compression,w.load,w.omega,w.slip,w.edge]:
			row.append("%.5f"%v)
	trace.store_csv_line(row)

func result(data: Dictionary) -> void:
	ticks_run += tick
	results[stage] = data
	print("OBS ",stage," ",JSON.stringify(data,"",true,false))

func braking(kmh: int, wet: bool) -> void:
	begin(("wet" if wet else "dry") + "_brake_%d"%kmh)
	var c := spawn(Vector3.ZERO,kmh)
	if wet:
		c.mu_factor = 0.605
	# Warm up tyres with straight unbraked coasting. Start measurement at
	# a controlled velocity with matching wheel speeds, no driver reaction delay.
	for j in range(70):
		await physics_frame
	var start := c.position
	c.linear_velocity = Vector3.FORWARD * kmh / 3.6
	for w in c.wheels:
		w.omega = kmh / 3.6 / c.spec.wheel_radius
	c.controls(0,1,0)
	var base_front := c.load_front
	var max_front := 0.0
	var min_back := 1e6
	var pitch := 0.0
	var break_time := -1.0
	var goal := 0.0
	var stop_at := Vector3.ZERO
	var active := 0
	for j in range(720):
		await physics_frame
		tick += 1
		record(c)
		max_front = maxf(max_front,c.load_front)
		min_back = minf(min_back,c.load_rear)
		pitch = maxf(pitch,absf(rad_to_deg(c.rotation.x)))
		if c.abs_active:
			active += 1
		if break_time < 0.0 and absf(c.linear_velocity.z) < 0.14:
			break_time = tick / 120.0
			goal = start.z - c.position.z
			stop_at = c.position
		if break_time >= 0.0 and tick >= roundi(break_time*120)+120:
			break
	var mean_decel := pow(kmh/3.6,2) / maxf(2.0*goal,0.001)
	var drift := c.position.distance_to(stop_at)
	result({"speed_kmh":kmh,"m":goal,"s":break_time,"mean_mps2":mean_decel,"pitch_deg":pitch,"front_base_N":base_front,"front_peak_N":max_front,"rear_min_N":min_back,"roll_after_m":drift,"abs_ticks":active})
	require(break_time > 0.0 and mean_decel > (3.6 if wet else 5.2) and mean_decel < 11.0,stage+" stop window")
	require(max_front > base_front + 620.0 and pitch > 0.32,stage+" physical load transfer")
	require(absf(c.position.x) < 0.2 and drift < 0.085,stage+" no brake creep")
	require(min_back > 120.0,stage+" rear tyres retain load")

func kerb(mm: int, kmh: int, degrees: float, detailed: bool = true) -> void:
	begin("edge_%03d_%02d_%02d_%s"%[mm,kmh,roundi(degrees),"patch" if detailed else "centre"])
	var c := spawn(Vector3.ZERO,kmh)
	c.detailed = detailed
	# Near edge runs obliquely across the left wheel. The right tyre is
	# laterally outside the strip, independent of the attack angle.
	var stripe := Basis(Vector3.UP,deg_to_rad(degrees))
	var edge := Vector3(-c.spec.track/2,0,-5.25)
	var step := mm / 1000.0
	surface(lab,Vector3(1.02,step,1.72), Vector3(0.0,step/2.0,-0.86),Transform3D(stripe,edge))
	var bump := 0.0
	var rebound := 1e6
	var right := 0.0
	var peak := 0.0
	var contact_tick := -1
	var roll := 0.0
	var kick := 0.0
	var first_distance := -1.0
	var initial := c.spec.droop(true)
	var max_lift := 0.0
	var max_side := 0.0
	var steer_response := 0.0
	var window := (5.25*3.6/kmh)+1.55
	for j in range(ceili(window*120.0)):
		await physics_frame
		tick += 1
		record(c)
		var front := c.wheels[0]
		var x := front.compression - initial
		if x > 0.006 and contact_tick < 0 and c.position.z < -2.0:
			contact_tick = tick
			first_distance = (c.global_transform*c.spec.arm(0)).z-edge.z
		if contact_tick >= 0:
			bump = maxf(bump,x)
			peak = maxf(peak,front.load)
			right = maxf(right, c.wheels[1].compression-initial)
			rebound = minf(rebound,x)
		max_side = maxf(max_side,absf(c.position.x))
		kick = maxf(kick,absf(rad_to_deg(c.steer_kick)))
		max_lift = maxf(max_lift,c.position.y-c.spec.cg_height)
		roll = maxf(roll,absf(rad_to_deg(c.rotation.z)))
		steer_response = maxf(steer_response,absf(rad_to_deg(c.angular_velocity.y)))
	result({"hit_tick":contact_tick,"hub_before_edge_m":first_distance,"bump_mm":bump*1000,"other_mm":right*1000,"rebound_mm":rebound*1000,"load_N":peak,"roll_deg":roll,"kick_deg":kick,"lift_m":max_lift,"departure_m":max_side,"yaw_rate_deg_s":steer_response,"exit_kmh":c.speed*3.6})
	require(contact_tick>0 and bump > 0.014 and bump < 0.1201,stage+" independent kerb compression")
	require(roll > 0.14 and roll < 18.0 and max_lift < 0.32,stage+" controlled roll and lift")
	require(peak > 3350 and peak < 20000,stage+" spring impulse in range")
	require(c.global_basis.y.y > 0.98 and c.position.is_finite(),stage+" recovery")
	if detailed:
		require(kick>0.005 and bump>right,stage+" steering feedback and isolated wheel travel")

func impact(lead: int, offset: float) -> void:
	begin("impact_40_%02d_%03d"%[lead,roundi(offset*100)])
	var a := spawn(Vector3.ZERO,40)
	var b := spawn(Vector3(offset,0,-5.5),lead)
	var entry := Vector2(40,lead)/3.6
	var exit := Vector2.ZERO
	var omega := 0.0
	var contacted := -1
	var after := false
	var yaw := 0.0
	for j in range(175):
		await physics_frame
		tick += 1
		record(a)
		record(b,"B")
		var now := -Vector2(a.linear_velocity.z,b.linear_velocity.z)
		if a.car_contacts>0 and contacted<0:
			contacted = tick
		if contacted < 0:
			entry = now
		else:
			omega = maxf(omega, maxf(absf(a.angular_velocity.y), absf(b.angular_velocity.y)))
			yaw = maxf(yaw,maxf(absf(a.rotation.y),absf(b.rotation.y)))
			if tick >= contacted + 3 and not after:
				exit = now
				after = true
	var loss := 0.5 * a.mass * (entry.length_squared()-exit.length_squared()) / 1000.0
	result({"hit_tick":contacted,"a_before_kmh":entry.x*3.6,"b_before_kmh":entry.y*3.6,"a_after_kmh":exit.x*3.6,"b_after_kmh":exit.y*3.6,"longitudinal_loss_kJ":loss,"max_yaw_rate_rad_s":omega,"max_yaw_deg":rad_to_deg(yaw),"peak_contact_Ns":a.impact_peak,"a_zone":a.impact_zone,"b_zone":b.impact_zone,"events":a.impact_count})
	require(after and exit.x < entry.x and exit.y > entry.y and loss > 0.2,stage+" momentum transfer")
	require(absf(exit.x+exit.y-entry.x-entry.y)<0.85,stage+" longitudinal momentum")
	require(a.impact_peak>30.0 and b.impact_peak>30.0 and a.impact_count>=1,stage+" contact signal")
	if offset > 0.0:
		require(omega > 0.22,stage+" rotation")
	else:
		require(omega < 0.37,stage+" centred contact")

func hill(kg: int) -> void:
	var basis := Basis(Vector3.RIGHT,atan(0.1))
	begin("grade_10pct_%dkg"%kg,basis)
	var c := spawn(Vector3.ZERO,0,basis)
	c.add_payload(kg)
	c.controls(0,1,0)
	for j in range(180):
		await physics_frame
		tick += 1
		record(c)
	var drift := absf(c.position.dot(basis.z))
	var start := c.position
	var load := c.wheels[0].compression
	c.controls(0,0,0)
	for j in range(240):
		await physics_frame
		tick += 1
		record(c)
	var rollback := (c.position-start).dot(basis.z)
	var end_speed := -c.forward_speed
	c.controls(1,0,0)
	for j in range(440):
		await physics_frame
		tick += 1
		record(c)
	result({"payload_kg":kg,"brake_hold_drift_m":drift,"rollback_2s_m":rollback,"rollback_mps":end_speed,"front_compression_mm":load*1000,"climb_kmh":c.forward_speed*3.6})
	require(drift < 0.18 and rollback>0.4 and rollback<2.45 and c.forward_speed>1.0,stage+" hill hold, rollback, climb")

func drive() -> void:
	begin("acceleration")
	var c := spawn(Vector3.ZERO,0)
	c.controls(1,0,0)
	var split := 0.0
	for j in range(1200):
		await physics_frame
		tick += 1
		record(c)
		if split == 0.0 and c.forward_speed * 3.6 >= 60.0:
			split = tick/120.0
	var flat := c.speed*3.6
	var error := c.position.x
	c.controls(0.08,0,0.47)
	for j in range(115):
		await physics_frame
		tick += 1
		record(c)
	result({"s_to_60":split,"kmh_10s":flat,"drift_m":error,"gear":c.gear,"steer_x_m":c.position.x,"roll_deg":rad_to_deg(c.rotation.z),"rate_rad_s":c.angular_velocity.y})
	require(split>2.0 and split < 9.8 and absf(error)<0.5 and flat>65.0,"launch and straight-line stability")
	require(c.position.x>0.75 and c.global_basis.y.y>0.95,"turn right")
	begin("reverse")
	c = spawn(Vector3.ZERO,0)
	c.controls(0.62,0,0,0,true)
	for j in range(250):
		await physics_frame
		tick += 1
		record(c)
	result({"kmh":c.forward_speed*3.6,"z_m":c.position.z})
	require(c.position.z>1.0 and c.forward_speed < -1,"reverse drive")

func run() -> void:
	started = Time.get_ticks_usec()
	var args := OS.get_cmdline_user_args()
	if args.size()>0:
		out_path = args[0]
		DirAccess.make_dir_recursive_absolute(out_path)
		trace = FileAccess.open(out_path.path_join("telemetry.csv"),FileAccess.WRITE)
		var head := "case,body,tick,x,y,z,vx,vy,vz,pitch,yaw,roll,yaw_rate,steer,kick,throttle,brake,rpm,gear,contact_count,peak_ns"
		for corner in ["fl","fr","rl","rr"]:
			for field in ["compression_m","load_N","omega","slip","edge"]:
				head += "," + corner + "_" + field
		trace.store_line(head)
	require(Engine.physics_ticks_per_second == 120, "fixed rate")
	await drive()
	for kmh in [30,60]:
		await braking(kmh,false)
		await braking(kmh,true)
		require(results["wet_brake_%d"%kmh].m > results["dry_brake_%d"%kmh].m * 1.25,"wet surface extends stop")
	for mm in [50,120]:
		for kmh in [12,30]:
			for deg in [0.0,25.0]:
				await kerb(mm,kmh,deg)
	await kerb(120,30,0,false)
	await impact(30,0)
	await impact(10,0)
	await impact(10,1.08)
	await hill(0)
	await hill(240)
	require(results.grade_10pct_240kg.front_compression_mm > results.grade_10pct_0kg.front_compression_mm+4.0,"payload compression")
	var seconds := 1e-6 * (Time.get_ticks_usec()-started)
	var report := {"version":Engine.get_version_info().string,"physics_hz":Engine.physics_ticks_per_second,"observations":results,"simulated_ticks":ticks_run,"elapsed_wall_s":seconds,"checks":checks,"failures":failures}
	print("DYNAMICS %d assertions, %d failures, %d measured ticks in %.3f wall seconds"%[checks,failures,ticks_run,seconds])
	if trace != null:
		trace.close()
		var file := FileAccess.open(out_path.path_join("dynamics.json"), FileAccess.WRITE)
		file.store_line(JSON.stringify(report,"  ",true,false))
		file.close()
	if not failures:
		print("DYNAMICS_OK")
	quit(1 if failures else 0)
