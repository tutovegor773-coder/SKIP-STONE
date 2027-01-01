extends SceneTree

const Haptics := preload("res://scripts/haptics.gd")

class Recorder extends Object:
	var active := false
	var calls: Array[Vector4] = []
	var live := false
	var starts := 0
	var stops := 0
	var levels: Array[float] = []

	func surf_update(level: float) -> void:
		if not live:
			starts += 1
		live = true
		levels.append(level)

	func surf_stop() -> void:
		stops += 1
		live = false

	func set_active(value: bool) -> void:
		active = value

	func pulse(intensity: float, sharpness: float, seconds: float, count: int) -> bool:
		calls.append(Vector4(intensity, sharpness, seconds, count))
		return true


var _failures := 0
var _checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, label: String) -> void:
	_checks += 1
	if not condition:
		push_error(label)
		_failures += 1


func _run() -> void:
	var recorder := Recorder.new()
	Engine.register_singleton(Haptics.BRIDGE, recorder)
	var driver := Haptics.new()
	root.add_child(driver)
	driver.configure(true, 0.5)
	_check(recorder.active, "Bridge did not activate")
	for event in Haptics.PATTERNS:
		driver.play(event)
		var pulse: Vector4 = Haptics.PATTERNS[event]
		pulse.x *= 0.5
		_check(recorder.calls.back().is_equal_approx(pulse), "Bad pulse for " + str(event))
	_check(recorder.calls.size() == 17, "Expected 17 haptic patterns")
	_check(driver._next_drag_ms > 0, "Drag throttle was never armed")
	driver._next_drag_ms = Time.get_ticks_msec() + 5000
	driver.play(&"tension")
	driver.play(&"undefined")
	driver.play(&"release", NAN)
	driver.play(&"release", -1.0)
	driver.configure(false, 1.0)
	driver.play(&"record")
	_check(not recorder.active, "Disabled engine remained active")
	driver.configure(true, 0.0)
	driver.play(&"reward")
	driver.configure(true, 1.0)
	driver.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	driver.play(&"perfect")
	_check(not recorder.active and recorder.calls.size() == 17, "Ignored event played")
	driver.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	driver.play(&"browse", 0.3)
	_check(recorder.active and recorder.calls.size() == 18, "Resume failed")
	_check(is_equal_approx(recorder.calls.back().x, 0.075), "Dynamic gain failed")
	_continuous(driver, recorder)
	driver.surf_update(0.0, 0.0)
	driver.free()
	_check(not recorder.active and not recorder.live and recorder.stops == recorder.starts, "Engine remained active at exit")
	var runs := recorder.starts
	Engine.unregister_singleton(Haptics.BRIDGE)
	recorder.free()
	var fallback := Haptics.new()
	root.add_child(fallback)
	fallback.play(&"button")
	fallback.surf_update(1.0, 1.0)
	_check(not fallback._surf_live, "Fallback cannot simulate a continuous event")
	fallback.surf_stop()
	fallback.free()
	print("HAPTICS patterns=17 glides=", runs, " checks=", _checks, " failures=", _failures)
	quit(1 if _failures else 0)

func _continuous(driver: Haptics, recorder: Recorder) -> void:
	var before := recorder.calls.size()
	driver.configure(true, 0.7, 0.8)
	driver.surf_update(0.0, 0.0)
	_check(recorder.live and is_equal_approx(recorder.levels.back(), 0.10), "Wrong surf onset")
	_check(driver._next_surf_ms > 0, "Surf throttle was never armed")
	driver._next_surf_ms = Time.get_ticks_msec() + 5000
	driver.surf_update(0.8, 0.1)
	_check(recorder.levels.size() == 1, "Duplicate update in one frame")
	for i in 120:
		driver._next_surf_ms = 0 # Advance the dispatch gate without waiting in real time.
		driver.surf_update(i / 120.0, 0.0)
		var level: float = recorder.levels.back()
		_check(level >= 0.15 and level <= 0.20 and level >= recorder.levels[-2], "Bad gain ramp")
	_check(recorder.starts == 1 and recorder.calls.size() == before and recorder.stops == 0, "Pulse train during surf")
	driver._next_surf_ms = 0
	driver.surf_update(0.8, -1.0)
	driver._next_surf_ms = 0
	driver.surf_update(0.8, 1.0)
	_check(recorder.levels.back() > recorder.levels[-2], "Missing wave response")
	driver.configure(true, 1.0, 1.0)
	driver.surf_update(100.0, 100.0)
	_check(is_equal_approx(recorder.levels.back(), 0.28), "Peak exceeded")
	driver.play(&"lift")
	driver.surf_stop()
	_check(not recorder.live and recorder.stops == 1 and recorder.calls.size() == before + 1, "Lift did not interrupt")
	driver.surf_update(0.8, 1.0)
	driver.configure(true, 1.0, 0.0)
	driver.surf_update(0.5, 0.0)
	_check(recorder.active and not recorder.live, "Separate surf mute")
	driver.configure(true, 0.5, 0.5)
	driver.surf_update(0.8, 1.0)
	_check(recorder.live and recorder.levels.back() < 0.10, "Weak gain")
	driver.surf_update(NAN, 0.1)
	_check(not recorder.live, "Nonfinite input")
	driver.surf_update(0.0, 0.0)
	driver.configure(false, 1.0)
	_check(not recorder.live and not recorder.active, "Vibration disabled mid-ride")
	driver.configure(true, 1.0)
	for what in [Node.NOTIFICATION_APPLICATION_FOCUS_OUT, Node.NOTIFICATION_APPLICATION_PAUSED]:
		driver.surf_update(0.5, 0.0)
		_check(recorder.live, "Failed to activate")
		driver.notification(what)
		driver.surf_update(1.0, 1.0)
		_check(not recorder.live and not recorder.active, "Suspension failed")
		driver.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
		_check(recorder.active and not recorder.live, "Resumed a stale vibration")
	driver.surf_update(0.0, 0.0)
	driver.play(&"sink")
	_check(not recorder.live and recorder.stops == recorder.starts, "Sink left live player")
