extends Resource
## Fictional 1.3-litre front-drive supermini. SI units, local -Z points forward.
## Wheel order is front left, front right, rear left, rear right.
@export var mass_kg := 1200.0
@export var wheel_radius := 0.307
@export var tyre_half_width := 0.089
@export var track := 1.482
@export var front_arm := 1.075
@export var rear_arm := 1.355
@export var cg_height := 0.535
@export var front_spring := 34200.0
@export var rear_spring := 29200.0
@export var front_antiroll := 6500.0
@export var rear_antiroll := 4900.0
@export var damper_bump := 2400.0
@export var damper_rebound := 3480.0
@export var wheel_inertia := 1.18
@export var friction := 0.99
@export var front_brake_bias := 0.665
@export var brake_torque := 4250.0
@export var steer_limit := 0.57
@export var engine_nm := 136.0
@export var ratios := PackedFloat32Array([3.48, 2.02, 1.36, 1.01, 0.805])
@export var final_drive := 4.105
@export var idle_rpm := 890.0
@export var redline := 6540.0
@export var drag_area := 0.68

func wheel_base() -> float:
	return front_arm + rear_arm

func spring(front: bool) -> float:
	return front_spring if front else rear_spring

func static_load(front: bool) -> float:
	return (9.81 if bike else 4.905) * mass_kg * (rear_arm if front else front_arm) / wheel_base()

func droop(front: bool) -> float:
	return static_load(front) / spring(front)

func arm(index: int) -> Vector3:
	return Vector3(track * (-0.5 if index % 2 == 0 else 0.5), 0.0, -front_arm if index < 2 else rear_arm)

# Optional parameters for production engines. An empty curve retains the original
# 1.3-litre envelope used by the M1 telemetry fixtures.
var front_drive:=1.
var torque_points:=PackedVector2Array()
var upshift:=5950.
var shift:=.285
var launch:=1020.
var front_stiffness:=46400.
var rear_stiffness:=50700.
var steering_gain:=1.
var steering_speed:=.0102
var tcs:=1.018
var speed_limit:=0.
var dimensions:=Vector4(1.776,1.517,1.84,2.09)
var clearance:=.165
var moment:=Vector3(1410.,1610.,518.)
var code:="kiran"
var bike:=false
var electronics:=true
var suspension_extra:=.116
var throttle_rise:=4.2
var primary_ratio:=1.
var bump_limit:=17200.
var rolling_factor:=.0135

func configure(record:Dictionary) -> void:
	code=record.id
	mass_kg=record.kg
	engine_nm=record.nm
	bike=record.kind=="bike"
	clearance=record.clearance/1000.
	var dim:Array=record.dimensions
	dimensions=Vector4(dim[0],dim[1],dim[2],dim[3])
	if not record.has("physics"):return
	var data:Dictionary=record.physics
	for k in data:
		match k:
			"torque":
				torque_points.clear()
				for pair in data.torque:
					torque_points.append(Vector2(pair[0],pair[1]))
			"inertia":moment=Vector3(data.inertia[0],data.inertia[1],data.inertia[2])
			"ratios":ratios=PackedFloat32Array(data.ratios)
			_:
				assert(k in self, "Unrecognised vehicle property "+str(k))
				set(k,float(data[k]))
	assert(absf(wheel_base())>1.0 and wheel_radius>.20 and ratios.size()>=2)
	assert(front_drive>=0. and front_drive<=1. and cg_height>clearance)
	assert(torque_points.size()>=2 and torque_points[-1].x>=redline)
	assert(torque_points[0].x==0.)
	for i in range(1,torque_points.size()):
		assert(torque_points[i].x>torque_points[i-1].x)

func torque_at(value:float) -> float:
	if torque_points.is_empty():
		return engine_nm*clampf(1.0 - 0.245 * pow((value - 3860.0)/2980.0,2.0), 0.47, 1.0)
	for i in range(1,torque_points.size()):
		var b:=torque_points[i]
		if b.x>=value:
			var a:=torque_points[i-1]
			return lerpf(a.y,b.y,clampf((value-a.x)/(b.x-a.x),0.,1.))
	return torque_points[-1].y
