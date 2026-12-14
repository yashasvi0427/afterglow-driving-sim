extends RigidBody3D
## Guided traffic uses a low-cost lane follower until impact. On contact
## release the guide, leaving the normal rigid-body solver in charge.
const Plan=preload("res://src/v1/lane_plan.gd")
const Commuter=preload("res://src/v1/commuters.gd")
const Art=preload("res://src/v1/traffic_art.gd")
const Kit=preload("res://src/presentation/mesh_kit.gd")
const Y:=Vector3.UP
var trip:Plan
var ident:=0
var kind:=0
var half_length:=2.
var half_width:=.858
var height:=.771
var stage:=0
var speed:=.0
var progress:=.0
var wanted:=.0
var lead:=INF
var brake:=false
var flash:=false
var active:=true
var unpiloted:=false
var incident:=false
var released_for:=0.
var stopped_for:=.0
var contact_type:=""
var first_speed:=.0
var impulse:=.0
var outbound:=.0
var life:=.0
var waiting:=false
var advanced:=0
var blocked_since:=.0
var rolling:=false
var intent:Array[Transform3D]=[]
var guide:=Transform3D.IDENTITY
var goal_position:=Vector3.ZERO
var planned:=Transform3D.IDENTITY
var start:=Transform3D.IDENTITY
var elapsed:=0.
var interval:=0.
var distance:=0.
var wait_control:=0.
var interest:=0.
var step_period:=.1
var stop_lamps:MeshInstance3D
var head_lamps:MeshInstance3D
var body:MeshInstance3D
var commuter_lean:=.0
var close:=true
var wet:=false
var last_signal:=-1
var display_lights:=false
var tracked:=false
var driving:=false
var previous_velocity:=Vector3.ZERO
var release_delta:=.0
var index:=0
var near_signal:=-1

static func front_extent(type:int) -> float:
	if type==1:return 5.225
	if type==Commuter.TRIKE:return 1.226
	if type==Commuter.SCOOTER:return .881
	return 2.006

func setup(plan:Plan,type:int,number:int,render:bool,beams:bool,velocity:float) -> void:
	ident=number
	trip=plan
	kind=type
	name="Local vehicle %d"%number
	var bus:=type==1
	collision_layer=2
	collision_mask=2
	mass=11480. if bus else (1090. if type==0 else 1254.+(type-3)*81.)
	half_length=front_extent(type)
	half_width=1.213 if bus else .857
	height=1.556 if bus else .771
	if type==Commuter.TRIKE:
		mass=496.
		half_width=.604
		height=.887
	elif type==Commuter.SCOOTER:
		mass=191.
		half_width=.312
		height=.829
	max_contacts_reported=8
	can_sleep=false
	continuous_cd=true
	gravity_scale=0.
	angular_damp_mode=DAMP_MODE_REPLACE
	angular_damp=.0
	linear_damp_mode=DAMP_MODE_REPLACE
	linear_damp=.0
	center_of_mass_mode=CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass=Vector3(0.,-.291 if bus else -.191,0.)
	physics_material_override=PhysicsMaterial.new()
	physics_material_override.bounce=.058
	physics_material_override.friction=.464
	var shape:=BoxShape3D.new()
	shape.size=Vector3(half_width*2.,2.*(height-.16),half_length*2.)
	var hitbox:=CollisionShape3D.new()
	hitbox.shape=shape
	add_child(hitbox)
	if render:
		body=MeshInstance3D.new()
		body.name="Coach" if bus else ("Meter taxi" if type==0 else "City car")
		if kind==Commuter.TRIKE:body.name="Meter auto"
		if kind==Commuter.SCOOTER:body.name="Scooter"
		body.mesh=Art.mesh(type)
		body.position=-Y*height
		add_child(body)
		stop_lamps=MeshInstance3D.new()
		head_lamps=MeshInstance3D.new()
		for filaments:MeshInstance3D in [stop_lamps,head_lamps]:
			var behind:=filaments==stop_lamps
			filaments.mesh=Art.beams(type,behind)
			filaments.position=-Y*height
			filaments.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			filaments.visibility_range_end=166.
			filaments.visible=beams and not behind
			add_child(filaments)
	speed=velocity
	reset_pose()

