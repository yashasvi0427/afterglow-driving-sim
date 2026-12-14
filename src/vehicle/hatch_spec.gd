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
	return 4.905 * mass_kg * (rear_arm if front else front_arm) / wheel_base()

func droop(front: bool) -> float:
	return static_load(front) / spring(front)

func arm(index: int) -> Vector3:
	return Vector3(track * (-0.5 if index % 2 == 0 else 0.5), 0.0, -front_arm if index < 2 else rear_arm)
