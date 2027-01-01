extends SceneTree

const Flight = preload("res://scripts/sim/flight.gd")
const Catalog = preload("res://stones/catalog.gd")
const T = preload("res://resources/balance.tres")

var sim := Flight.new()
var rng := RandomNumberGenerator.new()
var failures := 0
var runs := 0
var farthest := 0.0
var fastest := 0.0
var longest := 0.0
var most := 0
var states := {}
var entry_speed := 0.0
var entry_time := 0.0
var rides := 0
var releases := 0
var bounces := 0
var sinks := 0
var results := 0
var points := 0
var combo := 0
var last_contact := -1.0

func _initialize() -> void:
	rng.seed = 472052
	sim.surf_started.connect(_begin)
	sim.surf_released.connect(_end)
	sim.bounced.connect(_bounce)
	sim.sunk.connect(_sink)
	sim.finished.connect(func(): results += 1)
	_input_tests()
	for stone in Catalog.TABLE.size():
		for location in T.wave_height.size():
			for style in 4:
				sim.water_clock = rng.randf_range(0.0, 100000.0)
				sim.launch(stone, location, Flight.SURF, rng.randf(), rng.randf_range(-1, 1), rng.randf(), rng.randf())
				_drive(style, 1.0 / [30, 60, 120][rng.randi_range(0, 2)])
	_check(states.size() == Flight.State.size(), "unvisited state " + str(states))
	_check(most >= 5 and longest >= 3.99 and fastest > 50.0, "could not reach the advertised limits")
	print("SURF throws=", runs, " states=", states.size(), " rides/throw=", most,
		" longest=", longest, " s peak=", fastest, " m/s farthest=", farthest, " m failures=", failures)
	quit(1 if failures else 0)

func _input_tests() -> void:
	states[sim.state] = true
	sim.water_clock = NAN
	sim.launch(-9, 900, 5, INF, NAN, -INF, NAN)
	sim.step(NAN)
	sim.step(-1.0)
	sim.step(INF)
	_drive(0, 1.0 / 60.0)
	for fps in [30, 60, 120]:
		var dt := 1.0 / float(fps)
		sim.launch(0, 5, Flight.SURF, 1.0, 1.0)
		_drive(1, dt)
		_check(rides >= 5, "five rides unreachable at %d Hz" % fps)
		sim.launch(0, 5, Flight.SURF, 1.0, -1.0)
		_drive(4, dt)
		_check(rides == 0 and bounces > 3, "tap was mistaken for a hold")
		sim.launch(0, 0, Flight.SURF, 1.0, 0.3)
		sim.press()
		_drive(5, dt)
		_check(rides == 0, "early press persisted until contact")
		sim.launch(0, 5, Flight.SURF, 1.0, 0.0)
		_drive(6, dt)
		_check(rides == 1 and absf(sim.surf_duration - T.surf_seconds) < 0.0001, "unbounded hold")
		sim.launch(0, 5, 0, 1.0, 0.0)
		_drive(0, dt)
		_check(rides == 0 and sim.surf_charge == 1.0, "surf crossed into classic")
	last_contact = -1.0
	sim.launch(0, 0, Flight.SURF, 1.0, -1.0)
	while sim.active and sim.time_to_contact > 0.12:
		sim.step(Flight.STEP)
	sim.press()
	sim.step(0.23)
	_check(sim.surfing, "buffered input failed")
	sim.reset()
	sim.release()
	_check(sim.state == Flight.State.READY and not sim.active and not sim.surfing and sim.surf_count == 0
		and sim.surf_charge == 1 and sim.surf_intensity == 0.0, "stale hold after reset")

