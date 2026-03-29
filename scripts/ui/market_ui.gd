extends CanvasLayer

@onready var shop_panel: PanelContainer = $ShopPanel
@onready var item_list: VBoxContainer = $ShopPanel/MarginContainer/VBoxContainer/ScrollContainer/ItemList
@onready var gold_label: Label = $ShopPanel/MarginContainer/VBoxContainer/TopBar/GoldLabel
@onready var tab_buy: Button = $ShopPanel/MarginContainer/VBoxContainer/TopBar/BuyTab
@onready var tab_sell: Button = $ShopPanel/MarginContainer/VBoxContainer/TopBar/SellTab
@onready var close_btn: Button = $ShopPanel/MarginContainer/VBoxContainer/CloseBtn

var _mode: String = "buy"

func _ready() -> void:
	shop_panel.visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	EventBus.market_requested.connect(_open_market)
	tab_buy.pressed.connect(func(): _switch_mode("buy"))
	tab_sell.pressed.connect(func(): _switch_mode("sell"))
	close_btn.pressed.connect(_close_market)

func _open_market() -> void:
	TimeManager.paused = true
	get_tree().paused = true
	shop_panel.visible = true
	_switch_mode("buy")

func _close_market() -> void:
	shop_panel.visible = false
	get_tree().paused = false
	TimeManager.paused = false

func _switch_mode(mode: String) -> void:
	_mode = mode
	tab_buy.modulate = Color(1, 1, 0.5) if mode == "buy" else Color.WHITE
	tab_sell.modulate = Color(1, 1, 0.5) if mode == "sell" else Color.WHITE
	_refresh_list()

func _refresh_list() -> void:
	for child in item_list.get_children():
		child.queue_free()
	_update_gold()

	if _mode == "buy":
		for herb_id in ItemDB.herbs:
			var herb: Dictionary = ItemDB.herbs[herb_id]
			var seed_cost: int = herb.get("seed_cost", 0)
			var seasons: Array = herb.get("seasons", [])
			var in_season := seasons.has(TimeManager.get_season())
			var label: String = herb.get("name", "") + "种子"
			if not in_season:
				label += "(非当季)"
			var row := _create_row(
				label,
				"%d灵石" % seed_cost,
				func(): _buy_seed(herb_id, seed_cost)
			)
			item_list.add_child(row)
	else:
		for item_id in Inventory.get_all_items():
			if ":" in item_id:
				var parts: PackedStringArray = item_id.split(":")
				var herb_id: String = parts[0]
				var quality := int(parts[1])
				var count: int = Inventory.get_count(item_id)
				var base_price := ItemDB.get_sale_price(herb_id, quality)
				var herb := ItemDB.get_herb(herb_id)
				var seasons: Array = herb.get("seasons", [])
				var modifier := 1.0 if seasons.has(TimeManager.get_season()) else 1.5
				var final_price := int(base_price * modifier)
				var display := "%s(%s)x%d" % [herb.get("name", ""), ItemDB.get_quality_name(quality), count]
				var price_text: String
				if modifier > 1.0:
					price_text = "%d灵石(×1.5)" % final_price
				else:
					price_text = "%d灵石" % final_price
				var fid: String = item_id
				var fp: int = final_price
				var row := _create_row(
					display,
					price_text,
					func(): _sell_herb(fid, fp)
				)
				item_list.add_child(row)

func _create_row(item_name: String, price_text: String, on_press: Callable) -> HBoxContainer:
	var row := HBoxContainer.new()
	var name_label := Label.new()
	name_label.text = item_name
	name_label.add_theme_font_size_override("font_size", UIConfig.font_normal)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_label)
	var price_label := Label.new()
	price_label.text = price_text
	price_label.add_theme_font_size_override("font_size", UIConfig.font_normal)
	row.add_child(price_label)
	var btn := Button.new()
	btn.text = "购买" if _mode == "buy" else "出售"
	btn.add_theme_font_size_override("font_size", UIConfig.font_small)
	btn.pressed.connect(on_press)
	row.add_child(btn)
	return row

func _buy_seed(herb_id: String, cost: int) -> void:
	if Inventory.spend_gold(cost):
		var seed_id := ItemDB.get_seed_id(herb_id)
		Inventory.add_item(seed_id)
		Hotbar.add_to_hotbar(seed_id)
		_refresh_list()
		var player := get_tree().get_first_node_in_group("player")
		if player:
			EventBus.show_floating_text.emit("-%d灵石" % cost, player.position - Vector2(0, 16), Color(1, 0.5, 0.5))

func _sell_herb(item_id: String, price: int) -> void:
	if Inventory.remove_item(item_id):
		Inventory.add_gold(price)
		_refresh_list()
		var player := get_tree().get_first_node_in_group("player")
		if player:
			EventBus.show_floating_text.emit("+%d灵石" % price, player.position - Vector2(0, 16), Color(0.5, 1, 0.5))

func _update_gold() -> void:
	gold_label.text = "灵石: %d" % Inventory.gold

func _unhandled_input(event: InputEvent) -> void:
	if not shop_panel.visible:
		return
	if event.is_action_pressed("pause"):
		_close_market()
		get_viewport().set_input_as_handled()
