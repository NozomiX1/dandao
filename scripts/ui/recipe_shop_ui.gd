extends CanvasLayer

@onready var panel: PanelContainer = $Panel
@onready var item_list: VBoxContainer = $Panel/MarginContainer/VBoxContainer/ScrollContainer/ItemList
@onready var gold_label: Label = $Panel/MarginContainer/VBoxContainer/TopBar/GoldLabel
@onready var close_btn: Button = $Panel/MarginContainer/VBoxContainer/CloseBtn

const NPC_ID := "fang_lao"
var _shop_data: Array = []
var _showing_gifts: bool = false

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
	_showing_gifts = false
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

	# Affinity info + gift button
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
	item_list.add_child(affinity_row)
	item_list.add_child(HSeparator.new())

	if _showing_gifts:
		_render_gift_list()
		return

	var discount := AffinityManager.get_discount(NPC_ID)
	for entry in _shop_data:
		var recipe_id: String = entry["recipe_id"]
		var base_price: int = int(entry["price"])
		var required_realm: int = int(entry.get("required_realm", 0))
		var required_affinity: int = int(entry.get("required_affinity", 0))
		var recipe := AlchemyManager.get_recipe(recipe_id)
		var recipe_name: String = recipe.get("name", recipe_id)
		var owned := AlchemyManager.is_recipe_unlocked(recipe_id)

		if required_affinity > 0 and AffinityManager.get_affinity(NPC_ID) < required_affinity:
			continue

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

			var price: int = AffinityManager.apply_discount(base_price, NPC_ID)
			var price_label := Label.new()
			price_label.text = "%d灵石" % price
			if discount > 0:
				price_label.add_theme_color_override("font_color", Color(0.4, 1.0, 0.4))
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
	AffinityManager.add_affinity(NPC_ID, 1)
	var recipe := AlchemyManager.get_recipe(recipe_id)
	var player := get_tree().get_first_node_in_group("player")
	if player:
		EventBus.show_floating_text.emit("获得丹方: %s" % recipe.get("name", ""), player.position - Vector2(0, 16), Color(1, 0.9, 0.3))
	_refresh()

func _show_gift_list() -> void:
	_showing_gifts = true
	_refresh()

func _render_gift_list() -> void:
	var back_btn := Button.new()
	back_btn.text = "← 返回商店"
	back_btn.add_theme_font_size_override("font_size", UIConfig.font_small)
	back_btn.pressed.connect(func():
		_showing_gifts = false
		_refresh()
	)
	item_list.add_child(back_btn)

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
		item_list.add_child(row)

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
