extends AudioStreamPlayer
## Short seamless stereo surf and resonant wind. No samples or external audio files.
static var loop:AudioStreamWAV
func _ready() -> void:
	name="Back Bay ambience"
	if loop==null:
		loop=AudioStreamWAV.new()
		loop.format=AudioStreamWAV.FORMAT_16_BITS
		loop.mix_rate=12000
		loop.stereo=true
		loop.loop_mode=AudioStreamWAV.LOOP_FORWARD
		var n:=12000*8
		loop.loop_end=n
		var samples:=PackedByteArray()
		samples.resize(4*n)
		var random:=RandomNumberGenerator.new()
		random.seed=49766
		var gust:=0.
		var water:=0.
		var wash:=0.
		for i in range(n):
			var t:=i/float(n)
			var wind:=random.randf_range(-1.,1.)
			var sand:=random.randf_range(-1.,1.)
			gust+=.031*(wind-gust)
			water+=.273*(wind-water)
			wash+=.113*(sand-wash)
			var envelope:=smoothstep(.0,.014,minf(t,1.-t))
			var swell:=.5+.27*sin(TAU*t*2.)+.13*sin(TAU*t*3.)
			var horn:=(sin(t*TAU*3216.)+.46*sin(t*TAU*4056.))*.031*smoothstep(.0,.008,.014-absf(t-.738))
			var sample:=gust+(water-.432*wash)*.22*swell+horn+.025*sin(t*TAU*408.)
			var pan:=wash*.147*swell
			samples.encode_s16(i*4,roundi((sample+pan)*19413.*envelope))
			samples.encode_s16(i*4+2,roundi((sample-pan)*19413.*envelope))
		loop.data=samples
	stream=loop
	volume_db=-9.
	play()
