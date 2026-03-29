extends CanvasLayer

@onready var panel: PanelContainer = $Panel
@onready var quest_list: VBoxContainer = $Panel/MarginContainer/VBoxContainer/ScrollContainer/QuestList
@onready var close_btn: Button = $Panel/MarginContainer/VBoxContainer/CloseBtn

func _ready() -> void:
	panel.visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	EventBus.quest_board_requested.connect(_open)
	close_btn.pressed.connect(_close)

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
	for child in quest_list.get_children():
		child.queue_free()

	var daily_header := Label.new()
	daily_header.text = "— 今日悬赏 —"
	daily_header.add_theme_font_size_override("font_size", UIConfig.font_large)
	daily_header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	quest_list.add_child(daily_header)

	if QuestManager.daily_quests.size() == 0:
		var empty := Label.new()
		empty.text = "今日悬赏已全部接取"
		empty.add_theme_font_size_override("font_size", UIConfig.font_small)
		empty.add_theme_color_override("font_color", Color(0.6, 0.6, 0.6))
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		quest_list.add_child(empty)

	for quest in QuestManager.daily_quests:
		var row := VBoxContainer.new()
		var desc := Label.new()
		desc.text = quest["description"]
		desc.add_theme_font_size_override("font_size", UIConfig.font_normal)
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD
		row.add_child(desc)

		var info_row := HBoxContainer.new()
		var reward_label := Label.new()
		var reward: Dictionary = quest["reward"]
		reward_label.text = "奖励: %d灵石" % int(reward.get("value", 0))
		reward_label.add_theme_font_size_override("font_size", UIConfig.font_small)
		reward_label.add_theme_color_override("font_color", Color(1, 0.9, 0.4))
		reward_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_row.add_child(reward_label)

		if QuestManager.active_quests.size() < QuestManager.MAX_ACTIVE:
			var btn := Button.new()
			btn.text = "接取"
			btn.add_theme_font_size_override("font_size", UIConfig.font_small)
			var qid: String = quest["id"]
			btn.pressed.connect(func(): _accept(qid))
			info_row.add_child(btn)
		else:
			var full := Label.new()
			full.text = "(已满)"
			full.add_theme_font_size_override("font_size", UIConfig.font_small)
			full.add_theme_color_override("font_color", Color(0.6, 0.6, 0.6))
			info_row.add_child(full)

		row.add_child(info_row)
		var sep := HSeparator.new()
		row.add_child(sep)
		quest_list.add_child(row)

	if QuestManager.active_quests.size() > 0:
		var active_header := Label.new()
		active_header.text = "— 进行中 (%d/%d) —" % [QuestManager.active_quests.size(), QuestManager.MAX_ACTIVE]
		active_header.add_theme_font_size_override("font_size", UIConfig.font_large)
		active_header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		quest_list.add_child(active_header)

	for quest in QuestManager.active_quests:
		var row := HBoxContainer.new()
		var desc := Label.new()
		var progress := QuestManager.get_quest_progress(quest)
		desc.text = "%s [%d/%d]" % [quest["description"], progress, int(quest["count"])]
		desc.add_theme_font_size_override("font_size", UIConfig.font_normal)
		desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(desc)

		if QuestManager._check_completion(quest):
			var btn := Button.new()
			btn.text = "提交"
			btn.add_theme_font_size_override("font_size", UIConfig.font_small)
			var qid: String = quest["id"]
			btn.pressed.connect(func(): _submit(qid))
			row.add_child(btn)
		else:
			var abandon_btn := Button.new()
			abandon_btn.text = "放弃"
			abandon_btn.add_theme_font_size_override("font_size", UIConfig.font_small)
			abandon_btn.add_theme_color_override("font_color", Color(0.8, 0.4, 0.4))
			var qid: String = quest["id"]
			abandon_btn.pressed.connect(func(): _abandon(qid))
			row.add_child(abandon_btn)

		quest_list.add_child(row)

func _accept(quest_id: String) -> void:
	QuestManager.accept_quest(quest_id)
	_refresh()

func _abandon(quest_id: String) -> void:
	QuestManager.abandon_quest(quest_id)
	_refresh()

func _submit(quest_id: String) -> void:
	var reward := QuestManager.submit_quest(quest_id)
	if not reward.is_empty():
		var player := get_tree().get_first_node_in_group("player")
		if player:
			var rtype: String = str(reward.get("type", ""))
			var rvalue = reward.get("value", 0)
			match rtype:
				"spirit_stones":
					EventBus.show_floating_text.emit("+%d灵石" % int(rvalue), player.position - Vector2(0, 16), Color(0.5, 1, 0.5))
				_:
					EventBus.show_floating_text.emit("任务完成！", player.position - Vector2(0, 16), Color(1, 0.9, 0.3))
	_refresh()

func _unhandled_input(event: InputEvent) -> void:
	if not panel.visible:
		return
	if event.is_action_pressed("pause"):
		_close()
		get_viewport().set_input_as_handled()