func _drive(style: int, dt: float) -> void:
	rides = 0
	releases = 0
	bounces = 0
	sinks = 0
	results = 0
	points = 0
	combo = 0
	last_contact = -1.0
	var held := false
	var release_time := 0.0
	var last_distance := 0.0
	var started_at := sim.elapsed
	var steps := 0
	while sim.active and steps * dt < 65.0:
		states[sim.state] = true
		if style == 3:
			if rng.randf() < dt * 7.0:
				sim.press()
			if rng.randf() < dt * 6.0:
				sim.release()
		elif style == 4:
			if sim.time_to_contact < 0.035:
				sim.press()
				sim.release()
		elif style == 6:
			if sim.time_to_contact < 0.128:
				sim.press() # Repeated input without a matching finger-up.
		elif style != 5:
			if held and sim.elapsed >= release_time:
				sim.release()
				held = false
			var target := -0.02 if style == 2 else 0.125
			if not held and sim.time_to_contact < target:
				if style == 2 and bounces < (rides + 1) * 2:
					sim.tap()
				else:
					sim.press()
					held = true
					release_time = sim.elapsed + (0.62 if style == 1 else rng.randf_range(0.24, 4.5))
		sim.step(dt)
		steps += 1
		if not (sim.position.is_finite() and sim.velocity.is_finite() and sim.rotation.is_finite()
				and is_finite(sim.distance) and is_finite(sim.surf_charge) and is_finite(sim.surf_intensity)):
			_check(false, "nonfinite state")
			break
		if sim.speed > T.surf_speed_limit + 0.0001 or sim.distance < last_distance or sim.distance > T.course_length:
			_check(false, "course limits")
			break
		if sim.score != floori(sim.distance) + points:
			_check(false, "inconsistent score")
			break
		if absf(sim.position.x) > -sim.position.z * 0.1301 + 0.001:
			_check(false, "corridor")
			break
		if sim.surfing:
			var gap := sim.position.y - sim.surface_height()
			if gap < -0.00001 or gap > T.surf_ride_height + 0.00001:
				_check(false, "surface gap " + str(gap))
				break
			if sim.speed < entry_speed - 0.0001 or sim.speed > entry_speed * T.surf_multiplier + 0.0001:
				_check(false, "unbounded acceleration")
				break
			if absf(sim.surf_wave) > 1.0001 or not (sim.surf_intensity >= 0.0 and sim.surf_intensity <= 1.0):
				_check(false, "bad feedback")
				break
		elif sim.surf_intensity > 0.0:
			_check(false, "continuous feedback outside surf")
			break
		if sim.surf_charge < 0.0 or sim.surf_charge > 1.0:
			_check(false, "bad charge")
			break
		last_distance = sim.distance
	states[sim.state] = true
	_check(sim.elapsed >= started_at and sim.state == Flight.State.FINISHED and sim.position.y < -0.35, "incomplete sink")
	_check(sim.skips == bounces and bounces <= T.skip_limit and sinks == 1 and results == 1, "signal counts")
	_check(sim.surf_count == rides and rides == releases and rides <= T.surf_limit, "ride counts")
	_check(sim.surf_duration <= T.surf_seconds * rides + 0.001 and sim.surf_distance <= sim.distance, "ride totals")
	_check(sim.surf_perfects <= rides and sim.max_speed <= T.surf_speed_limit + 0.0001, "invalid statistics")
	farthest = maxf(farthest, sim.distance)
	fastest = maxf(fastest, sim.max_speed)
	most = maxi(most, rides)
	runs += 1

func _begin(_pos: Vector3) -> void:
	_check(releases == rides and sim.elapsed - last_contact > 0.1, "double activation")
	last_contact = sim.elapsed
	entry_speed = sim.speed
	entry_time = sim.elapsed
	rides += 1
	combo = 0

func _end(_pos: Vector3) -> void:
	var duration := sim.elapsed - entry_time
	_check(sim.velocity.y > 0 and sim.state == Flight.State.SURF_RELEASE and duration <= T.surf_seconds + 0.0001,
		"release impulse or duration")
	_check(sim.speed >= entry_speed * T.surf_retention - 0.0001, "lost momentum")
	longest = maxf(longest, duration)
	releases += 1

func _bounce(_pos: Vector3, perfect: bool, assisted: bool) -> void:
	_check(sim.elapsed - last_contact > 0.1 and rides == releases, "double skip")
	last_contact = sim.elapsed
	bounces += 1
	combo = combo + 1 if perfect else 0
	points += T.skip_points
	if perfect:
		points += mini(T.combo_limit, combo) * T.perfect_bonus
	elif assisted:
		points += T.good_bonus

func _sink(_pos: Vector3) -> void:
	sinks += 1
	_check(rides == releases and not sim.surfing, "sank while surfing")

func _check(ok: bool, message: String) -> void:
	if not ok:
		if failures < 12:
			printerr("surf ", runs, " ", message, " ", sim.result())
		failures += 1
