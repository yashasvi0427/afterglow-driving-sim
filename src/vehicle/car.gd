extends RigidBody3D
## The model is independent of player input, artwork and the test driver.
## Local axes: +X right, +Y up, -Z forward. Origin at the loaded centre of mass.
const Spec = preload("res://src/vehicle/hatch_spec.gd")
const Wheel = preload("res://src/vehicle/wheel.gd")
signal struck(other: Object, region: String, impulse_ns: float, position_world: Vector3)
var spec := Spec.new()
var wheels: Array[Wheel] = []
var mu_factor := 1.0
var detailed := true
var contact_count := 0
var impact_count := 0
var impact_position := Vector3.ZERO
var impact_peak := 0.0
var impact_zone := ""
var cooldown := 0.0
var grip := 0.0
var forward_speed := 0.0
var speed := 0.0
var direction := 1
var gear := 1
var rpm := 900.0
var clutch := 1.0
var steer := 0.0
var steer_kick := 0.0
var steer_target := 0.0
var throttle := 0.0
var pedal := 0.0
var brake := 0.0
var handbrake := 0.0
var load_front := 0.0
var load_rear := 0.0
var abs_active := false
var lateral_accel := 0.0
var forward_accel := 0.0
var prev_vel := Vector3.ZERO
var shift_time := 0.0
var lifetime := 0.0
var driven_distance := 0.0
var car_contacts := 0
var impact_vector:=Vector3.ZERO
var impact_estimated := false
# Keep only one unconfirmed impulse for the next physics callback.
var _pending_impact: Dictionary = {}
var payload := 0.0
var alignment := 0.0

func _init() -> void:
	mass = spec.mass_kg
	linear_damp_mode = DAMP_MODE_REPLACE
	angular_damp_mode = DAMP_MODE_REPLACE
	linear_damp = 0.0
	angular_damp = 0.15
	collision_layer = 2
	collision_mask = 1 | 2 | 4
	can_sleep = false
	continuous_cd = true
	center_of_mass_mode = CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3.ZERO
	inertia = Vector3(1410.0, 1610.0, 518.0)
	max_contacts_reported = 16
	contact_monitor = true
	physics_material_override = PhysicsMaterial.new()
	physics_material_override.friction = 0.37
	physics_material_override.bounce = 0.055
	# Bumpers and cabin are separately dimensioned. The bottom clears normal kerbs.
	_box("Sill", Vector3(0, -0.055, 0.14), Vector3(1.695, 0.647, 3.485))
	_box("Bonnet", Vector3(0, 0.004, -1.65), Vector3(1.574, 0.45, 0.34))
	_box("Hatch", Vector3(0, -0.015, 1.925), Vector3(1.603, 0.49, 0.34))
	var cabin := ConvexPolygonShape3D.new()
	var hull := PackedVector3Array()
	for side in [-1.0, 1.0]:
		for v in [Vector3(.825,.232,-1.085),Vector3(.623,.925,-.242),Vector3(.64,.948,.875),Vector3(.645,.898,1.405),Vector3(.78,.273,1.878)]:
			hull.append(Vector3(side*v.x, v.y, v.z))
	cabin.points = hull
	var glass := CollisionShape3D.new()
	glass.name = "Roof"
	glass.shape = cabin
	add_child(glass)
	for i in range(4):
		wheels.append(Wheel.new(spec, i))

func _box(label: String, at: Vector3, extent: Vector3) -> void:
	var col := CollisionShape3D.new()
	col.name = label
	col.position = at
	var shape := BoxShape3D.new()
	shape.size = extent
	col.shape = shape
	add_child(col)

