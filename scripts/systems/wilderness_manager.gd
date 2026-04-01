extends Node

signal items_refreshed
signal beasts_refreshed

var active_items: Dictionary = {}  # "x,y" -> {herb_id: String, quality: String}
var collected_today: Array = []
var active_beasts: Dictionary = {}  # "x,y" -> beast_id
var defeated_today: Array = []
var tool_data: Dictionary = {}
var current_tool: String = "iron_sickle"
const TOOL_ORDER := ["iron_sickle", "silver_sickle", "dark_sickle"]

const SPAWN_MIN: int = 4
const SPAWN_MAX: int = 6
const RARE_CHANCE: float = 0.3
const BEAST_MIN: int = 1
const BEAST_MAX: int = 3
const BEAST_WEIGHTS := {"lingtu": 0.27, "huoque": 0.17, "hangui": 0.13, "tulingsu": 0.17, "jinfeng": 0.1, "youmingshe": 0.08, "duzhangchan": 0.08}

const QUALITY_WEIGHTS := {
	"common": 0.50,
	"good": 0.30,
	"superior": 0.15,
	"supreme": 0.05,
}

func _ready() -> void:
	TimeManager.day_changed.connect(_on_day_changed)
	_load_tool_data()

func refresh(candidate_positions: Array) -> void:
	active_items.clear()
	collected_today.clear()
	var positions := candidate_positions.duplicate()
	positions.shuffle()
	var spawn_min := SPAWN_MIN
	var spawn_max := SPAWN_MAX
	var rare_chance := RARE_CHANCE
	rare_chance += get_rare_bonus()
	if WeatherManager.is_foggy():
		spawn_min += 1
		spawn_max += 2
		rare_chance = 0.5
	elif WeatherManager.is_drought():
		spawn_max = maxi(spawn_max - 1, spawn_min)
	var count := randi_range(spawn_min, spawn_max)
	var current_season := TimeManager.get_season()
	for i in range(mini(count, positions.size())):
		var pos: Vector2 = positions[i]
		var key := _pos_key(pos)
		var roll := randf()
		var herb_id: String
		var quality: String
		if roll < rare_chance:
			herb_id = _random_rare_herb(current_season)
			if herb_id == "":
				herb_id = _random_common_herb()
				quality = _random_quality()
			else:
				quality = "good"
		else:
			herb_id = _random_common_herb()
			quality = _random_quality()
		active_items[key] = {"herb_id": herb_id, "quality": quality}
	items_refreshed.emit()

func collect(pos: Vector2) -> Dictionary:
	var key := _pos_key(pos)
	if not active_items.has(key):
		return {}
	var item: Dictionary = active_items[key]
	active_items.erase(key)
	collected_today.append(key)
	var quality_index := _quality_name_to_index(item.quality)
	if WeatherManager.is_rainy():
		var rain_herb := ItemDB.get_herb(item.herb_id)
		if rain_herb.get("element", "") == "water":
			quality_index = mini(quality_index + 1, 3)
	quality_index = clampi(quality_index + get_tool_bonus(), 0, 3)
	Inventory.add_herb(item.herb_id, quality_index)
	var herb := ItemDB.get_herb(item.herb_id)
	var herb_element: String = herb.get("element", "")
	if RandomEventManager.is_lingqi_tide_active(herb_element):
		Inventory.add_herb(item.herb_id, quality_index)
	Hotbar.add_to_hotbar(item.herb_id + ":" + str(quality_index))
	EventBus.herb_collected.emit(item.herb_id, item.quality)
	return item

func refresh_beasts(candidate_positions: Array) -> void:
	active_beasts.clear()
	defeated_today.clear()
	var positions := candidate_positions.duplicate()
	positions.shuffle()
	var count := randi_range(BEAST_MIN, BEAST_MAX)
	for i in range(mini(count, positions.size())):
		var pos: Vector2 = positions[i]
		var key := _pos_key(pos)
		if active_items.has(key):
			continue
		active_beasts[key] = _random_beast()
	beasts_refreshed.emit()

func _random_beast() -> String:
	var roll := randf()
	var cumulative := 0.0
	for beast_id in BEAST_WEIGHTS:
		cumulative += BEAST_WEIGHTS[beast_id]
		if roll <= cumulative:
			return beast_id
	return "lingtu"

func defeat_beast(pos: Vector2) -> void:
	var key := _pos_key(pos)
	active_beasts.erase(key)
	defeated_today.append(key)

func has_item_at(pos: Vector2) -> bool:
	return active_items.has(_pos_key(pos))

func get_item_at(pos: Vector2) -> Dictionary:
	return active_items.get(_pos_key(pos), {})

func _random_common_herb() -> String:
	var ids := ItemDB.get_common_herb_ids()
	return ids[randi() % ids.size()]

func _random_rare_herb(season: String) -> String:
	var ids := ItemDB.get_rare_herb_ids()
	var in_season: Array = []
	for herb_id in ids:
		var herb := ItemDB.get_herb(herb_id)
		var seasons: Array = herb.get("seasons", [])
		if seasons.has(season):
			in_season.append(herb_id)
	if in_season.is_empty():
		return ""
	return in_season[randi() % in_season.size()]

func _random_quality() -> String:
	var roll := randf()
	var cumulative := 0.0
	for q in QUALITY_WEIGHTS:
		cumulative += QUALITY_WEIGHTS[q]
		if roll <= cumulative:
			return q
	return "common"

func _quality_name_to_index(quality_name: String) -> int:
	match quality_name:
		"common": return 0
		"good": return 1
		"superior": return 2
		"supreme": return 3
		_: return 0

func _pos_key(pos: Vector2) -> String:
	return "%d,%d" % [int(pos.x), int(pos.y)]

func _on_day_changed(_day: int) -> void:
	pass

func _load_tool_data() -> void:
	var file := FileAccess.open("res://data/tools.json", FileAccess.READ)
	tool_data = JSON.parse_string(file.get_as_text())

func get_tool_bonus() -> int:
	return int(tool_data[current_tool].get("quality_bonus", 0))

func get_rare_bonus() -> float:
	return float(tool_data[current_tool].get("rare_bonus", 0.0))

func get_tool_name() -> String:
	return tool_data[current_tool].get("name", "铁镰")

func can_buy_tool(tool_id: String) -> bool:
	if tool_id == current_tool:
		return false
	if tool_id not in tool_data:
		return false
	var req_realm: int = int(tool_data[tool_id].get("required_realm", 0))
	if CultivationManager.level < req_realm:
		return false
	var current_idx: int = TOOL_ORDER.find(current_tool)
	var target_idx: int = TOOL_ORDER.find(tool_id)
	return target_idx > current_idx

func buy_tool(tool_id: String) -> bool:
	if not can_buy_tool(tool_id):
		return false
	var cost: int = int(tool_data[tool_id].get("cost", 0))
	if not Inventory.spend_gold(cost):
		return false
	current_tool = tool_id
	return true

func get_save_data() -> Dictionary:
	return {
		"active_items": active_items.duplicate(true),
		"collected_today": collected_today.duplicate(),
		"active_beasts": active_beasts.duplicate(true),
		"defeated_today": defeated_today.duplicate(),
		"current_tool": current_tool,
	}

func load_save_data(data: Dictionary) -> void:
	active_items = data.get("active_items", {})
	collected_today = data.get("collected_today", [])
	active_beasts = data.get("active_beasts", {})
	defeated_today = data.get("defeated_today", [])
	current_tool = data.get("current_tool", "iron_sickle")
