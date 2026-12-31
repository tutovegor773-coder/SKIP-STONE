extends SceneTree

const FOLEY = preload("res://audio/foley.gd")

func _initialize() -> void:
	var bake := "--bake" in OS.get_cmdline_user_args()
	if bake:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FOLEY.BASE))
		var synthesizer := FOLEY.new()
		for key in FOLEY.CLIPS:
			var wav := synthesizer.synthesize(key)
			if wav.save_to_wav(FOLEY.BASE + key + ".wav") != OK:
				printerr("Could not save ", key)
				quit(1)
				return
	var started := Time.get_ticks_usec()
	var bank := FOLEY.build()
	var elapsed := (Time.get_ticks_usec() - started) / 1000.0
	var bytes := 0
	for name in FOLEY.CLIPS:
		if not name in bank:
			printerr("Missing clip ", name)
			quit(1)
			return
		var wav: AudioStreamWAV = bank[name]
		if wav.format != AudioStreamWAV.FORMAT_16_BITS:
			printerr("Expected PCM16 for short foley clip ",name)
			quit(1)
			return
		var samples := wav.data
		bytes += samples.size()
		var highest := 0
		var sum_squares := 0.0
		for i in range(0, samples.size(), 2):
			var value := samples.decode_s16(i)
			highest = maxi(highest, absi(value))
			sum_squares += value * value
		var rms := sqrt(sum_squares * 2.0 / samples.size()) / 32768.0
		if absf(wav.get_length() - FOLEY.CLIPS[name]) > 0.001 or highest > 31500 or rms < 0.004:
			printerr("Audio check failed ", name)
			quit(1)
			return
		print(name, " peak=", highest, " rms_dB=", snappedf(linear_to_db(rms), 0.1))
	print("FOLEY clips=", bank.size(), " bytes=", bytes, " load_ms=", elapsed)
	quit(0)