func configure(record:Dictionary) -> void:
	# Called before insertion in the world. Only rebuild shapes for a new body.
	spec.configure(record)
	if spec.code=="kiran":return
	for shape in get_children():
		if shape is CollisionShape3D:shape.free()
	wheels.clear()
	mass=spec.mass_kg
	inertia=spec.moment
	rpm=spec.idle_rpm
	if spec.bike:return
	var d:=spec.dimensions
	var bottom:=spec.clearance-spec.cg_height
	var belt:=d.y*.589-spec.cg_height
	var nose:=d.z-.16
	var tail:=d.w-.16
	# Low-slung cars have a tapering undertray. The full-width low point is
	# between the axles. A square box at the bumper would snag on a step
	# before the leading tyre could develop a vertical reaction.
	var taper:=maxf(.0,.166-spec.clearance)
	_box("Sill",Vector3(0,(bottom+taper+belt)*.5,(tail-nose)*.5),Vector3(d.x*.959,belt-bottom-taper,tail+nose-.278))
	if taper>.0:
		var points:=PackedVector3Array()
		for side:float in [-1.,1.]:
			for v in [Vector2(-spec.front_arm-.24,bottom+taper+.026),Vector2(-spec.front_arm+.314,bottom),Vector2(spec.rear_arm-.275,bottom),Vector2(spec.rear_arm+.233,bottom+taper+.026)]:
				points.append(Vector3(d.x*.403*side,v.y,v.x))
		var belly:=CollisionShape3D.new()
		var profile:=ConvexPolygonShape3D.new()
		profile.points=points
		belly.name="Sloping undertray"
		belly.shape=profile
		add_child(belly)
	_box("Front bumper",Vector3(0,lerpf(bottom,belt,.465),-nose),Vector3(d.x*.899,(belt-bottom)*.75,.32))
	_box("Rear bumper",Vector3(0,lerpf(bottom,belt,.51),tail),Vector3(d.x*.909,(belt-bottom)*.795,.32))
	var hull:=PackedVector3Array()
	var cab:Dictionary=record.get("canopy",{})
	var peak:=d.y-spec.cg_height
	var glass_width:=d.x*.36
	for side in [-1.,1.]:
		for v in [Vector3(d.x*.443,belt-.08,cab.get("cowl",-.956)),Vector3(glass_width,peak-.054,cab.get("roof_f",-.18)),Vector3(glass_width,peak-.04,cab.get("roof_b",.818)),Vector3(d.x*.42,belt-.03,cab.get("deck",1.657))]:
			hull.append(Vector3(v.x*side,v.y,v.z))
	var glass:=CollisionShape3D.new()
	var canopy:=ConvexPolygonShape3D.new()
	canopy.points=hull
	glass.shape=canopy
	glass.name="Cabin"
	add_child(glass)
	for i in range(4):wheels.append(Wheel.new(spec,i))

func add_payload(kg: float) -> void:
	payload = clampf(kg, 0.0, 320.0)
	mass = spec.mass_kg + payload
	inertia = spec.moment * mass / spec.mass_kg

func place(tr: Transform3D, velocity_mps: float = 0.0) -> void:
	global_transform = tr
	linear_velocity = -tr.basis.z * velocity_mps
	angular_velocity = Vector3.ZERO
	prev_vel = linear_velocity
	for w in wheels:
		w.clear(velocity_mps)
	reset_physics_interpolation()
	forward_speed = velocity_mps
	speed = absf(velocity_mps)
	direction = -1 if velocity_mps < 0 else 1
	gear = 1
	shift_time = 0.0
	while gear < spec.ratios.size() and _geared_rpm(gear) > 4560.0:
		gear += 1
	rpm = maxf(spec.idle_rpm, _geared_rpm(gear))
	clutch = 1.0
	steer = 0.0
	steer_kick = 0.0
	lifetime = 0.0
	driven_distance = 0.0
	forward_accel = 0.0
	lateral_accel = 0.0
	controls(0.0,0.0,0.0)
	throttle = 0.0
	cooldown = 0.0
	impact_count = 0
	impact_peak = 0.0
	impact_zone = ""
	car_contacts = 0
	impact_vector = Vector3.ZERO
	impact_estimated = false
	_pending_impact.clear()
	contact_count = 0
	impact_position = Vector3.ZERO

func controls(gas: float, foot_brake: float, right: float, parking: float = 0.0, reverse: bool = false) -> void:
	pedal = clampf(gas, 0.0, 1.0)
	brake = clampf(foot_brake, 0.0, 1.0)
	steer_target = clampf(right, -1.0, 1.0)
	handbrake = clampf(parking, 0.0, 1.0)
	if (reverse and direction > 0) or (not reverse and direction < 0):
		if speed < 0.65:
			direction = -1 if reverse else 1
			gear = 1
			throttle = 0.0
		else:
			brake = maxf(brake, pedal)
			pedal = 0.0

func _geared_rpm(g: int) -> float:
	var shaft := absf(wheels[0].omega + wheels[1].omega) * 0.5
	if spec.bike:shaft=absf(wheels[1].omega)
	elif spec.front_drive<1.:
		var rear:=absf(wheels[2].omega+wheels[3].omega)*.5
		shaft=lerpf(rear,shaft,spec.front_drive)
	return shaft * spec.ratios[g - 1] * spec.final_drive * spec.primary_ratio * (30.0 / PI)

