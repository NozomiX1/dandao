extends CanvasLayer

@onready var panel: PanelContainer = $Panel
@onready var dialog_label: RichTextLabel = $Panel/MarginContainer/VBoxContainer/DialogLabel
@onready var quest_label: Label = $Panel/MarginContainer/VBoxContainer/QuestLabel
@onready var progress_label: Label = $Panel/MarginContainer/VBoxContainer/ProgressLabel
@onready var action_btn: Button = $Panel/MarginContainer/VBoxContainer/ActionBtn
@onready var close_btn: Button = $Panel/MarginContainer/VBoxContainer/CloseBtn

const NPC_ID := "elder"
var _gift_item_id: String = ""

func _ready() -> void:
	panel.visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	EventBus.elder_requested.connect(_open)
	close_btn.pressed.connect(_close)
	action_btn.pressed.connect(_on_action)

func _open() -> void:
	TimeManager.paused = true
	get_tree().paused = true
	_gift_item_id = ""
	panel.visible = true
	_refresh()

func _close() -> void:
	panel.visible = false
	get_tree().paused = false
	TimeManager.paused = false

func _refresh() -> void:
	var aff_val: int = AffinityManager.get_affinity(NPC_ID)
	var tier_name: String = AffinityManager.get_tier_name(NPC_ID)
	var aff_text := "[color=#aaaaaa]好感: %d (%s)[/color]\n\n" % [aff_val, tier_name]

	var quest := QuestManager.get_current_main_quest()
	if quest.is_empty():
		dialog_label.text = aff_text + "你已完成所有考验。好好修炼吧。"
		quest_label.text = ""
		progress_label.text = ""
		_show_secondary_action()
		return

	if QuestManager.is_main_quest_complete():
		dialog_label.text = aff_text + quest.get("dialog_after", "")
		quest_label.text = quest.get("description", "")
		var reward: Dictionary = quest.get("reward", {})
		progress_label.text = "奖励: %s" % _reward_display(reward)
		action_btn.text = "领取奖励"
		action_btn.visible = true
	else:
		dialog_label.text = aff_text + quest.get("dialog_before", "")
		quest_label.text = "任务: %s" % quest.get("description", "")
		var progress := QuestManager.get_quest_progress(quest)
		var count: int = int(quest.get("count", 1))
		progress_label.text = "进度: %d/%d" % [progress, count]
		_show_secondary_action()

func _show_secondary_action() -> void:
	if AffinityManager.get_tier(NPC_ID) >= 2 and not AffinityManager.teaching_given_today:
		action_btn.text = "请求指点（免费修为）"
		action_btn.visible = true
	elif AffinityManager.can_gift(NPC_ID):
		action_btn.text = "赠送"
		action_btn.visible = true
	else:
		action_btn.visible = false
		if AffinityManager.get_tier(NPC_ID) >= 2 and AffinityManager.teaching_given_today:
			progress_label.text = "今日已受指点"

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
	if action_btn.text == "赠送":
		_show_gift_panel()
		return
	if action_btn.text == "确认赠送":
		_do_gift()
		return
	if action_btn.text == "返回":
		_refresh()
		return
	if action_btn.text.begins_with("请求指点"):
		var rate := CultivationManager.get_meditate_rate()
		CultivationManager.add_exp(rate)
		AffinityManager.teaching_given_today = true
		var player := get_tree().get_first_node_in_group("player")
		if player:
			EventBus.show_floating_text.emit("+%d修为（指点）" % rate, player.position - Vector2(0, 16), Color(0.6, 0.8, 1.0))
		_refresh()
		return
	# Main quest reward
	var reward := QuestManager.submit_main_quest()
	if not reward.is_empty():
		AffinityManager.add_affinity(NPC_ID, 5)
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

func _show_gift_panel() -> void:
	var best_id := ""
	var best_val := 0
	for item_id in Inventory.get_all_items():
		if not (":" in item_id) or item_id.begins_with("seed_"):
			continue
		var val := AffinityManager.get_gift_value(item_id)
		if val > best_val:
			best_val = val
			best_id = item_id
	if best_id == "":
		dialog_label.text = "没有可赠送的物品"
		quest_label.text = ""
		progress_label.text = ""
		action_btn.text = "返回"
		action_btn.visible = true
		return
	_gift_item_id = best_id
	var display := ItemDB.get_item_display_name(best_id)
	dialog_label.text = "赠送：%s\n好感 +%d" % [display, best_val]
	quest_label.text = ""
	progress_label.text = ""
	action_btn.text = "确认赠送"
	action_btn.visible = true

func _do_gift() -> void:
	if _gift_item_id == "":
		_refresh()
		return
	var gained := AffinityManager.give_gift(NPC_ID, _gift_item_id)
	_gift_item_id = ""
	if gained > 0:
		var player := get_tree().get_first_node_in_group("player")
		if player:
			EventBus.show_floating_text.emit("好感 +%d" % gained, player.position - Vector2(0, 16), Color(1.0, 0.7, 0.8))
	_refresh()

func _unhandled_input(event: InputEvent) -> void:
	if not panel.visible:
		return
	if event.is_action_pressed("pause"):
		_close()
		get_viewport().set_input_as_handled()
