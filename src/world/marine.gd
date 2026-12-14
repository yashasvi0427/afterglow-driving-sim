extends "res://src/world/site.gd"
## The waterfront scene uses mapped stations. Environment art is interpretive.
const Soona = preload("res://src/world/soona.gd")
var track:Course

func generate(route:Course) -> void:
	name="Waterfront"
	track=route
	random.seed=421016
	var corner:=Soona.new()
	add_child(corner)
	var site:Array=track.marks["137188112"]
	corner.transform=facade(track,site[0],site[1])
	corner.build()
