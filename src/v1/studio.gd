extends Node3D
const Kit=preload("res://src/presentation/mesh_kit.gd")
const Y:=Vector3.UP
const ORIGIN:=Vector3(-1020,24,-950)
const DECK_SHADER=preload("res://src/v1/deck.gdshader")
var angle:=2.535
var pitch:=.182
var zoom:=1.
var touched:=false
var deck:MeshInstance3D
var lights:Array[SpotLight3D]=[]

func _ready() -> void:
	name="Sea terrace"
	position=ORIGIN
	var steel:=Kit.new()
	var lights_out:=Kit.new()
	var halo:=Kit.new()
	var stage:=Kit.new()
	stage.cylinder(-Y*.35,Vector3.ZERO,12.2,Color.WHITE,112)
	var mat:=ShaderMaterial.new()
	mat.shader=DECK_SHADER
	deck=stage.bake(self,"Turntable",mat,false)
	for j in range(112):
		var a:=Vector3.FORWARD.rotated(Y,j*TAU/112.)
		var b:=Vector3.FORWARD.rotated(Y,(j+1)*TAU/112.)
		steel.beam(a*11.78+Y*.54,b*11.78+Y*.54,.062,.061,Color("#adb6be"))
		steel.beam(a*11.78+Y*.12,b*11.78+Y*.12,.021,.018,Color("#778997"))
		lights_out.beam(a*11.58+Y*.012,b*11.58+Y*.012,.036,.02,Color("#ff9d5e"))
		if j%3==0:steel.cylinder(a*11.78,a*11.78+Y*.55,.018,Color("#8296a3"),7)
		if j%28<20:
			halo.beam(a*3.1+Y*5.85,b*3.1+Y*5.85,.108,.07,Color("#ffedd1"))
	steel.bake(self,"Brushed rail",Kit.solid(.25,.63),false)
	lights_out.bake(self,"Apron",Kit.solid(.2,.0,true),false)
	halo.bake(self,"Light rig",Kit.solid(.14,.0,true),false)
	for side in [-1.,1.]:
		var lamp:=SpotLight3D.new()
		add_child(lamp)
		lamp.position=Vector3(3.52*side,4.7,side*2.5)
		lamp.look_at(ORIGIN+Y*.55)
		lamp.spot_range=10.
		lamp.spot_angle=48
		lamp.light_color=Color("#fff2d6") if side<0. else Color("#bee1ff")
		lamp.light_energy=6.45
		lamp.light_specular=1.5
		lights.append(lamp)
	visible=false

func turn(dx:float,dy:float) -> void:
	angle=wrapf(angle+dx,-PI,PI)
	pitch=clampf(pitch+dy,.025,1.19)
	touched=true

func closer(by:float) -> void:
	zoom=clampf(zoom+by,.50,1.32)
	touched=true

func home() -> void:
	angle=2.535
	pitch=.182
	zoom=1.
	touched=false

func frame(cam:Camera3D,dt:float,small:bool,long_car:=false) -> void:
	if not touched:angle+=dt*.088
	var r:=(6.41 if not small else 4.15)*zoom*(1.262 if long_car else 1.)
	var aim:=ORIGIN+Y*(.803 if small else .732)
	cam.fov=39.5
	cam.near=.035
	cam.far=4800.
	cam.h_offset=-.189*r
	var shift:=Vector3(sin(angle)*cos(pitch),sin(pitch),cos(angle)*cos(pitch))*r
	cam.global_position=aim+shift
	cam.look_at(aim,Y)
