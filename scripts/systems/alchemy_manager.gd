extends Node

var recipes: Dictionary = {}
var discovered: Dictionary = {}
var unlocked_recipes: Array = []
var proficiency: Dictionary = {}
var proficiency_levels: Array = []
var furnace_data: Dictionary = {}
var current_furnace: String = "stone"
const FURNACE_ORDER := ["stone", "copper", "silver", "gold"]
const MUTANT_CHANCE := 0.02

const DEFAULT_UNLOCKED := ["peiyuan", "cuihuo", "shengxi", "runze", "gutu"]

func _ready() -> void:
	_load_recipes()
	_load_alchemy_data()
	_load_furnace_data()

func _load_recipes() -> void:
	var file := FileAccess.open("res://data/recipes.json", FileAccess.READ)
	recipes = JSON.parse_string(file.get_as_text())

func _load_alchemy_data() -> void:
	var file := FileAccess.open("res://data/alchemy.json", FileAccess.READ)
	var data: Dictionary = JSON.parse_string(file.get_as_text())
	proficiency_levels = data.get("proficiency_levels", [])

func _load_furnace_data() -> void:
	var file := FileAccess.open("res://data/furnaces.json", FileAccess.READ)
	furnace_data = JSON.parse_string(file.get_as_text())

func get_furnace_bonus() -> int:
	return int(furnace_data[current_furnace].get("quality_bonus", 0))

func get_green_size() -> float:
	return float(furnace_data[current_furnace].get("green_size", 0.15))

func get_furnace_name() -> String:
	return furnace_data[current_furnace].get("name", "石炉")

func can_buy_furnace(furnace_id: String) -> bool:
	if furnace_id == current_furnace:
		return false
	if furnace_id not in furnace_data:
		return false
	var req_realm: int = int(furnace_data[furnace_id].get("required_realm", 0))
	if CultivationManager.level < req_realm:
		return false
	var current_idx: int = FURNACE_ORDER.find(current_furnace)
	var target_idx: int = FURNACE_ORDER.find(furnace_id)
	return target_idx > current_idx

func buy_furnace(furnace_id: String) -> bool:
	if not can_buy_furnace(furnace_id):
		return false
	var cost: int = int(furnace_data[furnace_id].get("cost", 0))
	if not Inventory.spend_gold(cost):
		return false
	current_furnace = furnace_id
	return true

func roll_mutation() -> String:
	if randf() >= MUTANT_CHANCE:
		return "none"
	if randf() < 0.5:
		return "quality"
	return "special"

func get_mutant_effect(recipe_id: String) -> Dictionary:
	var recipe: Dictionary = recipes.get(recipe_id, {})
	return recipe.get("mutant_effect", recipe.get("effect", {}))

func find_recipe(herb_a: String, herb_b: String) -> String:
	for recipe_id in recipes:
		var mats: Array = recipes[recipe_id]["materials"]
		if (mats[0] == herb_a and mats[1] == herb_b) or (mats[0] == herb_b and mats[1] == herb_a):
			return recipe_id
	return ""

func get_element_modifier(recipe_id: String) -> int:
	var relation: String = recipes[recipe_id].get("element_relation", "")
	match relation:
		"synergy": return 1
		"clash": return -1
		_: return 0

func calculate_quality(recipe_id: String, quality_a: int, quality_b: int, fire_modifier: int) -> int:
	var avg_quality: float = (quality_a + quality_b) / 2.0
	var element_mod := get_element_modifier(recipe_id)
	var realm_bonus := CultivationManager.get_alchemy_bonus()
	var prof_bonus := get_proficiency_bonus(recipe_id)
	var furnace_bonus := get_furnace_bonus()
	var final_quality := roundi(avg_quality) + element_mod + fire_modifier + realm_bonus + prof_bonus + furnace_bonus
	return clampi(final_quality, 0, 3)

func discover(recipe_id: String) -> bool:
	if discovered.has(recipe_id):
		return false
	discovered[recipe_id] = true
	return true

func is_discovered(recipe_id: String) -> bool:
	return discovered.has(recipe_id)

func get_recipe(recipe_id: String) -> Dictionary:
	return recipes.get(recipe_id, {})

func get_fire_targets(recipe_id: String) -> Array:
	return recipes[recipe_id].get("fire_targets", [0.5, 0.5])

func is_recipe_unlocked(recipe_id: String) -> bool:
	return recipe_id in unlocked_recipes

func unlock_recipe(recipe_id: String) -> void:
	if recipe_id not in unlocked_recipes:
		unlocked_recipes.append(recipe_id)
		EventBus.recipe_unlocked.emit(recipe_id)

func add_proficiency(recipe_id: String) -> int:
	proficiency[recipe_id] = proficiency.get(recipe_id, 0) + 1
	var old_level := _get_level_for_count(proficiency[recipe_id] - 1)
	var new_level := _get_level_for_count(proficiency[recipe_id])
	if new_level > old_level:
		return new_level
	return -1

func get_proficiency_count(recipe_id: String) -> int:
	return proficiency.get(recipe_id, 0)

func get_proficiency_level(recipe_id: String) -> int:
	return _get_level_for_count(get_proficiency_count(recipe_id))

func get_proficiency_bonus(recipe_id: String) -> int:
	var level := get_proficiency_level(recipe_id)
	if level < proficiency_levels.size():
		return int(proficiency_levels[level].get("bonus", 0))
	return 0

func get_proficiency_name(recipe_id: String) -> String:
	var level := get_proficiency_level(recipe_id)
	if level < proficiency_levels.size():
		return proficiency_levels[level].get("name", "")
	return ""

func get_next_proficiency_threshold(recipe_id: String) -> int:
	var level := get_proficiency_level(recipe_id)
	if level + 1 < proficiency_levels.size():
		return int(proficiency_levels[level + 1].get("required", 999))
	return int(proficiency_levels[level].get("required", 0))

func _get_level_for_count(count: int) -> int:
	var level := 0
	for i in range(proficiency_levels.size()):
		if count >= int(proficiency_levels[i].get("required", 0)):
			level = i
	return level

func check_material_unlocks(material_id: String) -> Array:
	var newly_unlocked: Array = []
	for recipe_id in recipes:
		if recipe_id in unlocked_recipes:
			continue
		var mats: Array = recipes[recipe_id].get("materials", [])
		if material_id in mats:
			unlock_recipe(recipe_id)
			newly_unlocked.append(recipe_id)
	return newly_unlocked

func get_save_data() -> Dictionary:
	return {
		"discovered": discovered.duplicate(),
		"unlocked_recipes": unlocked_recipes.duplicate(),
		"proficiency": proficiency.duplicate(),
		"current_furnace": current_furnace,
	}

func load_save_data(data: Dictionary) -> void:
	discovered = data.get("discovered", {})
	unlocked_recipes = data.get("unlocked_recipes", [])
	if unlocked_recipes.is_empty():
		unlocked_recipes = DEFAULT_UNLOCKED.duplicate()
	proficiency = data.get("proficiency", {})
	current_furnace = data.get("current_furnace", "stone")
