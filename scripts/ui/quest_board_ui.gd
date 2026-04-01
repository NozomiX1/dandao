extends CanvasLayer

@onready var panel: PanelContainer = $Panel
@onready var quest_list: VBoxContainer = $Panel/MarginContainer/VBoxContainer/ScrollContainer/QuestList
@onready var close_btn: Button = $Panel/MarginContainer/VBoxContainer/CloseBtn

const NPC_ID := "quest_board"
var _showing_gifts: bool = false

func _ready() -> void:
	panel.visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	EventBus.quest_board_requested.connect(_open)
	close_btn.pressed.connect(_close)

func _open() -> void:
	TimeManager.paused = true
	get_tree().paused = true
	_showing_gifts = false
	panel.visible = true
	_refresh()

func _close() -> void:
	panel.visible = false
	get_tree().paused = false
	TimeManager.paused = false

func _refresh() -> void:
	for child in quest_list.get_children():
		child.queue_free()

	var affinity_row := HBoxContainer.new()
	var aff_label := Label.new()
	var aff_val: int = AffinityManager.get_affinity(NPC_ID)
	var tier_name: String = AffinityManager.get_tier_name(NPC_ID)
	aff_label.text = "好感: %d (%s)" % [aff_val, tier_name]
	aff_label.add_theme_font_size_override("font_size", UIConfig.font_small)
	aff_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	affinity_row.add_child(aff_label)
	var gift_btn := Button.new()
	gift_btn.add_theme_font_size_override("font_size", UIConfig.font_small)
	if AffinityManager.can_gift(NPC_ID):
		gift_btn.text = "赠送"
		gift_btn.pressed.connect(_show_gift_list)
	else:
		gift_btn.text = "今日已赠送"
		gift_btn.disabled = true
	affinity_row.add_child(gift_btn)
	quest_list.add_child(affinity_row)
	quest_list.add_child(HSeparator.new())

	if _showing_gifts:
		_render_gift_list()
		return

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
		var reward_val: int = int(reward.get("value", 0))
		var is_bonus: bool = quest.get("bonus", false)
		if is_bonus:
			reward_label.text = "奖励: %d灵石 (特别悬赏)" % reward_val
			reward_label.add_theme_color_override("font_color", Color(1, 0.7, 0.3))
		else:
			reward_label.text = "奖励: %d灵石" % reward_val
			reward_label.add_theme_color_override("font_color", Color(1, 0.9, 0.4))
		reward_label.add_theme_font_size_override("font_size", UIConfig.font_small)
		reward_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_row.add_child(reward_label)

		if quest.has("days_remaining"):
			var days: int = int(quest["days_remaining"])
			var deadline_label := Label.new()
			deadline_label.text = "剩余%d天" % days
			deadline_label.add_theme_font_size_override("font_size", UIConfig.font_small)
			if days <= 1:
				deadline_label.add_theme_color_override("font_color", Color(1, 0.3, 0.3))
			else:
				deadline_label.add_theme_color_override("font_color", Color(0.7, 0.7, 0.7))
			info_row.add_child(deadline_label)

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

	if QuestManager.npc_quests.size() > 0:
		var npc_header := Label.new()
		npc_header.text = "— NPC 专属委托 —"
		npc_header.add_theme_font_size_override("font_size", UIConfig.font_large)
		npc_header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		quest_list.add_child(npc_header)

	for quest in QuestManager.npc_quests:
		var row := VBoxContainer.new()
		var desc := Label.new()
		desc.text = quest["description"]
		desc.add_theme_font_size_override("font_size", UIConfig.font_normal)
		desc.add_theme_color_override("font_color", Color(0.4, 0.7, 1.0))
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD
		row.add_child(desc)

		var info_row := HBoxContainer.new()
		var reward_label := Label.new()
		var reward: Dictionary = quest["reward"]
		var reward_val: int = int(reward.get("value", 0))
		var bonus_text := ""
		if quest.has("bonus_reward"):
			var btype: String = str(quest["bonus_reward"].get("type", ""))
			match btype:
				"recipe_fragment":
					bonus_text = " + 丹方碎片"
				"rare_seed":
					bonus_text = " + 稀有种子"
				"cultivation_exp":
					bonus_text = " + 修为经验"
		reward_label.text = "奖励: %d灵石%s" % [reward_val, bonus_text]
		reward_label.add_theme_color_override("font_color", Color(0.4, 0.7, 1.0))
		reward_label.add_theme_font_size_override("font_size", UIConfig.font_small)
		reward_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_row.add_child(reward_label)

		if quest.has("days_remaining"):
			var days: int = int(quest["days_remaining"])
			var deadline_label := Label.new()
			deadline_label.text = "剩余%d天" % days
			deadline_label.add_theme_font_size_override("font_size", UIConfig.font_small)
			if days <= 1:
				deadline_label.add_theme_color_override("font_color", Color(1, 0.3, 0.3))
			else:
				deadline_label.add_theme_color_override("font_color", Color(0.7, 0.7, 0.7))
			info_row.add_child(deadline_label)

		if QuestManager.active_quests.size() < QuestManager.MAX_ACTIVE:
			var btn := Button.new()
			btn.text = "接取"
			btn.add_theme_font_size_override("font_size", UIConfig.font_small)
			var qid: String = quest["id"]
			btn.pressed.connect(func(): _accept_npc(qid))
			info_row.add_child(btn)
		else:
			var full := Label.new()
			full.text = "(已满)"
			full.add_theme_font_size_override("font_size", UIConfig.font_small)
			full.add_theme_color_override("font_color", Color(0.6, 0.6, 0.6))
			info_row.add_child(full)

		row.add_child(info_row)
		row.add_child(HSeparator.new())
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
		var deadline_text := ""
		if quest.has("days_remaining"):
			var days: int = int(quest["days_remaining"])
			if days <= 1:
				deadline_text = " (剩余%d天!)" % days
			else:
				deadline_text = " (剩余%d天)" % days
		desc.text = "%s [%d/%d]%s" % [quest["description"], progress, int(quest["count"]), deadline_text]
		if quest.has("days_remaining") and int(quest["days_remaining"]) <= 1:
			desc.add_theme_color_override("font_color", Color(1, 0.3, 0.3))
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

