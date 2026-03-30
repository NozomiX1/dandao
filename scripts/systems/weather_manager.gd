extends Node

var active_weather: String = ""
var preview_weather: String = ""

const WEATHER_TYPES := ["sunny", "rainy", "foggy", "drought"]

const SEASON_WEIGHTS := {
	"spring": {"sunny": 30, "rainy": 40, "foggy": 20, "drought": 10},
	"summer": {"sunny": 50, "rainy": 20, "foggy": 10, "drought": 20},
	"autumn": {"sunny": 40, "rainy": 20, "foggy": 30, "drought": 10},
	"winter": {"sunny": 30, "rainy": 10, "foggy": 20, "drought": 40},
}

const WEATHER_NAMES := {
	"sunny": "晴",
	"rainy": "雨",
	"foggy": "雾",
	"drought": "旱",
}

const WEATHER_DESCRIPTIONS := {
	"sunny": "万里无云",
	"rainy": "细雨绵绵 — 水系采药品质提升，药田免浇水",
	"foggy": "浓雾弥漫 — 山野出现隐藏药材",
	"drought": "天干物燥 — 山野药材减少，未浇水作物品质大降",
}

const WEATHER_COLORS := {
	"sunny": Color(1.0, 0.9, 0.3),
	"rainy": Color(0.4, 0.7, 1.0),
	"foggy": Color(0.7, 0.7, 0.8),
	"drought": Color(0.9, 0.5, 0.2),
}

func _ready() -> void:
	if active_weather == "":
		active_weather = _roll_weather()

func _roll_weather() -> String:
	var season := TimeManager.get_season()
	var weights: Dictionary = SEASON_WEIGHTS.get(season, SEASON_WEIGHTS["spring"])
	var total := 0
	for w in weights:
		total += weights[w]
	var roll := randi() % total
	var cumulative := 0
	for weather_id in WEATHER_TYPES:
		cumulative += weights[weather_id]
		if roll < cumulative:
			return weather_id
	return "sunny"

func roll_preview() -> void:
	preview_weather = _roll_weather()

func activate_preview() -> void:
	if preview_weather != "":
		active_weather = preview_weather
		preview_weather = ""

func is_rainy() -> bool:
	return active_weather == "rainy"

func is_foggy() -> bool:
	return active_weather == "foggy"

func is_drought() -> bool:
	return active_weather == "drought"

func get_weather_name() -> String:
	return WEATHER_NAMES.get(active_weather, "")

func get_preview_description() -> String:
	return WEATHER_DESCRIPTIONS.get(preview_weather, "")

func get_preview_color() -> Color:
	return WEATHER_COLORS.get(preview_weather, Color.WHITE)

func get_active_color() -> Color:
	return WEATHER_COLORS.get(active_weather, Color.WHITE)

func get_save_data() -> Dictionary:
	return {
		"active_weather": active_weather,
		"preview_weather": preview_weather,
	}

func load_save_data(data: Dictionary) -> void:
	active_weather = data.get("active_weather", "")
	preview_weather = data.get("preview_weather", "")
