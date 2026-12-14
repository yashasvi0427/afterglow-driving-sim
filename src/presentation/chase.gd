extends Camera3D
## A spring boom with a separate vertical horizon, drag-look and collision check.
const Car = preload("res://src/vehicle/car.gd")
var target: Car
var mode := 0
var rear_view := false
var orbit := 0.0
var elevation := 0.0
var dragging := false
var pinned := false
var delay := 0.0
var arm := Vector3.BACK
var eye_y := 0.0
var base_pitch := 0.0
var jolt := 0.0
var timer := 0.0
var mode_labels := ["Chase","Low chase","Bonnet","Wide"]
var fixed := false
var fixed_pose := Transform3D.IDENTITY
var fixed_fov := 52.0
var zoom := 1.0
var after_placement:=0
var short_boom:=false

func bind(car:Car) -> void:
	target = car
	name = "Chase"
	near = .084
	far = 5650
	fov = 57
	current = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	snap()

func snap() -> void:
	arm = target.global_basis.z
	eye_y = target.global_position.y
	base_pitch = arm.y
	orbit = 0
	elevation = 0
	zoom = 1.0
	dragging = false
	pinned = false
	timer = 0.0
	jolt = 0.0
	rear_view = false
	fixed = false
	after_placement=2
	tick(0.0,true)

func next_view() -> String:
	mode = (mode+1)%mode_labels.size()
	snap()
	return mode_labels[mode]

func pointer(event:InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index in [MOUSE_BUTTON_RIGHT,MOUSE_BUTTON_LEFT]:
			dragging = event.pressed
			delay = 1.5
		if event.button_index == MOUSE_BUTTON_WHEEL_UP: zoom=maxf(.72,zoom-.065)
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN: zoom=minf(1.43,zoom+.065)
	if event is InputEventMouseMotion and dragging:
		orbit = wrapf(orbit-event.relative.x*.007,-PI,PI)
		elevation = clampf(elevation+event.relative.y*.009,-1.34,4.8)
		delay = 1.5

func _process(delta:float) -> void:
	if target and not fixed:
		tick(minf(delta,.1),after_placement>0)
		after_placement=maxi(0,after_placement-1)
	elif fixed:
		global_transform = fixed_pose
		fov = fixed_fov

func tick(delta:float, instant:=false) -> void:
	timer += delta
	var tr := target.global_transform if instant else target.get_global_transform_interpolated()
	# Interpolation history can still refer to the old carriageway for one
	# draw after a reset from input. Do not damp a teleport as a suspension bump.
	if tr.origin.distance_squared_to(target.global_position)>3.24:
		tr=target.global_transform
		instant=true
	if absf(eye_y-tr.origin.y)>2.05:
		instant=true
	var v := target.linear_velocity
	var speed := target.speed
	var mount := tr.origin
	var up := Vector3.UP
	var heading := tr.basis.z.slide(up).normalized()
	if heading.length_squared() < .1: heading = Vector3.BACK
	var settled := 1.0 if instant else 1.0-exp(-delta*7.5)
	var drift := clampf(tr.basis.x.dot(v)*.026,-.23,.23) if target.forward_speed>4.0 else 0.0
	var want := heading.rotated(up,-drift)
	if instant or arm.dot(want)<-.9:
		arm = want
	else:
		arm = arm.slerp(want,settled).normalized()
	eye_y = lerpf(eye_y,mount.y,1.0 if instant else 1.0-exp(-delta*15.0))
	base_pitch = lerpf(base_pitch,clampf(tr.basis.z.y,-.21,.21),settled)
	delay = maxf(0,delay-delta)
	if delay<=0 and not dragging and not pinned:
		orbit = lerp_angle(orbit,0.0,1.0-exp(-5.0*delta))
		elevation = lerpf(elevation,0.0,1.0-exp(-5.0*delta))
	var blend := smoothstep(2.,37.,speed)
	var boom := [6.59,5.28,0.0,8.29]
	var heights := [2.18,1.29,0.0,3.61]
	var lenses := [56.,52.,69.,59.]
	if short_boom:
		boom=[4.83,3.42,0.,7.01]
		heights=[1.877,1.061,0.,3.21]
		lenses=[52.,49.,78.,59.]
	var away := arm.rotated(up,orbit+(PI if rear_view else 0.0))
	var fov_goal:float = lenses[mode]+blend*5.8
	fov = lerpf(fov,fov_goal,settled)
	jolt = maxf(jolt-2.6*delta,0)
	if mode==2:
		var dir := -tr.basis.z
		global_position = mount+tr.basis.y*.74+dir*.898
		if rear_view:
			dir = tr.basis.z
			global_position = mount+tr.basis.y*.738+dir*1.935
		var oriented := dir.rotated(tr.basis.y,orbit)
		look_at(global_position+oriented-tr.basis.y*.092,tr.basis.y)
		return
	var range_m := (float(boom[mode])+blend*.52)*zoom
	var rise := float(heights[mode])+elevation
	var shoulder := clampf(-target.lateral_accel*.013,-.12,.12)
	var pos := mount + away*range_m + tr.basis.x*shoulder
	pos.y = maxf(mount.y+.46,eye_y+rise*sqrt(zoom)+range_m*base_pitch*heading.dot(away))
	var centre := mount+up*.51
	var q := PhysicsRayQueryParameters3D.create(centre,pos,1|4)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		pos = (hit.position as Vector3)+hit.normal*.26
	global_position = pos+Vector3(sin(timer*62.),cos(timer*51.),0)*jolt*.047
	var aim := mount-away*3.5
	aim.y = lerpf(mount.y,eye_y,.63)+.532 - base_pitch*3.5*heading.dot(away)
	aim += tr.basis.x * clampf(-target.angular_velocity.y*.82,-.34,.34)
	if global_position.distance_to(aim)>.06:
		look_at(aim,up)
		rotate_object_local(Vector3.BACK,clampf(-target.lateral_accel*.0014,-.022,.022))
