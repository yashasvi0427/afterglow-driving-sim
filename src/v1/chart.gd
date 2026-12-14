extends RefCounted
## An offline north-up chart in the same metre space as the physical roads.
## Fills use GEOS triangles. Strokes are line pairs. Every bucket has a true
## bounding box so crossings remain visible from either neighbouring tile.
const OCEAN:=Color("#0b2634")
const CHANNEL:=Color("#1d5262")
const TONES:=[Color("#273b49"),Color("#123342"),Color("#6d6455"),Color("#254944"),
	Color("#354956"),Color("#60a4ae"),Color("#42535f"),Color("#4c6371"),
	Color("#5a7480"),Color("#687d8a"),Color("#87969b"),Color("#9ba49e")]
const LOD:=[0.,0.,0.,.032,.196,0.,.185,.048,.022,.014,.0,.0]
const STROKE:=[0.,0.,0.,0.,0.,1.85,3.,4.37,5.53,5.83,6.31,7.42]
const MIN_WIDTH:=[.0,.0,.0,.0,.0,1.36,.88,.95,1.015,.91,1.26,1.64]
var network
var legal:Array[Dictionary]=[]
var metadata:Dictionary
var groups:Array[Dictionary]=[]
var places:Array=[]
var loaded:=false
var ground_bounds:=Rect2()
var draw_batches:=0
var total_vertices:=0
var largest:=PackedInt32Array()
var active_a:=PackedVector2Array()
var active_b:=PackedVector2Array()
var active_guides:Array[Dictionary]=[]
var timings:={}
var asset_size:=0

static func read_groups(filename:String) -> Array[Dictionary]:
	var result:Array[Dictionary]=[]
	var file:=FileAccess.open(filename,FileAccess.READ)
	if file==null or file.get_buffer(4).get_string_from_ascii()!="AG01":
		push_error("Chart file error "+filename)
		return result
	var size:=file.get_32()
	if size<=4 or size>128*1024*1024:
		push_error("Invalid chart length")
		return result
	var unpacked:=file.get_buffer(file.get_length()-8).decompress(size,FileAccess.COMPRESSION_DEFLATE)
	if unpacked.size()!=size:
		push_error("Truncated chart file")
		return result
	var n:=unpacked.decode_u32(0)
	var offset:=4
	for i in range(n):
		if offset+28>size:break
		var x:=unpacked.decode_float(offset)
		var z:=unpacked.decode_float(offset+4)
		var bounds:=Rect2(x,z,unpacked.decode_float(offset+8)-x,unpacked.decode_float(offset+12)-z)
		var style:=unpacked.decode_u32(offset+16)
		var count:=unpacked.decode_u32(offset+24)
		var end:=offset+28+count*8
		if end>size:break
		# Rebuild only a Godot PackedVector2Array header. The .bin stores
		# little-endian float32 x,z pairs, never serialized game objects.
		unpacked.encode_u32(offset+20,TYPE_PACKED_VECTOR2_ARRAY)
		var positions:PackedVector2Array=bytes_to_var(unpacked.slice(offset+20,end))
		result.append({"bounds":bounds,"style":style,"points":positions})
		offset=end
	if offset!=size or result.size()!=n:
		push_error("Incomplete chart")
		result.clear()
	return result

func prepare(course) -> void:
	if loaded:return
	var start:=Time.get_ticks_usec()
	metadata=JSON.parse_string(FileAccess.get_file_as_string("res://data/mumbai/chart.json"))
	var b:Array=metadata.bounds
	ground_bounds=Rect2(b[0],b[1],b[2]-b[0],b[3]-b[1])
	places=metadata.places
	groups=read_groups("res://data/mumbai/chart.bin")
	if course.network_active:
		network=course.streets
		legal=read_groups("res://data/mumbai/legal.bin")
	var max_vertices:=0
	for part in groups:
		var num:int=part.points.size()
		if part.style<=4:max_vertices=maxi(max_vertices,num)
		total_vertices+=num
	largest.resize(max_vertices)
	for i in range(max_vertices):largest[i]=i
	for i in range(course.points.size()):
		var p:Vector3=course.points[i]
		var q:Vector3=p+course.rights[i]*course.other[i]
		active_a.append(Vector2(p.x,p.z))
		active_b.append(Vector2(q.x,q.z))
	for d in range(61,int(course.length),137):
		for back:bool in [false,true]:
			var tr:Transform3D=course.spawn(d,back)
			active_guides.append({"pos":Vector2(tr.origin.x,tr.origin.z),"dir":Vector2(-tr.basis.z.x,-tr.basis.z.z).normalized()})
	loaded=not groups.is_empty()
	timings.prepare_us=Time.get_ticks_usec()-start
	asset_size=metadata.cartography.bytes

func background(c:Control,rect:Rect2,origin:Vector2,zoom:float) -> void:
	var visible:=Rect2((rect.position-origin)/zoom,rect.size/zoom).grow(17.)
	c.draw_rect(rect,OCEAN)
	c.draw_set_transform(origin,0.,Vector2.ONE*zoom)
	draw_batches=0
	for part in groups:
		var style:int=part.style
		if zoom<LOD[style] or not visible.intersects(part.bounds,true):continue
		var pts:PackedVector2Array=part.points
		var tint:Color=TONES[style]
		if style<=4:
			RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(),largest.slice(0,pts.size()),pts,PackedColorArray([tint]))
		else:
			if style==5:
				c.draw_multiline(pts,CHANNEL,maxf(4.7/zoom,12.3),false)
			var thick:=maxf(MIN_WIDTH[style]/zoom,STROKE[style])
			c.draw_multiline(pts,tint,thick,zoom>.061 or style in [5,9,10,11])
		draw_batches+=1
	c.draw_set_transform(Vector2.ZERO,0.,Vector2.ONE)

func corridor(c:Control,origin:Vector2,zoom:float,tone:Color) -> void:
	c.draw_set_transform(origin,0.,Vector2.ONE*zoom)
	if network:
		var view:=Rect2((Vector2(405,0)-origin)/zoom,Vector2(875,720)/zoom).grow(32.)
		for part in legal:
			if not part.bounds.intersects(view,true):continue
			var tag:int=part.style
			if tag>=24 and network.mode!=2 or tag>=12 and tag<24 and network.mode!=1:continue
			var cls:=tag%12
			if zoom<[.214,.111,.048,.023,.0,.0][cls-6]:continue
			var paint:=Color("#efaa5f") if cls>=9 else Color("#c98b5d")
			if cls<8:paint=Color("#bf8054")
			var w:=maxf((.935 if cls<9 else 1.52)/zoom,STROKE[cls])
			c.draw_multiline(part.points,paint,w,zoom>.092)
	var offset:=maxf(3.18/zoom,8.05)
	for street in [active_a,active_b]:
		c.draw_polyline(street,Color("#182934"),offset+3.8/zoom,true)
	for street in [active_a,active_b]:
		c.draw_polyline(street,tone,offset,true)
	c.draw_set_transform(Vector2.ZERO,0.,Vector2.ONE)
	if zoom>.74:
		for guide in active_guides:
			var p:Vector2=origin+guide.pos*zoom
			if p.x<392 or p.x>1280 or p.y<0 or p.y>720:continue
			var d:Vector2=guide.dir
			var l:=clampf(zoom*3.22,3.21,8.4)
			c.draw_polyline(PackedVector2Array([p-d*l+d.orthogonal()*l*.69,p+d*l,p-d*l-d.orthogonal()*l*.69]),Color("#673927"),1.9,true)
