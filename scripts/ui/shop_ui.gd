extends CanvasLayer

@onready var panel: PanelContainer = $Panel
@onready var customer_label: RichTextLabel = $Panel/MarginContainer/VBoxContainer/CustomerLabel
@onready var elixir_list: VBoxContainer = $Panel/MarginContainer/VBoxContainer/ScrollContainer/ElixirList
@onready var skip_btn: Button = $Panel/MarginContainer/VBoxContainer/BottomBar/SkipBtn
@onready var close_btn: Button = $Panel/MarginContainer/VBoxContainer/BottomBar/CloseBtn
@onready var gold_label: Label = $Panel/MarginContainer/VBoxContainer/TopBar/GoldLabel
@onready var rep_label: Label = $Panel/MarginContainer/VBoxContainer/TopBar/RepLabel
@onready var result_label: RichTextLabel = $Panel/MarginContainer/VBoxContainer/ResultLabel

var _customers: Array = []
var _current_index: int = 0
var _showing_result: bool = false
var _total_earned: int = 0

func _ready() -> void:
	panel.visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	EventBus.shop_manage_requested.connect(_on_shop_requested)
	skip_btn.pressed.connect(_on_skip)
	close_btn.pressed.connect(_close)

func _on_shop_requested() -> void:
	if not ShopManager.can_open_shop():
		var player := get_tree().get_first_node_in_group("player")
		if player:
			EventBus.show_floating_text.emit("天色已晚，明日再开铺", player.position - Vector2(0, 16), Color(1.0, 0.4, 0.4))
		return
	_open()

func _open() -> void:
	TimeManager.paused = true
	get_tree().paused = true
	_customers = ShopManager.generate_customers()
	_current_index = 0
	_total_earned = 0
	_showing_result = false
	panel.visible = true
	close_btn.visible = false
	_show_current_customer()

func _close() -> void:
	panel.visible = false
	get_tree().paused = false
	TimeManager.paused = false
	ShopManager.advance_shop_time()
	if _total_earned > 0:
		var player := get_tree().get_first_node_in_group("player")
		if player:
			EventBus.show_floating_text.emit("营业结束 +%d灵石" % _total_earned, player.position - Vector2(0, 16), Color(0.5, 1.0, 0.5))

func _show_current_customer() -> void:
	_showing_result = false
	result_label.visible = false
	_update_top_bar()
	if _current_index >= _customers.size():
		_show_session_end()
		return
	var c: Dictionary = _customers[_current_index]
	var type_text: String = "[color=#ffdd66]富[/color] " if c["type"] == ShopManager.CUSTOMER_TYPE_RICH else ""
	customer_label.text = "%s[b]%s[/b]（第%d/%d位客人）\n\n「%s」" % [
		type_text, c["name"], _current_index + 1, _customers.size(), c["symptom_desc"]
	]
	skip_btn.visible = true
	skip_btn.text = "没有合适的"
	close_btn.visible = false
	_refresh_elixir_list()

func _refresh_elixir_list() -> void:
	for child in elixir_list.get_children():
		child.queue_free()

	var has_elixirs := false
	for item_id in Inventory.get_all_items():
		if not item_id.begins_with("elixir:"):
			continue
		has_elixirs = true
		var parts: PackedStringArray = item_id.split(":")
		var recipe_id: String = parts[1]
		var quality := int(parts[2])
		var count: int = Inventory.get_count(item_id)
		var recipe := AlchemyManager.get_recipe(recipe_id)
		var display := "%s(%s) x%d" % [recipe.get("name", ""), ItemDB.get_quality_name(quality), count]

		var row := HBoxContainer.new()
		var name_label := Label.new()
		name_label.text = display
		name_label.add_theme_font_size_override("font_size", UIConfig.font_normal)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_label)
		var btn := Button.new()
		btn.text = "推荐"
		btn.add_theme_font_size_override("font_size", UIConfig.font_small)
		var iid: String = item_id
		btn.pressed.connect(func(): _recommend(iid))
		row.add_child(btn)
		elixir_list.add_child(row)

	if not has_elixirs:
		var empty := Label.new()
		empty.text = "（没有丹药可推荐）"
		empty.add_theme_font_size_override("font_size", UIConfig.font_normal)
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		elixir_list.add_child(empty)

func _recommend(item_id: String) -> void:
	if _showing_result:
		return
	var parts: PackedStringArray = item_id.split(":")
	var recipe_id: String = parts[1]
	var quality := int(parts[2])
	var customer: Dictionary = _customers[_current_index]
	var result := ShopManager.judge_match(customer, recipe_id, quality)

	if result["tier"] == "mismatch":
		_show_result("[color=#ff6666]%s摇了摇头：「这不是我要的……」[/color]\n口碑 %d" % [customer["name"], result["rep_change"]], result)
	else:
		Inventory.remove_item(item_id)
		var tier_text: String = "完美对症" if result["tier"] == "perfect" else "勉强对症"
		var color: String = "#66ff77" if result["tier"] == "perfect" else "#ffdd66"
		_show_result("[color=%s]%s! %s满意地付了钱[/color]\n+%d灵石  口碑 +%d" % [
			color, tier_text, customer["name"], result["price"], result["rep_change"]
		], result)
		_total_earned += result["price"]

	ShopManager.apply_result(result)

func _on_skip() -> void:
	if _showing_result:
		_current_index += 1
		_show_current_customer()
		return
	_current_index += 1
	_show_current_customer()

func _show_result(text: String, _result: Dictionary) -> void:
	_showing_result = true
	result_label.text = text
	result_label.visible = true
	skip_btn.text = "下一位"
	skip_btn.visible = true
	# Hide recommend buttons
	for child in elixir_list.get_children():
		child.queue_free()
	_update_top_bar()

func _show_session_end() -> void:
	customer_label.text = "[center][b]今日营业结束[/b][/center]\n\n共接待 %d 位客人\n收入 [color=#66ff77]%d 灵石[/color]\n当前口碑: %d" % [
		_customers.size(), _total_earned, ShopManager.reputation
	]
	for child in elixir_list.get_children():
		child.queue_free()
	skip_btn.visible = false
	close_btn.visible = true
	close_btn.text = "关门"

func _update_top_bar() -> void:
	gold_label.text = "灵石: %d" % Inventory.gold
	rep_label.text = "口碑: %d" % ShopManager.reputation

func _unhandled_input(event: InputEvent) -> void:
	if not panel.visible:
		return
	if event.is_action_pressed("pause"):
		if _current_index >= _customers.size():
			_close()
		get_viewport().set_input_as_handled()
