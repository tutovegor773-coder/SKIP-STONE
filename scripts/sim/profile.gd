extends RefCounted

const STONES = preload("res://stones/catalog.gd")
const T = preload("res://resources/balance.tres")
const GOALS = preload("res://resources/goals.gd")
const STREAK := 1
const RELAX := 2
const TRIAL := 3
const TODAY := 4
const MAX_FILE := 1048576
const HISTORY_LIMIT := 10

var settings := {
	"music": 0.36, "ambient": 0.7, "sfx": 0.8, "haptic": 0.7, "shake": true,
	"language": "ru" if OS.get_locale_language() == "ru" else "en",
	"quality": -1, "fps": 60,
}
var tutorial_done := false
var coins := T.starting_balance
var stone := 0
var location := 0
var owned_stones: Array[int] = [0]
var owned_locations: Array[int] = [0]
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
	if not already_owned:
		owned_locations.append(id)
		coins -= cost
	location = id
	if save_data():
		return true
	location = old
	if not already_owned:
		coins += cost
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
	if not already_owned:
		owned_stones.append(id)
		coins -= cost
	stone = id
	if save_data():
		return true
	stone = old
	if not already_owned:
		coins += cost
		owned_stones.erase(id)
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
	for row in GOALS.MILESTONES:
		entries.append(_entry(row, int(get(row[0]))))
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

func finish_throw(result: Dictionary) -> Dictionary:
	var data := _clean_result(result)
	if data.is_empty():
		return {"reward": 0, "record": false, "unlocked": []}
	var mode: int = data.mode
	var before := _goals(mode)
	var record: bool = data.distance > best_distance and mode != RELAX
	throws += 1
	total_distance += data.distance
	total_skips += data.skips
	total_perfects += data.perfects
	if mode != RELAX:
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
	var after := _goals(mode)
	for i in after.size():
		if after[i].done and not before[i].done:
			reward += int(after[i].reward)
			unlocked.append(after[i])
	coins += reward
	var saved := save_data()
	return {"record": record, "reward": reward, "unlocked": unlocked, "saved": saved}

static func _number(x: Variant, fallback: float = 0.0) -> float:
	if typeof(x) in [TYPE_FLOAT, TYPE_INT] and is_finite(float(x)):
		return clampf(float(x), 0.0, 1.0e12)
	return fallback

static func _clean_result(input: Variant) -> Dictionary:
	if not input is Dictionary:
		return {}
	var out := {}
	for key in ["distance", "skips", "perfects", "combo", "score", "stone", "location", "mode", "accuracy"]:
		var value := _number(input.get(key), -1.0)
		if value < 0.0:
			return {}
		out[key] = int(value)
	out.distance = float(input.distance)
	if out.distance < 0.0 or out.distance > 5000 or out.combo > out.perfects or out.perfects > out.skips or out.skips > T.skip_limit:
		return {}
	if out.stone >= STONES.TABLE.size() or out.location >= T.location_prices.size() or out.mode > TODAY or out.accuracy > 100:
		return {}
	return out

func _payload() -> Dictionary:
	return {
		"version": 1, "settings": settings, "tutorial_done": tutorial_done, "coins": coins,
		"stone": stone, "location": location, "owned_stones": owned_stones,
		"owned_locations": owned_locations, "best_distance": best_distance, "best_score": best_score,
		"best_skips": best_skips, "best_combo": best_combo, "total_distance": total_distance,
		"throws": throws, "total_skips": total_skips, "total_perfects": total_perfects,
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
	if not d is Dictionary or _number(d.get("version")) != 1.0:
		return {}
	if not d.get("settings") is Dictionary or not d.get("owned_stones") is Array or not d.get("owned_locations") is Array:
		return {}
	return d

static func _ids(list: Array, bound: int) -> Array[int]:
	var out: Array[int] = [0]
	for x in list:
		var id := int(_number(x))
		if id > 0 and id < bound and not id in out:
			out.append(id)
	return out

static func _progress(data: Variant, metrics: Array) -> Dictionary:
	var clean := {}
	if data is Dictionary:
		for row in metrics:
			clean[row[0]] = int(_number(data.get(row[0])))
	return clean

func _load_settings(data: Dictionary) -> void:
	for key in ["music", "ambient", "sfx", "haptic"]:
		settings[key] = minf(1.0, _number(data.get(key), settings[key]))
	if data.get("shake") is bool:
		settings.shake = data.shake
	if data.get("language") in ["ru", "en"]:
		settings.language = data.language
	var fps := int(_number(data.get("fps")))
	if fps in [30, 60, 120]:
		settings.fps = fps
	if data.get("quality") != -1.0:
		settings.quality = clampi(int(_number(data.get("quality"), -1.0)), -1, 2)
	else:
		settings.quality = -1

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
