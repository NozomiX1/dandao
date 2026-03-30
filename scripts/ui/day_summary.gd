extends CanvasLayer

@onready var panel: PanelContainer = $Panel
@onready var summary_label: RichTextLabel = $Panel/MarginContainer/VBoxContainer/SummaryLabel
@onready var continue_btn: Button = $Panel/MarginContainer/VBoxContainer/ContinueBtn

var _gold_start: int = 0
var _exp_start: int = 0
var _harvests: int = 0
var _brews: int = 0
var _quests_completed: int = 0

func _ready() -> void:
	panel.visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	TimeManager.day_ending.connect(_show_summary)
	TimeManager.day_changed.connect(_on_new_day)
	EventBus.action_performed.connect(_on_action)
	EventBus.quest_completed.connect(_on_quest_completed)
	continue_btn.pressed.connect(_on_continue)
	_gold_start = Inventory.gold
	_exp_start = CultivationManager.exp

func _on_new_day(_day: int) -> void:
	_gold_start = Inventory.gold
	_exp_start = CultivationManager.exp
	_harvests = 0
	_brews = 0
	_quests_completed = 0
	RandomEventManager.activate_pending()
	ShopManager.activate_preview_demands()
	WeatherManager.activate_preview()
	if not RandomEventManager.active_event.is_empty():
		var event_names := {
			"lingqi_tide": "灵气潮汐",
			"sanxiu_visit": "散修来访",
			"yaoen": "药瘟",
		}
		var event_type: String = RandomEventManager.active_event.get("type", "")
		var event_name: String = event_names.get(event_type, "")
		if event_name != "":
			var player := get_tree().get_first_node_in_group("player")
			if player:
				var color := RandomEventManager.get_active_color()
				EventBus.show_floating_text.emit("天道：%s" % event_name, player.position - Vector2(0, 24), color)
	# Weather floating text
	var weather_player := get_tree().get_first_node_in_group("player")
	if weather_player and WeatherManager.active_weather != "":
		var weather_name := WeatherManager.get_weather_name()
		var weather_color := WeatherManager.get_active_color()
		EventBus.show_floating_text.emit("天气：%s" % weather_name, weather_player.position - Vector2(0, 36), weather_color)

func _on_quest_completed(_quest_id: String) -> void:
	_quests_completed += 1

func _on_action(action: String, _tile: Vector2i) -> void:
	if action == "harvest":
		_harvests += 1
	elif action == "brew":
		_brews += 1

func _show_summary() -> void:
	get_tree().paused = true
	var gold_diff: int = Inventory.gold - _gold_start
	var planted := 0
	var mature := 0
	for pos in FarmManager.tiles:
		var tile: Dictionary = FarmManager.tiles[pos]
		if tile["state"] == FarmManager.TileState.PLANTED:
			planted += 1
		elif tile["state"] == FarmManager.TileState.MATURE:
			mature += 1

	var season_name := TimeManager.get_season_name()
	var season_day := TimeManager.get_season_day()
	var days_left := 7 - season_day
	var text := "[center]第%d天结束[/center]\n" % TimeManager.day
	text += "[center]%s·第%d天（还剩%d天）[/center]\n\n" % [season_name, season_day, days_left]
	text += "种植中: %d 块\n" % planted
	text += "已成熟: %d 块\n" % mature
	if _harvests > 0:
		text += "今日收获: %d 次\n" % _harvests
	if _brews > 0:
		text += "今日炼丹: %d 次\n" % _brews
	if _quests_completed > 0:
		text += "完成任务: [color=#ffdd66]%d[/color] 个\n" % _quests_completed
	var active_count := QuestManager.active_quests.size()
	if active_count > 0:
		text += "进行中任务: %d 个\n" % active_count
	var exp_gained: int = CultivationManager.exp - _exp_start
	if exp_gained > 0:
		text += "修为: [color=#66bbff]+%d[/color]\n" % exp_gained
	text += "境界: %s\n" % CultivationManager.get_level_name()
	text += "灵石: %d" % Inventory.gold
	if gold_diff != 0:
		@warning_ignore("shadowed_global_identifier")
		var sign := "+" if gold_diff > 0 else ""
		text += " ([color=%s]%s%d[/color])" % [
			"#66ff77" if gold_diff > 0 else "#ff6666",
			sign, gold_diff
		]
	text += "\n"
	# Roll tomorrow's event and show preview
	RandomEventManager.clear_active()
	RandomEventManager.roll_next_event()
	var preview := RandomEventManager.get_preview_text()
	if preview != "":
		var preview_color := RandomEventManager.get_preview_color()
		text += "\n[color=#%s]明日预兆：%s[/color]\n" % [preview_color.to_html(false), preview]
	# Shop demand preview for tomorrow
	ShopManager.roll_preview_demands()
	var demand_descs := ShopManager.get_preview_descriptions()
	if not demand_descs.is_empty():
		text += "[color=#ffcc66]明日药铺行情：%s[/color]\n" % "、".join(PackedStringArray(demand_descs))
	# Weather preview for tomorrow
	WeatherManager.roll_preview()
	var weather_desc := WeatherManager.get_preview_description()
	if weather_desc != "":
		var weather_color := WeatherManager.get_preview_color()
		text += "[color=#%s]明日天气：%s[/color]\n" % [weather_color.to_html(false), weather_desc]
	summary_label.text = text
	panel.visible = true

func _on_continue() -> void:
	panel.visible = false
	get_tree().paused = false
	TimeManager.advance_to_next_day()