func reset_pose() -> void:
	guide=trip.pose(progress)
	guide.origin+=guide.basis.y*height
	planned=guide
	start=guide
	transform=guide
	linear_velocity=-guide.basis.z*speed
	interval=.0
	elapsed=.0
	wait_control=.0

func update(dt:float) -> void:
	life+=dt
	if unpiloted:
		released_for+=dt
		return
	wait_control-=dt
	var dv:=wanted-speed
	var push:=1.31 if kind==1 else 2.28
	if kind==Commuter.TRIKE:push=1.68
	var slow:=3.153 if kind==1 else 4.25
	if lead<.26+speed*.741:slow=5.698 if wet else 7.86
	speed=move_toward(speed,wanted,dt*(push if dv>0 else slow))
	progress=minf(progress+speed*dt,trip.length)
	if speed<.22:stopped_for+=dt
	else:stopped_for=0.
	if stop_lamps:
		var red:=dv<-.46 or speed<.58
		if red!=brake:stop_lamps.visible=red
		brake=red
	# Path samples are sparse at the edge of the active radius. Physics
	# still runs at 120 Hz. Interpolate poses between the samples.
	if elapsed+.00005>=interval or (speed<=.02 and rolling):
		start=guide
		interval=step_period
		elapsed=.0
		planned=trip.pose(minf(trip.length,progress+speed*maxf(.0,interval-dt)))
		planned.origin+=planned.basis.y*height
		rolling=speed>.02
	elapsed+=dt
	guide=start.interpolate_with(planned,clampf(elapsed/interval,.0,1.))
	# Lean the visual around the tyre contact during turns. The ambient
	# scooter uses the inexpensive traffic body, independent of rider input.
	if kind==Commuter.SCOOTER and body and close:
		var delta:=trip.point(progress+2.)-2.*trip.point(progress)+trip.point(progress-2.)
		var bend:=delta.dot(guide.basis.x)*.25
		var lean:=-clampf(atan(bend*speed*speed/9.81),-.475,.475)
		commuter_lean=move_toward(commuter_lean,lean,dt*1.42)
		body.rotation.z=commuter_lean
		stop_lamps.rotation.z=commuter_lean
		head_lamps.rotation.z=commuter_lean

func _integrate_forces(state:PhysicsDirectBodyState3D) -> void:
	if unpiloted:
		outbound=maxf(outbound,state.linear_velocity.length())
		return
	# A swept hit can change velocity a tick before the contact
	# manifold appears. Never feed that momentum back to the guide.
	if driving:
		release_delta=state.linear_velocity.distance_to(previous_velocity)
		if release_delta>.149:
			incident=true
			contact_type="swept"
	for j in range(state.get_contact_count()):
		var other:=state.get_contact_collider_object(j)
		if not (other is RigidBody3D):continue
		contact_type="traffic" if other.has_meta(&"local_traffic") else "vehicle"
		impulse=maxf(impulse,state.get_contact_impulse(j).length())
		incident=true
	if incident:
		unpiloted=true
		first_speed=speed
		gravity_scale=1.
		collision_mask=1|2|4
		linear_damp=.116
		angular_damp=.588
		if stop_lamps:stop_lamps.visible=true
		return
	var dt:=state.step
	var tr:=state.transform
	var velocity:=(guide.origin-tr.origin)/dt
	state.linear_velocity=velocity.limit_length(speed+1.67)
	previous_velocity=state.linear_velocity
	driving=true
	var turn:=(guide.basis*tr.basis.transposed()).orthonormalized().get_rotation_quaternion()
	if turn.w<.0:turn=-turn
	var angle:=turn.get_angle()
	state.angular_velocity=turn.get_axis()*minf(1.634,angle/dt) if angle>.00001 else Vector3.ZERO
