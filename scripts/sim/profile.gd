extends RefCounted

const STONES = preload("res://stones/catalog.gd")
const T = preload("res://resources/balance.tres")
const GOALS = preload("res://resources/goals.gd")
const STREAK := 1
const RELAX := 2
const TRIAL := 3
const TODAY := 4
const SURF := 5
const ABANDONED_LAKE := 5
const SAVE_VERSION := 2
const SURF_DEFAULTS := {
	"throws": 0, "max_speed": 0.0, "surf_distance": 0.0, "surf_duration": 0.0,
	"surf_count": 0, "surf_perfects": 0, "best_count": 0, "best_skips": 0,
	"total_distance": 0.0, "best_distance": 0.0, "best_score": 0,
}
const MAX_FILE := 1048576
const HISTORY_LIMIT := 10

var settings := {
	"music": 0.36, "ambient": 0.7, "sfx": 0.8, "haptic": 0.7, "shake": true,
	"language": "ru" if OS.get_locale_language() == "ru" else "en",
	"quality": -1, "fps": 60, "surf_haptic": 0.8, "weather": 2,
}
var tutorial_done := false
var coins := T.starting_balance
var stone := 0
var location := 0
var owned_stones: Array[int] = [0]
var owned_locations: Array[int] = [0, ABANDONED_LAKE]
var favorites: Array[int] = []
var intro_seen := false
var visited_lake := false
var surf_stats := SURF_DEFAULTS.duplicate()
var best_distance := 0.0
var best_score := 0
var best_skips := 0
var best_combo := 0
var total_distance := 0.0
var throws := 0
var total_skips := 0
var total_perfects := 0
var history: Array = []
var endless_score := 0
var endless_combo := 0

var _path := "user://skip.json"
var _date := ""
var _daily_progress := {}
var _trial_progress := {}
var _recovered := false

func begin_session() -> void:
	endless_score = 0
	endless_combo = 0
	_refresh_day()

func location_price(id: int) -> int:
	if id < 0 or id >= T.location_prices.size():
		return -1
	return T.location_prices[id]

func select_location(id: int) -> bool:
	var cost := location_price(id)
	if cost < 0:
		return false
	var already_owned := id in owned_locations
	if not already_owned and cost > coins:
		return false
	var old := location
	var before := achievements()
	var balance := coins
	var visited := visited_lake
	if not already_owned:
		owned_locations.append(id)
		coins -= cost
	location = id
	visited_lake = visited_lake or id == ABANDONED_LAKE
	coins += _achievement_gain(before, achievements())
	if save_data():
		return true
	location = old
	visited_lake = visited
	coins = balance
	if not already_owned:
		owned_locations.erase(id)
	return false

func select_stone(id: int) -> bool:
	if id < 0 or id >= STONES.TABLE.size():
		return false
	var cost := int(STONES.stone(id).price)
	var already_owned := id in owned_stones
	if not already_owned and cost > coins:
		return false
	var old := stone
	var before := achievements()
	var balance := coins
	if not already_owned:
		owned_stones.append(id)
		coins -= cost
	stone = id
	coins += _achievement_gain(before, achievements())
	if save_data():
		return true
	stone = old
	coins = balance
	if not already_owned:
		owned_stones.erase(id)
	return false

func toggle_favorite(id: int) -> bool:
	if id < 0 or id >= STONES.TABLE.size():
		return false
	var old := favorites.duplicate()
	if id in favorites:
		favorites.erase(id)
	else:
		favorites.append(id)
	if save_data():
		return true
	favorites = old
	return false

func _refresh_day() -> void:
	var stamp := Time.get_date_string_from_system(false)
	if stamp != _date:
		_date = stamp
		_daily_progress.clear()

func _entry(row: Array, amount: int) -> Dictionary:
	return {
		"name": row[3], "en": row[4], "target": row[1], "reward": row[2],
		"progress": mini(amount, row[1]), "done": amount >= int(row[1]),
	}