func _production_engine(dt:float) -> float:
	# Wet clutch launch, interpolated crank torque, shift cut and a coast drag.
	# Gear selection uses driven-wheel speed, including slip. The governor only
	# trims engine torque. Gravity, braking and contact impulses remain active.
	throttle=move_toward(throttle,pedal*(1.-brake),dt*(spec.throttle_rise if pedal>throttle else 9.))
	shift_time=maxf(0.,shift_time-dt)
	var target:=lerpf(spec.upshift*.491,spec.upshift,throttle)
	if shift_time<=0. and direction>0:
		if gear<spec.ratios.size() and _geared_rpm(gear)>target:
			gear+=1
			shift_time=spec.shift
		elif gear>1 and _geared_rpm(gear)<lerpf(maxf(spec.idle_rpm*1.27,spec.upshift*.207),spec.upshift*.495,throttle) and _geared_rpm(gear-1)<target*.914:
			gear-=1
			shift_time=spec.shift*.798
	clutch=1.-smoothstep(0.,spec.shift*.692,shift_time)
	var shaft:=_geared_rpm(gear)
	var wanted:=maxf(spec.idle_rpm+spec.launch*throttle,shaft)
	rpm=lerpf(rpm,minf(wanted,spec.redline+180.),1.-exp(-dt*20.))
	var torque:=spec.torque_at(rpm)*throttle*(1.-smoothstep(spec.redline-180.,spec.redline,rpm))
	if spec.speed_limit>0.:torque*=1.-smoothstep(spec.speed_limit-3.,spec.speed_limit,speed*3.6)
	if direction<0:torque*=.58*(1.-smoothstep(4.,7.2,speed))
	var overrun:=0.
	if brake<.01 and speed>.4:
		overrun=(1.-throttle)*spec.engine_nm*(.062+rpm/spec.redline*.087)*clampf(forward_speed/2.4,-1.,1.)
	var ratio:=spec.ratios[gear-1]*spec.final_drive*spec.primary_ratio
	return (direction*torque-overrun)*ratio*.9*clutch

func _powertrain(dt: float) -> float:
	if not spec.torque_points.is_empty():return _production_engine(dt)
	throttle = move_toward(throttle, pedal * (1.0 - brake), dt * (4.2 if pedal > throttle else 9.0))
	shift_time = maxf(shift_time - dt, 0.0)
	if shift_time <= 0 and direction > 0:
		if gear < spec.ratios.size() and _geared_rpm(gear) > lerpf(2970.0, 5950.0, throttle):
			gear += 1
			shift_time = 0.285
		elif gear > 1 and _geared_rpm(gear) < lerpf(1350.0, 2450.0, throttle) and _geared_rpm(gear-1) < 5150.0:
			gear -= 1
			shift_time = 0.21
	clutch = 1.0 - smoothstep(0.0, 0.19, shift_time)
	var crank := _geared_rpm(gear)
	var wanted := maxf(spec.idle_rpm + 1020.0 * throttle, crank)
	rpm = lerpf(rpm, wanted, 1.0 - exp(-18.0*dt))
	var curve := clampf(1.0 - 0.245 * pow((rpm - 3860.0)/2980.0,2.0), 0.47, 1.0)
	var limiter := (1.0 - smoothstep(spec.redline - 220.0, spec.redline, rpm))
	var torque := spec.engine_nm * throttle * curve * limiter
	var ratio := spec.ratios[gear-1] * spec.final_drive
	if direction < 0:
		torque *= 0.62 * (1.0 - smoothstep(6.3, 8.0, speed))
	var overrun := 0.0
	if brake < 0.01 and speed > 0.4:
		overrun = (1.0 - throttle) * (9.0 + rpm * 0.0016) * clampf(forward_speed/2.4, -1.0, 1.0)
	return (direction * torque - overrun) * ratio * 0.895 * clutch

func impact_text() -> String:
	return ("~" if impact_estimated else "") + "%d N·s"%roundi(impact_peak)

func _remember_change(state: PhysicsDirectBodyState3D) -> void:
	# On some single-tick contacts the two bodies exchange momentum before
	# a manifold impulse becomes readable. Only consider an isolated body,
	# a large jump and a stable pre-impact history. Never apply another force.
	if contact_count == 0 or lifetime < 2.5 * state.step: return
	var delta := state.linear_velocity - prev_vel
	if delta.length_squared() < 0.09: return
	var other := state.get_contact_collider_object(0)
	if not other is RigidBody3D: return
	var centre := Vector3.ZERO
	for i in range(contact_count):
		if state.get_contact_collider_object(i) != other: return
		centre += state.get_contact_local_position(i)
	centre /= float(contact_count)
	# The wheel data still describe the preceding step. Linear damping is
	# zero. Subtract the external impulse from gravity, air and the tyres.
	var external := state.total_gravity * mass - prev_vel * prev_vel.length() * (0.6125 * spec.drag_area)
	for w in wheels:
		if w.load > 0.5:
			external += w.surface_normal * w.load + w.tyre_force
	var residual := mass * delta - state.step * external
	if residual.length() < 360.0: return
	_pending_impact = {"other":other, "centre":centre, "impulse":residual, "pose":state.transform}

