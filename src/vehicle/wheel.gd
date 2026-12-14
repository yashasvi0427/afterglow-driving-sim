extends RefCounted
## A wheel carries its own spring, damper, tyre and angular momentum.
## Each probe follows a sample of the rounded rolling envelope. A step can
## lift the wheel and push it back before the hub crosses the kerb.
const Spec = preload("res://src/vehicle/hatch_spec.gd")
var spec: Spec
var index: int
var front: bool
var arm: Vector3
var free_length: float
var max_travel: float
var tread: Array[Vector3] = []
var query := PhysicsRayQueryParameters3D.new()

var touching := false
var compression := 0.0
var previous := 0.0
var length := 0.0
var contact := Vector3.ZERO
var surface_normal := Vector3.UP
var tangent := Vector3.FORWARD
var lateral := Vector3.RIGHT
var steer := 0.0
var load := 0.0
var spring_load := 0.0
var slip := 0.0
var side_slip := 0.0
var grip_use := 0.0
var omega := 0.0
var spin := 0.0
var edge := 0.0
var contact_speed := 0.0
var tyre_force := Vector3.ZERO
var local_mu := 1.0
var abs_active := false
var drive_limited := false
var sample_count := 0
var contact_radius:=0.
var lean_trail:=0.
var lateral_thrust:=0.

func _init(s: Spec, i: int) -> void:
	spec = s
	index = i
	front = i < 2
	arm = spec.arm(i)
	free_length = spec.cg_height - spec.wheel_radius + spec.droop(front)
	max_travel = spec.droop(front) + spec.suspension_extra
	query.collision_mask = 1
	query.collide_with_areas = false
	query.hit_from_inside = false
	# X follows the patch forward, Z crosses the tread and Y is the
	# distance from hub to tyre surface, all in metres.
	for along in [0.0, -0.095, 0.095, -0.17, 0.17, -0.234, 0.234, -0.281, 0.281]:
		if absf(along)>=spec.wheel_radius:continue
		var drop := sqrt(spec.wheel_radius * spec.wheel_radius - along * along)
		tread.append(Vector3(along, drop, 0.0))
		if absf(along) < 0.25:
			for side in [-1.0, 1.0]:
				tread.append(Vector3(along, drop - 0.011, side * spec.tyre_half_width * 0.93))
	clear(0.0)

func clear(forward_mps: float) -> void:
	omega = forward_mps / spec.wheel_radius
	compression = spec.droop(front)
	previous = compression
	length = free_length - compression
	touching = false
	spin = 0.0
	steer = 0.0
	load = 0.0
	slip = 0.0
	side_slip = 0.0
	edge = 0.0
	grip_use = 0.0
	tyre_force = Vector3.ZERO
	abs_active = false
	drive_limited = false

func probe(space: PhysicsDirectSpaceState3D, tr: Transform3D, angle: float, dt: float, detailed: bool) -> void:
	steer = angle
	var was_touching := touching
	touching = false
	var up := tr.basis.y
	var fwd := -tr.basis.z.rotated(up, angle)
	var right := tr.basis.x.rotated(up, angle)
	var pivot := tr * arm
	var ray := -up * (free_length + spec.wheel_radius + 0.085)
	var best := free_length + 0.001
	var best_offset := Vector3.ZERO
	var middle_height := -10.0
	var normal := up
	var road_mu := 1.0
	sample_count = 0
	for offset in tread:
		if not detailed and sample_count > 0:
			break
		sample_count += 1
		var start := pivot + fwd * offset.x + right * offset.z + up * 0.08
		query.from = start
		query.to = start + ray
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			continue
		var point: Vector3 = hit.position
		var height := (point - pivot).dot(up)
		if sample_count == 1:
			middle_height = height
		var candidate := -height - offset.y
		if candidate >= best or (hit.normal as Vector3).dot(up) < 0.26:
			continue
		best = candidate
		best_offset = offset
		normal = hit.normal
		contact = point
		road_mu = hit.collider.get_meta(&"grip", 1.0)
		touching = true
	previous = compression
	compression = clampf(free_length - best, 0.0, max_travel)
	length = free_length - compression
	edge = 0.0
	spring_load = 0.0
	local_mu = road_mu
	surface_normal = normal
	if touching:
		# Keep the true plane normal on slopes. Where the leading part of a
		# tyre meets a step, point the reaction toward the hub instead.
		var top_above := (contact - pivot).dot(up) - middle_height
		if middle_height > -5.0 and top_above > 0.025 and best_offset.length_squared() > 0.0:
			var beyond_plane := top_above + (fwd * best_offset.x + right * best_offset.z).dot(normal) / maxf(0.35, up.dot(normal))
			edge = clampf((beyond_plane - 0.017) / 0.044, 0.0, 1.0)
			var hub_dir := (pivot - up * best - contact).normalized()
			surface_normal = normal.lerp(hub_dir, edge * 0.88).normalized()
		# Limit the high-frequency damper force on discrete samples of a sharp edge.
		var rate := (compression - previous) / dt
		if not was_touching:
			rate = 0.0
		var bump := maxf(compression - (max_travel - 0.04), 0.0)
		var damp := spec.damper_bump if rate > 0.0 else spec.damper_rebound
		var slow := clampf(rate, -0.52, 0.52)
		var damper := damp * (slow + 0.28 * clampf(rate - slow, -3.8, 5.5))
		spring_load = clampf(spec.spring(front) * compression + damper + 2300000.0 * bump * bump, 0.0, spec.bump_limit)
	tangent = fwd.slide(surface_normal).normalized()
	lateral = tangent.cross(surface_normal).normalized()

