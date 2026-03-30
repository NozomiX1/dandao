extends Node

signal scene_changed(scene_name: String)

var current_scene_path: String = ""
var pending_spawn_id: String = ""
var _transition_layer: CanvasLayer
var _transition_rect: ColorRect
var _is_transitioning: bool = false

func _ready() -> void:
	_setup_transition_overlay()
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
		RandomEventManager.load_save_data(data.get("random_events", {}))
		ShopManager.load_save_data(data.get("shop", {}))
		WeatherManager.load_save_data(data.get("weather", {}))
		CodexManager.load_save_data(data.get("codex", {}))
		AffinityManager.load_save_data(data.get("affinity", {}))
		var saved_scene: String = data.get("scene", "")
		if saved_scene != "" and saved_scene != "res://scenes/maps/homestead.tscn":
			call_deferred("change_scene", saved_scene, "")
		else:
			current_scene_path = "res://scenes/maps/homestead.tscn"
	else:
		current_scene_path = "res://scenes/maps/homestead.tscn"

func _setup_transition_overlay() -> void:
	_transition_layer = CanvasLayer.new()
	_transition_layer.layer = 100
	_transition_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_transition_layer)
	_transition_rect = ColorRect.new()
	_transition_rect.color = Color.BLACK
	_transition_rect.anchors_preset = Control.PRESET_FULL_RECT
	var vw: int = ProjectSettings.get_setting("display/window/size/viewport_width")
	var vh: int = ProjectSettings.get_setting("display/window/size/viewport_height")
	_transition_rect.size = Vector2(vw, vh)
	_transition_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_transition_rect.modulate.a = 0.0
	_transition_layer.add_child(_transition_rect)

func change_scene(path: String, spawn_id: String = "") -> void:
	if _is_transitioning:
		return
	_is_transitioning = true
	pending_spawn_id = spawn_id
	current_scene_path = path
	var tween := create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(_transition_rect, "modulate:a", 1.0, 0.15)
	tween.tween_callback(func():
		get_tree().change_scene_to_file(path)
		scene_changed.emit(path)
	)
	tween.tween_interval(0.1)
	tween.tween_property(_transition_rect, "modulate:a", 0.0, 0.2)
	tween.tween_callback(func(): _is_transitioning = false)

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
