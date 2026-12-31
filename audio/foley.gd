extends RefCounted

# Original non-musical foley. Bake offline with tests/sim_foley.gd. In the
# exported game only ten small PCM buffers are loaded, with no synthesis cost.
const RATE := 32000
const CLIPS := {
	"throw": 0.49, "splash": 0.43, "splash2": 0.49, "splash3": 0.56,
	"tap": 0.105, "button": 0.099, "perfect": 0.365, "sink": 0.85,
	"record": 0.98, "reward": 0.67,
}
const BASE := "res://audio/foley/"

var _left := PackedFloat32Array()
var _right := PackedFloat32Array()
var _rng := RandomNumberGenerator.new()
var _frames := 0

static func build() -> Dictionary:
	var bank := {}
	for key in CLIPS:
		var path := BASE + String(key) + ".wav"
		var clip: AudioStreamWAV
		if ResourceLoader.exists(path):
			clip = load(path) as AudioStreamWAV
		if clip == null:
			clip = AudioStreamWAV.load_from_file(path)
		if clip != null:
			bank[key] = clip
	return bank

func synthesize(key: String) -> AudioStreamWAV:
	if not CLIPS.has(key):
		return null
	_rng.seed = 420713 + key.hash()
	_frames = roundi(CLIPS[key] * RATE)
	_left.resize(_frames)
	_right.resize(_frames)
	_left.fill(0.0)
	_right.fill(0.0)
	var level := 0.72
	match key:
		"throw":
			# Fingertips releasing wet stone, sleeve rustle and air shear.
			_air(0.0, 0.077, 0.012, 1960, 760, 0.32, 0.16, -0.5)
			_air(0.022, 0.295, 0.071, 790, 211, 0.38, 0.54, -0.28)
			_air(0.044, 0.312, 0.073, 1090, 291, 0.9, 0.36, 0.4)
			_air(0.008, 0.407, 0.077, 272, 94, 0.96, 0.59, 0.03)
			_air(0.061, 0.273, 0.041, 4960, 1320, 0.39, 0.11, 0.24)
			level = 0.53
		"splash", "splash2", "splash3":
			var size := 1.0 if key == "splash" else (0.82 if key == "splash2" else 1.24)
			_splash(size)
		"sink":
			_ping(0.0, 262.0, 0.65, 0.027, -0.67, 0.0)
			_air(0.0, 0.149, 0.003, 1560, 314, 0.6, 0.58, -0.2)
			_air(0.022, 0.64, 0.049, 436, 81, 0.77, 0.53, 0.14)
			_air(0.084, 0.49, 0.018, 780, 138, 1.73, 0.38, -0.18)
			for i in 83:
				var t := 0.009 + 0.59 * pow(_rand(), 2.8)
				var fraction := t / 0.61
				var radius := 2.7 + 4.0 * fraction + 11.0 * pow(_rand(), 2.0)
				var amp := 0.17 * _rand() * (1.0 - 0.79 * fraction)
				_ping(t, 3260.0 / radius, amp, 0.009 + 0.001 * radius, 0.32, _pan())
			_ping(0.245, 212, 0.11, 0.027, 0.52, -0.2)
			_ping(0.468, 339, 0.061, 0.019, 0.63, 0.23)
			level = 0.66
		"tap":
			_air(0.0, 0.019, 0.0007, 2400, 1540, 0.52, 0.38, 0.0)
			_ping(0.0009, 612, 0.53, 0.007, -0.44, 0.0)
			_ping(0.006, 1184, 0.14, 0.0076, 0.13, 0.17)
			_ping(0.008, 294, 0.34, 0.011, -0.08, 0.0)
			level = 0.39
		"button":
			_air(0.0, 0.035, 0.00075, 1710, 490, 0.7, 0.24, 0.0)
			_ping(0.0, 477, 0.59, 0.0105, -0.14, 0.0)
			_ping(0.0005, 1393, 0.18, 0.008, -0.035, -0.12)
			_ping(0.001, 2398, 0.11, 0.0043, 0.015, 0.12)
			level = 0.30
		"perfect":
			# A cavity contracts after a large drop, followed by fine beads.
			_ping(0.0, 719, 0.76, 0.031, 0.56, 0.0)
			_ping(0.002, 2150, 0.21, 0.015, 0.19, 0.04)
			_air(0.0, 0.081, 0.0024, 2560, 1650, 1.1, 0.15, 0.12)
			for i in 17:
				_ping(0.029 + 0.16 * pow(_rand(), 2.0), 1800 + 2000 * _rand(), 0.053 * _rand(), 0.008, 0.08, _pan())
			level = 0.52
		"record":
			# One resonant impact exciting several non-harmonic glass modes.
			_ping(0.0001, 589.4, 0.46, 0.185, -0.0028, 0.0)
			_ping(0.0001, 595.8, 0.13, 0.154, -0.003, 0.12)
			_ping(0.0004, 1561.2, 0.19, 0.104, -0.005, -0.21)
			_ping(0.0004, 2918.3, 0.071, 0.083, -0.007, 0.31)
			_air(0.0, 0.17, 0.007, 1532, 477, 0.46, 0.23, -0.12)
			_air(0.008, 0.55, 0.093, 2260, 721, 0.58, 0.073, 0.31)
			_air(0.029, 0.64, 0.10, 2880, 796, 0.38, 0.057, -0.52)
			level = 0.49
		"reward":
			# A palmful of loose pebbles rolling against one another.
			_air(0.0, 0.31, 0.035, 1420, 309, 0.66, 0.27, -0.23)
			for i in 56:
				var t := 0.009 + 0.369 * pow(_rand(), 1.41)
				var size := 0.45 + _rand()
				var gain := _rand() * (0.39 - t * 0.71)
				var pan := _pan()
				_ping(t, 686 / size, gain, 0.01 * size, -0.008, pan)
				_ping(t, 1817 / size, gain * 0.51, 0.017 * size, -0.006, pan)
				_ping(t, 3149 / size, gain * 0.32, 0.007 * size, -0.01, pan)
			level = 0.55
	return _encode(level)

