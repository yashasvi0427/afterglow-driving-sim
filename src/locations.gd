extends Node2D

const References = preload("res://src/reference_data.gd")
const GOLD := Color("#ffcf6a")
const MINT := Color("#66e7ce")
const PAPER := Color("#f7f6fc")
const MUTED := Color("#babed0")
var points: Dictionary
var mountain := false

func _ready() -> void:
	points = References.read_points()
	if points.is_empty():
		push_error("Location data unavailable.")
		get_tree().quit(1)
	queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_TAB, KEY_SPACE, KEY_LEFT, KEY_RIGHT]:
			mountain = not mountain
			queue_redraw()

func words(at: Vector2, content: String, size: int, colour: Color) -> void:
	draw_string(ThemeDB.fallback_font, at, content, HORIZONTAL_ALIGNMENT_LEFT, -1, size, colour)

func _draw() -> void:
	draw_rect(Rect2(-100,-100,1600,1000),Color("#101321"))
	words(Vector2(1134, 58), "G   /   Drive", 16, PAPER)
	if points.is_empty():
		return
	var region := "jibhi_shoja" if mountain else "marine_drive"
	var tint := MINT if mountain else GOLD
	var ids := points.keys().filter(func(i): return points[i].area == region)
	ids.sort()
	words(Vector2(55, 58), "A F T E R G L O W     /     L O C A T I O N   S T U D Y", 16, tint)
	words(Vector2(55, 122), "Jibhi to Shoja" if mountain else "Marine Drive", 44, PAPER)
	words(Vector2(55, 159), "Himachal Pradesh" if mountain else "Mumbai, Maharashtra", 20, MUTED)
	var bounds := Rect2(points[ids[0]].metres, Vector2.ZERO)
	for key in ids:
		bounds = bounds.expand(points[key].metres)
	var scale_px := minf(405.0 / bounds.size.x, 395.0 / bounds.size.y)
	var centre := Vector2(822, 304)
	var frame := Rect2(544, 43, 555, 511)
	draw_rect(frame, Color("#191d32"))
	for i in range(1, 11):
		var x := frame.position.x + i * frame.size.x / 11.0
		draw_line(Vector2(x, 43), Vector2(x, 554), Color("#25293f"))
	for i in range(1, 10):
		var y := frame.position.y + i * frame.size.y / 10.0
		draw_line(Vector2(544, y), Vector2(1099, y), Color("#25293f"))
	words(Vector2(1037, 76), "N ↑", 18, MUTED)
	for i in range(ids.size()):
		var key: String = ids[i]
		var entry: Dictionary = points[key]
		var pos: Vector2 = centre + (entry.metres - bounds.get_center()) * scale_px
		var offset := Vector2(-50, 24) if key == "H02" else Vector2(12, -8)
		draw_circle(pos, 10.0, Color(tint, 0.18), true, -1, true)
		draw_circle(pos, 4.5, tint, true, -1, true)
		words(pos + offset, key, 15, tint)
		var y := 230 + i * 50
		words(Vector2(55, y), key, 18, tint)
		words(Vector2(122, y), entry.name, 20, PAPER)
	var metres := 500 if mountain else 200
	draw_line(Vector2(574, 518), Vector2(574 + metres * scale_px, 518), PAPER, 3)
	words(Vector2(574, 505), str(metres) + " m", 15, MUTED)
	words(Vector2(55, 525), "Tab   /   Switch region", 18, tint)
	words(Vector2(55, 595), "Study points only. Road access and entrances remain unverified.", 17, MUTED)
	words(Vector2(55, 625), "© OpenStreetMap contributors   ·   ODbL 1.0   ·   openstreetmap.org/copyright   ·   Positions via Mapcarta", 14, MUTED)