func achievements() -> Array:
	var entries := []
	var minerals := 0
	var diamonds := 0
	for id in owned_stones:
		minerals += int(STONES.is_mineral(id))
		diamonds += int(STONES.stone(id).diamond)
	var metrics := {
		"minerals": minerals, "diamonds": diamonds, "surf_count": surf_stats.surf_count,
		"best_count": surf_stats.best_count, "perfect_contact": total_perfects + int(surf_stats.surf_perfects),
		"distance_record": int(best_distance > 0.0 or surf_stats.best_distance > 0.0),
	}
	for row in GOALS.MILESTONES:
		var progress := int(metrics[row[0]]) if row[0] in metrics else int(get(row[0]))
		entries.append(_entry(row, progress))
	return entries

func challenges() -> Array:
	var entries := []
	for row in GOALS.TRIALS:
		entries.append(_entry(row, int(_trial_progress.get(row[0], 0))))
	return entries

func _today_rows() -> Array:
	_refresh_day()
	var rng := RandomNumberGenerator.new()
	rng.seed = _date.hash()
	var rows := GOALS.DAILY.duplicate(true)
	var goals := []
	for i in 3:
		var row: Array = rows.pop_at(rng.randi_range(0, rows.size() - 1))
		row[1] += row[2] * rng.randi_range(0, 4)
		row[2] = T.daily_reward
		goals.append(row)
	return goals

func daily() -> Array:
	var entries := []
	for row in _today_rows():
		entries.append(_entry(row, int(_daily_progress.get(row[0], 0))))
	return entries

func _goals(mode: int) -> Array:
	var out := achievements()
	if mode == TRIAL:
		out.append_array(challenges())
	elif mode == TODAY:
		out.append_array(daily())
	return out

func _achievement_gain(before: Array, after: Array, unlocked: Array = []) -> int:
	var reward := 0
	for i in after.size():
		if after[i].done and not before[i].done:
			reward += int(after[i].reward)
			unlocked.append(after[i])
	return reward

func _finish_surf(data: Dictionary) -> void:
	surf_stats.throws += 1
	surf_stats.surf_distance += data.surf_distance
	surf_stats.surf_duration += data.surf_duration
	surf_stats.surf_count += data.surf_count
	surf_stats.surf_perfects += data.surf_perfects
	surf_stats.total_distance += data.distance
	surf_stats.max_speed = maxf(surf_stats.max_speed, data.max_speed)
	surf_stats.best_count = maxi(surf_stats.best_count, data.surf_count)
	surf_stats.best_skips = maxi(surf_stats.best_skips, data.skips)
	surf_stats.best_distance = maxf(surf_stats.best_distance, data.distance)
	surf_stats.best_score = maxi(surf_stats.best_score, data.score)

func finish_throw(result: Dictionary) -> Dictionary:
	var data := _clean_result(result)
	if data.is_empty():
		return {"reward": 0, "record": false, "unlocked": [], "saved": false}
	var mode: int = data.mode
	var before := _goals(mode)
	var previous: float = surf_stats.best_distance if mode == SURF else best_distance
	var record: bool = data.distance > previous and mode != RELAX
	visited_lake = visited_lake or data.location == ABANDONED_LAKE
	throws += 1
	total_distance += data.distance
	total_skips += data.skips
	total_perfects += data.perfects
	if mode == SURF:
		_finish_surf(data)
	elif mode != RELAX:
		best_distance = maxf(best_distance, data.distance)
		best_combo = maxi(best_combo, data.combo)
		best_skips = maxi(best_skips, data.skips)
		best_score = maxi(best_score, data.score)
		history.append(data)
		history.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.distance > b.distance)
		if history.size() > HISTORY_LIMIT:
			history.resize(HISTORY_LIMIT)
	if mode == STREAK:
		endless_combo = mini(T.streak_limit, endless_combo + 1) if data.perfects > 0 else 0
		endless_score += int(data.score) + int(data.perfects) * endless_combo * T.good_bonus
	elif mode == TRIAL:
		for row in GOALS.TRIALS:
			var key: String = row[0]
			# One short skip shouldn't complete the accuracy goal.
			if key == "accuracy" and data.skips < 4:
				continue
			_trial_progress[key] = maxi(int(_trial_progress.get(key, 0)), int(data[key]))
	elif mode == TODAY:
		for row in _today_rows():
			var key: String = row[0]
			var gain := 1 if key == "throws" else int(data[key])
			_daily_progress[key] = mini(int(row[1]), int(_daily_progress.get(key, 0)) + gain)
	var unlocked := []
	var reward := T.base_reward + floori(data.distance / T.meters_per_coin) + int(data.perfects)
	reward += _achievement_gain(before, _goals(mode), unlocked)
	coins += reward
	var saved := save_data()
	return {"record": record, "reward": reward, "unlocked": unlocked, "saved": saved}

