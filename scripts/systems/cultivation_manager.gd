extends Node

signal level_up(level_name: String)
signal exp_changed(amount: int)

var realms: Array = []
@warning_ignore("shadowed_global_identifier")
var exp: int = 0
var level: int = 0

func _ready() -> void:
	_load_data()

func _load_data() -> void:
	var file := FileAccess.open("res://data/cultivation.json", FileAccess.READ)
	var data: Dictionary = JSON.parse_string(file.get_as_text())
	realms = data.get("realms", [])

func add_exp(amount: int) -> void:
	exp += amount
	exp_changed.emit(exp)
	_check_level_up()

func _check_level_up() -> void:
	while level < realms.size() - 1:
		var next_req: int = realms[level + 1].get("required_exp", 999999)
		if exp >= next_req:
			level += 1
			level_up.emit(get_level_name())
		else:
			break

func get_level_name() -> String:
	return realms[level].get("name", "???")

func get_next_threshold() -> int:
	if level >= realms.size() - 1:
		return realms[level].get("required_exp", 0)
	return realms[level + 1].get("required_exp", 0)

func get_progress() -> float:
	if level >= realms.size() - 1:
		return 1.0
	var current_req: int = realms[level].get("required_exp", 0)
	var next_req: int = realms[level + 1].get("required_exp", 1)
	var range_size := next_req - current_req
	if range_size <= 0:
		return 1.0
	return clampf(float(exp - current_req) / float(range_size), 0.0, 1.0)

func get_speed_multiplier() -> float:
	return realms[level].get("speed_mult", 1.0)

func get_alchemy_bonus() -> int:
	return realms[level].get("alchemy_bonus", 0)

func get_meditate_rate() -> int:
	return realms[level].get("meditate_rate", 10)

func get_save_data() -> Dictionary:
	return {"exp": exp, "level": level}

func load_save_data(data: Dictionary) -> void:
	exp = data.get("exp", 0)
	level = data.get("level", 0)
