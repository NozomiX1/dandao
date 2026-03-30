extends Node

var discovered_herbs: Dictionary = {}
var discovered_recipes: Dictionary = {}
var discovered_beasts: Dictionary = {}

var _herbs_data: Dictionary = {}
var _recipes_data: Dictionary = {}
var _beasts_data: Dictionary = {}

const ELEMENT_NAMES := {"wood": "木", "fire": "火", "water": "水", "earth": "土", "metal": "金"}

func _ready() -> void:
	_load_data()
	EventBus.herb_collected.connect(_on_herb_collected)
	EventBus.battle_ended.connect(_on_battle_ended)

func _load_data() -> void:
	var herbs_file := FileAccess.open("res://data/herbs.json", FileAccess.READ)
	_herbs_data = JSON.parse_string(herbs_file.get_as_text())
	var recipes_file := FileAccess.open("res://data/recipes.json", FileAccess.READ)
	_recipes_data = JSON.parse_string(recipes_file.get_as_text())
	var beasts_file := FileAccess.open("res://data/beasts.json", FileAccess.READ)
	_beasts_data = JSON.parse_string(beasts_file.get_as_text())

func _on_herb_collected(herb_id: String, _quality: String) -> void:
	if not discovered_herbs.has(herb_id):
		discovered_herbs[herb_id] = {"count": 0}
	discovered_herbs[herb_id]["count"] += 1

func record_brew(recipe_id: String) -> void:
	if not discovered_recipes.has(recipe_id):
		discovered_recipes[recipe_id] = {"count": 0}
	discovered_recipes[recipe_id]["count"] += 1

func _on_battle_ended(victory: bool) -> void:
	if not victory:
		return
	var beast_id: String = BattleManager.enemy_id
	if beast_id == "":
		return
	if not discovered_beasts.has(beast_id):
		discovered_beasts[beast_id] = {"count": 0}
	discovered_beasts[beast_id]["count"] += 1

func get_completion() -> Dictionary:
	var total: int = _herbs_data.size() + _recipes_data.size() + _beasts_data.size()
	var discovered: int = discovered_herbs.size() + discovered_recipes.size() + discovered_beasts.size()
	return {"discovered": discovered, "total": total}

func get_all_herb_ids() -> Array:
	return _herbs_data.keys()

func get_all_recipe_ids() -> Array:
	return _recipes_data.keys()

func get_all_beast_ids() -> Array:
	return _beasts_data.keys()

func get_herb_data(herb_id: String) -> Dictionary:
	return _herbs_data.get(herb_id, {})

func get_recipe_data(recipe_id: String) -> Dictionary:
	return _recipes_data.get(recipe_id, {})

func get_beast_data(beast_id: String) -> Dictionary:
	return _beasts_data.get(beast_id, {})

func get_effect_text(effect: Dictionary) -> String:
	var etype: String = effect.get("type", "")
	match etype:
		"cultivation":
			return "修为 +%d" % effect.get("base_exp", 0)
		"heal":
			return "恢复 %d 生命" % effect.get("amount", 0)
		"def_buff":
			return "防御 +%d（%d回合）" % [effect.get("amount", 0), effect.get("turns", 0)]
		"atk_buff":
			var elem: String = ELEMENT_NAMES.get(effect.get("element", ""), "")
			return "攻击 +%d%s（%d回合）" % [effect.get("amount", 0), elem, effect.get("turns", 0)]
		"atk_element_buff":
			var elem: String = ELEMENT_NAMES.get(effect.get("element", ""), "")
			return "%s属性附魔（%d回合）" % [elem, effect.get("turns", 0)]
		_:
			return ""

func get_season_text(seasons: Array) -> String:
	var names := {"spring": "春", "summer": "夏", "autumn": "秋", "winter": "冬"}
	var result: Array = []
	for s in seasons:
		var name: String = names.get(s, "")
		if name != "":
			result.append(name)
	return "、".join(PackedStringArray(result))

func get_save_data() -> Dictionary:
	return {
		"herbs": discovered_herbs.duplicate(true),
		"recipes": discovered_recipes.duplicate(true),
		"beasts": discovered_beasts.duplicate(true),
	}

func load_save_data(data: Dictionary) -> void:
	discovered_herbs = data.get("herbs", {})
	discovered_recipes = data.get("recipes", {})
	discovered_beasts = data.get("beasts", {})
