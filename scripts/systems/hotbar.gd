extends Node

signal selection_changed(index: int)
signal slot_changed(index: int, item_id: String)

const SLOT_COUNT: int = 8

var slots: Array = []
var selected: int = 0

func _ready() -> void:
	slots.resize(SLOT_COUNT)
	slots.fill("")
	slots[0] = "hoe"
	slots[1] = "watering_can"

func _unhandled_input(event: InputEvent) -> void:
	for i in range(SLOT_COUNT):
		if event.is_action_pressed("hotbar_%d" % (i + 1)):
			select(i)
			return
	if event is InputEventMouseButton:
		if event.pressed:
			if event.button_index == MOUSE_BUTTON_WHEEL_UP:
				select(posmod(selected - 1, SLOT_COUNT))
			elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				select(posmod(selected + 1, SLOT_COUNT))

func select(index: int) -> void:
	selected = clampi(index, 0, SLOT_COUNT - 1)
	selection_changed.emit(selected)

func get_selected_item() -> String:
	return slots[selected]

func set_slot(index: int, item_id: String) -> void:
	slots[index] = item_id
	slot_changed.emit(index, item_id)

func find_empty_slot() -> int:
	for i in range(SLOT_COUNT):
		if slots[i] == "":
			return i
	return -1

func add_to_hotbar(item_id: String) -> bool:
	for i in range(SLOT_COUNT):
		if slots[i] == item_id:
			return true
	var idx := find_empty_slot()
	if idx == -1:
		return false
	set_slot(idx, item_id)
	return true

func get_save_data() -> Dictionary:
	return {"slots": slots.duplicate(), "selected": selected}

func load_save_data(data: Dictionary) -> void:
	var saved_slots: Array = data.get("slots", [])
	slots = []
	for i in range(SLOT_COUNT):
		if i < saved_slots.size():
			slots.append(str(saved_slots[i]))
		else:
			slots.append("")
	selected = data.get("selected", 0)
