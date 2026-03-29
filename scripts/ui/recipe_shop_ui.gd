extends CanvasLayer

@onready var panel: PanelContainer = $Panel
@onready var item_list: VBoxContainer = $Panel/MarginContainer/VBoxContainer/ScrollContainer/ItemList
@onready var gold_label: Label = $Panel/MarginContainer/VBoxContainer/TopBar/GoldLabel
@onready var close_btn: Button = $Panel/MarginContainer/VBoxContainer/CloseBtn

var _shop_data: Array = []

func _ready() -> void:
	panel.visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	EventBus.recipe_shop_requested.connect(_open)
	close_btn.pressed.connect(_close)
	_load_shop_data()

func _load_shop_data() -> void:
	var file := FileAccess.open("res://data/recipe_shop.json", FileAccess.READ)
	_shop_data = JSON.parse_string(file.get_as_text())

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

	for entry in _shop_data:
		var recipe_id: String = entry["recipe_id"]
		var price: int = int(entry["price"])
		var required_realm: int = int(entry.get("required_realm", 0))
		var recipe := AlchemyManager.get_recipe(recipe_id)
		var recipe_name: String = recipe.get("name", recipe_id)
		var owned := AlchemyManager.is_recipe_unlocked(recipe_id)

		var row := HBoxContainer.new()
		var name_label := Label.new()
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_label.add_theme_font_size_override("font_size", UIConfig.font_normal)

		if owned:
			name_label.text = "%s (已拥有)" % recipe_name
			name_label.add_theme_color_override("font_color", Color(0.5, 0.5, 0.5))
			row.add_child(name_label)
		elif CultivationManager.level < required_realm:
			var realm_name: String = CultivationManager.realms[required_realm].get("name", "")
			name_label.text = "%s (需%s境)" % [recipe_name, realm_name]
			name_label.add_theme_color_override("font_color", Color(0.7, 0.4, 0.4))
			row.add_child(name_label)
		else:
			var mats: Array = recipe.get("materials", [])
			var mat_names: Array = []
			for mid in mats:
				var herb := ItemDB.get_herb(mid)
				mat_names.append(herb.get("name", mid))
			name_label.text = "%s (%s)" % [recipe_name, "+".join(mat_names)]
			row.add_child(name_label)

			var price_label := Label.new()
			price_label.text = "%d灵石" % price
			price_label.add_theme_font_size_override("font_size", UIConfig.font_normal)
			row.add_child(price_label)

			var btn := Button.new()
			btn.text = "购买"
			btn.add_theme_font_size_override("font_size", UIConfig.font_small)
			btn.disabled = Inventory.gold < price
			var rid: String = recipe_id
			var p: int = price
			btn.pressed.connect(func(): _buy(rid, p))
			row.add_child(btn)

		item_list.add_child(row)

func _buy(recipe_id: String, price: int) -> void:
	if not Inventory.spend_gold(price):
		return
	AlchemyManager.unlock_recipe(recipe_id)
	var recipe := AlchemyManager.get_recipe(recipe_id)
	var player := get_tree().get_first_node_in_group("player")
	if player:
		EventBus.show_floating_text.emit("获得丹方: %s" % recipe.get("name", ""), player.position - Vector2(0, 16), Color(1, 0.9, 0.3))
	_refresh()

func _unhandled_input(event: InputEvent) -> void:
	if not panel.visible:
		return
	if event.is_action_pressed("pause"):
		_close()
		get_viewport().set_input_as_handled()
