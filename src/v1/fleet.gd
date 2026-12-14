extends RefCounted
## Authoring parameters describe fictional vehicles. Catalogue numbers are design
## estimates. Measured simulation results are reported separately by the tests.
const Car=preload("res://src/vehicle/car.gd")
const Motorcycle=preload("res://src/vehicle/motorcycle.gd")
const CycleArt=preload("res://src/v1/cycle_art.gd")
const Coach=preload("res://src/v1/coach.gd")
const Hatch=preload("res://src/vehicle/hatch_art.gd")
var records:Array=[]
var by_id:Dictionary={}
var colours:Dictionary={}
var index:=0
var filter_kind:="car"

func _init() -> void:
	records=JSON.parse_string(FileAccess.get_file_as_string("res://data/mumbai/fleet.json"))
	for i in range(records.size()):
		var spec:Dictionary=records[i]
		assert(not by_id.has(spec.id) and spec.colours.size()>0)
		by_id[spec.id]=i
		colours[spec.id]=0

func selected() -> Dictionary:
	return records[index]

func entries(kind:String) -> Array[int]:
	var result:Array[int]=[]
	for i in range(records.size()):
		if records[i].kind==kind: result.append(i)
	return result

func next_index(amount:int) -> int:
	var subset:=entries(filter_kind)
	return subset[posmod(subset.find(index)+amount,subset.size())]

func swatch() -> int:
	return colours[selected().id]

func paint() -> Color:
	return Color(selected().colours[swatch()][1])

func create_vehicle() -> Car:
	var chassis:Car=Motorcycle.new() if selected().kind=="bike" else Car.new()
	chassis.configure(selected())
	return chassis

func body(car:Car) -> Node3D:
	if car is Motorcycle:
		var motorcycle:=CycleArt.new()
		motorcycle.attach(car as Motorcycle)
		return motorcycle
	var model:Hatch
	if selected().id=="kiran":model=Hatch.new()
	else:
		var coach:=Coach.new()
		coach.prepare(selected())
		model=coach
	model.attach(car)
	return model

func recolour(model:Node3D) -> void:
	if model.has_method("recolour"):
		model.recolour(paint())
		return
	var shell:=model.get_node("Pressed panels") as MeshInstance3D
	var coating:=shell.mesh.surface_get_material(0) as ShaderMaterial
	coating.set_shader_parameter("pigment",paint())
