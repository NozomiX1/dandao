extends CanvasLayer

@onready var panel: PanelContainer = $Panel
@onready var item_list: VBoxContainer = $Panel/MarginContainer/VBoxContainer/ScrollContainer/ItemList
@onready var gold_label: Label = $Panel/MarginContainer/VBoxContainer/TopBar/GoldLabel
@onready var close_btn: Button = $Panel/MarginContainer/VBoxContainer/CloseBtn

const NPC_ID := "yao_po"
const EXCLUSIVE_SEEDS := ["seed_zi_lingzhi", "seed_hanbinglian", "seed_jiuyang"]
const SEED_PRICE := 200
var _showing_gifts: bool = false

func _ready() -> void:
	panel.visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	EventBus.material_shop_requested.connect(_open)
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
	for child in item_list.get_children():
		child.queue_free()
	gold_label.text = "灵石: %d" % Inventory.gold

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

	var rare_ids := ItemDB.get_rare_herb_ids()
	for herb_id in rare_ids:
		var herb := ItemDB.get_herb(herb_id)
		var herb_name: String = herb.get("name", herb_id)
		var base_price: int = int(herb.get("base_sale", 50)) * 3
		var price: int = AffinityManager.apply_discount(base_price, NPC_ID)

		var row := HBoxContainer.new()
		var name_label := Label.new()
		name_label.text = "%s (良品)" % herb_name
		name_label.add_theme_font_size_override("font_size", UIConfig.font_normal)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_label)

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
		var hid: String = herb_id
		var p: int = price
		btn.pressed.connect(func(): _buy_herb(hid, p))
		row.add_child(btn)

		item_list.add_child(row)

	if AffinityManager.get_tier(NPC_ID) >= 2:
		item_list.add_child(HSeparator.new())
		var header := Label.new()
		header.text = "— 珍稀种子（信赖特供）—"
		header.add_theme_font_size_override("font_size", UIConfig.font_small)
		header.add_theme_color_override("font_color", Color(1.0, 0.9, 0.3))
		header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		item_list.add_child(header)

		for seed_id in EXCLUSIVE_SEEDS:
			var herb_id: String = ItemDB.get_herb_id_from_seed(seed_id)
			var herb := ItemDB.get_herb(herb_id)
			var seed_name: String = herb.get("name", herb_id) + "种子"
			var price: int = AffinityManager.apply_discount(SEED_PRICE, NPC_ID)

			var row := HBoxContainer.new()
			var name_label := Label.new()
			name_label.text = seed_name
			name_label.add_theme_font_size_override("font_size", UIConfig.font_normal)
			name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(name_label)

			var price_label := Label.new()
			price_label.text = "%d灵石" % price
			price_label.add_theme_color_override("font_color", Color(0.4, 1.0, 0.4))
			price_label.add_theme_font_size_override("font_size", UIConfig.font_normal)
			row.add_child(price_label)

			var btn := Button.new()
			btn.text = "购买"
			btn.add_theme_font_size_override("font_size", UIConfig.font_small)
			btn.disabled = Inventory.gold < price
			var sid: String = seed_id
			var sp: int = price
			btn.pressed.connect(func(): _buy_seed(sid, sp))
			row.add_child(btn)

			item_list.add_child(row)

	# Furnace upgrades
	var has_furnace_section := false
	for furnace_id in AlchemyManager.FURNACE_ORDER:
		if furnace_id == "stone":
			continue
		var fdata: Dictionary = AlchemyManager.furnace_data.get(furnace_id, {})
		var req_realm: int = int(fdata.get("required_realm", 0))
		if CultivationManager.level < req_realm:
			continue
		if not has_furnace_section:
			has_furnace_section = true
			item_list.add_child(HSeparator.new())
			var header := Label.new()
			header.text = "— 炉鼎 —"
			header.add_theme_font_size_override("font_size", UIConfig.font_small)
			header.add_theme_color_override("font_color", Color(1.0, 0.7, 0.3))
			header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			item_list.add_child(header)

		var fname: String = fdata.get("name", furnace_id)
		var cost: int = int(fdata.get("cost", 0))
		var can_buy := AlchemyManager.can_buy_furnace(furnace_id)

		var row := HBoxContainer.new()
		var name_label := Label.new()
		name_label.text = fname
		name_label.add_theme_font_size_override("font_size", UIConfig.font_normal)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_label)

		var price_label := Label.new()
		if not can_buy:
			price_label.text = "已拥有"
			price_label.add_theme_color_override("font_color", Color(0.6, 0.6, 0.6))
		else:
			price_label.text = "%d灵石" % cost
		price_label.add_theme_font_size_override("font_size", UIConfig.font_normal)
		row.add_child(price_label)

		if can_buy:
			var btn := Button.new()
			btn.text = "购买"
			btn.add_theme_font_size_override("font_size", UIConfig.font_small)
			btn.disabled = Inventory.gold < cost
			var fid: String = furnace_id
			btn.pressed.connect(func(): _buy_furnace(fid))
			row.add_child(btn)

		item_list.add_child(row)

	# Gathering tool upgrades
	var has_tool_section := false
	for tool_id in WildernessManager.TOOL_ORDER:
		if tool_id == "iron_sickle":
			continue
		var tdata: Dictionary = WildernessManager.tool_data.get(tool_id, {})
		var req_realm: int = int(tdata.get("required_realm", 0))
		if CultivationManager.level < req_realm:
			continue
		if not has_tool_section:
			has_tool_section = true
			item_list.add_child(HSeparator.new())
			var header := Label.new()
			header.text = "— 采集工具 —"
			header.add_theme_font_size_override("font_size", UIConfig.font_small)
			header.add_theme_color_override("font_color", Color(0.3, 0.9, 0.6))
			header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			item_list.add_child(header)

		var tname: String = tdata.get("name", tool_id)
		var cost: int = int(tdata.get("cost", 0))
		var can_buy := WildernessManager.can_buy_tool(tool_id)

		var row := HBoxContainer.new()
		var name_label := Label.new()
		name_label.text = tname
		name_label.add_theme_font_size_override("font_size", UIConfig.font_normal)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_label)

		var price_label := Label.new()
		if not can_buy:
			price_label.text = "已拥有"
			price_label.add_theme_color_override("font_color", Color(0.6, 0.6, 0.6))
		else:
			price_label.text = "%d灵石" % cost
		price_label.add_theme_font_size_override("font_size", UIConfig.font_normal)
		row.add_child(price_label)

		if can_buy:
			var btn := Button.new()
			btn.text = "购买"
			btn.add_theme_font_size_override("font_size", UIConfig.font_small)
			btn.disabled = Inventory.gold < cost
			var tid: String = tool_id
			btn.pressed.connect(func(): _buy_tool(tid))
			row.add_child(btn)

		item_list.add_child(row)

