extends RefCounted
## One small repeatable noise texture for asphalt aggregate, stucco, sky and waves.
static var image: ImageTexture

static func get_texture() -> ImageTexture:
	if image: return image
	var data := PackedByteArray()
	var rng := RandomNumberGenerator.new()
	rng.seed = 1954
	data.resize(512*512*3)
	for i in range(data.size()):
		data[i] = rng.randi() & 255
	var source := Image.create_from_data(512,512,false,Image.FORMAT_RGB8,data)
	source.generate_mipmaps()
	image = ImageTexture.create_from_image(source)
	return image
