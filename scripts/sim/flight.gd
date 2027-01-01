extends RefCounted

signal bounced(pos: Vector3, perfect: bool, assisted: bool)
signal surf_started(pos: Vector3)
signal surf_released(pos: Vector3)
signal sunk(pos: Vector3)
signal finished()

enum State { READY, FLYING, WATER_CONTACT, BOUNCING, SURF_ENTER, SURFING, SURF_RELEASE, SINKING, FINISHED }

const CATALOG = preload("res://stones/catalog.gd")
const T = preload("res://resources/balance.tres")
const START := Vector3(0, 1.1, 0)
const STEP := 1.0 / 120.0
const RELAX := 2
const SURF := 5

var state := State.READY
var active: bool:
	get: return state != State.READY and state != State.FINISHED
var sinking: bool:
	get: return state == State.SINKING
var surfing: bool:
	get: return state == State.SURF_ENTER or state == State.SURFING
var speed: float:
	get: return Vector2(velocity.x, velocity.z).length()

var position := START
var velocity := Vector3.ZERO
var rotation := Vector3.ZERO
var distance := 0.0
var skips := 0
var perfects := 0
var combo := 0
var best_combo := 0
var score := 0
var time_to_contact := INF
var perfect_window := T.perfect_seconds
var good_window := T.good_seconds
var water_clock := 0.0
var elapsed := 0.0
var max_speed := 0.0
var surf_charge := 1.0
var surf_intensity := 0.0
var surf_wave := 0.0
var surf_count := 0
var surf_distance := 0.0
var surf_duration := 0.0
var surf_perfects := 0

var _stone := 0
var _location := 0
var _mode := 0
var _spin := 0.0
var _control := 0.0
var _lift := 0.0
var _mass := 0.0
var _drag := 0.0
var _glide := 0.0
var _water_loss := 0.0
var _carry := 0.0
var _tap_error := INF
var _slide_time := 0.0
var _hits := 0
var _bonus := 0
var _sink_start := 0.0
var _sink_velocity := Vector3.ZERO
var _wave_phase := 0.0
var _held := false
var _pending := false
var _pressed_at := 0.0
var _entry_speed := 0.0
var _target_speed := 0.0
var _ride_time := 0.0
var _next_ride := 0.0
var _heading := Vector2.ZERO

func reset() -> void:
	state = State.READY
	position = START
	rotation = Vector3.ZERO
	velocity = Vector3.ZERO
	distance = 0.0
	skips = 0
	perfects = 0
	combo = 0
	best_combo = 0
	score = 0
	time_to_contact = INF
	_tap_error = INF
	_slide_time = 0.0
	elapsed = 0.0
	_carry = 0.0
	_hits = 0
	_bonus = 0
	max_speed = 0.0
	surf_charge = 1.0
	surf_intensity = 0.0
	surf_wave = 0.0
	surf_count = 0
	surf_distance = 0.0
	surf_duration = 0.0
	surf_perfects = 0
	_held = false
	_pending = false
	_ride_time = 0.0
	_next_ride = 0.0

static func _unit(value: float) -> float:
	return clampf(value, 0.0, 1.0) if is_finite(value) else 0.5

func launch(stone_id: int, location: int, mode: int, power: float,
		direction: float, angle: float = 0.5, spin: float = 0.5) -> void:
	reset()
	_stone = clampi(stone_id, 0, CATALOG.TABLE.size() - 1)
	_location = clampi(location, 0, T.wave_height.size() - 1)
	_mode = clampi(mode, 0, SURF)
	var stone: Dictionary = CATALOG.stone(_stone)
	_control = stone.control
	_lift = stone.bounce
	_mass = maxf(0.01, float(stone.mass) * 0.01)
	# Preserve the original 25 launch/impact curves. New forms also vary
	# their losses with the contact patch and water resistance.
	var flatness := _unit(stone.get("flatness", 0.5))
	var resistance := _unit(stone.get("water_drag", 0.5))
	_water_loss = (resistance - flatness) * 0.031 if _stone >= 25 else 0.0
	_glide = clampf(0.62 * float(stone.get("glide", stone.speed))
		+ 0.23 * flatness + 0.15 * (1.0 - resistance), 0.0, 1.0)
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
	max_speed = speed
	state = State.FLYING
	_estimate_contact()


# The first press owns the approach. Only a press in the surf buffer can
# become a ride. A held finger after an automatic release cannot re-arm it.
func press() -> void:
	if _mode != SURF:
		tap()
		return
	if _held or not active or sinking or surfing or _tap_error != INF:
		return
	_held = true
	if time_to_contact > T.surf_buffer or not _can_surf():
		tap()
		return
	_pressed_at = elapsed
	_tap_error = absf(time_to_contact)
	_pending = true

