extends SceneTree

# The generator shares the foley resonators. It is not run in the game.
# Use --script res://tools/bake_nature.gd -- --bake to regenerate the WAVs.
const BASE := "res://audio/nature/"

func _initialize() -> void:
	var bake := "--bake" in OS.get_cmdline_user_args()
	if bake:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(BASE))
	var failed := false
	for place in 5:
		var file := BASE + str(place) + ".wav"
		if bake:
			var field := Nature.new()
			var clip := field.generate(place)
			if clip.save_to_wav(file) != OK:
				printerr("Cannot save ", file)
				quit(1)
				return
		var loaded := AudioStreamWAV.load_from_file(file)
		if loaded == null or not _verify(loaded, place):
			failed = true
	quit(1 if failed else 0)

func _verify(clip: AudioStreamWAV, place: int) -> bool:
	var buf := clip.data
	var size := buf.size()
	var energy := 0.0
	var peak := 0
	var difference := 0
	for i in range(0, size, 2):
		var value := buf.decode_s16(i)
		peak = maxi(peak, absi(value))
		energy += value * value
		if i >= 4:
			difference = maxi(difference, absi(value - buf.decode_s16(i - 4)))
	var seam := maxi(absi(buf.decode_s16(0) - buf.decode_s16(size - 4)), absi(buf.decode_s16(2) - buf.decode_s16(size - 2)))
	var rms := sqrt(2.0 * energy / size) / 32768.0
	print("NATURE ", place, " peak=", peak, " rms_dB=", snappedf(linear_to_db(rms), 0.1), " seam/max delta=", seam, "/", difference)
	return peak < 31000 and absf(clip.get_length() - Nature.SECONDS) < 0.001 and rms > 0.035 and seam <= difference

