extends Node

signal inventory_changed
signal gold_changed(amount: int)

var items: Dictionary = {}  # item_id -> count
var gold: int = 100  # 灵石, start with 100

func add_item(item_id: String, count: int = 1) -> void:
	items[item_id] = items.get(item_id, 0) + count
	inventory_changed.emit()

func remove_item(item_id: String, count: int = 1) -> bool:
	if items.get(item_id, 0) < count:
		return false
	items[item_id] -= count
	if items[item_id] <= 0:
		items.erase(item_id)
	inventory_changed.emit()
	return true

func get_count(item_id: String) -> int:
	return items.get(item_id, 0)

func has_item(item_id: String, count: int = 1) -> bool:
	return get_count(item_id) >= count

func add_herb(herb_id: String, quality: int, count: int = 1) -> void:
	var key := herb_id + ":" + str(quality)
	add_item(key, count)

func add_elixir(recipe_id: String, quality: int, count: int = 1) -> void:
	var key := "elixir:" + recipe_id + ":" + str(quality)
	add_item(key, count)

func add_gold(amount: int) -> void:
	gold += amount
	gold_changed.emit(gold)

func spend_gold(amount: int) -> bool:
	if gold < amount:
		return false
	gold -= amount
	gold_changed.emit(gold)
	return true

func get_all_items() -> Dictionary:
	return items.duplicate()

func get_save_data() -> Dictionary:
	return {"items": items.duplicate(), "gold": gold}

func load_save_data(data: Dictionary) -> void:
	items = data.get("items", {})
	gold = data.get("gold", 100)
