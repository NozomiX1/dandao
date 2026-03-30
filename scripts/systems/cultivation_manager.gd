extends Node

signal level_up(level_name: String)
signal exp_changed(amount: int)

var realms: Array = []
@warning_ignore("shadowed_global_identifier")
var exp: int = 0
var level: int = 0
var breakthrough_ready: bool = false

const HEART_DEMON := {
	"xinmo_huanying": {
		"name": "心魔幻影",
		"element": "none",
		"hp": 100,
		"atk": 14,
		"def": 6,
		"drops": [],
		"exp": 0,
		"stones_min": 0,
		"stones_max": 0,
	}
}

func _ready() -> void:
	_load_data()

func _load_data() -> void:
	var file := FileAccess.open("res://data/cultivation.json", FileAccess.READ)
	var data: Dictionary = JSON.parse_string(file.get_as_text())
	realms = data.get("realms", [])

func add_exp(amount: int) -> void:
	exp += amount
	exp_changed.emit(exp)
	_check_breakthrough_ready()

func _check_breakthrough_ready() -> void:
	if breakthrough_ready:
		return
	if level >= realms.size() - 1:
		return
	var next_req: int = realms[level + 1].get("required_exp", 999999)
	if exp >= next_req:
		breakthrough_ready = true

func get_trial_type() -> String:
	if level >= realms.size() - 1:
		return "none"
	return realms[level + 1].get("trial_type", "none")

func get_trial_config() -> Dictionary:
	if level >= realms.size() - 1:
		return {}
	return realms[level + 1].get("trial_config", {})

func get_next_realm_name() -> String:
	if level >= realms.size() - 1:
		return ""
	return realms[level + 1].get("name", "")

func on_trial_success() -> void:
	level += 1
	breakthrough_ready = false
	var config: Dictionary = realms[level].get("trial_config", {})
	var plots_reward: int = config.get("plots_reward", 0)
	if plots_reward > 0:
		FarmManager.expand_plots(plots_reward)
	level_up.emit(get_level_name())

func on_trial_failure() -> void:
	var current_req: int = realms[level].get("required_exp", 0)
	var next_req: int = realms[level + 1].get("required_exp", 0)
	var penalty := int((next_req - current_req) * 0.2)
	exp = maxi(exp - penalty, current_req)
	breakthrough_ready = false
	exp_changed.emit(exp)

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
	return {"exp": exp, "level": level, "breakthrough_ready": breakthrough_ready}

func load_save_data(data: Dictionary) -> void:
	exp = data.get("exp", 0)
	level = data.get("level", 0)
	breakthrough_ready = data.get("breakthrough_ready", false)