func resolve(state: PhysicsDirectBodyState3D, dt: float, roll: float, drive: float, brake: float, mu_factor: float, use_abs: bool) -> void:
	var r := spec.wheel_radius
	var iw := spec.wheel_inertia
	var origin := state.transform.origin
	load = maxf(0.0, spring_load + roll) if touching else 0.0
	abs_active = false
	drive_limited = false
	tyre_force = Vector3.ZERO
	grip_use = 0.0
	slip = 0.0
	side_slip = 0.0
	if load > 0.5:
		var off := contact - origin
		var v := state.linear_velocity + state.angular_velocity.cross(off)
		contact_speed = tangent.dot(v)
		var sideways := lateral.dot(v)
		var speed := absf(contact_speed)
		var mu := spec.friction * mu_factor * local_mu * clampf(1.0 - 0.075 * (load / 3000.0 - 1.0), 0.80, 1.12)
		var budget := load * mu
		var f_lat := -(spec.front_stiffness if front else spec.rear_stiffness) * sideways / (speed + 2.4)
		if spec.bike:
			f_lat+=lateral_thrust*budget
			if brake>budget*r*1.26 and not use_abs and absf(omega*r)<speed*.28:
				f_lat*=.22
		# At high pedal pressure modulate each brake against available grip.
		# Partial throttle allows slip. Traction control prevents endless wheelspin.
		if use_abs and speed > 1.6 and brake > budget * r * 0.955:
			brake = budget * r * 0.955
			abs_active = true
		if (not spec.bike or spec.electronics) and absf(drive) > budget * r * spec.tcs:
			drive = signf(drive) * budget * r * spec.tcs
			drive_limited = true
		if (not spec.bike or spec.electronics) and spec.tcs>1.02 and absf(omega*r-contact_speed)>maxf(1.12,speed*.137) and drive*omega>0.:
			drive*=1.-.45*smoothstep(.13,.36,absf(omega*r-contact_speed)/maxf(4.,speed))
			drive_limited=true
		var rolling := spec.rolling_factor * load * r * clampf(contact_speed * 3.0, -1.0, 1.0)
		var free_w := omega + (drive - rolling) * dt / iw
		var brake_step := brake * dt / iw
		# The contact force changes wheel speed within this same step. Solve
		# longitudinal slip implicitly instead of subtracting two large torques
		# explicitly at walking pace. Static brake torque may balance wheel torque.
		var k := (20800. if spec.bike else 56600.0) / maxf(speed, 1.75)
		var locked_force := clampf(-k * contact_speed, -budget, budget)
		var brake_sign := signf(free_w - locked_force * r * dt / iw)
		var candidate_w := free_w - brake_sign * brake_step
		var f_long := k * (candidate_w * r - contact_speed) / (1.0 + k * dt * (r * r / iw + 0.0025))
		var locked := brake_step > 0.0 and absf(free_w - locked_force * r * dt / iw) <= brake_step
		if locked:
			f_long = locked_force
		slip = (omega * r - contact_speed) / maxf(speed, 1.75)
		side_slip = atan2(sideways, speed + 0.65)
		var friction_demand := Vector2(f_long, f_lat)
		var norm := friction_demand.length() / maxf(budget, 0.001)
		var peak := 1.0 - 0.105 * smoothstep(0.18, 0.95, maxf(absf(slip), absf(side_slip)))
		if norm > peak:
			friction_demand *= peak / norm
		grip_use = minf(norm, 1.0)
		omega = move_toward(free_w - friction_demand.x * r * dt / iw, 0.0, brake_step)
		tyre_force = tangent * friction_demand.x + lateral * friction_demand.y
		state.apply_force(surface_normal * load + tyre_force, off)
	else:
		omega = move_toward(omega + drive * dt / iw, 0.0, (brake + 1.4) * dt / iw)
	var ceiling:=210. if spec.code=="kiran" else 388.
	omega = clampf(omega, -ceiling, ceiling)
	spin = wrapf(spin - omega * dt, -PI, PI)
