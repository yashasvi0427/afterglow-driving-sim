extends RefCounted
## An opt-in wall-clock sample for the device actually playing the game.
## No network, no account context and no absolute player name or home path.
const PERIOD:=15.
var samples:=PackedFloat64Array()
var last_usec:=0
var elapsed:=0.
var on:=false
var report:Dictionary={}
var result_path:="user://Afterglow-last-run.json"
var written:=false

static func percentile(sorted:PackedFloat64Array,level:float) -> float:
	if sorted.is_empty(): return 0.
	return sorted[clampi(ceili(sorted.size()*level)-1,0,sorted.size()-1)]

func begin(view:Viewport,label:String,station:float,eco:bool) -> void:
	samples.clear()
	elapsed=0.
	last_usec=0
	written=false
	on=true
	report={"engine":Engine.get_version_info().string,"os":OS.get_name(),
		"processor":OS.get_processor_name(),"adapter":RenderingServer.get_video_adapter_name(),
		"renderer":RenderingServer.get_current_rendering_method(),"display":DisplayServer.get_name(),
		"physics_hz":Engine.physics_ticks_per_second,"route":label,"start_m":station,
		"width":view.get_window().size.x,"height":view.get_window().size.y,
		"economy":eco,"msaa_enum":view.msaa_3d,"scale_3d":view.scaling_3d_scale}

func tick(now:int) -> bool:
	if not on: return false
	if last_usec>0 and now>last_usec:
		var dt:=(now-last_usec)*.001
		samples.append(dt)
		elapsed+=dt*.001
	last_usec=now
	return elapsed>=PERIOD

func end(station:float) -> String:
	on=false
	if samples.size()<3: return "Frame test cancelled"
	var ordered:=samples.duplicate()
	ordered.sort()
	report["end_m"]=station
	report["frames"]=samples.size()
	report["seconds"]=elapsed
	report["fps"]=samples.size()/elapsed
	report["p50_ms"]=percentile(ordered,.5)
	report["p95_ms"]=percentile(ordered,.95)
	report["p99_ms"]=percentile(ordered,.99)
	report["intervals_ms"]=samples
	var f:=FileAccess.open(result_path,FileAccess.WRITE)
	if f:
		f.store_line(JSON.stringify(report,"  ",true,false))
		f.close()
		written=true
	print("FRAME_SAMPLE ",report.frames," frames, ",report.seconds," s. Saved ",written)
	return "%.1f fps    ·    p95 %.1f ms    ·    %s"%[report.fps,report.p95_ms,"Saved locally" if written else "Write failed"]
