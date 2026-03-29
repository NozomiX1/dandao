extends CanvasLayer

@onready var panel: PanelContainer = $Panel
@onready var item_list: VBoxContainer = $Panel/MarginContainer/VBoxContainer/ScrollContainer/ItemList
@onready var gold_label: Label = $Panel/MarginContainer/VBoxContainer/TopBar/GoldLabel
@onready var close_btn: Button = $Panel/MarginContainer/VBoxContainer/CloseBtn

func _ready() -> void:
	panel.visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	EventBus.material_shop_requested.connect(_open)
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
	for child in item_list.get_children():
		child.queue_free()
	gold_label.text = "灵石: %d" % Inventory.gold

	var rare_ids := ItemDB.get_rare_herb_ids()
	for herb_id in rare_ids:
		var herb := ItemDB.get_herb(herb_id)
		var herb_name: String = herb.get("name", herb_id)
		var base_sale: int = int(herb.get("base_sale", 50))
		var price: int = base_sale * 3

		var row := HBoxContainer.new()
		var name_label := Label.new()
		name_label.text = "%s (良品)" % herb_name
		name_label.add_theme_font_size_override("font_size", UIConfig.font_normal)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_label)

		var price_label := Label.new()
		price_label.text = "%d灵石" % price
		price_label.add_theme_font_size_override("font_size", UIConfig.font_normal)
		row.add_child(price_label)

		var btn := Button.new()
		btn.text = "购买"
		btn.add_theme_font_size_override("font_size", UIConfig.font_small)
		btn.disabled = Inventory.gold < price
		var hid: String = herb_id
		var p: int = price
		btn.pressed.connect(func(): _buy(hid, p))
		row.add_child(btn)

		item_list.add_child(row)

func _buy(herb_id: String, price: int) -> void:
	if not Inventory.spend_gold(price):
		return
	Inventory.add_herb(herb_id, 1)
	var herb := ItemDB.get_herb(herb_id)
	var player := get_tree().get_first_node_in_group("player")
	if player:
		EventBus.show_floating_text.emit("购入 %s" % herb.get("name", ""), player.position - Vector2(0, 16), Color(0.7, 0.5, 1.0))
	_refresh()

func _unhandled_input(event: InputEvent) -> void:
	if not panel.visible:
		return
	if event.is_action_pressed("pause"):
		_close()
		get_viewport().set_input_as_handled()
