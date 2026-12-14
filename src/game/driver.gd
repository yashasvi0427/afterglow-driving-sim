extends RefCounted
## Convert conventional key or stick controls to actuator requests. No input
## code changes a chassis transform or velocity. Test drivers share this interface.
const Car = preload("res://src/vehicle/car.gd")
var backwards := false
var reverse_wait := 0.0
var still_holding := true
var joystick := -1
var override_inputs := false
var gas := 0.0
var slow := 0.0
var steer := 0.0
var park := 0.0

func reset() -> void:
	backwards = false
	reverse_wait = 0.0
	still_holding = true
	manual(0,0,0)

func manual(pedal:float,brake:float,turn:float,handbrake:=0.0) -> void:
	gas = pedal
	slow = brake
	steer = turn
	park = handbrake

static func key(a:Key,b:Key) -> float:
	return float(Input.is_physical_key_pressed(a) or Input.is_key_pressed(b))

func read() -> void:
	if override_inputs: return
	gas = key(KEY_W,KEY_UP)
	slow = key(KEY_S,KEY_DOWN)
	steer = key(KEY_D,KEY_RIGHT)-key(KEY_A,KEY_LEFT)
	park = float(Input.is_key_pressed(KEY_SPACE))
	if joystick<0: return
	gas = maxf(gas,Input.get_joy_axis(joystick,JOY_AXIS_TRIGGER_RIGHT))
	slow = maxf(slow,Input.get_joy_axis(joystick,JOY_AXIS_TRIGGER_LEFT))
	var x := Input.get_joy_axis(joystick,JOY_AXIS_LEFT_X)
	if absf(x)>.135: steer = signf(x)*pow((absf(x)-.135)/.865,1.38)
	if Input.is_joy_button_pressed(joystick,JOY_BUTTON_A): park=1.

func apply(car:Car,dt:float) -> void:
	if gas>.02 or slow>.02 or park>.1: still_holding=false
	if still_holding:
		car.controls(0.0,1.0,steer)
		return
	# Always stop before engaging reverse. A tap on S at a junction holds the car.
	if slow>.05 and gas<.03 and park<.08 and car.speed<.45:
		reverse_wait += dt
		if reverse_wait>.43: backwards=true
	else:
		reverse_wait=0.
	if gas>.02 and car.speed<.45: backwards=false
	if backwards:
		car.controls(slow,gas,steer,park,true)
	else:
		car.controls(gas,slow,steer,park,false)
