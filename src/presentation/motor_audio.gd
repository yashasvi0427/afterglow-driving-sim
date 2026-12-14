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
var firing:=2.
var character:=1.
var lumpy:=.0
var deep:=.0
var blower:=.0
var turbine:=.0
var spool:=.0
var previous_gear:=1
var starter:=.0
var clutch_pop:=.0
var engine_name:="Kiran 1.3 S"
var monsoon:=false

func configure(record:Dictionary) -> void:
	engine_name=record.name
	firing=record.cylinders*.5
	character=record.timbre
	lumpy={"meher":.53,"tara":.29,"sahyadri":.27,"riva":.55,"raahi":.18,"ghat":.265,"kaze":.137}.get(record.id,.067)
	deep={"meher":.35,"tara":.42,"sahyadri":.52,"aara":.14,"vayu":.54,"agni":.73,"riva":.68,"ghat":.39}.get(record.id,.168)
	blower=.47 if record.id in ["aara","sahyadri","vayu"] else .0

func ignite() -> void:
	starter=.74
	revs=213.
	crank=.0

func start(chassis:Car) -> void:
	name=engine_name+" sound"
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
	if previous_gear!=car.gear:
		clutch_pop=.067*character
		snarl=maxf(snarl,.082)
		previous_gear=car.gear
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
		var cycle:=crank*firing+(.105+lumpy*.192)*sin(crank*.5)
		spool+=.00031*(accelerator-spool)
		turbine=fmod(turbine+TAU*(648.+spool*1630.+intake*23.)*INV_HZ,TAU)
		var intensity:=clampf((revs-840.)*.000163,0.,1.)
		var ignition:=sin(cycle)+.37*sin(cycle*2.+.57)+.218*sin(cycle*3.-1.)+.093*sin(cycle*5.+.46)
		var mechanical:=.082*sin(crank)+.083*sin(crank*3.-.762)+.056*sin(crank*7.+.237)+.053*sin(cycle*6.+.644)
		var harmonic:=sin(crank*floorf(maxf(1.,firing*.5))+.21)
		ignition+=deep*.24*harmonic+sin(cycle*4.-.57)*.171*(character-.75)
		ignition*=1.+lumpy*(.62*sin(.5*crank+.431)+.22*pressure)
		if firing<=1.:
			ignition+=sin(crank+.13)*.524+sin(cycle*4.+.52)*.282+sin(cycle*7.+.21)*.102
			ignition*=.767
		var exhaust:=(ignition+mechanical*character)*(.076+.106*accelerator+.054*intensity)+intake*(.052+.087*accelerator)
		exhaust+=(.035+.18*accelerator)*(.57+.41*sin(cycle+.6))*(hiss-intake)
		exhaust+=sin(crank*8.)*.017*intensity*accelerator
		exhaust+=blower*spool*spool*(.033*sin(turbine)+.163*(hiss-intake))
		if starter>0.:
			starter=maxf(0.,starter-INV_HZ)
			var kick:=smoothstep(.31,.66,starter)
			exhaust=exhaust*(1.-kick*.75)+kick*(sin(crank*9.)*.061+.236*belt+.043*sin(crank*12.))
		var rolling:=(.074+.127*dist)*dist*(wheel_noise-pressure)+belt*foley
		var bed:=(coast*(.71+.367*sin(wind_phase))+wind)*(whoosh+pressure+.39*belt)
		var scrub:=slide*(.178*(b-belt)+.088*sin(squeal_phase)+.044*sin(squeal_phase*2.))
		var hit:=knock*(.533*sin(knock_phase)+.319*pressure)+crunch*(.78*hiss+.238*air)+tick*intake+snarl*pressure
		knock*=.99934
		crunch*=.99947
		tick*=.99784
		snarl*=.99862
		if monsoon:rolling+=dist*.155*(hiss-whoosh)
		var mono:=gain*exhaust+rolling+scrub+hit+clutch_pop*(sin(crank)+pressure)
		clutch_pop*=.9983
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
