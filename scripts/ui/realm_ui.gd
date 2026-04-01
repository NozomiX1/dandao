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
	SecretRealmManager.node_completed.connect(_on_node_completed)
	continue_btn.pressed.connect(_on_continue)
	retreat_btn.pressed.connect(_on_retreat)

func _on_node_completed(node: Dictionary, layer_loot: Array) -> void:
	# Don't show this panel for event nodes (they have their own UI)
	if node["type"] == "event":
		return

	get_tree().paused = true
	var node_name: String = _node_type_name(node["type"])
	var layer_num: int = SecretRealmManager.current_layer + 1
	title_label.text = "第%d层 %s 完成" % [layer_num, node_name]

	if layer_loot.is_empty():
		floor_loot_label.text = "本次无收获"
	else:
		var text := "[color=#aaffaa]本次获得：[/color]\n"
		for entry in layer_loot:
			text += "  %s x%d\n" % [ItemDB.get_item_display_name(entry["item"]), int(entry["count"])]
		floor_loot_label.text = text

	if SecretRealmManager.realm_loot.is_empty():
		total_loot_label.text = ""
	else:
		var text := "[color=#aaaaff]累计获得：[/color]\n"
		for entry in SecretRealmManager.realm_loot:
			text += "  %s x%d\n" % [ItemDB.get_item_display_name(entry["item"]), int(entry["count"])]
		total_loot_label.text = text

	var is_final := SecretRealmManager.current_layer >= SecretRealmManager.get_total_layers() - 1
	if is_final:
		continue_btn.visible = false
		retreat_btn.text = "带着战利品离开"
	else:
		continue_btn.visible = true
		continue_btn.text = "查看地图"
		retreat_btn.text = "带着战利品离开"

	panel.visible = true

func _on_continue() -> void:
	panel.visible = false
	get_tree().paused = false
	SecretRealmManager.show_map_requested.emit()

func _on_retreat() -> void:
	panel.visible = false
	get_tree().paused = false
	SecretRealmManager.retreat()
	GameManager.change_scene("res://scenes/maps/wilderness.tscn", "spawn_from_homestead")

func _node_type_name(node_type: String) -> String:
	match node_type:
		"battle": return "战斗"
		"elite": return "精英战"
		"gather": return "采集"
		"spring": return "灵泉"
		"treasure": return "宝箱"
		"trap": return "陷阱"
		"boss": return "Boss"
		_: return "事件"

func _unhandled_input(event: InputEvent) -> void:
	if not panel.visible:
		return
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
