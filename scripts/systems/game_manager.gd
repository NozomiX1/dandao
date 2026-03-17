extends Node

signal scene_changed(scene_name: String)

var current_scene_path: String = ""

func _ready() -> void:
	if SaveManager.has_save():
		var data := SaveManager.load_game()
		TimeManager.load_save_data(data.get("time", {}))
		Inventory.load_save_data(data.get("inventory", {}))
		FarmManager.load_save_data(data.get("farm", {}))
		Hotbar.load_save_data(data.get("hotbar", {}))
		AlchemyManager.load_save_data(data.get("alchemy", {}))
		CultivationManager.load_save_data(data.get("cultivation", {}))

func change_scene(path: String) -> void:
	current_scene_path = path
	get_tree().change_scene_to_file(path)
	scene_changed.emit(path)
