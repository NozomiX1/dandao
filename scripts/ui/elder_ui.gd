extends CanvasLayer

@onready var panel: PanelContainer = $Panel
@onready var dialog_label: RichTextLabel = $Panel/MarginContainer/VBoxContainer/DialogLabel
@onready var quest_label: Label = $Panel/MarginContainer/VBoxContainer/QuestLabel
@onready var progress_label: Label = $Panel/MarginContainer/VBoxContainer/ProgressLabel
@onready var action_btn: Button = $Panel/MarginContainer/VBoxContainer/ActionBtn
@onready var close_btn: Button = $Panel/MarginContainer/VBoxContainer/CloseBtn

func _ready() -> void:
	panel.visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	EventBus.elder_requested.connect(_open)
	close_btn.pressed.connect(_close)
	action_btn.pressed.connect(_on_action)

func _open() -> void:
	TimeManager.paused = true
	get_tree().paused = true
	panel.visible = true
	_refresh()

func _close() -> void:
	panel.visible = false
	get_tree().paused = false
	TimeManager.paused = false

func _refresh() -> void:
	var quest := QuestManager.get_current_main_quest()
	if quest.is_empty():
		dialog_label.text = "你已完成所有考验。好好修炼吧。"
		quest_label.text = ""
		progress_label.text = ""
		action_btn.visible = false
		return

	if QuestManager.is_main_quest_complete():
		dialog_label.text = quest.get("dialog_after", "")
		quest_label.text = quest.get("description", "")
		var reward: Dictionary = quest.get("reward", {})
		progress_label.text = "奖励: %s" % _reward_display(reward)
		action_btn.text = "领取奖励"
		action_btn.visible = true
	else:
		dialog_label.text = quest.get("dialog_before", "")
		quest_label.text = "任务: %s" % quest.get("description", "")
		var progress := QuestManager.get_quest_progress(quest)
		var count: int = int(quest.get("count", 1))
		progress_label.text = "进度: %d/%d" % [progress, count]
		action_btn.visible = false

func _reward_display(reward: Dictionary) -> String:
	var rtype: String = str(reward.get("type", ""))
	var rvalue = reward.get("value", 0)
	match rtype:
		"spirit_stones": return "%d灵石" % int(rvalue)
		"recipe_unlock":
			var recipe := AlchemyManager.get_recipe(str(rvalue))
			return "丹方: %s" % recipe.get("name", str(rvalue))
		"farm_expand": return "药田扩展+%d格" % int(rvalue)
		_: return str(rvalue)

func _on_action() -> void:
	var reward := QuestManager.submit_main_quest()
	if not reward.is_empty():
		var player := get_tree().get_first_node_in_group("player")
		if player:
			var rtype: String = str(reward.get("type", ""))
			var rvalue = reward.get("value", 0)
			match rtype:
				"spirit_stones":
					EventBus.show_floating_text.emit("+%d灵石" % int(rvalue), player.position - Vector2(0, 16), Color(0.5, 1, 0.5))
				"recipe_unlock":
					EventBus.show_floating_text.emit("获得新丹方！", player.position - Vector2(0, 16), Color(1, 0.9, 0.3))
				"farm_expand":
					EventBus.show_floating_text.emit("药田扩展！", player.position - Vector2(0, 16), Color(0.4, 0.9, 0.4))
	_refresh()

func _unhandled_input(event: InputEvent) -> void:
	if not panel.visible:
		return
	if event.is_action_pressed("pause"):
		_close()
		get_viewport().set_input_as_handled()
