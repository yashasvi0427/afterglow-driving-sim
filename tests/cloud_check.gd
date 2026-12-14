extends SceneTree

const References = preload("res://src/reference_data.gd")
var failed := false

func verify(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		printerr("FAIL  " + label)
	else:
		print("PASS  " + label)

func _initialize() -> void:
	call_deferred("run_checks")

func box_body(x: float, kmh: float) -> RigidBody3D:
	var body := RigidBody3D.new()
	body.mass = 1200.0
	body.gravity_scale = 0
	body.linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	body.linear_damp = 0.0
	body.lock_rotation = true
	body.can_sleep = false
	body.position = Vector3(x, 0, 0)
	body.linear_velocity = Vector3(kmh / 3.6, 0, 0)
	body.physics_material_override = PhysicsMaterial.new()
	body.physics_material_override.bounce = 0.0
	var hitbox := CollisionShape3D.new()
	hitbox.shape = BoxShape3D.new()
	body.add_child(hitbox)
	root.add_child(body)
	return body

func check_impact(lead_speed: float) -> void:
	var back := box_body(0, 40)
	var front := box_body(2.2, lead_speed)
	for i in range(110):
		await physics_frame
	var u := back.linear_velocity.x
	var v := front.linear_velocity.x
	var expected := (40.0 + lead_speed) / 3.6
	var expected_loss := 300 * pow((40.0 - lead_speed) / 3.6, 2)
	var measured_loss := 600 * (pow(40.0 / 3.6, 2) + pow(lead_speed / 3.6, 2) - u*u - v*v)
	print("  Closing %.0f km/h | final %.3f, %.3f km/h | loss %.3f kJ | ideal %.3f kJ" % [40-lead_speed, u*3.6, v*3.6, measured_loss / 1000, expected_loss / 1000])
	verify(absf(u+v-expected) < 0.01, "longitudinal momentum within tolerance")
	verify(absf(measured_loss-expected_loss) < expected_loss * 0.03, "inelastic energy loss within 3 percent")
	back.queue_free()
	front.queue_free()
	await process_frame

func run_checks() -> void:
	var points := References.read_points()
	verify(points.size() == 9, "nine location references")
	for pair in [["M02","M03",681.0],["H01","H04",3558.0]]:
		if not points.has(pair[0]) or not points.has(pair[1]):
			verify(false, "missing regional pair")
			continue
		var gap: float = points[pair[0]].metres.distance_to(points[pair[1]].metres)
		verify(absf(gap - float(pair[2])) < 3.0, "%s to %s approximately %.0f m straight-line" % [pair[0],pair[1],gap])
	verify(Engine.physics_ticks_per_second == 120, "120 Hz fixed physics")
	await check_impact(30)
	await check_impact(10)
	if not failed:
		print("AFTERGLOW_CHECK_OK")
	quit(1 if failed else 0)