func release() -> void:
	_held = false
	_pending = false
	if surfing:
		_release_surf()
	elif state == State.WATER_CONTACT and _tap_error != INF:
		_impact()

func tap() -> void:
	if not active or sinking or surfing or _tap_error != INF:
		return
	if time_to_contact > good_window + 0.08:
		return
	_tap_error = absf(time_to_contact)
	if state == State.WATER_CONTACT:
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
	elapsed += dt
	rotation.y = fposmod(rotation.y + dt * _spin, TAU)
	if sinking:
		_sink_step(dt)
		return
	if surfing:
		_ride_step(dt)
		return
	if _mode == SURF and state != State.WATER_CONTACT and surf_count < T.surf_limit:
		surf_charge = minf(1.0, surf_charge + T.surf_recharge * dt)
	_spin *= exp(-dt * 0.075)
	var spin_stability := clampf(_spin * 0.032, 0.0, 1.0)
	var roll := 0.12 + 0.2 * (1.0 - spin_stability) * sin(rotation.y)
	var pitch := clampf(-velocity.y * 0.045, -0.22, 0.22)
	if state == State.SURF_RELEASE:
		rotation.x = lerpf(rotation.x, pitch, 1.0 - exp(-dt * 17.0))
		rotation.z = lerpf(rotation.z, roll, 1.0 - exp(-dt * 17.0))
	else:
		rotation.z = roll
		rotation.x = pitch
	var prev_pos := position
	var damp := 1.0 / (1.0 + _drag * speed * dt / 24.0)
	velocity.x *= damp
	velocity.z *= damp
	_advance(dt)
	if state == State.WATER_CONTACT:
		_slide_time += dt
		time_to_contact = -_slide_time
		position.y = surface_height()
		_resolve_contact()
		return
	velocity.y -= T.gravity * dt
	position.y += (velocity.y + 0.5 * T.gravity * dt) * dt
	var water := surface_height()
	if velocity.y < 0.0 and position.y <= water:
		# Interpolate the crossing for true contact time, independent of tick.
		var old_height := prev_pos.y - _surface(prev_pos, elapsed - dt)
		var penetration := maxf(water - position.y, 0.0)
		var late := dt * penetration / maxf(old_height + penetration, 0.00001)
		position.y = water
		_slide_time = clampf(late, 0.0, dt)
		time_to_contact = -_slide_time
		state = State.WATER_CONTACT
		_resolve_contact()
	else:
		if velocity.y <= 0.0:
			state = State.FLYING
		_estimate_contact()

func _advance(dt: float) -> void:
	position.x += dt * velocity.x
	position.z += dt * velocity.z
	distance = Vector2(position.x, position.z).length()
	score = floori(distance) + _bonus

func _resolve_contact() -> void:
	if _pending and _held:
		# A quick tap still gives the usual bounce, even if it straddles the crest.
		if elapsed - _pressed_at < T.surf_hold:
			return
		_pending = false
		if _can_surf():
			_enter_surf()
			return
	if _tap_error != INF or _mode == RELAX or _slide_time >= T.late_seconds:
		_impact()

func surface_height() -> float:
	return _surface(position, elapsed)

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
		h -= _surface(position + velocity * eta, elapsed + eta)
		eta = maxf(0.0, (vy + sqrt(maxf(vy * vy + 2.0 * g * h, 0.0))) / g)
	time_to_contact = eta

# Reserve space for the whole next arc above the lowest possible trough.
# The stone always ends on water, even on a fast run towards the far shore.
func _fits_arc(horizontal: float, vertical: float) -> bool:
	var drop := 2.0 * T.wave_height[_location] + T.surf_ride_height
	var flight := (vertical + sqrt(vertical * vertical + 2.0 * T.gravity * drop)) / T.gravity
	var contact := T.late_seconds + T.surf_hold + 3.0 * STEP
	return distance + horizontal * (flight + contact) < T.course_length

func _can_surf() -> bool:
	return surf_count < T.surf_limit and elapsed >= _next_ride and speed >= T.surf_min_speed \
		and surf_charge >= T.surf_min_charge and _fits_arc(speed, T.surf_jump + T.surf_jump_bonus)

func _enter_surf() -> void:
	state = State.SURF_ENTER
	surf_count += 1
	surf_perfects += int(_tap_error <= perfect_window)
	combo = 0
	_tap_error = INF
	time_to_contact = INF
	_ride_time = 0.0
	_heading = Vector2(velocity.x, velocity.z).normalized()
	_entry_speed = speed
	var multiplier := 1.0 + (T.surf_multiplier - 1.0) * lerpf(0.72, 1.0, _glide)
	_target_speed = minf(_entry_speed * multiplier, T.surf_speed_limit)
	velocity.y = 0.0
	surf_wave = position.y / T.wave_height[_location] if T.wave_height[_location] > 0 else 0.0
	surf_started.emit(position)

