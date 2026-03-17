extends Node

var recipes: Dictionary = {}
var discovered: Dictionary = {}  # recipe_id -> true

func _ready() -> void:
	_load_recipes()

func _load_recipes() -> void:
	var file := FileAccess.open("res://data/recipes.json", FileAccess.READ)
	recipes = JSON.parse_string(file.get_as_text())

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
	var final_quality := roundi(avg_quality) + element_mod + fire_modifier + realm_bonus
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

func get_save_data() -> Dictionary:
	return {"discovered": discovered.duplicate()}

func load_save_data(data: Dictionary) -> void:
	discovered = data.get("discovered", {})
