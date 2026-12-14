extends RefCounted
## Each cell is independently compressed. Only bytes for visible districts are
## fetched from the local PCK. No arbitrary object deserialization.
const ROOT:="res://data/mumbai/"
const LIMIT:=8*1024*1024
var info:Dictionary={}
var sections:Dictionary={}
var files:Array[FileAccess]=[]
var reads:=0
var largest:=0
var bytes:=0
var micros:=0

func setup(label:String,region:String) -> bool:
	var path:=ROOT+label+".json"
	if not FileAccess.file_exists(path):return false
	info=JSON.parse_string(FileAccess.get_file_as_string(path))
	if info.region!=region or info.cell_width!=192:return false
	for filename:String in info.files:
		var f:=FileAccess.open(ROOT+filename,FileAccess.READ)
		if not f or f.get_buffer(4).get_string_from_ascii()!="AX05":return false
		files.append(f)
	for part:Array in info.tiles:
		var offset:=PackedInt64Array(part.slice(2))
		if offset[0]>=files.size() or offset[1]+offset[2]>files[offset[0]].get_length():return false
		if offset[3]>LIMIT or offset[3]<8:return false
		sections[Vector2i(int(part[0]),int(part[1]))]=offset
	info.erase("tiles")
	return not sections.is_empty()

func read(key:Vector2i) -> Dictionary:
	if not sections.has(key):return {}
	var start:=Time.get_ticks_usec()
	var pos:PackedInt64Array=sections[key]
	var f:=files[pos[0]]
	f.seek(pos[1])
	var raw:=f.get_buffer(pos[2]).decompress(pos[3],FileAccess.COMPRESSION_DEFLATE)
	if raw.size()!=pos[3]:
		push_error("Damaged cell "+str(key))
		return {}
	var n:=raw.decode_u32(0)
	var size:=raw.decode_u32(4)
	var at:=8
	var triangles:={}
	for i in range(n):
		if at+12>raw.size():break
		var layer:=raw.decode_u32(at)
		var numer:=raw.decode_u32(at+8)
		var end:=at+12+numer*12
		if numer%3!=0 or end>raw.size():break
		raw.encode_u32(at+4,TYPE_PACKED_VECTOR3_ARRAY)
		var faces:PackedVector3Array=bytes_to_var(raw.slice(at+4,end))
		triangles[layer]=faces
		at=end
	if triangles.size()!=n or at+size!=raw.size():
		push_error("Invalid triangle block "+str(key))
		return {}
	var details:Dictionary=JSON.parse_string(raw.slice(at).get_string_from_utf8()) if size else {}
	reads+=1
	largest=maxi(largest,raw.size())
	bytes+=raw.size()
	micros+=Time.get_ticks_usec()-start
	return {"geometry":triangles,"detail":details}
