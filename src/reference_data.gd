extends RefCounted

const SOURCE := "res://data/Afterglow-Locations.geojson"
const ORIGINS := {"marine_drive": "M02", "jibhi_shoja": "H01"}

static func read_points() -> Dictionary:
	var collection = JSON.parse_string(FileAccess.get_file_as_string(SOURCE))
	if not collection is Dictionary or collection.get("type") != "FeatureCollection":
		push_error("Expected a GeoJSON FeatureCollection")
		return {}
	var points := {}
	for feature in collection.features:
		var prop: Dictionary = feature.properties
		var xy: Array = feature.geometry.coordinates
		var key: String = feature.id
		if feature.geometry.type != "Point" or xy.size() != 2 or points.has(key):
			push_error("Invalid feature " + key)
			return {}
		if not ORIGINS.has(prop.area) or prop.get("verified_ground_access", true) or prop.get("usable_as_vehicle_stop", true):
			push_error("A reference must be kept separate from a verified stop: " + key)
			return {}
		points[key] = {"name": prop.name, "area": prop.area, "lon": float(xy[0]), "lat": float(xy[1])}
	for key in points:
		var item: Dictionary = points[key]
		var origin: Dictionary = points.get(ORIGINS[item.area], {})
		if origin.is_empty():
			push_error("Region origin missing")
			return {}
		# Local approximation for display only. Work in doubles until the final conversion.
		var east := 6371000.0 * deg_to_rad(float(item.lon) - float(origin.lon)) * cos(deg_to_rad(float(origin.lat)))
		var north := 6371000.0 * deg_to_rad(float(item.lat) - float(origin.lat))
		item["metres"] = Vector2(east, -north)
	return points
