extends CanvasLayer

@onready var panel: PanelContainer = $Panel
@onready var status_label: RichTextLabel = $Panel/VBoxContainer/StatusLabel

func _ready() -> void:
	panel.visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		_toggle_pause()

func _toggle_pause() -> void:
	var is_paused := not get_tree().paused
	get_tree().paused = is_paused
	panel.visible = is_paused
	TimeManager.paused = is_paused
	if is_paused:
		_refresh_status()

func _refresh_status() -> void:
	var season_name := TimeManager.get_season_name()
	var season_day := TimeManager.get_season_day()
	var days_left := 7 - season_day
	var text := ""
	text += "[color=#aaaaaa]%s·第%d天（还剩%d天）[/color]\n" % [season_name, season_day, days_left]
	text += "境界: %s   灵石: [color=#ffdd66]%d[/color]\n" % [CultivationManager.get_level_name(), Inventory.gold]
	var active := QuestManager.active_quests.size()
	if active > 0:
		text += "活跃任务: %d/%d\n" % [active, QuestManager.MAX_ACTIVE]
		var quest: Dictionary = QuestManager.active_quests[0]
		var progress := QuestManager.get_quest_progress(quest)
		text += "[color=#e6d599]> %s [%d/%d][/color]" % [quest["description"], progress, int(quest["count"])]
	status_label.text = text

func _on_continue_pressed() -> void:
	_toggle_pause()

func _on_save_pressed() -> void:
	SaveManager.save_game()

func _on_inventory_pressed() -> void:
	_toggle_pause()
	EventBus.inventory_requested.emit()

func _on_quit_pressed() -> void:
	SaveManager.save_game()
	get_tree().quit()
