extends CanvasLayer

@onready var panel: PanelContainer = $Panel
@onready var summary_label: RichTextLabel = $Panel/MarginContainer/VBoxContainer/SummaryLabel
@onready var continue_btn: Button = $Panel/MarginContainer/VBoxContainer/ContinueBtn

func _ready() -> void:
	panel.visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	TimeManager.day_ending.connect(_show_summary)
	continue_btn.pressed.connect(_on_continue)

func _show_summary() -> void:
	get_tree().paused = true
	var text := "[center]第%d天结束[/center]\n\n" % TimeManager.day
	var planted := 0
	var mature := 0
	for pos in FarmManager.tiles:
		var tile: Dictionary = FarmManager.tiles[pos]
		if tile["state"] == FarmManager.TileState.PLANTED:
			planted += 1
		elif tile["state"] == FarmManager.TileState.MATURE:
			mature += 1
	text += "种植中: %d 块\n" % planted
	text += "已成熟: %d 块\n" % mature
	text += "灵石: %d\n" % Inventory.gold
	summary_label.text = text
	panel.visible = true

func _on_continue() -> void:
	panel.visible = false
	get_tree().paused = false
	TimeManager.advance_to_next_day()
