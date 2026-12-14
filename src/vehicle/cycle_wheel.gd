extends "res://src/vehicle/wheel.gd"
## The rounded shoulder is a crown swept around the rim. As the bike rolls
## the point vertically below its hub migrates across this contact patch.
const FRACTIONS:=[0.,-.279,.279,-.512,.512,-.733,.733,-.886,.886]
var held:=.0
var suspension_axis:=Vector3.UP

func probe(space: PhysicsDirectSpaceState3D,tr:Transform3D,angle:float,dt:float,detailed:bool) -> void:
	var up:=tr.basis.y
	var cross:=tr.basis.x.rotated(up,angle)
	var lateral_offset:=clampf(-cross.y,-.94,.94)
	var round_r:=spec.tyre_half_width*.944
	var side:=round_r*lateral_offset
	var drop:=round_r*sqrt(maxf(.0,1.-lateral_offset*lateral_offset))
	var main:=spec.wheel_radius-round_r
	tread.clear()
	for f:float in FRACTIONS:
		var z:=f*main
		var y:=sqrt(maxf(.0,main*main-z*z))+drop
		tread.append(Vector3(z,y,side))
		if detailed and absf(f)<.32:
			for s:float in [-.387,.387]:
				var u:=clampf(lateral_offset+s,-.96,.96)
				var rim:=y-drop+round_r*sqrt(1.-u*u)
				tread.append(Vector3(z,rim,u*round_r))
	super.probe(space,tr,angle,dt,detailed)
	lateral_thrust=clampf(lateral_offset*.078,-.071,.071)
	# Project the spring force onto the ground normal as the machine leans.
	spring_load*=clampf(up.dot(surface_normal),.441,1.)
	suspension_axis=up
