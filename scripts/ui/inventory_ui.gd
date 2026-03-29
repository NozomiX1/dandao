extends CanvasLayer

const BEAST_ITEM_NAMES := {
	"beast_lingtu_fur": "灵兔毛",
	"beast_huoque_feather": "火雀羽",
	"beast_hangui_shell": "龟甲片",
}

@onready var panel: PanelContainer = $Panel
@onready var item_list: VBoxContainer = $Panel/MarginContainer/VBoxContainer/ScrollContainer/ItemList
@onready var close_btn: Button = $Panel/MarginContainer/VBoxContainer/CloseBtn

func _ready() -> void:
	panel.visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	EventBus.inventory_requested.connect(_open)
	close_btn.pressed.connect(_close)

func _open() -> void:
	panel.visible = true
	_refresh()

func _close() -> void:
	panel.visible = false

func _refresh() -> void:
	for child in item_list.get_children():
		child.queue_free()

	var herbs: Array = []
	var elixirs: Array = []
	var others: Array = []

	for item_id in Inventory.get_all_items():
		var count: int = Inventory.get_count(item_id)
		if count <= 0:
			continue
		if item_id.begins_with("elixir:"):
			elixirs.append(item_id)
		elif ":" in item_id:
			herbs.append(item_id)
		else:
			others.append(item_id)

	if not herbs.is_empty():
		_add_header("— 草药 —")
		for item_id in herbs:
			var parts: PackedStringArray = item_id.split(":")
			var herb := ItemDB.get_herb(parts[0])
			var quality_name := ItemDB.get_quality_name(int(parts[1]))
			var count: int = Inventory.get_count(item_id)
			_add_row("%s (%s)" % [herb.get("name", parts[0]), quality_name], "x%d" % count)

	if not elixirs.is_empty():
		_add_header("— 丹药 —")
		for item_id in elixirs:
			var parts: PackedStringArray = item_id.split(":")
			var recipe := AlchemyManager.get_recipe(parts[1])
			var quality_name := ItemDB.get_quality_name(int(parts[2]))
			var count: int = Inventory.get_count(item_id)
			_add_row("%s (%s)" % [recipe.get("name", parts[1]), quality_name], "x%d" % count)

	var beast_mats: Array = []
	var misc: Array = []
	for item_id in others:
		if item_id.begins_with("beast_"):
			beast_mats.append(item_id)
		else:
			misc.append(item_id)

	if not beast_mats.is_empty():
		_add_header("— 灵兽材料 —")
		for item_id in beast_mats:
			var count: int = Inventory.get_count(item_id)
			_add_row(_item_display_name(item_id), "x%d" % count)

	if not misc.is_empty():
		_add_header("— 工具/种子 —")
		for item_id in misc:
			var count: int = Inventory.get_count(item_id)
			var display_name: String = item_id
			if ItemDB.is_seed(item_id):
				var herb_id := ItemDB.get_herb_id_from_seed(item_id)
				var herb := ItemDB.get_herb(herb_id)
				display_name = herb.get("name", herb_id) + "种子"
			_add_row(display_name, "x%d" % count)

	if herbs.is_empty() and elixirs.is_empty() and others.is_empty():
		_add_header("背包为空")

func _item_display_name(item_id: String) -> String:
	return BEAST_ITEM_NAMES.get(item_id, item_id)

func _add_header(text: String) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", UIConfig.font_large)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	item_list.add_child(label)

func _add_row(name_text: String, count_text: String) -> void:
	var row := HBoxContainer.new()
	var name_label := Label.new()
	name_label.text = name_text
	name_label.add_theme_font_size_override("font_size", UIConfig.font_normal)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_label)
	var count_label := Label.new()
	count_label.text = count_text
	count_label.add_theme_font_size_override("font_size", UIConfig.font_normal)
	count_label.add_theme_color_override("font_color", Color(0.8, 0.8, 0.6))
	row.add_child(count_label)
	item_list.add_child(row)

func _unhandled_input(event: InputEvent) -> void:
	if not panel.visible:
		return
	if event.is_action_pressed("pause"):
		_close()
		get_viewport().set_input_as_handled()
