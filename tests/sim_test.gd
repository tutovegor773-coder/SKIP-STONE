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
	_expect(player.owned_stones == [0] and player.owned_locations == [0,5], "wrong initial inventory")
	_expect(player.settings.language in ["ru", "en"], "initial locale")
	_expect(not player.select_stone(24) and not player.select_location(4), "overspend")
	_expect(not player.select_stone(-1) and not player.select_location(6), "invalid index")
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
	for c in player.challenges() + player.daily() + player.achievements().slice(0, 9):
		_expect(c.done and c.progress == c.target, "unmet goal " + c.en)
		_expect(c.name != c.en and c.reward > 0, "goal translations or price")
	var retry := player.finish_throw(sim.result())
	_expect(retry.unlocked.is_empty(), "goals paid twice")
	_expect(player.history.size() == 10, "history cap")
	for i in range(1, player.history.size()):
		_expect(player.history[i].distance <= player.history[i-1].distance, "leaderboard ordering")
	var tally := player.throws
	_expect(player.finish_throw({"score": INF}).reward == 0 and tally == player.throws, "invalid result")
	player.coins += 20000
	for id in STONES.TABLE.size():
		_expect(player.select_stone(id) and player.stone == id, "stone selection " + str(id))
	_expect(player.select_stone(24), "restore legacy selection")
	for id in 6:
		_expect(player.select_location(id) and player.location == id, "region " + str(id))
	_expect(player.select_location(4), "restore legacy region")
	_check_surf(player)
	_expect(player.achievements().size() == 17, "missing achievements")
	for entry in player.achievements():
		_expect(entry.done and entry.progress == entry.target, "unfinished " + entry.en)
		_expect(entry.name != entry.en and entry.reward > 0, "missing description")
	player.settings.language = "en"
	player.settings.haptic = 0.0
	player.settings.music = 0.875
	player.settings.fps = 120
	player.settings.quality = 3
	player.settings.weather = 4
	player.settings.surf_haptic = 0.625
	player.intro_seen = true
	_expect(player.toggle_favorite(0) and player.toggle_favorite(62) and player.toggle_favorite(53), "favorite actions")
	_expect(not player.toggle_favorite(-1) and not player.toggle_favorite(63), "invalid favorites")
	_expect(player.toggle_favorite(53) and player.favorites == [0,62], "remove favorite")
	player.settings.shake = false
	player.tutorial_done = true
	_expect(player.save_data(), "save")
	var copy := PROFILE.new()
	_expect(copy.load_data(path), "load")
	_expect(copy.tutorial_done and copy.settings == player.settings, "save options")
	_expect(copy.owned_stones == player.owned_stones and copy.owned_locations == player.owned_locations, "save collection")
	_expect(copy.stone == 24 and copy.location == 4, "save active loadout")
	_expect(copy.intro_seen and copy.favorites == [0,62] and copy.visited_lake, "save new options")
	for key in PROFILE.SURF_DEFAULTS:
		var actual: Variant = copy.surf_stats[key]
		_expect(typeof(actual) == typeof(player.surf_stats[key]) and absf(actual - player.surf_stats[key]) < 0.000001,
			"save surf records " + key)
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
	_check_migration(path)
	for suffix in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))
	print("PROFILE checks=", checks, " failures=", failures)
	quit(1 if failures else 0)

