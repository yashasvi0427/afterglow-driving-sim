extends "res://src/presentation/hud.gd"

func book() -> void:
	draw_rect(Rect2(0,0,1280,720),Color(.021,.035,.06,.57))
	box(Rect2(185,75,910,570),Color(.034,.055,.086,.966),20)
	emblem(Vector2(249,139))
	text(Vector2(293,151),"AFTERGLOW",39,BRIGHT,1)
	text(Vector2(1042,143),"MILESTONE  01     /     PAUSED",15,SUN,0,2)
	draw_line(Vector2(235,181),Vector2(1044,181),Color(1,1,1,.15),1)
	text(Vector2(236,221),"DRIVING",15,SUN)
	text(Vector2(670,221),"ROADBOOK",15,SUN)
	var controls := [["W   S","Accelerate  /  brake, hold to reverse"],["A   D","Steer, or use the arrow keys"],["SPACE","Handbrake"],["C   Q","Cycle camera  /  look back"],["DRAG","Orbit  ·  scroll to zoom"],["R   T","Recover on road  /  turn around"],["H   F3","Hide HUD  /  inspect suspension"],["F   B","Full screen  /  15 s frame test"],["M   P","Sound %s  /  %s"%["off" if muted else "on","economy" if economy else "quality"]]]
	var roads := [["1","Nariman Point  ·  free drive"],["2","Soona Mahal  ·  Churchgate"],["3","Jibhi to Shoja  ·  hill road"],["4","Two-car impact  ·  repeatable"],["5","60 km/h brake test"],["6","Kerb crossing  ·  left wheels"],["7","Pickup practice  ·  Soona Mahal"],["V   G","Grip %s  /  location study"%["wet" if wet else "dry"]],["ESC","Return to the road"]]
	for i in range(controls.size()):
		for pair in [[236,controls[i]],[670,roads[i]]]:
			var x:float=pair[0]
			var y:=254+i*31
			box(Rect2(x,y-19,67,26),Color("#273648"),5)
			text(Vector2(x+33,y),pair[1][0],14,MINT,0,1,false)
			text(Vector2(x+83,y),pair[1][1],17,BRIGHT,0,0,false)
	draw_line(Vector2(235,528),Vector2(1044,528),Color(1,1,1,.15),1)
	text(Vector2(235,558),"Closed driving sections. Road widths, elevations, buildings and turnaround areas are interpreted.",15,SUB)
	text(Vector2(235,584),"© OpenStreetMap contributors   ·   ODbL 1.0   ·   openstreetmap.org/copyright",14,SUB)
	text(Vector2(235,608),"Terrain from Copernicus DEM GLO-30   ·   Barlow and Noto Sans Devanagari   ·   See data credits with the game.",13,SUB)
