extends CanvasLayer

@onready var panel: PanelContainer = $Panel
@onready var slot_a_btn: Button = $Panel/MarginContainer/VBoxContainer/MaterialRow/SlotA
@onready var slot_b_btn: Button = $Panel/MarginContainer/VBoxContainer/MaterialRow/SlotB
@onready var brew_btn: Button = $Panel/MarginContainer/VBoxContainer/BrewBtn
@onready var result_label: Label = $Panel/MarginContainer/VBoxContainer/ResultLabel
@onready var recipe_list: VBoxContainer = $Panel/MarginContainer/VBoxContainer/ScrollContainer/RecipeList
@onready var close_btn: Button = $Panel/MarginContainer/VBoxContainer/CloseBtn
@onready var title_label: Label = $Panel/MarginContainer/VBoxContainer/TitleLabel
@onready var fire_minigame: CanvasLayer = $FireMinigame

var _slot_a: String = ""
var _slot_b: String = ""
var _quality_a: int = 0
var _quality_b: int = 0
var _selecting_slot: String = ""

func _ready() -> void:
	panel.visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	EventBus.alchemy_requested.connect(_open)
	slot_a_btn.pressed.connect(func(): _show_herb_picker("a"))
	slot_b_btn.pressed.connect(func(): _show_herb_picker("b"))
	brew_btn.pressed.connect(_start_brew)
	close_btn.pressed.connect(_close)
	fire_minigame.minigame_finished.connect(_on_fire_finished)

func _open() -> void:
	TimeManager.paused = true
	get_tree().paused = true
	_slot_a = ""
	_slot_b = ""
	_quality_a = 0
	_quality_b = 0
	result_label.text = ""
	title_label.text = "炼丹炉 [%s]" % AlchemyManager.get_furnace_name()
	result_label.remove_theme_color_override("font_color")
	_update_slots()
	_update_recipe_book()
	panel.visible = true

func _close() -> void:
	panel.visible = false
	get_tree().paused = false
	TimeManager.paused = false

func _update_slots() -> void:
	if _slot_a == "":
		slot_a_btn.text = "[材料1]"
	elif ItemDB.is_beast_material(_slot_a):
		slot_a_btn.text = ItemDB.get_item_display_name(_slot_a)
	else:
		var herb := ItemDB.get_herb(_slot_a)
		slot_a_btn.text = "%s(%s)" % [herb.get("name", ""), ItemDB.get_quality_name(_quality_a)]
	if _slot_b == "":
		slot_b_btn.text = "[材料2]"
	elif ItemDB.is_beast_material(_slot_b):
		slot_b_btn.text = ItemDB.get_item_display_name(_slot_b)
	else:
		var herb := ItemDB.get_herb(_slot_b)
		slot_b_btn.text = "%s(%s)" % [herb.get("name", ""), ItemDB.get_quality_name(_quality_b)]
	brew_btn.disabled = (_slot_a == "" or _slot_b == "")

func _show_herb_picker(slot: String) -> void:
	_selecting_slot = slot
	for child in recipe_list.get_children():
		child.queue_free()
	for item_id in Inventory.get_all_items():
		if ":" in item_id and not item_id.begins_with("elixir:"):
			var parts: PackedStringArray = item_id.split(":")
			var herb_id: String = parts[0]
			var quality := int(parts[1])
			var count: int = Inventory.get_count(item_id)
			var herb := ItemDB.get_herb(herb_id)
			var btn := Button.new()
			btn.text = "%s(%s) x%d" % [herb.get("name", ""), ItemDB.get_quality_name(quality), count]
			btn.add_theme_font_size_override("font_size", UIConfig.font_small)
			btn.pressed.connect(func(): _pick_herb(herb_id, quality))
			recipe_list.add_child(btn)
		elif ItemDB.is_beast_material(item_id):
			var count: int = Inventory.get_count(item_id)
			var display_name: String = ItemDB.get_item_display_name(item_id)
			var btn := Button.new()
			btn.text = "%s x%d" % [display_name, count]
			btn.add_theme_font_size_override("font_size", UIConfig.font_small)
			var mat_id: String = item_id
			btn.pressed.connect(func(): _pick_herb(mat_id, -1))
			recipe_list.add_child(btn)

