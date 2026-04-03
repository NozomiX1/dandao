extends Node

signal time_changed(hour: int, minute: int)
signal day_changed(day: int)
signal phase_changed(phase: String)
signal day_ending
signal season_changed(season: String)

# Config
const MINUTES_PER_REAL_SECOND: float = 7.0
const DAY_START_HOUR: int = 6
const DAY_END_HOUR: int = 22

# State
var day: int = 1
var hour: int = 6
var minute: int = 0
var paused: bool = false

var _accumulated: float = 0.0
var _current_phase: String = ""

func _process(_delta: float) -> void:
	if paused:
		return
	_accumulated += _delta * MINUTES_PER_REAL_SECOND
	while _accumulated >= 1.0:
		_accumulated -= 1.0
		_advance_minute()

func _advance_minute() -> void:
	minute += 1
	if minute >= 60:
		minute = 0
		hour += 1
		if hour >= DAY_END_HOUR:
			_trigger_day_end()
			return
	time_changed.emit(hour, minute)
	var new_phase := get_phase()
	if new_phase != _current_phase:
		_current_phase = new_phase
		phase_changed.emit(new_phase)

func _trigger_day_end() -> void:
	paused = true
	day_ending.emit()

func get_phase() -> String:
	if hour < 12:
		return "morning"
	elif hour < 17:
		return "afternoon"
	elif hour < 20:
		return "evening"
	else:
		return "night"

func get_time_string() -> String:
	return "第%d年 %s·第%d天 %02d:%02d" % [get_year(), get_season_name(), get_season_day(), hour, minute]

func get_season() -> String:
	var day_in_year := ((day - 1) % 28)
	if day_in_year < 7:
		return "spring"
	if day_in_year < 14:
		return "summer"
	if day_in_year < 21:
		return "autumn"
	return "winter"

func get_season_name() -> String:
	match get_season():
		"spring": return "春"
		"summer": return "夏"
		"autumn": return "秋"
		"winter": return "冬"
		_: return ""

func get_season_day() -> int:
	return ((day - 1) % 7) + 1

func get_year() -> int:
	@warning_ignore("integer_division")
	return ((day - 1) / 28) + 1

func advance_to_next_day() -> void:
	var old_season := get_season()
	day += 1
	hour = DAY_START_HOUR
	minute = 0
	_accumulated = 0.0
	paused = false
	day_changed.emit(day)
	time_changed.emit(hour, minute)
	_current_phase = get_phase()
	phase_changed.emit(_current_phase)
	var new_season := get_season()
	if new_season != old_season:
		season_changed.emit(new_season)

func get_save_data() -> Dictionary:
	return {"day": day, "hour": hour, "minute": minute}

func load_save_data(data: Dictionary) -> void:
	day = data.get("day", 1)
	hour = data.get("hour", DAY_START_HOUR)
	minute = data.get("minute", 0)
