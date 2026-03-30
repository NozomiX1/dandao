extends Node

const SAVE_PATH: String = "user://save.json"

func save_game() -> void:
	var data := {
		"time": TimeManager.get_save_data(),
		"scene": GameManager.current_scene_path,
		"player": _get_player_data(),
		"inventory": Inventory.get_save_data(),
		"farm": FarmManager.get_save_data(),
		"hotbar": Hotbar.get_save_data(),
		"alchemy": AlchemyManager.get_save_data(),
		"cultivation": CultivationManager.get_save_data(),
		"wilderness": WildernessManager.get_save_data(),
		"quests": QuestManager.get_save_data(),
		"random_events": RandomEventManager.get_save_data(),
		"shop": ShopManager.get_save_data(),
		"weather": WeatherManager.get_save_data(),
		"codex": CodexManager.get_save_data(),
		"affinity": AffinityManager.get_save_data(),
	}
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify(data, "\t"))
	EventBus.game_saved.emit()

func load_game() -> Dictionary:
	if not FileAccess.file_exists(SAVE_PATH):
		return {}
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	var json := JSON.new()
	json.parse(file.get_as_text())
	return json.data

func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)

func _get_player_data() -> Dictionary:
	var player := get_tree().get_first_node_in_group("player")
	if player:
		return {"x": player.position.x, "y": player.position.y}
	return {}
