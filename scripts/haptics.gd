extends Node

## Each gesture has a gain, a sharpness, a pulse width in seconds and a pulse count.
## Pass just numbers to the bridge. This keeps tuning the feel independent of Xcode.
const PATTERNS := {
	&"select": Vector4(0.36, 0.41, 0.026, 1),
	&"touch": Vector4(0.16, 0.24, 0.014, 1),
	&"tension": Vector4(0.20, 0.14, 0.034, 1),
	&"release": Vector4(0.53, 0.62, 0.032, 1),
	&"first": Vector4(0.46, 0.33, 0.038, 1),
	&"bounce": Vector4(0.31, 0.40, 0.024, 1),
	&"perfect": Vector4(0.49, 0.70, 0.022, 2),
	&"streak": Vector4(0.57, 0.78, 0.021, 3),
	&"combo": Vector4(0.42, 0.54, 0.019, 2),
	&"collision": Vector4(0.61, 0.22, 0.047, 1),
	&"sink": Vector4(0.28, 0.08, 0.075, 1),
	&"record": Vector4(0.64, 0.61, 0.036, 3),
	&"reward": Vector4(0.54, 0.67, 0.029, 2),
	&"button": Vector4(0.22, 0.58, 0.016, 1),
	&"browse": Vector4(0.25, 0.47, 0.018, 1),
}

const BRIDGE := &"SkipHaptics"
var _bridge: Object
var _enabled := true
var _gain := 0.75
var _suspended := false
var _next_drag_ms := 0


func _ready() -> void:
	if Engine.has_singleton(BRIDGE):
		_bridge = Engine.get_singleton(BRIDGE)
		_sync()


func configure(enabled: bool, intensity: float) -> void:
	_enabled = enabled
	_gain = clampf(intensity, 0.0, 1.0) if is_finite(intensity) else 0.0
	_sync()


func play(event: StringName, strength := 1.0) -> void:
	if not _active() or not PATTERNS.has(event) or not is_finite(strength) or strength <= 0.0:
		return
	if event == &"tension":
		var now := Time.get_ticks_msec()
		if now < _next_drag_ms:
			return
		_next_drag_ms = now + 95
	var pulse: Vector4 = PATTERNS[event]
	var amplitude := pulse.x * _gain * minf(strength, 1.0)
	if is_instance_valid(_bridge):
		if _bridge.call(&"pulse", amplitude, pulse.y, pulse.z, int(pulse.w)):
			return
	# On devices without the bridge, request a single short system pulse.
	if OS.has_feature("ios") or OS.has_feature("android"):
		Input.vibrate_handheld(roundi(pulse.z * 1000.0), amplitude)


func suspend() -> void:
	_suspended = true
	_sync()


func resume() -> void:
	_suspended = false
	_sync()


func _active() -> bool:
	return _enabled and _gain > 0.0 and not _suspended


func _sync() -> void:
	if is_instance_valid(_bridge):
		_bridge.call(&"set_active", _active())


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT:
			suspend()
		NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN:
			resume()
		NOTIFICATION_EXIT_TREE:
			suspend()
