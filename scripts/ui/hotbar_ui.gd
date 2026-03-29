extends CanvasLayer

const SLOT_SIZE: int = 20
const COLOR_NORMAL := Color(0.15, 0.15, 0.2, 0.8)
const COLOR_SELECTED := Color(0.3, 0.3, 0.1, 0.9)
const BORDER_NORMAL := Color(0.4, 0.4, 0.5, 0.6)
const BORDER_SELECTED := Color(1.0, 0.9, 0.3, 1.0)

@onready var container: HBoxContainer = $MarginContainer/HBoxContainer
@onready var item_name_label: Label = $MarginContainer/ItemName

var _name_tween: Tween

func _ready() -> void:
	item_name_label.modulate.a = 0.0
	_build_slots()
	Hotbar.selection_changed.connect(_on_selection_changed)
	Hotbar.slot_changed.connect(_on_slot_changed)
	Inventory.inventory_changed.connect(_refresh_all)

func _make_style(bg_color: Color, border_color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg_color
	style.border_width_left = 1
	style.border_width_right = 1
	style.border_width_top = 1
	style.border_width_bottom = 1
	style.border_color = border_color
	style.content_margin_left = 1
	style.content_margin_right = 1
	style.content_margin_top = 1
	style.content_margin_bottom = 1
	return style

func _build_slots() -> void:
	for i in range(Hotbar.SLOT_COUNT):
		var slot := PanelContainer.new()
		slot.custom_minimum_size = Vector2(SLOT_SIZE, SLOT_SIZE)
		slot.name = "Slot%d" % i
		slot.add_theme_stylebox_override("panel", _make_style(COLOR_NORMAL, BORDER_NORMAL))

		# Label
		var label := Label.new()
		label.name = "Label"
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", UIConfig.font_small)
		slot.add_child(label)

		# Key number hint (top-left corner)
		var key_label := Label.new()
		key_label.name = "KeyHint"
		key_label.text = str(i + 1)
		key_label.add_theme_font_size_override("font_size", UIConfig.font_tiny)
		key_label.add_theme_color_override("font_color", Color(0.6, 0.6, 0.6, 0.5))
		key_label.position = Vector2(1, -1)
		key_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(key_label)

		container.add_child(slot)
	_refresh_all()

func _refresh_all() -> void:
	for i in range(Hotbar.SLOT_COUNT):
		_update_slot(i)
	_update_selection()

func _update_slot(index: int) -> void:
	var slot := container.get_child(index) as PanelContainer
	var label := slot.get_node("Label") as Label
	var item_id: String = Hotbar.slots[index]
	if item_id == "":
		label.text = ""
	elif item_id == "hoe" or item_id == "watering_can":
		label.text = "锄" if item_id == "hoe" else "水"
	elif ItemDB.is_seed(item_id):
		var count := Inventory.get_count(item_id)
		if count <= 0:
			Hotbar.set_slot(index, "")
			label.text = ""
			return
		var herb := ItemDB.get_herb(ItemDB.get_herb_id_from_seed(item_id))
		label.text = "%s%d" % [herb.get("name", "?").left(1), count]
	elif ItemDB.is_elixir(item_id):
		var count := Inventory.get_count(item_id)
		if count <= 0:
			Hotbar.set_slot(index, "")
			label.text = ""
			return
		var recipe_id: String = item_id.split(":")[1]
		var recipe := AlchemyManager.get_recipe(recipe_id)
		label.text = "%s%d" % [recipe.get("name", "?").left(1), count]
	else:
		label.text = item_id.left(1)

func _update_selection() -> void:
	for i in range(Hotbar.SLOT_COUNT):
		var slot := container.get_child(i) as PanelContainer
		var selected := (i == Hotbar.selected)
		if selected:
			slot.add_theme_stylebox_override("panel", _make_style(COLOR_SELECTED, BORDER_SELECTED))
		else:
			slot.add_theme_stylebox_override("panel", _make_style(COLOR_NORMAL, BORDER_NORMAL))

func _on_selection_changed(_index: int) -> void:
	_update_selection()
	_show_item_name()

func _show_item_name() -> void:
	var item_id: String = Hotbar.slots[Hotbar.selected]
	if item_id == "":
		item_name_label.text = ""
		return
	item_name_label.text = ItemDB.get_item_display_name(item_id)
	item_name_label.modulate.a = 1.0
	if _name_tween:
		_name_tween.kill()
	_name_tween = create_tween()
	_name_tween.tween_interval(1.2)
	_name_tween.tween_property(item_name_label, "modulate:a", 0.0, 0.4)

func _on_slot_changed(index: int, _item_id: String) -> void:
	_update_slot(index)
