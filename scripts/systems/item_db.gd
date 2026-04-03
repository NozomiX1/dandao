extends Node

var herbs: Dictionary = {}

const QUALITY_NAMES := ["凡品", "良品", "上品", "极品"]
const QUALITY_MULTIPLIERS := [0.5, 0.75, 1.0, 1.5]

const BEAST_MATERIAL_NAMES := {
	"beast_lingtu_fur": "灵兔毛",
	"beast_huoque_feather": "火雀羽",
	"beast_hangui_shell": "龟甲片",
	"beast_tulingsu_whisker": "灵鼠须",
	"beast_jinfeng_honey": "金蜂蜜",
	"beast_shimoguai_core": "灵石矿",
	"beast_youmingshe_scale": "幽蛇鳞",
	"beast_duzhangchan_gland": "蟾毒腺",
	"beast_wugong_leg": "蜈蚣足",
	"beast_fugufu_wing": "腐蝠翼",
	"beast_duxie_tail": "蝎尾针",
	"beast_dujiao_scale": "毒蛟鳞",
}

func _ready() -> void:
	_load_herbs()

func _load_herbs() -> void:
	var file := FileAccess.open("res://data/herbs.json", FileAccess.READ)
	herbs = JSON.parse_string(file.get_as_text())

func get_herb(herb_id: String) -> Dictionary:
	return herbs.get(herb_id, {})

func get_seed_id(herb_id: String) -> String:
	return "seed_" + herb_id

func get_herb_id_from_seed(seed_id: String) -> String:
	return seed_id.trim_prefix("seed_")

func is_seed(item_id: String) -> bool:
	return item_id.begins_with("seed_")

func get_quality_index(missed_days: int) -> int:
	return clampi(3 - missed_days, 0, 3)

func get_quality_name(quality: int) -> String:
	return QUALITY_NAMES[clampi(quality, 0, 3)]

func get_sale_price(herb_id: String, quality: int) -> int:
	var herb := get_herb(herb_id)
	var base: int = herb.get("base_sale", 0)
	return int(base * QUALITY_MULTIPLIERS[clampi(quality, 0, 3)])

func get_item_display_name(item_id: String) -> String:
	if is_seed(item_id):
		var herb := get_herb(get_herb_id_from_seed(item_id))
		return herb.get("name", item_id) + "种子"
	if herbs.has(item_id):
		return herbs[item_id].get("name", item_id)
	if item_id == "hoe":
		return "锄头"
	if item_id == "watering_can":
		return "浇水壶"
	if item_id == "recipe_fragment":
		return "丹方碎片"
	if BEAST_MATERIAL_NAMES.has(item_id):
		return BEAST_MATERIAL_NAMES[item_id]
	if is_elixir(item_id):
		return get_elixir_display_name(item_id)
	if ":" in item_id:
		var parts: PackedStringArray = item_id.split(":")
		var herb_id: String = parts[0]
		if herbs.has(herb_id):
			var quality := int(parts[1])
			return "%s(%s)" % [herbs[herb_id].get("name", herb_id), get_quality_name(quality)]
	return item_id

func is_elixir(item_id: String) -> bool:
	return item_id.begins_with("elixir:")

func is_beast_material(item_id: String) -> bool:
	return item_id.begins_with("beast_")

func get_elixir_display_name(item_id: String) -> String:
	var parts: PackedStringArray = item_id.split(":")
	if parts.size() < 3:
		return item_id
	var recipe_id: String = parts[1]
	var quality_str: String = parts[2]
	var recipe := AlchemyManager.get_recipe(recipe_id)
	if quality_str == "mutant":
		return "%s·异" % recipe.get("name", recipe_id)
	var quality := int(quality_str)
	return "%s(%s)" % [recipe.get("name", recipe_id), get_quality_name(quality)]

func get_elixir_sale_price(recipe_id: String, quality: int) -> int:
	var recipe := AlchemyManager.get_recipe(recipe_id)
	var base: int = recipe.get("base_sale", 0)
	var price := int(base * QUALITY_MULTIPLIERS[clampi(quality, 0, 3)])
	if RandomEventManager.is_sanxiu_visit_active(recipe_id):
		price *= 3
	return price

func get_mutant_sale_price(recipe_id: String) -> int:
	var recipe := AlchemyManager.get_recipe(recipe_id)
	var base: int = recipe.get("base_sale", 0)
	var price := base * 2
	if RandomEventManager.is_sanxiu_visit_active(recipe_id):
		price *= 3
	return price

func is_wild_only(herb_id: String) -> bool:
	var herb := get_herb(herb_id)
	return herb.get("wild_only", false)

func get_common_herb_ids() -> Array:
	var result: Array = []
	for herb_id in herbs:
		if not herbs[herb_id].get("wild_only", false):
			result.append(herb_id)
	return result

func get_rare_herb_ids() -> Array:
	var result: Array = []
	for herb_id in herbs:
		if herbs[herb_id].get("wild_only", false):
			result.append(herb_id)
	return result