static func _number(x: Variant, fallback: float = 0.0) -> float:
	if typeof(x) in [TYPE_FLOAT, TYPE_INT] and is_finite(float(x)):
		return clampf(float(x), 0.0, 1.0e12)
	return fallback

static func _valid_number(value: Variant) -> bool:
	return typeof(value) in [TYPE_FLOAT, TYPE_INT] and is_finite(float(value)) and value >= 0.0

static func _clean_result(input: Variant) -> Dictionary:
	if not input is Dictionary or not _valid_number(input.get("distance")):
		return {}
	var out := {"distance": float(input.distance)}
	for key in ["skips", "perfects", "combo", "score", "stone", "location", "mode", "accuracy"]:
		var x: Variant = input.get(key)
		if not _valid_number(x) or x > 1e9 or floorf(x) != x:
			return {}
		out[key] = int(x)
	# Retain valid historical results even if future course lengths change.
	if out.distance > 5000 or out.combo > out.perfects or out.perfects > out.skips or out.skips > T.skip_limit:
		return {}
	if out.stone >= STONES.TABLE.size() or out.location >= T.location_prices.size() or out.mode > SURF or out.accuracy > 100:
		return {}
	if out.mode == SURF:
		for key in ["max_speed", "surf_count", "surf_duration", "surf_distance", "surf_perfects"]:
			var x: Variant = input.get(key, 0)
			if not _valid_number(x):
				return {}
			out[key] = float(x)
		if out.max_speed > T.surf_speed_limit + 0.0001 or out.surf_distance > out.distance + 0.0001:
			return {}
		if out.surf_count > T.surf_limit or out.surf_perfects > out.surf_count or out.distance > T.course_length:
			return {}
		if out.surf_duration > T.surf_seconds * out.surf_count + 0.0001:
			return {}
		if out.surf_distance > out.max_speed * out.surf_duration + 0.05:
			return {}
		for key in ["surf_count", "surf_perfects"]:
			if floorf(out[key]) != out[key]:
				return {}
			out[key] = int(out[key])
	return out

func _payload() -> Dictionary:
	return {
		"version": SAVE_VERSION, "settings": settings, "tutorial_done": tutorial_done, "coins": coins,
		"stone": stone, "location": location, "owned_stones": owned_stones,
		"owned_locations": owned_locations, "best_distance": best_distance, "best_score": best_score,
		"best_skips": best_skips, "best_combo": best_combo, "total_distance": total_distance,
		"throws": throws, "total_skips": total_skips, "total_perfects": total_perfects,
		"favorites": favorites, "intro_seen": intro_seen, "visited_lake": visited_lake, "surf_stats": surf_stats,
		"history": history, "date": _date, "daily": _daily_progress, "trials": _trial_progress,
	}

func save_data() -> bool:
	# Write and close the new state before replacing the previous save. Keep
	# one validated recovery generation even after a corrupt primary load.
	var primary := ProjectSettings.globalize_path(_path)
	var stage := primary + ".tmp"
	var backup := primary + ".bak"
	var file := FileAccess.open(stage, FileAccess.WRITE)
	if file == null:
		push_warning("Could not stage profile: %s" % FileAccess.get_open_error())
		return false
	file.store_string(JSON.stringify(_payload(), "", false, true))
	file.flush()
	var ok := file.get_error() == OK
	file.close()
	if not ok:
		return false
	if FileAccess.file_exists(primary):
		if _recovered:
			if DirAccess.remove_absolute(primary) != OK:
				return false
		else:
			if FileAccess.file_exists(backup) and DirAccess.remove_absolute(backup) != OK:
				return false
			if DirAccess.rename_absolute(primary, backup) != OK:
				return false
	if DirAccess.rename_absolute(stage, primary) != OK:
		return false
	_recovered = false
	return true

