extends "res://src/presentation/chase.gd"
## The production camera retains the original chase springs and world query.
const Y:=Vector3.UP
var eye:=Vector3(.356,.7,.06)
var tracking:=false
var bike:=false
var air:=0.
var view_roll:=0.
var current_horizon:=Vector3.UP
var driver_look:=0.

func _init() -> void:
	mode_labels=["Chase","Low chase","Bonnet","Wide","Cockpit","Cinematic"]

func setup(chassis:Car,head:Vector3,motorcycle:bool) -> void:
	eye=head
	bike=motorcycle
	short_boom=bike
	mode_labels[2]="Handlebar" if bike else "Bonnet"
	mode_labels[4]="Rider view" if bike else "Cockpit"
	mode=0
	view_roll=0.
	bind(chassis)

func tick(dt:float,instant:=false) -> void:
	if not is_instance_valid(target):return
	near=.033 if mode==4 or mode==2 else .084
	set_cull_mask_value(3,not bike or mode not in [2,4] or rear_view)
	set_cull_mask_value(2,mode!=4 or rear_view or bike)
	if mode<2 or mode==3:
		super.tick(dt,instant)
		return
	if mode==2 and not bike:
		super.tick(dt,instant)
		var pose:=target.global_transform if instant else target.get_global_transform_interpolated()
		var d:=target.spec.dimensions
		if rear_view:
			global_position=pose*Vector3(0,d.y*.839-target.spec.cg_height,d.w+.073)
		else:
			global_position=pose*Vector3(0,d.y*.79-target.spec.cg_height,-maxf(.935,d.z*.554))
		if not rear_view:rotate_object_local(Vector3.RIGHT,-.078)
		return
	timer+=dt
	var tr:=target.global_transform if instant else target.get_global_transform_interpolated()
	if tr.origin.distance_squared_to(target.global_position)>3.24:tr=target.global_transform
	var cf:=tr.basis
	var centre:=tr.origin
	var up:=cf.y
	var back:=cf.z
	var forward:=-back
	var facing:=forward.slide(Y).normalized()
	if facing.length_squared()<.01:facing=Vector3.FORWARD
	if rear_view:
		global_position=tr*Vector3(0,eye.y+.105,target.spec.dimensions.w+.128)
		look_at(global_position+back-Y*.068,Y)
		fov=68.
		return
	if mode==5:
		var dir:=facing.rotated(Y,.824+.616*sin(.256*timer)+orbit)
		var gap:=(5.78+smoothstep(7.,29.,target.speed)*1.95)*zoom
		var anchor:=centre+Y*(.273 if not bike else .486)
		var pos:=anchor+dir*gap+Y*maxf(.12,.68+.57*cos(.376*timer)+elevation)
		var ray:=PhysicsRayQueryParameters3D.create(anchor,pos,1|4)
		var result:=get_world_3d().direct_space_state.intersect_ray(ray)
		if not result.is_empty():
			pos=result.position+result.normal*.28
			if pos.distance_to(centre)<3.:
				pos=anchor-facing*4.82+Y*2.83
		global_position=pos
		if pos.distance_to(anchor)>.06:look_at(anchor,Y)
		fov=43. if not bike else 34.
		return
	delay=maxf(0.,delay-dt)
	if not dragging and delay<=0.:
		orbit=lerp_angle(orbit,0.,1.-exp(-5.*dt))
		elevation=lerpf(elevation,0.,1.-exp(-5.*dt))
	var bob:=sin(timer*33.)*target.speed*.000073
	var delta:=clampf(-target.lateral_accel*.0032,-.046,.046)
	var local:=eye+Vector3(delta,bob,clampf(target.forward_accel*.0027,-.029,.042))
	if mode==2:
		local=Vector3(0,eye.y-.159,eye.z-.087)
		fov=79.
	else:fov=76.5 if not bike else 78.1
	fov=clampf(fov*zoom,55.,94.)
	global_position=tr*local
	var h:=clampf(orbit,-1.194,1.194)
	var dir:=forward.rotated(cf.y,h)
	var y:=up.lerp(Y,.435 if bike else .079).normalized()
	var pitch:=.158 if not bike else (.232 if mode==2 else .191)
	look_at(global_position+dir-y*(pitch+elevation*.093),y)
