extends Node

signal floor_started(floor_num: int, floor_name: String)
signal event_started(event: Dictionary)
@warning_ignore("unused_signal")
signal event_completed
signal floor_completed(floor_num: int, floor_loot: Array)
signal realm_exited(loot: Array, reason: String)

var realms: Dictionary = {}

var realm_active: bool = false
var current_realm: String = ""
var current_floor: int = 0
var max_floors: int = 0
var realm_loot: Array = []
var floor_loot: Array = []

var floor_events: Array = []
var current_event_index: int = -1
var spring_used: bool = false
var battle_occurred: bool = false
var boss_pending: bool = false

func _ready() -> void:
	_load_data()

func _load_data() -> void:
	var file := FileAccess.open("res://data/realms.json", FileAccess.READ)
	realms = JSON.parse_string(file.get_as_text())

func enter_realm(realm_id: String) -> void:
	current_realm = realm_id
	var realm: Dictionary = realms[realm_id]
	max_floors = int(realm["floors"])
	current_floor = 0
	realm_loot = []
	spring_used = false
	battle_occurred = false
	realm_active = true
	EventBus.realm_entered.emit(realm_id)
	advance_floor()

func advance_floor() -> void:
	current_floor += 1
	floor_loot = []
	floor_events = generate_events(current_floor - 1)
	current_event_index = -1
	var realm: Dictionary = realms[current_realm]
	var floor_name := "%s 第%d层" % [realm["name"], current_floor]
	floor_started.emit(current_floor, floor_name)

func generate_events(floor_index: int) -> Array:
	var events: Array = []
	var pool: Array = []
	pool.append({"type": "battle", "weight": 35})
	pool.append({"type": "gather", "weight": 30})
	if not spring_used:
		pool.append({"type": "spring", "weight": 15})
	pool.append({"type": "treasure", "weight": 10})
	pool.append({"type": "trap", "weight": 10})

	for i in range(2):
		var picked := _weighted_pick(pool)
		events.append({"type": picked})
		if picked == "spring":
			spring_used = true
			pool = pool.filter(func(e: Dictionary): return e["type"] != "spring")

	if current_floor >= max_floors and not battle_occurred:
		var has_battle := false
		for e in events:
			if e["type"] == "battle":
				has_battle = true
				break
		if not has_battle:
			events[0] = {"type": "battle"}

	for e in events:
		if e["type"] == "battle":
			battle_occurred = true
			break

	var realm: Dictionary = realms[current_realm]
	var floor_cfg: Dictionary = realm["floor_config"][floor_index]
	for e in events:
		e["floor_config"] = floor_cfg

	return events

func _weighted_pick(pool: Array) -> String:
	var total_weight: int = 0
	for entry in pool:
		total_weight += int(entry["weight"])
	var roll := randi() % total_weight
	var cumulative: int = 0
	for entry in pool:
		cumulative += int(entry["weight"])
		if roll < cumulative:
			return entry["type"]
	return pool[0]["type"]

func start_next_event() -> void:
	current_event_index += 1
	if current_event_index >= floor_events.size():
		if is_final_floor() and not boss_pending:
			var realm: Dictionary = realms[current_realm]
			var boss_id: String = realm.get("boss_id", "")
			if boss_id != "":
				boss_pending = true
				var boss_event := {"type": "boss", "boss_id": boss_id}
				event_started.emit(boss_event)
				return
		floor_completed.emit(current_floor, floor_loot)
		return
	var event: Dictionary = floor_events[current_event_index]
	event_started.emit(event)

func on_event_complete() -> void:
	start_next_event()

func add_loot(item_id: String, count: int = 1) -> void:
	for entry in floor_loot:
		if entry["item"] == item_id:
			entry["count"] += count
			_add_to_realm_loot(item_id, count)
			return
	floor_loot.append({"item": item_id, "count": count})
	_add_to_realm_loot(item_id, count)

func _add_to_realm_loot(item_id: String, count: int) -> void:
	for entry in realm_loot:
		if entry["item"] == item_id:
			entry["count"] += count
			return
	realm_loot.append({"item": item_id, "count": count})

func retreat() -> void:
	_grant_loot(realm_loot)
	var loot_copy := realm_loot.duplicate(true)
	EventBus.realm_exited_signal.emit("retreat")
	_reset()
	realm_exited.emit(loot_copy, "retreat")

func on_defeat() -> void:
	var total_items: int = 0
	for entry in realm_loot:
		total_items += int(entry["count"])
	var to_remove := int(ceil(total_items * 0.5))
	var indices: Array = []
	for i in range(realm_loot.size()):
		for j in range(int(realm_loot[i]["count"])):
			indices.append(i)
	indices.shuffle()
	for k in range(mini(to_remove, indices.size())):
		var idx: int = indices[k]
		realm_loot[idx]["count"] -= 1
	realm_loot = realm_loot.filter(func(e: Dictionary): return int(e["count"]) > 0)
	_grant_loot(realm_loot)
	var loot_copy := realm_loot.duplicate(true)
	EventBus.realm_exited_signal.emit("defeat")
	_reset()
	realm_exited.emit(loot_copy, "defeat")

func _grant_loot(loot: Array) -> void:
	for entry in loot:
		var item_id: String = entry["item"]
		var count: int = int(entry["count"])
		Inventory.add_item(item_id, count)
		if ItemDB.is_beast_material(item_id):
			AlchemyManager.check_material_unlocks(item_id)

func _reset() -> void:
	realm_active = false
	current_realm = ""
	current_floor = 0
	max_floors = 0
	realm_loot = []
	floor_loot = []
	floor_events = []
	current_event_index = -1
	spring_used = false
	battle_occurred = false
	boss_pending = false

func is_final_floor() -> bool:
	return current_floor >= max_floors