func _pick_herb(herb_id: String, quality: int) -> void:
	if _selecting_slot == "a":
		_slot_a = herb_id
		_quality_a = quality
	else:
		_slot_b = herb_id
		_quality_b = quality
	_selecting_slot = ""
	_update_slots()
	_update_recipe_book()

func _start_brew() -> void:
	var key_a: String = _slot_a if _quality_a == -1 else _slot_a + ":" + str(_quality_a)
	var key_b: String = _slot_b if _quality_b == -1 else _slot_b + ":" + str(_quality_b)
	if key_a == key_b:
		if not Inventory.has_item(key_a, 2):
			_set_result("材料不足！", Color(1, 0.4, 0.4))
			return
	else:
		if not Inventory.has_item(key_a) or not Inventory.has_item(key_b):
			_set_result("材料不足！", Color(1, 0.4, 0.4))
			return

	var recipe_id := AlchemyManager.find_recipe(_slot_a, _slot_b)
	if recipe_id == "":
		Inventory.remove_item(key_a)
		Inventory.remove_item(key_b)
		_set_result("炼丹失败…配方不对", Color(1, 0.4, 0.4))
		var player := get_tree().get_first_node_in_group("player")
		if player:
			EventBus.show_floating_text.emit("炼丹失败！", player.position - Vector2(0, 16), Color(1, 0.4, 0.4))
		_slot_a = ""
		_slot_b = ""
		_update_slots()
		return

	Inventory.remove_item(key_a)
	Inventory.remove_item(key_b)

	var targets := AlchemyManager.get_fire_targets(recipe_id)
	fire_minigame.start(targets)

func _on_fire_finished(fire_modifier: int) -> void:
	var recipe_id := AlchemyManager.find_recipe(_slot_a, _slot_b)
	var qa: int = _quality_a if _quality_a >= 0 else 2
	var qb: int = _quality_b if _quality_b >= 0 else 2
	var quality := AlchemyManager.calculate_quality(recipe_id, qa, qb, fire_modifier)
	var recipe := AlchemyManager.get_recipe(recipe_id)
	var recipe_name: String = recipe.get("name", recipe_id)

	var mutation := AlchemyManager.roll_mutation()
	var is_mutant_special := false

	if mutation == "quality":
		quality = 3
	elif mutation == "special":
		is_mutant_special = true

	if is_mutant_special:
		Inventory.add_item("elixir:" + recipe_id + ":mutant")
		Hotbar.add_to_hotbar("elixir:" + recipe_id + ":mutant")
	else:
		Inventory.add_elixir(recipe_id, quality)
		Hotbar.add_to_hotbar("elixir:" + recipe_id + ":" + str(quality))

	CodexManager.record_brew(recipe_id)
	EventBus.action_performed.emit("brew", Vector2i.ZERO)
	var is_new := AlchemyManager.discover(recipe_id)
	var prof_level_up := AlchemyManager.add_proficiency(recipe_id)

	if is_mutant_special:
		_set_result("变异！%s·异" % recipe_name, Color(1.0, 0.85, 0.2))
	elif mutation == "quality":
		_set_result("变异！极品 %s" % recipe_name, Color(1.0, 0.85, 0.2))
	elif is_new:
		var quality_name := ItemDB.get_quality_name(quality)
		_set_result("新丹方！%s(%s)" % [recipe_name, quality_name], Color(1, 0.9, 0.3))
	elif prof_level_up >= 0:
		var prof_name := AlchemyManager.get_proficiency_name(recipe_id)
		var quality_name := ItemDB.get_quality_name(quality)
		_set_result("丹术精进：%s！%s(%s)" % [prof_name, recipe_name, quality_name], Color(0.6, 0.9, 1.0))
	else:
		var quality_name := ItemDB.get_quality_name(quality)
		_set_result("炼成 %s(%s)" % [recipe_name, quality_name], Color(0.4, 1, 0.5))

	var player := get_tree().get_first_node_in_group("player")
	if player:
		if mutation != "none":
			EventBus.show_floating_text.emit("变异！", player.position - Vector2(0, 16), Color(1.0, 0.85, 0.2))
		else:
			EventBus.show_floating_text.emit("炼成 %s" % recipe_name, player.position - Vector2(0, 16), Color(0.9, 0.6, 1.0))
	_slot_a = ""
	_slot_b = ""
	_update_slots()
	_update_recipe_book()