func _read_impacts(state: PhysicsDirectBodyState3D) -> void:
	contact_count = state.get_contact_count()
	var strongest := 0.0
	var p := Vector3.ZERO
	var obj: Object = null
	# A bumper makes a manifold of simultaneous contacts. Report the resultant
	# vector per other body and its impulse-weighted centre, not one corner of it.
	var manifolds := {}
	for i in range(contact_count):
		var other := state.get_contact_collider_object(i)
		if other is RigidBody3D: car_contacts += 1
		var impulse := state.get_contact_impulse(i)
		var amount := impulse.length()
		if amount < .0001: continue
		if not manifolds.has(other):
			manifolds[other] = [Vector3.ZERO,Vector3.ZERO,0.]
		var entry:Array = manifolds[other]
		# Godot reports the local body's contact point in world coordinates.
		entry[0] += impulse
		entry[1] += state.get_contact_local_position(i) * amount
		entry[2] += amount
	for other in manifolds:
		var entry:Array = manifolds[other]
		var magnitude:float = entry[0].length()
		if magnitude > strongest:
			strongest = magnitude
			p = entry[1] / entry[2]
			obj = other
	# A solver value on the next tick takes precedence. Use the estimate
	# only if the collision has ended without a readable impulse.
	var inferred := false
	var pose := state.transform
	var vector := Vector3.ZERO
	if strongest > 0.0:
		vector = manifolds[obj][0]
	elif contact_count == 0 and not _pending_impact.is_empty() and is_instance_valid(_pending_impact.other):
		obj = _pending_impact.other
		vector = _pending_impact.impulse
		p = _pending_impact.centre
		pose = _pending_impact.pose
		strongest = vector.length()
		inferred = true
	if not _pending_impact.is_empty(): _pending_impact.clear()
	if contact_count > 0 and strongest < .0001: _remember_change(state)
	cooldown = maxf(0.0, cooldown - state.step)
	if strongest > 50.0:
		var local := pose.affine_inverse() * p
		var section := "front" if local.z < -1.38 else ("rear" if local.z > 1.58 else "door")
		var corner := "left" if local.x < -0.36 else ("right" if local.x > 0.36 else "centre")
		if strongest > impact_peak:
			impact_peak = strongest
			impact_position = p
			impact_vector = vector
			impact_estimated = inferred
			impact_zone = section + "-" + corner
		if cooldown == 0.0:
			impact_count += 1
			struck.emit(obj, section+"-"+corner, strongest, p)
		cooldown = 0.24

func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	var tr := state.transform
	var dt := state.step
	var v := state.linear_velocity
	lifetime += dt
	forward_speed = -tr.basis.z.dot(v)
	speed = Vector2(v.x, v.z).length()
	driven_distance += speed * dt
	var a := (v - prev_vel) / dt
	forward_accel = lerpf(forward_accel, clampf(-tr.basis.z.dot(a),-36.0,36.0),0.135)
	lateral_accel = lerpf(lateral_accel, clampf(tr.basis.x.dot(a),-36.0,36.0),0.135)
	_read_impacts(state)
	prev_vel = v
	var rack_limit := spec.steer_limit / (1.0 + spec.steering_speed * speed * speed)
	var desired := steer_target * rack_limit
	var slew := maxf(0.25, 2.16 / (1.0 + speed * 0.215))*spec.steering_gain
	steer = move_toward(steer, desired, dt * (slew if absf(desired) > absf(steer) else slew * 1.52))
	steer_kick *= exp(-10.5 * dt)
	var angle := clampf(steer + steer_kick + alignment, -0.64, 0.64)
	var space := state.get_space_state()
	for w in wheels:
		var turn := 0.0
		if w.front:
			# The inside wheel describes the smaller circle.
			turn = -atan(tan(angle) / (1.0 - w.arm.x * tan(angle) / spec.wheel_base()))
		w.probe(space, tr, turn, dt, detailed)
	var axle_drive := _powertrain(dt)
	grip = 0.0
	abs_active = false
	load_front = 0.0
	load_rear = 0.0
	for w in wheels:
		var other := wheels[w.index ^ 1]
		var roll := (w.compression - other.compression) * (spec.front_antiroll if w.front else spec.rear_antiroll)
		var bias := spec.front_brake_bias if w.front else 1.0 - spec.front_brake_bias
		var torque := brake * spec.brake_torque * bias * 0.5
		if not w.front:
			torque += handbrake * 2350.0
		var drive_share:=spec.front_drive if w.front else 1.-spec.front_drive
		w.resolve(state, dt, roll, 0.5 * axle_drive * drive_share, torque, mu_factor, w.front or handbrake <= 0.1)
		if w.front:
			load_front += w.load
			if w.edge > 0.0:
				steer_kick = clampf(steer_kick + w.arm.x * w.edge * w.load * dt * 0.00021, -0.073, 0.073)
		else:
			load_rear += w.load
		grip = maxf(grip, w.grip_use)
		abs_active = abs_active or w.abs_active
	state.apply_central_force(-v * v.length() * (0.6125 * spec.drag_area))