func _check_surf(player: PROFILE) -> void:
	var sim := FLIGHT.new()
	sim.launch(26, 5, 5, 1.0, -0.75)
	var held := false
	var release_time := 0.0
	while sim.active and sim.elapsed < 65.0:
		if held and sim.elapsed >= release_time:
			sim.release()
			held = false
		if not held and sim.time_to_contact < 0.04:
			if sim.surf_count < 5:
				sim.press()
				held = true
				release_time = sim.elapsed + 0.65
			else:
				sim.tap()
		sim.step(1.0 / 60.0)
	var best := player.best_distance
	var history := player.history.duplicate(true)
	var result := sim.result()
	var prize := player.finish_throw(result)
	_expect(prize.record and prize.saved and result.surf_count == 5, "invalid initial surf result")
	_expect(player.surf_stats.best_count == 5 and player.surf_stats.best_score == result.score, "surf high score")
	_expect(player.surf_stats.max_speed == result.max_speed and player.surf_stats.best_skips == result.skips, "surf records")
	_expect(player.surf_stats.best_distance == result.distance and result.surf_perfects == 5, "surf perfects")
	_expect(player.best_distance == best and player.history == history, "classic leaderboard polluted")
	var retry := player.finish_throw(result)
	_expect(not retry.record and retry.unlocked.is_empty() and retry.reward < prize.reward, "repeat achievements")
	_expect(player.surf_stats.throws == 2 and player.surf_stats.surf_count == 10, "surf totals")
	for field in ["surf_distance", "surf_duration"]:
		_expect(player.surf_stats[field] == 2.0 * result[field], "bad total " + field)
	_expect(player.surf_stats.total_distance == 2.0 * result.distance, "total distance")
	var funds := player.coins
	for key in result:
		var broken := result.duplicate()
		broken[key] = NAN
		_expect(player.finish_throw(broken).reward == 0, "ignored bad value " + key)
	result.surf_count = 1
	result.surf_duration = 5.0
	_expect(player.finish_throw(result).reward == 0 and player.coins == funds, "bad time accepted")

func _check_migration(path: String) -> void:
	var old := {
		"version": 1, "settings": {"language": "ru", "quality": 2, "haptic": 0.0, "fps": 30},
		"tutorial_done": true, "coins": 37, "stone": 24, "location": 4,
		"owned_stones": [0, 1, 21, 24], "owned_locations": [0, 2, 4], "best_score": 1703,
		"best_distance": 201.75, "best_skips": 17, "best_combo": 6, "total_distance": 7745.1,
		"throws": 90, "total_skips": 530, "total_perfects": 149,
		"history": [{"distance": 201.75, "skips": 17, "perfects": 9, "combo": 6, "score": 1703,
			"stone": 24, "location": 4, "mode": 0, "accuracy": 71}],
		"date": Time.get_date_string_from_system(false),
		"daily": {"distance": 154, "throws": 4}, "trials": {"combo": 6, "skips": 17},
	}
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(old))
	file.close()
	var migrated := PROFILE.new()
	_expect(migrated.load_data(path), "cannot open v1")
	_expect(migrated.settings.haptic == 0.0 and migrated.settings.quality == 2 and migrated.settings.fps == 30, "v1 settings")
	_expect(migrated.settings.surf_haptic == 0.8 and migrated.settings.weather == 2, "v2 defaults")
	_expect(migrated.history == old.history and migrated.owned_locations == [0, 2, 4, 5], "v1 history and maps")
	_expect(migrated._daily_progress.distance == 154 and migrated._trial_progress.combo == 6, "v1 tasks")
	_expect(migrated.surf_stats == PROFILE.SURF_DEFAULTS and not migrated.intro_seen, "new fields")
	for key in ["tutorial_done", "coins", "stone", "location", "owned_stones", "best_score", "throws",
			"best_distance", "best_skips", "best_combo", "total_distance", "total_skips", "total_perfects"]:
		_expect(migrated.get(key) == old[key], "v1 progress " + key)
	_expect(migrated.save_data() and PROFILE._read(path).version == 2, "save v2")
	_expect(PROFILE._read(path + ".bak").version == 1, "keep v1 backup")
	var again := PROFILE.new()
	_expect(again.load_data(path) and again.coins == 37 and again.owned_stones == old.owned_stones, "reload v2")
	_expect(again.select_location(5) and again.coins > 37 and again.visited_lake, "free lake and reward")
	var balance := again.coins
	_expect(again.select_location(5) and again.coins == balance, "second visit paid")

func _expect(condition: bool, why: String) -> void:
	checks += 1
	if not condition:
		if failures < 10:
			printerr("profile check ", checks, ": ", why)
		failures += 1