func _accept_npc(quest_id: String) -> void:
	QuestManager.accept_quest(quest_id)
	_refresh()

func _abandon(quest_id: String) -> void:
	QuestManager.abandon_quest(quest_id)
	_refresh()

func _submit(quest_id: String) -> void:
	var quest_data := {}
	for q in QuestManager.active_quests:
		if q["id"] == quest_id:
			quest_data = q
			break
	var reward := QuestManager.submit_quest(quest_id)
	if not reward.is_empty():
		AffinityManager.add_affinity(NPC_ID, 2)
		if quest_data.has("npc_id"):
			AffinityManager.add_affinity(quest_data["npc_id"], 3)
		var player := get_tree().get_first_node_in_group("player")
		if player:
			var rtype: String = str(reward.get("type", ""))
			var rvalue = reward.get("value", 0)
			match rtype:
				"spirit_stones":
					EventBus.show_floating_text.emit("+%d灵石" % int(rvalue), player.position - Vector2(0, 16), Color(0.5, 1, 0.5))
				_:
					EventBus.show_floating_text.emit("任务完成！", player.position - Vector2(0, 16), Color(1, 0.9, 0.3))
			if quest_data.has("bonus_reward"):
				var btype: String = str(quest_data["bonus_reward"].get("type", ""))
				var bonus_text := ""
				match btype:
					"recipe_fragment":
						bonus_text = "获得丹方碎片！"
					"rare_seed":
						bonus_text = "获得稀有种子！"
					"cultivation_exp":
						bonus_text = "获得修为经验！"
				if bonus_text != "":
					EventBus.show_floating_text.emit(bonus_text, player.position - Vector2(0, 32), Color(0.4, 0.7, 1.0))
	_refresh()

func _show_gift_list() -> void:
	_showing_gifts = true
	_refresh()

func _render_gift_list() -> void:
	var back_btn := Button.new()
	back_btn.text = "← 返回悬赏榜"
	back_btn.add_theme_font_size_override("font_size", UIConfig.font_small)
	back_btn.pressed.connect(func():
		_showing_gifts = false
		_refresh()
	)
	quest_list.add_child(back_btn)

	for item_id in Inventory.get_all_items():
		if not (":" in item_id):
			continue
		if item_id.begins_with("seed_"):
			continue
		var count: int = Inventory.get_count(item_id)
		var display := ItemDB.get_item_display_name(item_id)
		var gift_val := AffinityManager.get_gift_value(item_id)

		var row := HBoxContainer.new()
		var name_label := Label.new()
		name_label.text = "%s x%d (+%d好感)" % [display, count, gift_val]
		name_label.add_theme_font_size_override("font_size", UIConfig.font_normal)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_label)
		var btn := Button.new()
		btn.text = "赠送"
		btn.add_theme_font_size_override("font_size", UIConfig.font_small)
		var iid: String = item_id
		btn.pressed.connect(func(): _gift(iid))
		row.add_child(btn)
		quest_list.add_child(row)

func _gift(item_id: String) -> void:
	var gained := AffinityManager.give_gift(NPC_ID, item_id)
	if gained > 0:
		var player := get_tree().get_first_node_in_group("player")
		if player:
			EventBus.show_floating_text.emit("好感 +%d" % gained, player.position - Vector2(0, 16), Color(1.0, 0.7, 0.8))
	_showing_gifts = false
	_refresh()

func _unhandled_input(event: InputEvent) -> void:
	if not panel.visible:
		return
	if event.is_action_pressed("pause"):
		_close()
		get_viewport().set_input_as_handled()
