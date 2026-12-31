extends RefCounted

signal bounced(pos: Vector3, perfect: bool, assisted: bool)
signal sunk(pos: Vector3)
signal finished()

const CATALOG = preload("res://stones/catalog.gd")
const T = preload("res://resources/balance.tres")
const START := Vector3(0, 1.1, 0)
const STEP := 1.0 / 120.0
const RELAX := 2

var position := START
var velocity := Vector3.ZERO
var rotation := Vector3.ZERO
var distance := 0.0
var skips := 0
var perfects := 0
var combo := 0
var best_combo := 0
var score := 0
var active := false
var sinking := false
var time_to_contact := INF
var perfect_window := T.perfect_seconds
var good_window := T.good_seconds
var water_clock := 0.0

var _stone := 0
var _location := 0
var _mode := 0
var _spin := 0.0
var _control := 0.0
var _lift := 0.0
var _mass := 0.0
var _drag := 0.0
var _elapsed := 0.0
var _carry := 0.0
var _on_surface := false
var _tap_error := INF
var _slide_time := 0.0
var _hits := 0
var _bonus := 0
var _sink_start := 0.0
var _sink_velocity := Vector3.ZERO
var _wave_phase := 0.0

func reset() -> void:
	position = START
	rotation = Vector3.ZERO
	velocity = Vector3.ZERO
	distance = 0.0
	skips = 0
	perfects = 0
	combo = 0
	best_combo = 0
	score = 0
	active = false
	sinking = false
	_on_surface = false
	time_to_contact = INF
	_tap_error = INF
	_slide_time = 0.0
	_elapsed = 0.0
	_carry = 0.0
	_hits = 0
	_bonus = 0

static func _unit(value: float) -> float:
	return clampf(value, 0.0, 1.0) if is_finite(value) else 0.5

func launch(stone_id: int, location: int, mode: int, power: float,
		direction: float, angle: float = 0.5, spin: float = 0.5) -> void:
	reset()
	_stone = clampi(stone_id, 0, CATALOG.TABLE.size() - 1)
	_location = clampi(location, 0, T.wave_height.size() - 1)
	_mode = clampi(mode, 0, 4)
	var stone: Dictionary = CATALOG.stone(_stone)
	_control = stone.control
	_lift = stone.bounce
	_mass = stone.mass * 0.01
	_drag = T.drag / pow(_mass, 0.62)
	_spin = lerpf(T.min_spin, T.max_spin, _unit(spin))
	perfect_window = T.perfect_seconds * (0.74 + 0.36 * _control)
	good_window = T.good_seconds * (0.64 + 0.5 * _control)
	_wave_phase = fposmod(water_clock, TAU * 100.0) if is_finite(water_clock) else 0.0
	var launch_speed := lerpf(T.slowest, T.fastest, pow(_unit(power), 0.84))
	launch_speed *= 0.81 + 0.243 * float(stone.speed)
	var heading := clampf(direction, -1.0, 1.0) if is_finite(direction) else 0.0
	velocity = Vector3(heading * T.spread, 0.0, -1.0).normalized() * launch_speed
	velocity.y = T.lift * (0.2 + 0.8 * _unit(angle)) * (0.78 + 0.22 * _unit(power))
	active = true
	_estimate_contact()

# Only one tap is accepted in the approach to a given crest. Early taps cannot
# be upgraded by spamming the screen, and a late tap is resolved immediately.
func tap() -> void:
	if not active or sinking or _tap_error != INF:
		return
	if time_to_contact > good_window + 0.08:
		return
	_tap_error = absf(time_to_contact)
	if _on_surface:
		_impact()

func step(dt: float) -> void:
	if not active or dt <= 0.0 or not is_finite(dt):
		return
	# Fixed steps keep fast taps and contact counts consistent at 30/60/120 Hz.
	_carry += minf(dt, 0.25)
	while _carry + 1e-10 >= STEP and active:
		_carry -= STEP
		_tick(STEP)

func _tick(dt: float) -> void:
	_elapsed += dt
	rotation.y = fposmod(rotation.y + dt * _spin, TAU)
	if sinking:
		_sink_step(dt)
		return
	_spin *= exp(-dt * 0.075)
	var spin_stability := clampf(_spin * 0.032, 0.0, 1.0)
	rotation.z = 0.12 + 0.2 * (1.0 - spin_stability) * sin(rotation.y)
	rotation.x = clampf(-velocity.y * 0.045, -0.22, 0.22)
	var prev_pos := position
	var speed := Vector2(velocity.x, velocity.z).length()
	var damp := 1.0 / (1.0 + _drag * speed * dt / 24.0)
	velocity.x *= damp
	velocity.z *= damp
	position.x += dt * velocity.x
	position.z += dt * velocity.z
	distance = Vector2(position.x, position.z).length()
	score = floori(distance) + _bonus
	if _on_surface:
		_slide_time += dt
		time_to_contact = -_slide_time
		position.y = _surface(position, _elapsed)
		if _slide_time >= T.late_seconds:
			_impact()
		return
	velocity.y -= T.gravity * dt
	position.y += (velocity.y + 0.5 * T.gravity * dt) * dt
	var water := _surface(position, _elapsed)
	if velocity.y < 0.0 and position.y <= water:
		# Interpolate the crossing for true contact time, independent of tick.
		var old_height := prev_pos.y - _surface(prev_pos, _elapsed - dt)
		var penetration := maxf(water - position.y, 0.0)
		var late := dt * penetration / maxf(old_height + penetration, 0.00001)
		position.y = water
		_slide_time = clampf(late, 0.0, dt)
		time_to_contact = -_slide_time
		_on_surface = true
		if _tap_error != INF or _mode == RELAX:
			_impact()
	else:
		_estimate_contact()

