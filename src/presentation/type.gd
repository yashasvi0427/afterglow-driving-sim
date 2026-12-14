extends RefCounted
const FONT := ["res://assets/type/barlow/Barlow-SemiBold.ttf","res://assets/type/barlowcondensed/BarlowCondensed-BoldItalic.ttf","res://assets/type/notosansdevanagari/Devanagari.ttf"]
static var fonts := {}

static func face(i:int=0) -> Font:
	if fonts.has(i): return fonts[i]
	var path:String = FONT[i]
	if ResourceLoader.exists(path) and (not FileAccess.file_exists(path) or FileAccess.file_exists(path+".import") and not OS.has_feature("editor")):
		fonts[i]=load(path)
	else:
		var f := FontFile.new()
		f.data = FileAccess.get_file_as_bytes(path)
		f.generate_mipmaps = true
		f.hinting = TextServer.HINTING_LIGHT
		fonts[i]=f
	return fonts[i]
