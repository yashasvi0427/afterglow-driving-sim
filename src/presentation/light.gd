extends Node3D
const Grain = preload("res://src/presentation/grain.gd")
const SkyColour = preload("res://src/presentation/twilight.gdshader")
const Sea = preload("res://src/presentation/sea.gdshader")
var sun: DirectionalLight3D
var world: WorldEnvironment
var sky_material := ShaderMaterial.new()
var sea_material := ShaderMaterial.new()
var towards_sun: Vector3

func setup(hill:bool,city_water:=false) -> void:
	name = "Sunset"
	towards_sun = Vector3(-.81,.157,.48).normalized() if hill else Vector3(-.861,.117,-.507).normalized()
	world = WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	sky_material.shader = SkyColour
	sky_material.set_shader_parameter("grain",Grain.get_texture())
	sky_material.set_shader_parameter("sun_position",towards_sun)
	sky.sky_material = sky_material
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#adb6da") if not hill else Color("#b4bfda")
	env.ambient_light_energy = .626 if not hill else .731
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.fog_enabled = true
	env.fog_density = .00112 if not hill else .00104
	env.fog_light_color = Color("#efb497") if not hill else Color("#edb99e")
	env.fog_light_energy = 1.0
	env.fog_sun_scatter = .185
	env.fog_sky_affect = 0.0
	env.fog_aerial_perspective = .11
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	world.environment = env
	add_child(world)
	sun = DirectionalLight3D.new()
	sun.light_color = Color("#ffb672") if not hill else Color("#ffc584")
	sun.light_energy = .965 if not hill else .996
	sun.light_specular = .62
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 112.0
	sun.directional_shadow_split_1 = .244
	sun.directional_shadow_blend_splits = true
	sun.shadow_bias = .034
	sun.shadow_normal_bias = 1.33
	sun.light_angular_distance = 0.0
	add_child(sun)
	var angle := towards_sun
	angle.y = .38 if hill else .325
	sun.look_at(-angle,Vector3.UP)
	if not hill:
		var bay := MeshInstance3D.new()
		bay.name = "Arabian Sea"
		var water := PlaneMesh.new()
		water.size = Vector2(16500,16500)
		if city_water and FileAccess.file_exists("res://data/mumbai/ocean.bin"):
			var raw:=FileAccess.get_file_as_bytes("res://data/mumbai/ocean.bin")
			raw.encode_u32(0,TYPE_PACKED_VECTOR3_ARRAY)
			var data:=[]
			data.resize(Mesh.ARRAY_MAX)
			data[Mesh.ARRAY_VERTEX]=bytes_to_var(raw)
			var clipped:=ArrayMesh.new()
			clipped.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
			bay.mesh=clipped
		else:
			bay.mesh = water
			bay.position = Vector3(-1550,-2.55,-1810)
		sea_material.shader = Sea
		sea_material.set_shader_parameter("grain",Grain.get_texture())
		sea_material.set_shader_parameter("sun_position",towards_sun)
		bay.material_override = sea_material
		bay.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(bay)

func economy(on: bool) -> void:
	sun.directional_shadow_max_distance = 54.0 if on else 112.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if on else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
