extends Node

signal map_generated(realm_name: String)
signal node_selected(layer: int, index: int, node: Dictionary)
signal node_completed(node: Dictionary, layer_loot: Array)
signal realm_exited(loot: Array, reason: String)
signal show_map_requested

var realms: Dictionary = {}
var realm_events: Dictionary = {}

# --- Run state ---
var realm_active: bool = false
var current_realm: String = ""
var realm_map: Array = []       # Array of layers, each layer = Array of node dicts
var realm_edges: Array = []     # Array of layers, each = Array of edge dicts {from, to}
var current_layer: int = -1
var current_node_index: int = -1
var visited_nodes: Array = []   # Array of {layer, index}
var realm_loot: Array = []
var layer_loot: Array = []
var spring_count: int = 0
const MAX_SPRINGS := 2

# --- Miasma state ---
signal miasma_changed(value: int)
var miasma: int = 0
var miasma_enabled: bool = false

# --- Pending entry (set before scene change, consumed by secret_realm._ready) ---
var pending_realm: String = ""

func _ready() -> void:
	_load_data()

func _load_data() -> void:
	var file := FileAccess.open("res://data/realms.json", FileAccess.READ)
	realms = JSON.parse_string(file.get_as_text())
	file.close()
	var efile := FileAccess.open("res://data/realm_events.json", FileAccess.READ)
	realm_events = JSON.parse_string(efile.get_as_text())
	efile.close()

# =========== Enter / Exit ===========

func enter_realm(realm_id: String) -> void:
	current_realm = realm_id
	realm_loot = []
	layer_loot = []
	spring_count = 0
	current_layer = -1
	current_node_index = -1
	visited_nodes = []
	realm_active = true
	miasma = 0
	miasma_enabled = realms[realm_id].get("miasma", false)
	miasma_changed.emit(0)
	_generate_map()
	EventBus.realm_entered.emit(realm_id)
	# Auto-unlock 解瘴丹 recipe on first entry to duzhanglin
	if realm_id == "duzhanglin":
		AlchemyManager.unlock_recipe("jiezhang")
	var realm: Dictionary = realms[realm_id]
	map_generated.emit(realm["name"])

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

# =========== Node Selection ===========

func select_node(layer: int, index: int) -> void:
	var advancing_layer := miasma_enabled and layer > current_layer
	current_layer = layer
	current_node_index = index
	layer_loot = []
	visited_nodes.append({"layer": layer, "index": index})
	var node: Dictionary = realm_map[layer][index]
	node_selected.emit(layer, index, node)
	if advancing_layer:
		add_miasma_for_layer()

func on_node_complete() -> void:
	var node: Dictionary = realm_map[current_layer][current_node_index]
	node_completed.emit(node, layer_loot)

func get_reachable_nodes(layer: int) -> Array:
	# Returns indices of nodes in `layer` reachable from current position
	if layer == 0:
		# All layer-0 nodes are reachable at start
		var result: Array = []
		for i in range(realm_map[0].size()):
			result.append(i)
		return result
	if current_layer < 0:
		return []
	# Find edges from (current_layer, current_node_index) to layer
	var result: Array = []
	for edge in realm_edges[current_layer]:
		if int(edge["from"]) == current_node_index:
			result.append(int(edge["to"]))
	return result

func is_node_visited(layer: int, index: int) -> bool:
	for v in visited_nodes:
		if int(v["layer"]) == layer and int(v["index"]) == index:
			return true
	return false

func get_total_layers() -> int:
	return realm_map.size()

func get_layer_config_for(layer: int) -> Dictionary:
	var realm: Dictionary = realms[current_realm]
	var configs: Array = realm["layer_config"]
	var config_index := mini(layer / 2, configs.size() - 1)
	return configs[config_index]

func add_miasma_for_layer() -> void:
	if not miasma_enabled:
		return
	var realm: Dictionary = realms[current_realm]
	var amount: int = int(realm.get("miasma_per_layer", 0))
	_add_miasma(amount)

func add_miasma_for_node(node_type: String) -> void:
	if not miasma_enabled:
		return
	var realm: Dictionary = realms[current_realm]
	var per_node: Dictionary = realm.get("miasma_per_node", {})
	var amount: int = int(per_node.get(node_type, 0))
	_add_miasma(amount)

func reduce_miasma(amount: int) -> void:
	miasma = maxi(miasma - amount, 0)
	miasma_changed.emit(miasma)

func get_miasma_atk_penalty() -> float:
	if miasma >= 90:
		return 0.30
	elif miasma >= 60:
		return 0.20
	elif miasma >= 30:
		return 0.10
	return 0.0

func get_miasma_hp_tick_percent() -> float:
	if miasma >= 90:
		return 0.10
	elif miasma >= 60:
		return 0.05
	return 0.0

func _add_miasma(amount: int) -> void:
	if amount <= 0:
		return
	miasma = mini(miasma + amount, 100)
	miasma_changed.emit(miasma)

# =========== Loot ===========

func add_loot(item_id: String, count: int = 1) -> void:
	for entry in layer_loot:
		if entry["item"] == item_id:
			entry["count"] += count
			_add_to_realm_loot(item_id, count)
			return
	layer_loot.append({"item": item_id, "count": count})
	_add_to_realm_loot(item_id, count)

func _add_to_realm_loot(item_id: String, count: int) -> void:
	for entry in realm_loot:
		if entry["item"] == item_id:
			entry["count"] += count
			return
	realm_loot.append({"item": item_id, "count": count})

