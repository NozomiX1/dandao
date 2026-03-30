extends CanvasLayer

@onready var panel: PanelContainer = $Panel
@onready var title_label: Label = $Panel/MarginContainer/VBoxContainer/TitleLabel
@onready var floor_loot_label: RichTextLabel = $Panel/MarginContainer/VBoxContainer/ScrollContainer/LootVBox/FloorLootLabel
@onready var total_loot_label: RichTextLabel = $Panel/MarginContainer/VBoxContainer/ScrollContainer/LootVBox/TotalLootLabel
@onready var continue_btn: Button = $Panel/MarginContainer/VBoxContainer/ButtonRow/ContinueBtn
@onready var retreat_btn: Button = $Panel/MarginContainer/VBoxContainer/ButtonRow/RetreatBtn

func _ready() -> void:
	panel.visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	SecretRealmManager.floor_completed.connect(_on_floor_completed)
	continue_btn.pressed.connect(_on_continue)
	retreat_btn.pressed.connect(_on_retreat)

func _on_floor_completed(floor_num: int, floor_loot: Array) -> void:
	get_tree().paused = true
	title_label.text = "%s 第%d层 完成" % [SecretRealmManager.realms[SecretRealmManager.current_realm]["name"], floor_num]

	if floor_loot.is_empty():
		floor_loot_label.text = "本层无收获"
	else:
		var text := "[color=#aaffaa]本层获得：[/color]\n"
		for entry in floor_loot:
			text += "  %s x%d\n" % [_item_name(entry["item"]), int(entry["count"])]
		floor_loot_label.text = text

	if SecretRealmManager.realm_loot.is_empty():
		total_loot_label.text = ""
	else:
		var text := "[color=#aaaaff]累计获得：[/color]\n"
		for entry in SecretRealmManager.realm_loot:
			text += "  %s x%d\n" % [_item_name(entry["item"]), int(entry["count"])]
		total_loot_label.text = text

	if SecretRealmManager.is_final_floor():
		continue_btn.visible = false
		retreat_btn.text = "带着战利品离开"
	else:
		continue_btn.visible = true
		continue_btn.text = "继续深入（第%d层）" % (floor_num + 1)
		retreat_btn.text = "带着战利品离开"

	panel.visible = true

func _on_continue() -> void:
	panel.visible = false
	get_tree().paused = false
	SecretRealmManager.advance_floor()

func _on_retreat() -> void:
	panel.visible = false
	get_tree().paused = false
	SecretRealmManager.retreat()
	GameManager.change_scene("res://scenes/maps/wilderness.tscn", "spawn_from_homestead")

func _item_name(item_id: String) -> String:
	return ItemDB.get_item_display_name(item_id)

func _unhandled_input(event: InputEvent) -> void:
	if not panel.visible:
		return
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
