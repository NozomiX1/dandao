extends CanvasLayer

const SLOT_SIZE: int = 18
const SLOT_GAP: int = 2

@onready var container: HBoxContainer = $MarginContainer/HBoxContainer

func _ready() -> void:
	_build_slots()
	Hotbar.selection_changed.connect(_on_selection_changed)
	Hotbar.slot_changed.connect(_on_slot_changed)
	Inventory.inventory_changed.connect(_refresh_all)

func _build_slots() -> void:
	for i in range(Hotbar.SLOT_COUNT):
		var slot := PanelContainer.new()
		slot.custom_minimum_size = Vector2(SLOT_SIZE, SLOT_SIZE)
		slot.name = "Slot%d" % i
		var label := Label.new()
		label.name = "Label"
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", 6)
		slot.add_child(label)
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
	elif item_id == "hoe":
		label.text = "锄"
	elif item_id == "watering_can":
		label.text = "水"
	elif ItemDB.is_seed(item_id):
		var herb := ItemDB.get_herb(ItemDB.get_herb_id_from_seed(item_id))
		label.text = herb.get("name", "?").left(1)
	else:
		label.text = item_id.left(1)

func _update_selection() -> void:
	for i in range(Hotbar.SLOT_COUNT):
		var slot := container.get_child(i) as PanelContainer
		if i == Hotbar.selected:
			slot.modulate = Color(1.0, 1.0, 0.5)
		else:
			slot.modulate = Color(1.0, 1.0, 1.0)

func _on_selection_changed(_index: int) -> void:
	_update_selection()

func _on_slot_changed(index: int, _item_id: String) -> void:
	_update_slot(index)
