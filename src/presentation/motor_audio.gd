extends AudioStreamPlayer
## Live, sample-free cockpit/exterior mix. The in-line four fires twice per
## crank revolution. Slip, road speed, shifts, sharp edges and impacts feed
## separate signals. The synth is downstream of the mechanical simulation.
const Car = preload("res://src/vehicle/car.gd")
const HZ:=22050.
const INV_HZ:=1./HZ
var car:Car
var playing_stream: AudioStreamGeneratorPlayback
var random:=RandomNumberGenerator.new()
var crank:=0.
var wind_phase:=0.
var idle_flutter:=0.
var squeal_phase:=0.
var knock_phase:=0.
var revs:=895.
var accelerator:=0.
var intake:=0.
var hiss:=0.
var belt:=0.
var pressure:=0.
var brake_hiss:=0.
var knock:=0.
var crunch:=0.
var snarl:=0.
var slide:=0.
var rubber:=0.
var wheel_noise:=0.
var whoosh:=0.
var tick:=0.
var samples:=PackedVector2Array()
var cooldown:=0.
var bonnet:=false
var hill:=false

func start(chassis:Car) -> void:
	name="Kiran 1.3 sound"
	random.seed=378338
	car=chassis
	car.struck.connect(crash)
	var synth:=AudioStreamGenerator.new()
	synth.mix_rate=HZ
	synth.buffer_length=.127
	stream=synth
	play()
	playing_stream=get_stream_playback()
	process_priority=9

func crash(_body:Object,_zone:String,amount:float,_at:Vector3) -> void:
	var intensity:=clampf(sqrt(amount/4370.),.12,1.)
	knock=maxf(knock,intensity)
	crunch=maxf(crunch,intensity)
	knock_phase=0.

func _physics_process(dt:float) -> void:
	cooldown-=dt
	for w in car.wheels:
		if cooldown<0. and w.edge>.18 and w.load>3600.:
			var scale_factor:=clampf((w.load-3250.)*.000052,.06,.426)
			knock=maxf(knock,scale_factor)
			crunch=maxf(crunch,.3*scale_factor)
			cooldown=.071
		var slap:=maxf(0.,w.compression-w.previous)
		if slap>.029 and w.touching and cooldown<=0.:
			tick=maxf(tick,clampf(slap*3.5,0.,.25))
			cooldown=.044

func _process(_dt:float) -> void:
	if not is_instance_valid(playing_stream): return
	var available:=playing_stream.get_frames_available()
	if available<1: return
	samples.resize(available)
	var dist:=clampf(car.speed/37.,0.,1.26)
	var tyre:=0.
	for w in car.wheels:
		if w.touching:
			var skid:=maxf(absf(w.side_slip)*3.45,absf(w.slip)*.71)
			tyre=maxf(tyre,smoothstep(.135,.682,skid)*smoothstep(.7,7.,car.speed))
	var gain:=.72 if bonnet else 1.
	var wind:=dist*dist*.203
	var coast:=.005 if hill else .018
	var foley:=car.brake*smoothstep(1.5,6.,car.speed)*.056
	if car.shift_time>.241: snarl=maxf(snarl,.055)
	var rpm_step:=(car.rpm-revs)/available
	var pedal_step:=(car.throttle-accelerator)/available
	var slip_step:=(tyre-slide)/available
	for i in range(available):
		revs+=rpm_step
		accelerator+=pedal_step
		slide+=slip_step
		var n:=random.randf()*2.-1.
		var b:=random.randf()*2.-1.
		var air:=random.randf()*2.-1.
		hiss+=.37*(n-hiss)
		intake+=.127*(n-intake)
		pressure+=.036*(n-pressure)
		belt+=.12*(b-belt)
		whoosh+=.041*(air-whoosh)
		wheel_noise+=.293*(air-wheel_noise)
		rubber+=.072*(b-rubber)
		idle_flutter=fmod(idle_flutter+TAU*2.85*INV_HZ,TAU)
		var phase_step:=TAU*(revs/60.+.116*sin(idle_flutter)+intake*.433)*INV_HZ
		crank=fmod(crank+phase_step,TAU*2.)
		wind_phase=fmod(wind_phase+TAU*.229*INV_HZ,TAU)
		squeal_phase=fmod(squeal_phase+TAU*(751.+revs*.022+rubber*298.)*INV_HZ,TAU)
		knock_phase+=TAU*INV_HZ*(43.+knock*84.)
		var cycle:=crank*2.+.105*sin(crank*.5)
		var intensity:=clampf((revs-840.)*.000163,0.,1.)
		var ignition:=sin(cycle)+.37*sin(cycle*2.+.57)+.218*sin(cycle*3.-1.)+.093*sin(cycle*5.+.46)
		var mechanical:=.082*sin(crank)+.083*sin(crank*3.-.762)+.056*sin(crank*7.+.237)+.053*sin(cycle*6.+.644)
		var exhaust:=(ignition+mechanical)*(.076+.106*accelerator+.054*intensity)+intake*(.052+.087*accelerator)
		exhaust+=(.035+.18*accelerator)*(.57+.41*sin(cycle+.6))*(hiss-intake)
		exhaust+=sin(crank*8.)*.017*intensity*accelerator
		var rolling:=(.074+.127*dist)*dist*(wheel_noise-pressure)+belt*foley
		var bed:=(coast*(.71+.367*sin(wind_phase))+wind)*(whoosh+pressure+.39*belt)
		var scrub:=slide*(.178*(b-belt)+.088*sin(squeal_phase)+.044*sin(squeal_phase*2.))
		var hit:=knock*(.533*sin(knock_phase)+.319*pressure)+crunch*(.78*hiss+.238*air)+tick*intake+snarl*pressure
		knock*=.99934
		crunch*=.99947
		tick*=.99784
		snarl*=.99862
		var mono:=gain*exhaust+rolling+scrub+hit
		var spread:=(air-n)*(.0038+.019*dist*dist+.042*crunch)+belt*slide*.065
		samples[i]=Vector2(tanh(mono+bed+spread),tanh(mono+bed-spread))
	playing_stream.push_buffer(samples)

func _exit_tree() -> void:
	silence()

func silence() -> void:
	set_process(false)
	stop()
	playing_stream=null
	stream=null