func _grant_loot(loot: Array) -> void:
	for entry in loot:
		var item_id: String = entry["item"]
		var count: int = int(entry["count"])
		Inventory.add_item(item_id, count)
		if ItemDB.is_beast_material(item_id):
			AlchemyManager.check_material_unlocks(item_id)

# =========== Map Generation ===========

func _generate_map() -> void:
	var realm: Dictionary = realms[current_realm]
	var layers_count: int = int(realm["layers"])
	var nodes_per: Array = realm["nodes_per_layer"]
	realm_map = []
	realm_edges = []

	# Generate nodes per layer
	for layer_i in range(layers_count):
		var node_count: int = int(nodes_per[layer_i])
		var layer_nodes: Array = []
		if layer_i == layers_count - 1:
			# Boss layer
			layer_nodes.append({"type": "boss", "boss_id": realm["boss_id"]})
		else:
			for _n in range(node_count):
				var node_type := _pick_node_type(layer_i, layers_count, layer_nodes)
				var node := {"type": node_type}
				if node_type == "event":
					node["event_id"] = _pick_random_event()
				layer_nodes.append(node)
		realm_map.append(layer_nodes)

	# Generate edges between adjacent layers
	for layer_i in range(layers_count - 1):
		var from_count: int = realm_map[layer_i].size()
		var to_count: int = realm_map[layer_i + 1].size()
		var edges: Array = _generate_layer_edges(from_count, to_count)
		realm_edges.append(edges)
	# Last layer has no outgoing edges
	realm_edges.append([])

func _pick_node_type(layer_i: int, total_layers: int, existing_nodes: Array) -> String:
	var realm: Dictionary = realms[current_realm]
	var configs: Array = realm["layer_config"]
	var config_index := mini(layer_i / 2, configs.size() - 1)
	var cfg: Dictionary = configs[config_index]
	var allowed: Array = cfg["allowed_types"]

	# Build weighted pool from allowed types
	var pool: Array = []
	var weights := {
		"battle": 30, "elite": 10, "gather": 25,
		"spring": 8, "treasure": 12, "trap": 5, "event": 15
	}
	for t in allowed:
		pool.append({"type": t, "weight": weights.get(t, 10)})

	# Constraints: no elite on layers 0-1
	if layer_i <= 1:
		pool = pool.filter(func(e: Dictionary): return e["type"] != "elite")
	# No trap on layer 0
	if layer_i == 0:
		pool = pool.filter(func(e: Dictionary): return e["type"] != "trap")
	# Spring limit
	if spring_count >= MAX_SPRINGS:
		pool = pool.filter(func(e: Dictionary): return e["type"] != "spring")
	# Avoid duplicate types in same layer
	var existing_types: Array = []
	for n in existing_nodes:
		existing_types.append(n["type"])
	pool = pool.filter(func(e: Dictionary): return not existing_types.has(e["type"]))
	# Layer 5 (index 5) should have at least one elite or trap — handled by pool bias
	if layer_i == total_layers - 2 and existing_nodes.is_empty():
		# Force elite or trap for first node of second-to-last layer
		var forced: Array = pool.filter(func(e: Dictionary): return e["type"] == "elite" or e["type"] == "trap")
		if not forced.is_empty():
			pool = forced

	if pool.is_empty():
		return "battle"

	var picked := _weighted_pick(pool)
	if picked == "spring":
		spring_count += 1
	return picked

func _weighted_pick(pool: Array) -> String:
	var total_weight: int = 0
	for entry in pool:
		total_weight += int(entry["weight"])
	if total_weight <= 0:
		return pool[0]["type"]
	var roll := randi() % total_weight
	var cumulative: int = 0
	for entry in pool:
		cumulative += int(entry["weight"])
		if roll < cumulative:
			return entry["type"]
	return pool[0]["type"]

func _pick_random_event() -> String:
	var realm: Dictionary = realms[current_realm]
	var pool: Array = realm.get("event_pool", realm_events.keys())
	return pool[randi() % pool.size()]

func _generate_layer_edges(from_count: int, to_count: int) -> Array:
	# Ensure every from-node has at least 1 out-edge, every to-node has at least 1 in-edge
	var edges: Array = []
	var to_covered: Array = []
	to_covered.resize(to_count)
	to_covered.fill(false)
	var from_covered: Array = []
	from_covered.resize(from_count)
	from_covered.fill(false)

	# Step 1: Ensure each from-node has at least one edge
	for f in range(from_count):
		# Connect to a "natural" target (proportional position), with slight randomness
		var base_t: int = clampi(roundi(float(f) / maxi(from_count - 1, 1) * (to_count - 1)), 0, to_count - 1)
		edges.append({"from": f, "to": base_t})
		from_covered[f] = true
		to_covered[base_t] = true

	# Step 2: Ensure each to-node has at least one in-edge
	for t in range(to_count):
		if to_covered[t]:
			continue
		var base_f: int = clampi(roundi(float(t) / maxi(to_count - 1, 1) * (from_count - 1)), 0, from_count - 1)
		edges.append({"from": base_f, "to": t})
		to_covered[t] = true

	# Step 3: Add a few random cross-edges for branching (30% chance per from-node)
	for f in range(from_count):
		if randf() < 0.3:
			var t := randi() % to_count
			var already := false
			for e in edges:
				if int(e["from"]) == f and int(e["to"]) == t:
					already = true
					break
			if not already:
				edges.append({"from": f, "to": t})

	return edges

# =========== Reset ===========

func _reset() -> void:
	realm_active = false
	current_realm = ""
	realm_map = []
	realm_edges = []
	current_layer = -1
	current_node_index = -1
	visited_nodes = []
	realm_loot = []
	layer_loot = []
	spring_count = 0
	miasma = 0
	miasma_enabled = false