static func _read(p: String) -> Dictionary:
	if not FileAccess.file_exists(p):
		return {}
	var f := FileAccess.open(p, FileAccess.READ)
	if f == null or f.get_length() > MAX_FILE:
		return {}
	var parser := JSON.new()
	if parser.parse(f.get_as_text()) != OK:
		return {}
	var d: Variant = parser.data
	if not d is Dictionary or _number(d.get("version")) not in [1.0, float(SAVE_VERSION)]:
		return {}
	if not d.get("settings") is Dictionary or not d.get("owned_stones") is Array or not d.get("owned_locations") is Array:
		return {}
	return d

static func _ids(list: Variant, bound: int, include_zero := true) -> Array[int]:
	var out: Array[int] = []
	if include_zero:
		out.append(0)
	if list is Array:
		for x in list:
			if _valid_number(x) and x < bound and floorf(x) == x and int(x) not in out:
				out.append(int(x))
	return out

static func _progress(data: Variant, metrics: Array) -> Dictionary:
	var clean := {}
	if data is Dictionary:
		for row in metrics:
			clean[row[0]] = int(_number(data.get(row[0])))
	return clean

func _load_settings(data: Dictionary) -> void:
	for key in ["music", "ambient", "sfx", "haptic", "surf_haptic"]:
		settings[key] = minf(1.0, _number(data.get(key), settings[key]))
	if data.get("shake") is bool:
		settings.shake = data.shake
	if data.get("language") in ["ru", "en"]:
		settings.language = data.language
	var fps := int(_number(data.get("fps")))
	if fps in [30, 60, 120]:
		settings.fps = fps
	var quality: Variant = data.get("quality")
	settings.quality = clampi(int(quality), -1, 3) if _valid_number(quality) else -1
	settings.weather = clampi(int(_number(data.get("weather"), 2.0)), 0, 4)

func load_data(path: String = "user://skip.json") -> bool:
	_path = path
	var d := _read(_path)
	_recovered = d.is_empty()
	if _recovered:
		d = _read(_path + ".bak")
	if d.is_empty():
		_refresh_day()
		return false
	_load_settings(d.settings)
	tutorial_done = d.get("tutorial_done") is bool and d.tutorial_done
	coins = int(_number(d.get("coins"), T.starting_balance))
	owned_stones = _ids(d.owned_stones, STONES.TABLE.size())
	owned_locations = _ids(d.owned_locations, T.location_prices.size())
	if ABANDONED_LAKE not in owned_locations:
		owned_locations.append(ABANDONED_LAKE)
	favorites = _ids(d.get("favorites"), STONES.TABLE.size(), false)
	intro_seen = d.get("intro_seen") is bool and d.intro_seen
	visited_lake = intro_seen or (d.get("visited_lake") is bool and d.visited_lake)
	surf_stats = SURF_DEFAULTS.duplicate()
	if d.get("surf_stats") is Dictionary:
		for key in SURF_DEFAULTS:
			var value := _number(d.surf_stats.get(key))
			if SURF_DEFAULTS[key] is int:
				surf_stats[key] = int(value)
			else:
				surf_stats[key] = value
	stone = int(_number(d.get("stone")))
	location = int(_number(d.get("location")))
	if stone not in owned_stones:
		stone = 0
	if location not in owned_locations:
		location = 0
	for key in ["throws", "total_skips", "total_perfects", "best_score", "best_skips", "best_combo"]:
		set(key, int(_number(d.get(key))))
	for key in ["best_distance", "total_distance"]:
		set(key, _number(d.get(key)))
	history.clear()
	if d.get("history") is Array:
		for row in d.history:
			var valid := _clean_result(row)
			if not valid.is_empty():
				history.append(valid)
			if history.size() >= HISTORY_LIMIT:
				break
	_date = d.get("date", "") if d.get("date") is String else ""
	_daily_progress = _progress(d.get("daily"), GOALS.DAILY)
	_trial_progress = _progress(d.get("trials"), GOALS.TRIALS)
	begin_session()
	return true
