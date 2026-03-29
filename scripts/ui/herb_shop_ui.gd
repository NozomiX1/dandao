extends CanvasLayer

@onready var panel: PanelContainer = $Panel
@onready var item_list: VBoxContainer = $Panel/MarginContainer/VBoxContainer/ScrollContainer/ItemList
@onready var gold_label: Label = $Panel/MarginContainer/VBoxContainer/TopBar/GoldLabel
@onready var close_btn: Button = $Panel/MarginContainer/VBoxContainer/CloseBtn

func _ready() -> void:
	panel.visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	EventBus.herb_shop_requested.connect(_open)
	close_btn.pressed.connect(_close)

func _open() -> void:
	TimeManager.paused = true
	get_tree().paused = true
	panel.visible = true
	_refresh_list()

func _close() -> void:
	panel.visible = false
	get_tree().paused = false
	TimeManager.paused = false

func _refresh_list() -> void:
	for child in item_list.get_children():
		child.queue_free()
	gold_label.text = "灵石: %d" % Inventory.gold

	for item_id in Inventory.get_all_items():
		if not item_id.begins_with("elixir:"):
			continue
		var parts: PackedStringArray = item_id.split(":")
		var recipe_id: String = parts[1]
		var quality := int(parts[2])
		var count: int = Inventory.get_count(item_id)
		var recipe := AlchemyManager.get_recipe(recipe_id)
		var price := ItemDB.get_elixir_sale_price(recipe_id, quality)
		var display := "%s(%s) x%d" % [recipe.get("name", ""), ItemDB.get_quality_name(quality), count]

		var row := HBoxContainer.new()
		var name_label := Label.new()
		name_label.text = display
		name_label.add_theme_font_size_override("font_size", UIConfig.font_normal)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_label)
		var price_label := Label.new()
		price_label.text = "%d灵石" % price
		price_label.add_theme_font_size_override("font_size", UIConfig.font_normal)
		row.add_child(price_label)
		var btn := Button.new()
		btn.text = "出售"
		btn.add_theme_font_size_override("font_size", UIConfig.font_small)
		var iid: String = item_id
		var p: int = price
		btn.pressed.connect(func(): _sell(iid, p))
		row.add_child(btn)
		item_list.add_child(row)

func _sell(item_id: String, price: int) -> void:
	if Inventory.remove_item(item_id):
		Inventory.add_gold(price)
		_refresh_list()
		var player := get_tree().get_first_node_in_group("player")
		if player:
			EventBus.show_floating_text.emit("+%d灵石" % price, player.position - Vector2(0, 16), Color(0.5, 1, 0.5))

func _unhandled_input(event: InputEvent) -> void:
	if not panel.visible:
		return
	if event.is_action_pressed("pause"):
		_close()
		get_viewport().set_input_as_handled()
