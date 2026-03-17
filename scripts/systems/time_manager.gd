extends Node

signal time_changed(hour: int, minute: int)
signal day_changed(day: int)
signal phase_changed(phase: String)
signal day_ending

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

func _process(delta: float) -> void:
	if paused:
		return
	_accumulated += delta * MINUTES_PER_REAL_SECOND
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
	return "第%d天 %02d:%02d" % [day, hour, minute]

func advance_to_next_day() -> void:
	day += 1
	hour = DAY_START_HOUR
	minute = 0
	_accumulated = 0.0
	paused = false
	day_changed.emit(day)
	time_changed.emit(hour, minute)
	phase_changed.emit(get_phase())

func get_save_data() -> Dictionary:
	return {"day": day, "hour": hour, "minute": minute}

func load_save_data(data: Dictionary) -> void:
	day = data.get("day", 1)
	hour = data.get("hour", DAY_START_HOUR)
	minute = data.get("minute", 0)
