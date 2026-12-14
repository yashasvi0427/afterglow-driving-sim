extends RefCounted
## A data boundary for a future garage. Only the deterministic fault experiment
## uses it in Milestone 1. Contact never bills the player or silently saves state.
const Car=preload("res://src/vehicle/car.gd")
var toe_error:=0.0
var scuffed:PackedStringArray=[]

func apply(vehicle:Car) -> void:
	vehicle.alignment=clampf(toe_error,-.055,.055)

func align_wheels() -> void:
	toe_error=0.

func store_state() -> String:
	return JSON.stringify({"version":1,"toe_radians":toe_error,"marks":Array(scuffed)})

func restore_state(content:String) -> bool:
	var parsed=JSON.parse_string(content)
	if not parsed is Dictionary or parsed.get("version")!=1: return false
	if typeof(parsed.get("toe_radians")) not in [TYPE_INT,TYPE_FLOAT]: return false
	if not is_finite(parsed.toe_radians) or absf(parsed.toe_radians)>.055: return false
	if not parsed.get("marks") is Array or parsed.marks.size()>24: return false
	for place in parsed.marks:
		if not place is String or place.length()>64: return false
	toe_error=parsed.toe_radians
	scuffed=PackedStringArray(parsed.marks)
	return true
