extends SceneTree

const PROFILE = preload("res://scripts/sim/profile.gd")
const FLIGHT = preload("res://scripts/sim/flight.gd")
const STONES = preload("res://stones/catalog.gd")

var checks := 0
var failures := 0

func _initialize() -> void:
	var path := "user://test_sim_%s_%s.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	var player := PROFILE.new()
	_expect(not player.load_data(path), "expected a new test profile")
	_expect(player.owned_stones == [0] and player.owned_locations == [0], "wrong initial inventory")
	_expect(player.settings.language in ["ru", "en"], "initial locale")
	_expect(not player.select_stone(24) and not player.select_location(4), "overspend")
	_expect(not player.select_stone(-1) and not player.select_location(5), "invalid index")
	var initial := player.coins
	_expect(player.select_stone(1), "purchase stone")
	_expect(player.coins == initial - int(STONES.stone(1).price), "incorrect price")
	_expect(player.select_stone(0) and player.select_stone(1), "switch stones")
	_expect(player.coins == initial - int(STONES.stone(1).price), "double charge")
	var sim := FLIGHT.new()
	var last_throws := 0
	for mode in 5:
		player.begin_session()
		var old_best := player.best_distance
		var old_trials := player.challenges()
		var old_daily := player.daily()
		var old_score := player.endless_score
		var old_streak := player.endless_combo
		for i in 12:
			sim.launch(1, 0, mode, 0.86 + float(i) * 0.01, 0.12, 0.54, 1.0)
			while sim.active:
				if sim.time_to_contact < 0.018:
					sim.tap()
				sim.step(1.0 / 60.0)
			var funds := player.coins
			var prize := player.finish_throw(sim.result())
			_expect(prize.saved, "result not saved")
			_expect(prize.reward > 0 and player.coins - funds == prize.reward, "invalid reward")
			_expect(player.throws == last_throws + 1, "attempt not counted")
			last_throws = player.throws
			if mode == 1:
				_expect(player.endless_score > old_score, "endless score")
				_expect(player.endless_combo == old_streak + 1, "endless streak")
				old_score = player.endless_score
				old_streak = player.endless_combo
			if mode == 2:
				_expect(not prize.record and player.best_distance == old_best, "relax mode ranked")
		if mode != 3:
			_expect(old_trials == player.challenges(), "unexpected trial progress")
		if mode != 4:
			_expect(old_daily == player.daily(), "unexpected daily progress")
		if mode == 1:
			player.begin_session()
			_expect(player.endless_score == 0 and player.endless_combo == 0, "session reset")
	for c in player.challenges() + player.daily() + player.achievements():
		_expect(c.done and c.progress == c.target, "unmet goal " + c.en)
		_expect(c.name != c.en and c.reward > 0, "goal translations or price")
	var retry := player.finish_throw(sim.result())
	_expect(retry.unlocked.is_empty(), "goals paid twice")
	_expect(player.history.size() == 10, "history cap")
	for i in range(1, player.history.size()):
		_expect(player.history[i].distance <= player.history[i-1].distance, "leaderboard ordering")
	var tally := player.throws
	_expect(player.finish_throw({"score": INF}).reward == 0 and tally == player.throws, "invalid result")
	player.coins += 5000
	for id in 25:
		_expect(player.select_stone(id) and player.stone == id, "stone selection " + str(id))
	for id in 5:
		_expect(player.select_location(id) and player.location == id, "region " + str(id))
	player.settings.language = "en"
	player.settings.haptic = 0.0
	player.settings.music = 0.875
	player.settings.fps = 120
	player.settings.quality = 2
	player.settings.shake = false
	player.tutorial_done = true
	_expect(player.save_data(), "save")
	var copy := PROFILE.new()
	_expect(copy.load_data(path), "load")
	_expect(copy.tutorial_done and copy.settings == player.settings, "save options")
	_expect(copy.owned_stones == player.owned_stones and copy.owned_locations == player.owned_locations, "save collection")
	_expect(copy.stone == 24 and copy.location == 4, "save active loadout")
	_expect(copy.daily() == player.daily() and copy.challenges() == player.challenges(), "save tasks")
	_expect(copy.history.size() == player.history.size() and copy.throws == player.throws, "save history")
	for i in mini(copy.history.size(), player.history.size()):
		var loaded: Dictionary = copy.history[i]
		var original: Dictionary = player.history[i]
		_expect(is_equal_approx(loaded.distance, original.distance), "save distance")
		for key in ["score", "skips", "perfects", "combo", "stone", "location", "mode", "accuracy"]:
			_expect(loaded[key] == original[key], "save history " + key)
	copy.settings.quality = -1
	copy.settings.language = "ru"
	_expect(copy.save_data(), "autosave")
	var auto := PROFILE.new()
	_expect(auto.load_data(path) and auto.settings.quality == -1 and auto.settings.language == "ru", "auto quality")
	auto._date = "1999-12-31"
	for quest in auto.daily():
		_expect(quest.progress == 0 and not quest.done, "daily reset")
	var broken := FileAccess.open(path, FileAccess.WRITE)
	if broken != null:
		broken.store_string("{")
		broken.close()
		var fallback := PROFILE.new()
		_expect(fallback.load_data(path), "backup rescue")
		_expect(fallback.settings == player.settings and fallback.throws == player.throws, "wrong fallback generation")
		_expect(fallback.save_data() and copy.load_data(path), "restore primary")
	else:
		_expect(false, "cannot access test file")
	for suffix in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))
	print("PROFILE checks=", checks, " failures=", failures)
	quit(1 if failures else 0)

func _expect(condition: bool, why: String) -> void:
	checks += 1
	if not condition:
		if failures < 10:
			printerr("profile check ", checks, ": ", why)
		failures += 1