func _ride_step(dt: float) -> void:
	_ride_time += dt
	surf_duration += dt
	surf_charge = maxf(0.0, surf_charge - dt / T.surf_seconds)
	var blend := smoothstep(0.0, T.surf_enter, _ride_time)
	if _ride_time >= T.surf_enter:
		state = State.SURFING
	# Quadratic onset, then exponentially diminishing acceleration. At ramp
	# time we have gained about 96% of the available speed increment.
	var phase := _ride_time / (T.surf_ramp * lerpf(1.15, 0.85, _glide))
	var gain := 1.0 - (1.0 + 5.0 * phase) * exp(-5.0 * phase)
	var v := lerpf(_entry_speed, _target_speed, gain)
	velocity.x = _heading.x * v
	velocity.z = _heading.y * v
	var old_distance := distance
	_advance(dt)
	surf_distance += distance - old_distance
	max_speed = maxf(max_speed, speed)
	var water := surface_height()
	var height := water + T.surf_ride_height * blend
	var amplitude := T.wave_height[_location]
	surf_wave = clampf(water / amplitude, -1.0, 1.0) if amplitude > 0 else 0.0
	surf_intensity = blend * clampf(0.55 * gain + 0.45 * v / T.surf_speed_limit, 0.0, 1.0)
	velocity.y = (height - position.y) / dt
	position.y = height
	_spin *= exp(-dt * (0.36 - 0.1 * _glide))
	var slope := clampf(velocity.y / v, -0.12, 0.12)
	var pitch := 0.085 + slope + 0.018 * sin(_ride_time * 7.0)
	var roll := _heading.x * 0.54 + 0.045 * surf_wave + 0.025 * sin(rotation.y)
	var smoothing := 1.0 - exp(-dt * 18.0)
	rotation.x = lerpf(rotation.x, pitch, smoothing)
	rotation.z = lerpf(rotation.z, roll, smoothing)
	if surf_charge <= 1e-8 or _ride_time + 1e-8 >= T.surf_seconds \
			or not _fits_arc(v, T.surf_jump + T.surf_jump_bonus):
		_release_surf()

func _release_surf() -> void:
	state = State.SURF_RELEASE
	_next_ride = elapsed + T.surf_cooldown
	if surf_count >= T.surf_limit:
		surf_charge = 0.0
	var v := speed
	velocity.x *= T.surf_retention
	velocity.z *= T.surf_retention
	velocity.y = T.surf_jump + T.surf_jump_bonus * minf(1.0, v / T.surf_speed_limit)
	surf_intensity = 0.0
	surf_wave = 0.0
	_estimate_contact()
	surf_released.emit(position)

func _impact() -> void:
	var assisted := _tap_error <= good_window
	var perfect := _tap_error <= perfect_window
	var synced := assisted or _mode == RELAX
	var retention := T.perfect if perfect else (T.tapped if synced else T.coast)
	var stability := clampf(_spin / 35.0, 0.0, 1.0)
	var slope := (_surface(position - Vector3(0, 0, 0.05), elapsed) - position.y) / 0.05
	var loss := _water_loss + T.water_drag[_location] + maxf(0.0, slope) * 0.29
	loss += (1.0 - stability) * (1.0 - _control * 0.59) * 0.056
	retention += (_lift - 0.72) * 0.1 - loss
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
	if vy < T.min_vertical * 0.72 or not _fits_arc(out_speed, vy):
		_begin_sink()
		return
	var ratio := out_speed / speed
	velocity.x *= ratio
	velocity.z *= ratio
	velocity.y = vy
	_spin *= 0.88 + 0.07 * _control
	state = State.BOUNCING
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
	state = State.SINKING
	_held = false
	_pending = false
	_sink_start = elapsed
	_sink_velocity = velocity
	_sink_velocity.y = -0.64
	_spin *= 0.4
	time_to_contact = INF
	sunk.emit(position)

func _sink_step(dt: float) -> void:
	var t := elapsed - _sink_start
	velocity = _sink_velocity * exp(-t * 13.0)
	velocity.y = -0.64 - t * 1.35
	position += velocity * dt
	rotation.z += 1.9 * dt
	if t >= T.sink_seconds:
		state = State.FINISHED
		velocity = Vector3.ZERO
		finished.emit()

func result() -> Dictionary:
	return {
		"distance": distance, "skips": skips, "perfects": perfects, "combo": best_combo,
		"score": score, "stone": _stone, "location": _location, "mode": _mode,
		"surf_count": surf_count, "surf_duration": surf_duration, "surf_perfects": surf_perfects,
		"surf_distance": surf_distance, "max_speed": max_speed,
		"accuracy": roundi(_hits * 100.0 / maxf(skips, 1.0)),
	}
