extends SceneTree
## Fixed-angle quality-control images for the player car. Optional command-line directory.
const Hatch = preload("res://src/vehicle/hatch_art.gd")
const Car = preload("res://src/vehicle/car.gd")
const Kit = preload("res://src/presentation/mesh_kit.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var space := Node3D.new()
	root.add_child(space)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#d9bab1")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#d1defe")
	env.ambient_light_energy = 0.71
	var world := WorldEnvironment.new()
	world.environment = env
	space.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("#ffd188")
	sun.light_energy = 1.65
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 16
	space.add_child(sun)
	sun.look_at(Vector3(.82,-.64,-.32))
	var floor_mesh := Kit.new()
	floor_mesh.box(Vector3(0,-.05,0),Vector3(40,.1,40),Color("#b4a7aa"))
	floor_mesh.bake(space,"Floor",Kit.solid())
	var car := Car.new()
	space.add_child(car)
	car.freeze = true
	car.place(Transform3D(Basis.IDENTITY,Y_AXIS*car.spec.cg_height))
	var art := Hatch.new()
	art.attach(car)
	var cam := Camera3D.new()
	cam.fov = 32
	space.add_child(cam)
	cam.current = true
	var args := OS.get_cmdline_user_args()
	for pose in [Vector3(3.35,1.87,5.42),Vector3(-4.46,1.63,-4.9),Vector3(.01,2.2,6.05),Vector3(-5.6,1.1,.15)]:
		cam.position = pose
		cam.look_at(Vector3(0,.72,.18))
		for j in range(5): await process_frame
		if not args.is_empty() and DisplayServer.get_name()!="headless":
			DirAccess.make_dir_recursive_absolute(args[0])
			await RenderingServer.frame_post_draw
			var image := root.get_texture().get_image()
			var path := args[0].path_join("studio%d.jpg"%count)
			var err := image.save_jpg(path,.94)
			print("STUDIO ",count," ",image.get_size()," ",err)
			if err: quit(1); return
		count += 1
	print("STUDIO_READY")
	quit()

const Y_AXIS := Vector3.UP
var count := 0
