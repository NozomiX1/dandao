extends Node

signal inventory_changed

var items: Dictionary = {}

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

func get_save_data() -> Dictionary:
	return items.duplicate()

func load_save_data(data: Dictionary) -> void:
	items = data