func _splash(size: float) -> void:
	# Two short slaps flank the pressure pulse. Larger bubbles dominate
	# early, smaller scattered droplets dominate the tail of the spray.
	_ping(0.0, 458.0 / size, 0.60, 0.013 * size, -0.58, 0.0)
	_ping(0.002, 153.0 / size, 0.44, 0.022, -0.28, 0.05)
	_air(0.0, 0.043, 0.001, 2741, 870, 0.48, 0.67, -0.14)
	_air(0.011, 0.057, 0.002, 2210, 740, 0.67, 0.38, 0.21)
	_air(0.0, 0.19 * size, 0.003, 798, 255, 0.74, 0.61, -0.05)
	_air(0.012, 0.26 * size, 0.016, 4100, 1510, 0.58, 0.21, 0.52)
	_air(0.019, 0.23 * size, 0.009, 4550, 1100, 0.69, 0.19, -0.54)
	for i in 156:
		var t := 0.0013 + 0.263 * pow(_rand(), 3.0)
		var radius := (0.55 + 7.0 * pow(_rand(), 2.6)) * size
		var strength := (0.015 + 0.153 * _rand()) * exp(-t * 6.0)
		_ping(t * size, 3260.0 / radius, strength, 0.0021 + 0.0018 * radius, 0.09 + 0.22 * _rand(), _pan())
	for i in 24:
		var t := 0.052 + 0.26 * _rand()
		_ping(t * size, 1130 + _rand() * 2850, 0.042 * _rand(), 0.0038, 0.39, _pan())

func _rand() -> float:
	return _rng.randf()

func _pan() -> float:
	return _rng.randf_range(-0.75, 0.75)

func _ping(start: float, hz: float, gain: float, decay: float, sweep: float, pan: float) -> void:
	var first := roundi(start * RATE)
	var end := mini(_frames, first + roundi(decay * 6.0 * RATE))
	var phase := 0.0
	var envelope := 1.0
	var damp := exp(-1.0 / (decay * RATE))
	var advance := TAU * hz / RATE
	var l := sqrt(1.0 - pan)
	var r := sqrt(1.0 + pan)
	for i in range(first, end):
		var value := gain * envelope * sin(phase) * minf((i - first) / 18.0, 1.0)
		_left[i] += l * value
		_right[i] += r * value
		phase += advance * (1.0 + sweep * (1.0 - envelope))
		envelope *= damp

func _air(start: float, duration: float, attack: float, hi: float, lo: float,
		q: float, gain: float, pan: float) -> void:
	# White air through a moving second-order band-pass filter.
	var first := roundi(start * RATE)
	var end := mini(_frames, first + roundi(duration * RATE))
	var x1 := 0.0
	var x2 := 0.0
	var y1 := 0.0
	var y2 := 0.0
	var l := sqrt(1.0 - pan)
	var r := sqrt(1.0 + pan)
	for i in range(first, end):
		var t := (i - first) / float(RATE)
		var progress := t / duration
		var w := TAU * lerpf(hi, lo, progress) / RATE
		var alpha := sin(w) / (2.0 * q)
		var input := _rand() * 2.0 - 1.0
		var signal_out := (alpha * (input - x2) + 2.0 * cos(w) * y1 - (1.0 - alpha) * y2) / (1.0 + alpha)
		x2 = x1
		x1 = input
		y2 = y1
		y1 = signal_out
		var value := signal_out * gain * smoothstep(0.0, attack, t) * (1.0 - progress) * (1.0 - progress)
		_left[i] += l * value
		_right[i] += r * value

func _encode(level: float) -> AudioStreamWAV:
	var peak := 0.000001
	# Very short asymmetric water and shoreline echoes.
	for i in range(_frames - 1, -1, -1):
		if i >= 1497:
			_left[i] += _right[i - 681] * 0.104 + _left[i - 1497] * 0.046
			_right[i] += _left[i - 778] * 0.096 + _right[i - 1331] * 0.043
		peak = maxf(peak, maxf(absf(_left[i]), absf(_right[i])))
	var data := PackedByteArray()
	data.resize(_frames * 4)
	for i in _frames:
		var gain := level * 32767.0 / peak * smoothstep(0.0, 0.021 * RATE, _frames - 1 - i)
		data.encode_s16(i * 4, roundi(_left[i] * gain))
		data.encode_s16(i * 4 + 2, roundi(_right[i] * gain))
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.stereo = true
	clip.mix_rate = RATE
	clip.data = data
	return clip