func _surface(p: Vector3, t: float) -> float:
	# Same travelling wave pair and phase as the environment shader.
	var clock := t + _wave_phase
	return T.wave_height[_location] * (0.62 * sin(p.x * 1.35 + p.z * 1.72 - clock * 1.84)
		+ 0.38 * sin(p.x * 2.83 - p.z * 1.31 + clock * 2.39))

func _estimate_contact() -> void:
	var g := T.gravity
	var vy := velocity.y
	var h := position.y
	var eta := maxf(0.0, (vy + sqrt(maxf(vy * vy + 2.0 * g * h, 0.0))) / g)
	if eta < 0.32:
		h -= _surface(position + velocity * eta, _elapsed + eta)
		eta = maxf(0.0, (vy + sqrt(maxf(vy * vy + 2.0 * g * h, 0.0))) / g)
	time_to_contact = eta

func _impact() -> void:
	var assisted := _tap_error <= good_window
	var perfect := _tap_error <= perfect_window
	var synced := assisted or _mode == RELAX
	var retention := T.perfect if perfect else (T.tapped if synced else T.coast)
	var stability := clampf(_spin / 35.0, 0.0, 1.0)
	var slope := (_surface(position - Vector3(0, 0, 0.05), _elapsed) - position.y) / 0.05
	var loss := T.water_drag[_location] + maxf(0.0, slope) * 0.29
	loss += (1.0 - stability) * (1.0 - _control * 0.59) * 0.056
	retention += (_lift - 0.72) * 0.1 - loss
	var speed := Vector2(velocity.x, velocity.z).length()
	# Cap both tangent and normal energy. No inputs add energy over the approach.
	var out_speed := speed * clampf(retention, 0.48, 0.966)
	var required := T.stopping_speed * (1.0 + 0.15 * (_mass - 1.0) - 0.18 * (_lift - 0.7))
	if not synced:
		required += 1.65 + 1.15 * (1.0 - stability)
	if out_speed < required or skips >= T.skip_limit:
		_begin_sink()
		return
	var impulse := 1.38 + out_speed * 0.075 + _lift * 0.52
	if perfect:
		impulse += 0.21
	elif not synced:
		impulse *= 0.82
	impulse -= maxf(slope * 1.8, -0.15)
	var vy := minf(absf(velocity.y) * 0.993, maxf(impulse, T.min_vertical))
	if vy < T.min_vertical * 0.72:
		_begin_sink()
		return
	velocity.x *= out_speed / speed
	velocity.z *= out_speed / speed
	velocity.y = vy
	_spin *= 0.88 + 0.07 * _control
	_on_surface = false
	_tap_error = INF
	skips += 1
	if assisted:
		_hits += 1
	combo = combo + 1 if perfect else 0
	best_combo = maxi(best_combo, combo)
	perfects += int(perfect)
	_bonus += T.skip_points
	if perfect:
		_bonus += T.perfect_bonus * mini(T.combo_limit, combo)
	elif assisted:
		_bonus += T.good_bonus
	score = floori(distance) + _bonus
	_estimate_contact()
	bounced.emit(position, perfect, assisted)

func _begin_sink() -> void:
	sinking = true
	_on_surface = false
	_sink_start = _elapsed
	_sink_velocity = velocity
	_sink_velocity.y = -0.64
	_spin *= 0.4
	time_to_contact = INF
	sunk.emit(position)

func _sink_step(dt: float) -> void:
	var t := _elapsed - _sink_start
	velocity = _sink_velocity * exp(-t * 13.0)
	velocity.y = -0.64 - t * 1.35
	position += velocity * dt
	rotation.z += 1.9 * dt
	if t >= T.sink_seconds:
		active = false
		sinking = false
		velocity = Vector3.ZERO
		finished.emit()

func result() -> Dictionary:
	return {
		"distance": distance, "skips": skips, "perfects": perfects, "combo": best_combo,
		"score": score, "stone": _stone, "location": _location, "mode": _mode,
		"accuracy": roundi(_hits * 100.0 / maxf(skips, 1.0)),
	}
