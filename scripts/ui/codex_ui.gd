extends CanvasLayer

@onready var panel: PanelContainer = $Panel
@onready var herb_tab: Button = $Panel/MarginContainer/VBoxContainer/TopBar/HerbTab
@onready var recipe_tab: Button = $Panel/MarginContainer/VBoxContainer/TopBar/RecipeTab
@onready var beast_tab: Button = $Panel/MarginContainer/VBoxContainer/TopBar/BeastTab
@onready var completion_label: Label = $Panel/MarginContainer/VBoxContainer/TopBar/CompletionLabel
@onready var entry_list: VBoxContainer = $Panel/MarginContainer/VBoxContainer/ScrollContainer/EntryList
@onready var close_btn: Button = $Panel/MarginContainer/VBoxContainer/CloseBtn

var _current_tab: String = "herbs"

func _ready() -> void:
	panel.visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	herb_tab.pressed.connect(func(): _switch_tab("herbs"))
	recipe_tab.pressed.connect(func(): _switch_tab("recipes"))
	beast_tab.pressed.connect(func(): _switch_tab("beasts"))
	close_btn.pressed.connect(_close)

func _open() -> void:
	get_tree().paused = true
	panel.visible = true
	_switch_tab(_current_tab)

func _close() -> void:
	panel.visible = false
	get_tree().paused = false

func _switch_tab(tab: String) -> void:
	_current_tab = tab
	herb_tab.disabled = (tab == "herbs")
	recipe_tab.disabled = (tab == "recipes")
	beast_tab.disabled = (tab == "beasts")
	_update_completion()
	_refresh_list()

func _update_completion() -> void:
	var comp := CodexManager.get_completion()
	completion_label.text = "%d/%d" % [comp["discovered"], comp["total"]]

func _refresh_list() -> void:
	for child in entry_list.get_children():
		child.queue_free()
	match _current_tab:
		"herbs":
			_show_herbs()
		"recipes":
			_show_recipes()
		"beasts":
			_show_beasts()

func _show_herbs() -> void:
	for herb_id in CodexManager.get_all_herb_ids():
		var label := RichTextLabel.new()
		label.bbcode_enabled = true
		label.fit_content = true
		label.add_theme_font_size_override("normal_font_size", UIConfig.font_normal)
		if CodexManager.discovered_herbs.has(herb_id):
			var herb := CodexManager.get_herb_data(herb_id)
			var elem: String = CodexManager.ELEMENT_NAMES.get(herb.get("element", ""), "")
			var seasons := CodexManager.get_season_text(herb.get("seasons", []))
			var source: String = "山野" if herb.get("wild_only", false) else "药田"
			var count: int = CodexManager.discovered_herbs[herb_id]["count"]
			label.text = "[b]%s[/b] [color=#aaaaaa][%s][/color]\n季节：%s | 产地：%s\n已采集 [color=#66ff77]%d[/color] 次" % [
				herb.get("name", ""), elem, seasons, source, count
			]
		else:
			label.text = "[color=#666666]??? — 未发现[/color]"
		entry_list.add_child(label)
		var sep := HSeparator.new()
		entry_list.add_child(sep)

func _show_recipes() -> void:
	for recipe_id in CodexManager.get_all_recipe_ids():
		var label := RichTextLabel.new()
		label.bbcode_enabled = true
		label.fit_content = true
		label.add_theme_font_size_override("normal_font_size", UIConfig.font_normal)
		if CodexManager.discovered_recipes.has(recipe_id):
			var recipe := CodexManager.get_recipe_data(recipe_id)
			var mats: Array = recipe.get("materials", [])
			var mat_names: Array = []
			for mat_id in mats:
				mat_names.append(ItemDB.get_item_display_name(mat_id))
			var effect_text := CodexManager.get_effect_text(recipe.get("effect", {}))
			var count: int = CodexManager.discovered_recipes[recipe_id]["count"]
			label.text = "[b]%s[/b]\n材料：%s\n效果：%s\n已炼制 [color=#66ff77]%d[/color] 次" % [
				recipe.get("name", ""),
				" + ".join(PackedStringArray(mat_names)),
				effect_text,
				count
			]
		else:
			label.text = "[color=#666666]??? — 未发现[/color]"
		entry_list.add_child(label)
		var sep := HSeparator.new()
		entry_list.add_child(sep)

func _show_beasts() -> void:
	for beast_id in CodexManager.get_all_beast_ids():
		var label := RichTextLabel.new()
		label.bbcode_enabled = true
		label.fit_content = true
		label.add_theme_font_size_override("normal_font_size", UIConfig.font_normal)
		if CodexManager.discovered_beasts.has(beast_id):
			var beast := CodexManager.get_beast_data(beast_id)
			var elem: String = CodexManager.ELEMENT_NAMES.get(beast.get("element", ""), "")
			var drops: Array = beast.get("drops", [])
			var drop_names: Array = []
			for drop in drops:
				var drop_item: String = drop.get("item", "")
				drop_names.append(ItemDB.get_item_display_name(drop_item))
			var count: int = CodexManager.discovered_beasts[beast_id]["count"]
			label.text = "[b]%s[/b] [color=#aaaaaa][%s][/color]\n生命: %d | 攻: %d | 防: %d\n掉落：%s\n已击败 [color=#66ff77]%d[/color] 次" % [
				beast.get("name", ""), elem,
				beast.get("hp", 0), beast.get("atk", 0), beast.get("def", 0),
				"、".join(PackedStringArray(drop_names)),
				count
			]
		else:
			label.text = "[color=#666666]??? — 未发现[/color]"
		entry_list.add_child(label)
		var sep := HSeparator.new()
		entry_list.add_child(sep)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("codex"):
		if panel.visible:
			_close()
		else:
			_open()
		get_viewport().set_input_as_handled()
	elif panel.visible and event.is_action_pressed("pause"):
		_close()
		get_viewport().set_input_as_handled()