func _set_result(text: String, color: Color) -> void:
	result_label.text = text
	result_label.add_theme_color_override("font_color", color)

func _update_recipe_book() -> void:
	if _selecting_slot != "":
		return
	for child in recipe_list.get_children():
		child.queue_free()
	var title := Label.new()
	title.text = "— 丹方册 —"
	title.add_theme_font_size_override("font_size", UIConfig.font_normal)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	recipe_list.add_child(title)
	# Fragment exchange button
	var fragment_count: int = Inventory.get_count("recipe_fragment")
	if fragment_count > 0:
		var exchange_btn := Button.new()
		exchange_btn.text = "兑换丹方（碎片 %d/3）" % fragment_count
		exchange_btn.add_theme_font_size_override("font_size", UIConfig.font_small)
		if fragment_count < 3:
			exchange_btn.disabled = true
		else:
			exchange_btn.pressed.connect(_exchange_fragment)
			exchange_btn.add_theme_color_override("font_color", Color(1.0, 0.9, 0.3))
		recipe_list.add_child(exchange_btn)
	for recipe_id in AlchemyManager.recipes:
		if not AlchemyManager.is_recipe_unlocked(recipe_id):
			continue
		var recipe := AlchemyManager.get_recipe(recipe_id)
		var mats: Array = recipe["materials"]
		var name_a: String = ItemDB.get_item_display_name(mats[0]) if ItemDB.is_beast_material(mats[0]) else ItemDB.get_herb(mats[0]).get("name", "?")
		var name_b: String = ItemDB.get_item_display_name(mats[1]) if ItemDB.is_beast_material(mats[1]) else ItemDB.get_herb(mats[1]).get("name", "?")
		var prof_name := AlchemyManager.get_proficiency_name(recipe_id)
		var btn := Button.new()
		if AlchemyManager.is_discovered(recipe_id):
			btn.text = "%s [%s] = %s + %s" % [recipe.get("name", ""), prof_name, name_a, name_b]
		else:
			btn.text = "%s [%s] = ??? + ???" % [recipe.get("name", ""), prof_name]
		btn.add_theme_font_size_override("font_size", UIConfig.font_small)
		var rid: String = recipe_id
		if AlchemyManager.is_discovered(recipe_id):
			btn.pressed.connect(func(): _auto_fill_recipe(rid))
		recipe_list.add_child(btn)

func _auto_fill_recipe(recipe_id: String) -> void:
	var recipe := AlchemyManager.get_recipe(recipe_id)
	var mats: Array = recipe["materials"]
	_slot_a = ""
	_slot_b = ""
	for item_id in Inventory.get_all_items():
		if ItemDB.is_beast_material(item_id):
			if item_id == mats[0] and _slot_a == "":
				_slot_a = item_id
				_quality_a = -1
			elif item_id == mats[1] and _slot_b == "":
				_slot_b = item_id
				_quality_b = -1
		elif ":" in item_id and not item_id.begins_with("elixir:"):
			var parts: PackedStringArray = item_id.split(":")
			var herb_id: String = parts[0]
			var quality := int(parts[1])
			if herb_id == mats[0] and _slot_a == "":
				_slot_a = herb_id
				_quality_a = quality
			elif herb_id == mats[1] and _slot_b == "":
				_slot_b = herb_id
				_quality_b = quality
	_update_slots()

func _exchange_fragment() -> void:
	if not Inventory.has_item("recipe_fragment", 3):
		return
	var locked: Array = []
	for recipe_id in AlchemyManager.recipes:
		if not AlchemyManager.is_recipe_unlocked(recipe_id):
			locked.append(recipe_id)
	if locked.is_empty():
		_set_result("已全部解锁！", Color(0.6, 0.6, 0.6))
		return
	Inventory.remove_item("recipe_fragment", 3)
	var picked: String = locked[randi() % locked.size()]
	AlchemyManager.unlock_recipe(picked)
	var recipe := AlchemyManager.get_recipe(picked)
	_set_result("解锁新丹方：%s！" % recipe.get("name", picked), Color(1.0, 0.9, 0.3))
	_update_recipe_book()

func _unhandled_input(event: InputEvent) -> void:
	if not panel.visible:
		return
	if event.is_action_pressed("pause"):
		_close()
		get_viewport().set_input_as_handled()
