extends Node

signal scene_changed(scene_name: String)

var current_scene_path: String = ""
var pending_spawn_id: String = ""

func _ready() -> void:
	if SaveManager.has_save():
		var data := SaveManager.load_game()
		TimeManager.load_save_data(data.get("time", {}))
		Inventory.load_save_data(data.get("inventory", {}))
		FarmManager.load_save_data(data.get("farm", {}))
		Hotbar.load_save_data(data.get("hotbar", {}))
		AlchemyManager.load_save_data(data.get("alchemy", {}))
		CultivationManager.load_save_data(data.get("cultivation", {}))
		WildernessManager.load_save_data(data.get("wilderness", {}))
		QuestManager.load_save_data(data.get("quests", {}))
		var saved_scene: String = data.get("scene", "")
		if saved_scene != "" and saved_scene != "res://scenes/maps/homestead.tscn":
			call_deferred("change_scene", saved_scene, "")
		else:
			current_scene_path = "res://scenes/maps/homestead.tscn"
	else:
		current_scene_path = "res://scenes/maps/homestead.tscn"

func change_scene(path: String, spawn_id: String = "") -> void:
	pending_spawn_id = spawn_id
	current_scene_path = path
	get_tree().change_scene_to_file(path)
	scene_changed.emit(path)

func place_player_at_spawn() -> void:
	if pending_spawn_id == "":
		return
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		return
	var spawns := get_tree().get_first_node_in_group("spawns")
	if spawns == null:
		return
	var spawn := spawns.get_node_or_null(pending_spawn_id)
	if spawn:
		player.position = spawn.global_position
	pending_spawn_id = ""
