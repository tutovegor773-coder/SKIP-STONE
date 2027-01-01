extends SceneTree

const FLIGHT = preload("res://scripts/sim/flight.gd")
const CATALOG = preload("res://stones/catalog.gd")

var failures := 0
var count := 0
var high := 0.0
var max_skips := 0
var models := 0
var events := [0, 0, 0]

func _initialize() -> void:
	if "--geometry" in OS.get_cmdline_user_args():
		for stone in CATALOG.TABLE.size():
			_check_model(stone)
		print("GEOMETRY models=", models, " failures=", failures)
		quit(1 if failures else 0)
		return
	var sim := FLIGHT.new()
	sim.bounced.connect(func(_p:Vector3, _perfect:bool, _assisted:bool): events[0] += 1)
	sim.sunk.connect(func(_p:Vector3): events[1] += 1)
	sim.finished.connect(func(): events[2] += 1)
	var rng := RandomNumberGenerator.new()
	rng.seed = 472918
	for stone in CATALOG.TABLE.size():
		_check_model(stone)
		for location in FLIGHT.T.wave_height.size():
			for mode in FLIGHT.SURF + 1:
				for tap_style in 5:
					var direction := rng.randf_range(-1.0, 1.0)
					var power := rng.randf()
					var angle := rng.randf()
					var spin := rng.randf()
					var fps: int = [30, 60, 120][rng.randi_range(0, 2)]
					sim.water_clock = rng.randf() * 3000.0
					sim.launch(stone, location, mode, power, direction, angle, spin)
					_simulate(sim, tap_style, 1.0 / fps, rng)
	var baseline: Dictionary
	for fps in [30, 60, 120]:
		sim.launch(0, 0, 0, 1.0, 0.0, 0.65, 1.0)
		_simulate(sim, 0, 1.0 / fps, rng)
		if baseline.is_empty():
			baseline = sim.result()
		else:
			_expect(baseline == sim.result(), "no-input trajectory depends on frame rate")
	_expect(int(baseline.skips) > 0, "missing automatic bounce")
	for style in [0, 1, 2, 3]:
		sim.launch(0, 0, 0, 1.0, 0.0, 0.65, 1.0)
		_simulate(sim, style, 1.0 / 60.0, rng)
		print("Starter tap style ", style, " → ", sim.result())
		if style == 1 or style == 3:
			_expect(sim.perfects >= 5 and sim.skips > int(baseline.skips), "perfect tap has no benefit")
		if style == 2:
			_expect(sim.perfects == 0 and sim.skips >= int(baseline.skips), "good tap has no benefit")
	sim.launch(-1, 42, -1, NAN, INF, -INF, NAN)
	sim.step(NAN)
	sim.step(INF)
	sim.step(-1.0)
	_simulate(sim, 1, 1.0 / 60.0, rng)
	print("FLIGHT models=", models, " throws=", count, " max skips=", max_skips, " farthest=", high, " m failures=", failures)
	quit(1 if failures else 0)

func _check_model(id: int) -> void:
	var node := CATALOG.model(id)
	var arrays := node.mesh.surface_get_arrays(0)
	var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	_expect(positions.size() >= 500, "low mesh density")
	for k in positions.size():
		_expect(positions[k].is_finite() and normals[k].is_normalized(), "invalid mesh normal")
		_expect(positions[k].dot(normals[k]) > 0.0, "inverted mesh normal")
	for i in range(0, indices.size(), 3):
		var a := positions[indices[i]]
		var b := positions[indices[i+1]]
		var c := positions[indices[i+2]]
		_expect((c-a).cross(b-a).dot(a+b+c) > 0.0, "folded triangle")
	models += 1
	node.free()

func _simulate(sim: FLIGHT, style: int, step: float, rng: RandomNumberGenerator) -> void:
	var ticks := 0
	var last_distance := 0.0
	var last_speed := Vector2(sim.velocity.x, sim.velocity.z).length()
	var had_sink := false
	events.fill(0)
	while sim.active and ticks * step < 60.0:
		match style:
			1:
				if sim.time_to_contact <= 0.036:
					sim.tap()
			2:
				if sim.time_to_contact <= 0.122:
					sim.tap()
			3:
				if sim.time_to_contact < 0:
					sim.tap()
			4:
				if rng.randf() < step * 6.0:
					sim.tap()
		sim.step(step)
		var speed := Vector2(sim.velocity.x, sim.velocity.z).length()
		if speed > last_speed + 0.0001 or sim.distance < last_distance:
			_expect(false, "energy gain or regressing distance")
			break
		if not (sim.position.is_finite() and sim.velocity.is_finite() and sim.rotation.is_finite() and is_finite(sim.distance)):
			_expect(false, "nonfinite trajectory")
			break
		if absf(sim.position.x) > -sim.position.z * 0.1301 + 0.001:
			_expect(false, "stone left corridor")
			break
		if not sim.sinking and sim.active and sim.position.y < -0.07:
			_expect(false, "stone skipped through water")
			break
		ticks += 1
		had_sink = had_sink or sim.sinking
		last_speed = speed
		last_distance = sim.distance
	_expect(not sim.active and sim.position.y < -0.35 and had_sink, "incomplete sink")
	_expect(sim.skips <= 42 and sim.skips >= sim.perfects and sim.perfects >= sim.best_combo, "invalid streak")
	_expect(sim.skips == events[0] and events[1] == 1 and events[2] == 1, "wrong signal count")
	max_skips = maxi(max_skips, sim.skips)
	high = maxf(high, sim.distance)
	count += 1

func _expect(condition: bool, why: String) -> void:
	if not condition:
		if failures < 12:
			printerr("throw ", count, ", mesh ", models, " | ", why)
		failures += 1