func _buy_herb(herb_id: String, price: int) -> void:
	if not Inventory.spend_gold(price):
		return
	Inventory.add_herb(herb_id, 1)
	AffinityManager.add_affinity(NPC_ID, 1)
	var herb := ItemDB.get_herb(herb_id)
	var player := get_tree().get_first_node_in_group("player")
	if player:
		EventBus.show_floating_text.emit("购入 %s" % herb.get("name", ""), player.position - Vector2(0, 16), Color(0.7, 0.5, 1.0))
	_refresh()

func _buy_seed(seed_id: String, price: int) -> void:
	if not Inventory.spend_gold(price):
		return
	Inventory.add_item(seed_id)
	AffinityManager.add_affinity(NPC_ID, 1)
	var herb_id: String = ItemDB.get_herb_id_from_seed(seed_id)
	var herb := ItemDB.get_herb(herb_id)
	var player := get_tree().get_first_node_in_group("player")
	if player:
		EventBus.show_floating_text.emit("购入 %s种子" % herb.get("name", ""), player.position - Vector2(0, 16), Color(0.5, 0.9, 0.4))
	_refresh()

func _buy_furnace(furnace_id: String) -> void:
	if not AlchemyManager.buy_furnace(furnace_id):
		return
	var fname: String = AlchemyManager.get_furnace_name()
	var player := get_tree().get_first_node_in_group("player")
	if player:
		EventBus.show_floating_text.emit("获得 %s" % fname, player.position - Vector2(0, 16), Color(1.0, 0.7, 0.3))
	_refresh()

func _buy_tool(tool_id: String) -> void:
	if not WildernessManager.buy_tool(tool_id):
		return
	var tname: String = WildernessManager.get_tool_name()
	var player := get_tree().get_first_node_in_group("player")
	if player:
		EventBus.show_floating_text.emit("获得 %s" % tname, player.position - Vector2(0, 16), Color(0.3, 0.9, 0.6))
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