class Nature extends "res://audio/foley.gd":
	const SECONDS := 18
	const BLEND := 3
	const FULL := SECONDS + BLEND

	func generate(place: int) -> AudioStreamWAV:
		_rng.seed = 3601289 + place * 1607
		_frames = FULL * RATE
		_left.resize(_frames)
		_right.resize(_frames)
		_left.fill(0.0)
		_right.fill(0.0)
		match place:
			0: _lake()
			1: _river()
			2: _tropics()
			3: _mountains()
			4: _arctic()
		return _loop()

	func _lake() -> void:
		# Sheltered water, the faint higher rustle of pines, two birds.
		_wind(0.48, 0.12, 0.23)
		for j in 13:
			var t := 0.2 + j * 1.63 + 0.24 * _rand()
			_lap(t, 0.38 + _rand() * 0.51, 0.26 + 0.24 * _rand(), _pan())
		_finch(3.12, 0.057, -0.56, 1.0, 3)
		_finch(9.46, 0.037, 0.63, 0.84, 2)
		_finch(15.27, 0.042, -0.32, 0.96, 4)

	func _river() -> void:
		# Steady stream, several independent eddies and leaves in the canopy.
		_wind(0.28, 0.34, 0.35)
		for i in 12:
			var t := i * 1.72
			_air(t, 5.3, 0.8, 1560, 570, 0.43, 0.57, -0.52)
			_air(t + 0.4, 4.7, 0.62, 1820, 890, 0.56, 0.44, 0.6)
			_air(t + 0.73, 4.5, 0.57, 556, 307, 0.69, 0.73, 0.2)
		for i in 52:
			_lap(_rand() * FULL, 0.4 + _rand() * 0.7, 0.24 + 0.31 * _rand(), _pan())
		for i in 2700:
			var radius := 0.6 + 6.7 * pow(_rand(), 2.3)
			_ping(_rand() * FULL, 3260.0 / radius, 0.083 * _rand(), 0.003 + radius * 0.0013, _rand() * 0.42, _pan())
		_finch(2.17, 0.11, 0.51, 1.07, 4)
		_finch(6.89, 0.127, -0.64, 0.86, 2)
		_finch(9.44, 0.081, 0.54, 1.19, 3)
		_finch(12.88, 0.117, -0.54, 0.89, 5)
		_finch(17.23, 0.091, 0.42, 1.04, 2)

	func _tropics() -> void:
		_wind(0.48, 0.42, 0.16)
		# Break, foam and a staggered backwash through sand.
		for onset in [0.0, 4.72, 10.19, 15.28, 19.95]:
			var t: float = onset
			var strength := 0.87 + _rand() * 0.29
			_air(t, 6.25, 1.15, 226, 98, 0.73, 2.35 * strength, 0.0)
			_air(t + 0.12, 5.15, 1.31, 620, 285, 0.56, 0.82 * strength, -0.48)
			_air(t + 0.36, 5.4, 1.11, 734, 261, 0.67, 1.01 * strength, 0.44)
			_air(t + 0.66, 3.9, 0.53, 2730, 650, 0.36, 0.36 * strength, -0.6)
			_air(t + 0.81, 4.3, 0.41, 3150, 894, 0.37, 0.29 * strength, 0.63)
			_air(t + 2.76, 3.5, 0.87, 908, 3426, 0.48, 0.24, 0.03)
			for i in 8:
				_lap(t + 1.22 + 2.6 * _rand(), 0.47 + 0.76 * _rand(), 0.24 + 0.51 * _rand(), _pan())
		_call(7.6, 0.051, -0.63, 822.0, 0.68)
		_call(8.43, 0.038, -0.54, 761.0, 0.47)
		_call(16.2, 0.033, 0.6, 971.0, 0.39)

	func _mountains() -> void:
		_wind(0.88, 0.073, 0.044)
		for i in 9:
			_lap(0.29 + 2.37 * i + _rand(), 0.73 + 0.63 * _rand(), 0.26 + 0.14 * _rand(), _pan())
		for i in 5:
			var t := _rand() * FULL
			_air(t, 3.4, 0.72, 581, 339, 4.1, 0.15, _pan())
		_call(5.58, 0.024, -0.51, 536.0, 1.14)
		_call(6.24, 0.009, 0.64, 535.3, 1.14)
		_call(17.1, 0.016, 0.39, 614.0, 0.98)

	func _arctic() -> void:
		_wind(1.05, 0.31, 0.0)
		for j in 8:
			var t := j * 2.74
			_air(t, 6.5, 0.93, 194, 76, 0.83, 1.28, _pan())
			_air(t + 0.35, 4.2, 0.74, 459, 721, 4.6, 0.16, _pan())
			_lap(t + 1.0, 1.4, 0.51, _pan())
		for onset in [2.4, 6.89, 11.6, 17.73]:
			var t: float = onset
			var pan := _pan()
			_air(t, 1.04, 0.046, 313, 91, 3.8, 0.47, pan)
			_air(t + 0.073, 0.57, 0.203, 1370, 471, 7.6, 0.19, pan)
			for i in 19:
				var when := t + 0.54 * _rand()
				_ping(when, 64.0 + _rand() * 230, 0.11 * _rand(), 0.041, -0.44, pan)
				_air(when, 0.028, 0.0007, 1780, 430, 1.14, 0.12 * _rand(), pan)

	func _wind(low: float, hiss: float, leaves: float) -> void:
		for i in 13:
			var t := i * 1.62
			var pan := 0.54 if i % 2 == 0 else -0.56
			_air(t, 7.06, 1.04, 152 + _rand() * 189, 111, 0.74, (0.61 + 0.4 * _rand()) * low, pan)
			_air(t + 0.2, 5.08, 0.7, 690 + _rand() * 1800, 491, 0.51, hiss * (0.27 + _rand() * 0.38), -pan)
			if leaves > 0:
				_air(t, 3.7, 0.74, 3370, 1220, 0.39, leaves * (0.17 + _rand() * 0.32), pan)
		if leaves > 0:
			for i in 260:
				_air(_rand() * FULL, 0.037 + _rand() * 0.083, 0.004, 3610, 1410, 0.61, leaves * 0.18 * _rand(), _pan())

	func _lap(t: float, length: float, gain: float, pan: float) -> void:
		_air(t, length, length * 0.24, 1290, 397, 0.53, gain * 0.5, pan)
		_air(t + length * 0.13, length * 0.8, length * 0.13, 3740, 1186, 0.67, gain * 0.23, pan)
		for i in 64:
			var time := t + length * (0.12 + _rand() * 0.63)
			var radius := 0.78 + 5.49 * _rand()
			_ping(time, 3260 / radius, gain * _rand() * 0.144, 0.0039 + 0.0016 * radius, 0.07 + _rand() * 0.32, pan + _pan() * 0.24)

	func _finch(t: float, gain: float, pan: float, scale: float, count: int) -> void:
		for i in count:
			var length := 0.074 + _rand() * 0.087
			var pitch := (2222.0 + 530.0 * _rand()) * scale
			_call(t, gain * (0.68 + _rand() * 0.42), pan, pitch, length)
			t += length + 0.033 + _rand() * 0.058

	func _call(t: float, gain: float, pan: float, hz: float, duration: float) -> void:
		# Air-driven chirp with a curved falling pitch and irregular vibrato.
		var first := roundi(t * RATE)
		var count := roundi(duration * RATE)
		var phase := 0.0
		var depth := 0.17 + 0.26 * _rand()
		for i in mini(_frames - first, count):
			var x := i / float(count)
			var env := sin(PI * x)
			var vibrato := 0.019 * sin(43.0 * x + 3.0 * sin(x * 13.0))
			var pitch := hz * (1.0 + depth * sin(PI * 1.43 * x) + vibrato)
			phase += TAU * pitch / RATE
			var v := gain * env * env * (sin(phase) + 0.17 * sin(phase * 2.0) + 0.055 * sin(phase * 3.0))
			_left[first + i] += v * sqrt(1.0 - pan)
			_right[first + i] += v * sqrt(1.0 + pan)

	func _loop() -> AudioStreamWAV:
		# Equal-power overlap. The original waveform is contiguous at the
		# hard loop boundary, with the transition hidden 3 s into the clip.
		var n := RATE * SECONDS
		for i in BLEND * RATE:
			var phase := (PI / 2.0) * smoothstep(0.0, float(BLEND * RATE), float(i))
			_left[i] = _left[n + i] * cos(phase) + _left[i] * sin(phase)
			_right[i] = _right[n + i] * cos(phase) + _right[i] * sin(phase)
		var peak := 0.0
		var energy := 0.0
		for i in n:
			peak = maxf(peak, maxf(absf(_left[i]), absf(_right[i])))
			energy += _left[i] * _left[i] + _right[i] * _right[i]
		var gain := minf(0.106 / sqrt(energy / (2.0 * n)), 0.91 / peak)
		var data := PackedByteArray()
		data.resize(4 * n)
		for i in n:
			data.encode_s16(i * 4, roundi(_left[i] * gain * 32767))
			data.encode_s16(i * 4 + 2, roundi(_right[i] * gain * 32767))
		var clip := AudioStreamWAV.new()
		clip.format = AudioStreamWAV.FORMAT_16_BITS
		clip.stereo = true
		clip.mix_rate = RATE
		clip.data = data
		return clip
