extends SceneTree

const Haptics := preload("res://scripts/haptics.gd")

class Recorder extends Object:
	var active := false
	var calls: Array[Vector4] = []

	func set_active(value: bool) -> void:
		active = value

	func pulse(intensity: float, sharpness: float, seconds: float, count: int) -> bool:
		calls.append(Vector4(intensity, sharpness, seconds, count))
		return true


var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, label: String) -> void:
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
	_check(recorder.calls.size() == 15, "Expected 15 haptic patterns")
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
	_check(not recorder.active and recorder.calls.size() == 15, "Ignored event played")
	driver.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	driver.play(&"browse", 0.3)
	_check(recorder.active and recorder.calls.size() == 16, "Resume failed")
	_check(is_equal_approx(recorder.calls.back().x, 0.075), "Dynamic gain failed")
	driver.free()
	_check(not recorder.active, "Engine remained active at exit")
	Engine.unregister_singleton(Haptics.BRIDGE)
	recorder.free()
	var fallback := Haptics.new()
	root.add_child(fallback)
	fallback.play(&"button")
	fallback.free()
	print("Haptic routing: 15 events, %d failures." % _failures)
	quit(1 if _failures else 0)
