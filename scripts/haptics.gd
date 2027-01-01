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
	&"unlock": Vector4(0.47, 0.53, 0.030, 3),
	&"lift": Vector4(0.30, 0.31, 0.027, 1),
	&"button": Vector4(0.22, 0.58, 0.016, 1),
	&"browse": Vector4(0.25, 0.47, 0.018, 1),
}

const BRIDGE := &"SkipHaptics"
const SURF_PEAK := 0.28
const SURF_UPDATE_MS := 30
var _bridge: Object
var _enabled := true
var _gain := 0.75
var _surf_gain := 0.8
var _surf_live := false
var _next_surf_ms := 0
var _suspended := false
var _next_drag_ms := 0


func _ready() -> void:
	if Engine.has_singleton(BRIDGE):
		_bridge = Engine.get_singleton(BRIDGE)
		_sync()


func configure(enabled: bool, intensity: float, surf_gain: float = 0.8) -> void:
	_enabled = enabled
	_gain = clampf(intensity, 0.0, 1.0) if is_finite(intensity) else 0.0
	_surf_gain = clampf(surf_gain, 0.0, 1.0) if is_finite(surf_gain) else 0.0
	if not _active() or _surf_gain == 0.0:
		surf_stop()
	_next_surf_ms = 0
	_sync()


## A single native player follows the ride. Older plugins and unsupported
## devices stay silent instead of generating a train of system pulses.
func surf_update(intensity: float, wave: float) -> void:
	if not _active() or _surf_gain == 0.0 or not is_finite(intensity) or not is_finite(wave):
		surf_stop()
		return
	var now := Time.get_ticks_msec()
	if now < _next_surf_ms or not is_instance_valid(_bridge):
		return
	_next_surf_ms = now + SURF_UPDATE_MS
	if not _bridge.has_method(&"surf_update") or not _bridge.has_method(&"surf_stop"):
		return
	var level := 0.10
	if _surf_live:
		level = 0.15 + 0.05 * clampf(intensity, 0.0, 1.0) + 0.008 * clampf(wave, -1.0, 1.0)
	# Default sliders at 70% / 80% reproduce the authored intensity curve.
	var gain := (_gain / 0.7) * (_surf_gain / 0.8)
	_bridge.call(&"surf_update", minf(SURF_PEAK, level * gain))
	_surf_live = true


func surf_stop() -> void:
	if _surf_live and is_instance_valid(_bridge):
		_bridge.call(&"surf_stop")
	_surf_live = false
	_next_surf_ms = 0


func play(event: StringName, strength := 1.0) -> void:
	if event in [&"sink", &"lift"]:
		surf_stop()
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
	surf_stop()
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
		NOTIFICATION_PAUSED:
			surf_stop()
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT:
			suspend()
		NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN:
			resume()
		NOTIFICATION_EXIT_TREE:
			suspend()
