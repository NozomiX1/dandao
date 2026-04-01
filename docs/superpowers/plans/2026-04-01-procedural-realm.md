# Procedural Secret Realm Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace the fixed 3-floor secret realm with a 7-layer roguelike node map where players choose their path through branching routes of battles, gathering, events, and a final boss.

**Architecture:** SecretRealmManager gains map generation logic (node graph with edges). A new RealmMapUI draws the node map and handles selection. A new RealmEventUI handles text-choice events. The scene controller (secret_realm.gd) becomes a thin event dispatcher. Data files expanded with layer configs and event definitions.

**Tech Stack:** Godot 4.6, GDScript, JSON data files, CanvasLayer UI with draw_* for node map rendering.

**Spec:** `docs/superpowers/specs/2026-04-01-procedural-realm-design.md`

---

## File Structure

| Action | File | Responsibility |
|--------|------|----------------|
| Modify | `data/realms.json` | Expand to 7-layer config with per-layer beast/gather pools and allowed node types |
| Create | `data/realm_events.json` | Event node content: descriptions, options, outcomes |
| Modify | `scripts/systems/secret_realm_manager.gd` | Map generation, node state tracking, node selection, event dispatch |
| Create | `scripts/ui/realm_map_ui.gd` | Node map drawing + click interaction |
| Create | `scripts/ui/realm_event_ui.gd` | Text event panel with option buttons |
| Modify | `scripts/ui/realm_ui.gd` | Adapt from floor-completion to node-completion panel |
| Modify | `scripts/maps/secret_realm.gd` | Simplify to event executor, integrate map UI |
| Modify | `scenes/maps/secret_realm.tscn` | Add RealmMapUI and RealmEventUI nodes |

---

### Task 1: Update realm data for 7-layer system

**Files:**
- Modify: `data/realms.json`
- Create: `data/realm_events.json`

- [ ] **Step 1: Rewrite realms.json with 7-layer config**

Replace the entire file content:

```json
{
  "lingquan": {
    "name": "灵泉山",
    "layers": 7,
    "boss_id": "shimoguai",
    "nodes_per_layer": [2, 3, 3, 3, 2, 2, 1],
    "layer_config": [
      {
        "beast_pool": ["lingtu", "tulingsu"],
        "gather_pool": ["qingzhi", "chiyan"],
        "gather_quality_min": 0,
        "gather_quality_max": 1,
        "allowed_types": ["battle", "gather", "event", "spring", "treasure"]
      },
      {
        "beast_pool": ["lingtu", "huoque", "tulingsu"],
        "gather_pool": ["chiyan", "houtu", "zi_lingzhi"],
        "gather_quality_min": 1,
        "gather_quality_max": 2,
        "allowed_types": ["battle", "gather", "event", "spring", "treasure", "trap", "elite"]
      },
      {
        "beast_pool": ["huoque", "hangui", "jinfeng"],
        "gather_pool": ["zi_lingzhi", "jiuyang", "hanbinglian"],
        "gather_quality_min": 2,
        "gather_quality_max": 3,
        "allowed_types": ["battle", "gather", "event", "trap", "elite"]
      }
    ]
  }
}
```

Notes: `layer_config` has 3 entries shared by layer pairs: layers 1-2 use config[0], layers 3-4 use config[1], layers 5-6 use config[2]. Layer 7 (boss) doesn't need a config.

- [ ] **Step 2: Create realm_events.json**

```json
{
  "sanxiu_encounter": {
    "name": "遇到散修",
    "description": "一名散修在前方修炼，注意到了你的到来。",
    "options": [
      {
        "text": "切磋一番",
        "type": "battle_reward",
        "reward": {"type": "exp", "amount": 30}
      },
      {
        "text": "互通有无",
        "type": "item",
        "reward": {"type": "random_herb", "count": 1}
      },
      {
        "text": "各走各路",
        "type": "nothing"
      }
    ]
  },
  "ancient_stele": {
    "name": "残碑参悟",
    "description": "路边立着一块刻满古文的残碑，隐隐散发灵力波动。",
    "options": [
      {
        "text": "参悟碑文",
        "type": "gamble",
        "success_chance": 0.7,
        "success_reward": {"type": "exp", "amount": 40},
        "fail_penalty": {"type": "damage", "percent": 20}
      },
      {
        "text": "抄录碑文",
        "type": "item",
        "reward": {"type": "recipe_fragment", "count": 1}
      },
      {
        "text": "不理会",
        "type": "nothing"
      }
    ]
  },
  "spirit_fruit_tree": {
    "name": "灵果树",
    "description": "发现一棵结满果实的灵果树，果实散发诱人香气。",
    "options": [
      {
        "text": "摘取果实",
        "type": "gamble",
        "success_chance": 0.6,
        "success_reward": {"type": "heal", "percent": 30},
        "fail_penalty": {"type": "battle"}
      },
      {
        "text": "在树下修炼",
        "type": "reward",
        "reward": {"type": "exp", "amount": 20}
      },
      {
        "text": "离开",
        "type": "nothing"
      }
    ]
  },
  "fog_fork": {
    "name": "迷雾岔路",
    "description": "浓雾弥漫，前方隐约有两条小径。",
    "options": [
      {
        "text": "左边小径",
        "type": "gamble",
        "success_chance": 0.5,
        "success_reward": {"type": "gold", "amount_min": 30, "amount_max": 60},
        "fail_penalty": {"type": "damage", "amount": 25}
      },
      {
        "text": "右边小径",
        "type": "gamble",
        "success_chance": 0.6,
        "success_reward": {"type": "random_herb", "count": 1},
        "fail_penalty": {"type": "damage", "amount": 15}
      },
      {
        "text": "原地等雾散",
        "type": "nothing"
      }
    ]
  },
  "wounded_beast": {
    "name": "受伤的灵兽",
    "description": "一只受伤的灵兽蜷缩在角落，警惕地看着你。",
    "options": [
      {
        "text": "用丹药救治",
        "type": "spend_item",
        "cost": {"type": "any_elixir", "count": 1},
        "reward": {"type": "beast_material", "count": 2}
      },
      {
        "text": "趁虚击杀",
        "type": "item",
        "reward": {"type": "beast_material", "count": 1}
      },
      {
        "text": "绕道而行",
        "type": "nothing"
      }
    ]
  }
}
```

- [ ] **Step 3: Commit**

```bash
git add data/realms.json data/realm_events.json
git commit -m "feat: expand realm data for 7-layer node map system"
```

---

### Task 2: Rewrite SecretRealmManager with map generation

**Files:**
- Modify: `scripts/systems/secret_realm_manager.gd`

This is the core task. The manager gains map generation, node tracking, and a new signal flow.

- [ ] **Step 1: Rewrite secret_realm_manager.gd**

Replace the entire file:

```gdscript
extends Node

signal map_generated(realm_name: String)
signal node_selected(layer: int, index: int, node: Dictionary)
signal node_completed(node: Dictionary, layer_loot: Array)
signal realm_exited(loot: Array, reason: String)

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
	_generate_map()
	EventBus.realm_entered.emit(realm_id)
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
	current_layer = layer
	current_node_index = index
	layer_loot = []
	visited_nodes.append({"layer": layer, "index": index})
	var node: Dictionary = realm_map[layer][index]
	node_selected.emit(layer, index, node)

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
	var keys: Array = realm_events.keys()
	return keys[randi() % keys.size()]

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
```

- [ ] **Step 2: Verify no syntax errors**

Open the Godot editor or run a quick parse check. The script should load without errors.

- [ ] **Step 3: Commit**

```bash
git add scripts/systems/secret_realm_manager.gd
git commit -m "feat: rewrite SecretRealmManager with node map generation"
```

---

### Task 3: Create RealmMapUI (node map drawing + interaction)

**Files:**
- Create: `scripts/ui/realm_map_ui.gd`

This UI draws the 7-layer node map using `_draw()` calls, handles mouse click to select reachable nodes, and integrates with SecretRealmManager.

- [ ] **Step 1: Create realm_map_ui.gd**

```gdscript
extends CanvasLayer

const NODE_RADIUS := 12
const LAYER_SPACING := 36
const NODE_SPACING := 60
const MAP_MARGIN_TOP := 30
const MAP_MARGIN_BOTTOM := 40

const NODE_COLORS := {
	"battle": Color(0.9, 0.3, 0.3),
	"elite": Color(0.8, 0.2, 0.6),
	"gather": Color(0.3, 0.8, 0.3),
	"spring": Color(0.3, 0.7, 1.0),
	"treasure": Color(1.0, 0.85, 0.2),
	"trap": Color(0.9, 0.5, 0.1),
	"event": Color(0.7, 0.5, 1.0),
	"boss": Color(1.0, 0.15, 0.15),
}

const NODE_ICONS := {
	"battle": "剑",
	"elite": "骷",
	"gather": "草",
	"spring": "泉",
	"treasure": "宝",
	"trap": "险",
	"event": "？",
	"boss": "龙",
}

@onready var panel: PanelContainer = $Panel
@onready var map_canvas: Control = $Panel/MarginContainer/VBoxContainer/MapArea
@onready var title_label: Label = $Panel/MarginContainer/VBoxContainer/TitleLabel
@onready var info_label: Label = $Panel/MarginContainer/VBoxContainer/InfoLabel
@onready var retreat_btn: Button = $Panel/MarginContainer/VBoxContainer/RetreatBtn
@onready var loot_label: RichTextLabel = $Panel/MarginContainer/VBoxContainer/LootLabel

var _node_positions: Array = []  # Array of layers, each = Array of Vector2 (local to map_canvas)
var _reachable: Array = []       # Indices of reachable nodes in next layer

func _ready() -> void:
	panel.visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	retreat_btn.pressed.connect(_on_retreat)
	map_canvas.draw.connect(_on_map_draw)
	map_canvas.gui_input.connect(_on_map_input)
	SecretRealmManager.map_generated.connect(_on_map_generated)
	SecretRealmManager.node_completed.connect(_on_node_completed)

func _on_map_generated(realm_name: String) -> void:
	title_label.text = realm_name
	_calculate_positions()
	_update_reachable()
	_update_loot_display()
	_show()

func _on_node_completed(_node: Dictionary, _layer_loot: Array) -> void:
	_calculate_positions()
	_update_reachable()
	_update_loot_display()
	_show()

func _show() -> void:
	if SecretRealmManager.current_layer >= 0:
		info_label.text = "第%d层完成 — 选择下一个节点" % (SecretRealmManager.current_layer + 1)
	else:
		info_label.text = "选择起始节点"
	panel.visible = true
	get_tree().paused = true
	map_canvas.queue_redraw()

func hide_map() -> void:
	panel.visible = false
	get_tree().paused = false

func _calculate_positions() -> void:
	_node_positions = []
	var total_layers: int = SecretRealmManager.get_total_layers()
	var area_size: Vector2 = map_canvas.size
	for layer_i in range(total_layers):
		var layer_nodes: Array = SecretRealmManager.realm_map[layer_i]
		var count: int = layer_nodes.size()
		# Y: bottom = layer 0, top = layer N-1
		var y: float = area_size.y - MAP_MARGIN_BOTTOM - layer_i * LAYER_SPACING
		var positions: Array = []
		var total_width: float = (count - 1) * NODE_SPACING
		var start_x: float = (area_size.x - total_width) / 2.0
		for n in range(count):
			positions.append(Vector2(start_x + n * NODE_SPACING, y))
		_node_positions.append(positions)

func _update_reachable() -> void:
	var next_layer: int = SecretRealmManager.current_layer + 1
	if next_layer >= SecretRealmManager.get_total_layers():
		_reachable = []
		return
	_reachable = SecretRealmManager.get_reachable_nodes(next_layer)

func _update_loot_display() -> void:
	if SecretRealmManager.realm_loot.is_empty():
		loot_label.text = ""
	else:
		var text := "[color=#aaaaff]战利品：[/color]"
		for entry in SecretRealmManager.realm_loot:
			text += " %s x%d" % [ItemDB.get_item_display_name(entry["item"]), int(entry["count"])]
		loot_label.text = text

func _on_map_draw() -> void:
	var total_layers: int = SecretRealmManager.get_total_layers()

	# Draw edges first (below nodes)
	for layer_i in range(total_layers - 1):
		for edge in SecretRealmManager.realm_edges[layer_i]:
			var from_pos: Vector2 = _node_positions[layer_i][int(edge["from"])]
			var to_pos: Vector2 = _node_positions[layer_i + 1][int(edge["to"])]
			var edge_color := Color(0.4, 0.4, 0.4)
			# Highlight edges from current node to reachable
			if layer_i == SecretRealmManager.current_layer and int(edge["from"]) == SecretRealmManager.current_node_index:
				edge_color = Color(1.0, 1.0, 0.6, 0.8)
			map_canvas.draw_line(from_pos, to_pos, edge_color, 1.0)

	# Draw nodes
	for layer_i in range(total_layers):
		var layer_nodes: Array = SecretRealmManager.realm_map[layer_i]
		for n in range(layer_nodes.size()):
			var pos: Vector2 = _node_positions[layer_i][n]
			var node: Dictionary = layer_nodes[n]
			var node_type: String = node["type"]
			var base_color: Color = NODE_COLORS.get(node_type, Color.WHITE)

			var is_visited := SecretRealmManager.is_node_visited(layer_i, n)
			var is_reachable := (layer_i == SecretRealmManager.current_layer + 1) and _reachable.has(n)
			var is_current := (layer_i == SecretRealmManager.current_layer and n == SecretRealmManager.current_node_index)

			if is_visited and not is_current:
				base_color = base_color.darkened(0.5)
			elif is_reachable:
				# Pulsing highlight for reachable nodes
				base_color = base_color.lightened(0.2)

			# Node circle
			map_canvas.draw_circle(pos, NODE_RADIUS, base_color)

			# Border for reachable nodes
			if is_reachable:
				map_canvas.draw_arc(pos, NODE_RADIUS + 2, 0, TAU, 24, Color(1.0, 1.0, 0.6), 2.0)

			# Current node marker
			if is_current:
				map_canvas.draw_arc(pos, NODE_RADIUS + 2, 0, TAU, 24, Color.WHITE, 2.0)

			# Icon text
			var icon: String = NODE_ICONS.get(node_type, "?")
			map_canvas.draw_string(
				ThemeDB.fallback_font, pos + Vector2(-UIConfig.font_small * 0.3, UIConfig.font_small * 0.3),
				icon, HORIZONTAL_ALIGNMENT_LEFT, -1, UIConfig.font_small, Color.WHITE
			)

	# Layer labels on the left
	for layer_i in range(total_layers):
		if _node_positions[layer_i].is_empty():
			continue
		var y: float = _node_positions[layer_i][0].y
		var layer_text := "%d" % (layer_i + 1)
		map_canvas.draw_string(
			ThemeDB.fallback_font, Vector2(4, y + UIConfig.font_tiny * 0.3),
			layer_text, HORIZONTAL_ALIGNMENT_LEFT, -1, UIConfig.font_tiny, Color(0.6, 0.6, 0.6)
		)

func _on_map_input(event: InputEvent) -> void:
	if not event is InputEventMouseButton:
		return
	var mb: InputEventMouseButton = event as InputEventMouseButton
	if not mb.pressed or mb.button_index != MOUSE_BUTTON_LEFT:
		return

	var click_pos: Vector2 = mb.position
	var next_layer: int = SecretRealmManager.current_layer + 1
	if next_layer >= SecretRealmManager.get_total_layers():
		return

	# Check click against reachable node positions
	for idx in _reachable:
		var node_pos: Vector2 = _node_positions[next_layer][idx]
		if click_pos.distance_to(node_pos) <= NODE_RADIUS + 4:
			hide_map()
			SecretRealmManager.select_node(next_layer, idx)
			return

func _on_retreat() -> void:
	hide_map()
	SecretRealmManager.retreat()
	GameManager.change_scene("res://scenes/maps/wilderness.tscn", "spawn_from_homestead")

func _unhandled_input(event: InputEvent) -> void:
	if not panel.visible:
		return
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
```

- [ ] **Step 2: Commit**

```bash
git add scripts/ui/realm_map_ui.gd
git commit -m "feat: add RealmMapUI for node map drawing and selection"
```

---

### Task 4: Create RealmEventUI (text choice events)

**Files:**
- Create: `scripts/ui/realm_event_ui.gd`

Handles the `event` node type — displays description, options, and resolves outcomes.

- [ ] **Step 1: Create realm_event_ui.gd**

```gdscript
extends CanvasLayer

@onready var panel: PanelContainer = $Panel
@onready var title_label: Label = $Panel/MarginContainer/VBoxContainer/TitleLabel
@onready var desc_label: RichTextLabel = $Panel/MarginContainer/VBoxContainer/DescLabel
@onready var options_container: VBoxContainer = $Panel/MarginContainer/VBoxContainer/OptionsContainer
@onready var result_label: RichTextLabel = $Panel/MarginContainer/VBoxContainer/ResultLabel
@onready var close_btn: Button = $Panel/MarginContainer/VBoxContainer/CloseBtn

var _current_event_id: String = ""
var _resolved: bool = false

func _ready() -> void:
	panel.visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	close_btn.pressed.connect(_on_close)
	close_btn.visible = false

func show_event(event_id: String) -> void:
	_current_event_id = event_id
	_resolved = false
	var ev: Dictionary = SecretRealmManager.realm_events[event_id]
	title_label.text = ev["name"]
	desc_label.text = ev["description"]
	result_label.text = ""
	close_btn.visible = false

	# Clear old buttons
	for child in options_container.get_children():
		child.queue_free()

	# Create option buttons
	var options: Array = ev["options"]
	for i in range(options.size()):
		var opt: Dictionary = options[i]
		var btn := Button.new()
		btn.text = opt["text"]
		btn.add_theme_font_size_override("font_size", UIConfig.font_normal)
		var opt_index: int = i
		btn.pressed.connect(func(): _on_option_selected(opt_index))
		options_container.add_child(btn)

	panel.visible = true
	get_tree().paused = true

func _on_option_selected(index: int) -> void:
	if _resolved:
		return
	_resolved = true
	var ev: Dictionary = SecretRealmManager.realm_events[_current_event_id]
	var opt: Dictionary = ev["options"][index]

	# Hide option buttons
	for child in options_container.get_children():
		child.queue_free()

	var result_text := _resolve_option(opt)
	result_label.text = result_text
	close_btn.visible = true

func _resolve_option(opt: Dictionary) -> String:
	var opt_type: String = opt["type"]
	match opt_type:
		"nothing":
			return "[color=#888888]你选择了无视，继续前行。[/color]"
		"item":
			return _resolve_item_reward(opt["reward"])
		"reward":
			return _resolve_item_reward(opt["reward"])
		"battle_reward":
			# Trigger a battle, then grant reward on victory
			# For simplicity: grant exp directly (no actual battle for event nodes)
			var reward: Dictionary = opt["reward"]
			if reward["type"] == "exp":
				var amount: int = int(reward["amount"])
				CultivationManager.add_exp(amount)
				return "[color=#aaffaa]切磋获胜！获得修为 +%d[/color]" % amount
			return _resolve_item_reward(reward)
		"gamble":
			var chance: float = float(opt["success_chance"])
			if randf() < chance:
				return "[color=#aaffaa]成功！[/color]\n" + _resolve_reward(opt["success_reward"])
			else:
				return "[color=#ff6666]失败…[/color]\n" + _resolve_penalty(opt["fail_penalty"])
		"spend_item":
			# Check if player has any elixir
			var has_elixir := false
			for item_id in Inventory.items.keys():
				if item_id.begins_with("elixir:") and int(Inventory.items[item_id]) > 0:
					Inventory.remove_item(item_id, 1)
					has_elixir = true
					break
			if has_elixir:
				return "[color=#aaffaa]你用丹药救治了灵兽。[/color]\n" + _resolve_item_reward(opt["reward"])
			else:
				return "[color=#ff6666]你没有丹药可用…灵兽警惕地逃走了。[/color]"
	return ""

func _resolve_reward(reward: Dictionary) -> String:
	return _resolve_item_reward(reward)

func _resolve_item_reward(reward: Dictionary) -> String:
	var reward_type: String = reward["type"]
	match reward_type:
		"exp":
			var amount: int = int(reward["amount"])
			CultivationManager.add_exp(amount)
			return "[color=#aaffaa]获得修为 +%d[/color]" % amount
		"random_herb":
			var cfg: Dictionary = SecretRealmManager.get_layer_config_for(SecretRealmManager.current_layer)
			var pool: Array = cfg["gather_pool"]
			var herb_id: String = pool[randi() % pool.size()]
			var quality := randi_range(int(cfg["gather_quality_min"]), int(cfg["gather_quality_max"]))
			var item_key := herb_id + ":" + str(quality)
			var count: int = int(reward.get("count", 1))
			SecretRealmManager.add_loot(item_key, count)
			return "[color=#aaffaa]获得 %s x%d[/color]" % [ItemDB.get_item_display_name(item_key), count]
		"recipe_fragment":
			var count: int = int(reward.get("count", 1))
			SecretRealmManager.add_loot("recipe_fragment", count)
			return "[color=#aaffaa]获得 丹方碎片 x%d[/color]" % count
		"beast_material":
			var cfg: Dictionary = SecretRealmManager.get_layer_config_for(SecretRealmManager.current_layer)
			var beast_pool: Array = cfg["beast_pool"]
			var beast_id: String = beast_pool[randi() % beast_pool.size()]
			var beast_data: Dictionary = BattleManager.beasts.get(beast_id, {})
			var drops: Array = beast_data.get("drops", [])
			var count: int = int(reward.get("count", 1))
			if not drops.is_empty():
				var drop_id: String = drops[0]["item"]
				SecretRealmManager.add_loot(drop_id, count)
				return "[color=#aaffaa]获得 %s x%d[/color]" % [ItemDB.get_item_display_name(drop_id), count]
			return "[color=#888888]什么也没有获得。[/color]"
		"gold":
			var amount_min: int = int(reward.get("amount_min", reward.get("amount", 20)))
			var amount_max: int = int(reward.get("amount_max", reward.get("amount", 50)))
			var amount := randi_range(amount_min, amount_max)
			Inventory.add_gold(amount)
			return "[color=#ffdd55]获得 %d 灵石[/color]" % amount
		"heal":
			var percent: float = float(reward.get("percent", 30))
			var heal_amount := int(BattleManager.player_max_hp * percent / 100.0)
			BattleManager.player_hp = mini(BattleManager.player_hp + heal_amount, BattleManager.player_max_hp)
			return "[color=#55ddff]恢复生命 +%d[/color]" % heal_amount
	return ""

func _resolve_penalty(penalty: Dictionary) -> String:
	var pen_type: String = penalty["type"]
	match pen_type:
		"damage":
			var amount: int = 0
			if penalty.has("percent"):
				amount = int(BattleManager.player_max_hp * float(penalty["percent"]) / 100.0)
			else:
				amount = int(penalty.get("amount", 20))
			BattleManager.player_hp = maxi(BattleManager.player_hp - amount, 1)
			return "[color=#ff6666]受到 %d 点伤害[/color]" % amount
		"battle":
			# Trigger an actual battle with a random beast from current layer
			var cfg: Dictionary = SecretRealmManager.get_layer_config_for(SecretRealmManager.current_layer)
			var pool: Array = cfg["beast_pool"]
			var beast_id: String = pool[randi() % pool.size()]
			# We close the event UI and let secret_realm.gd handle the battle spawn
			_close_for_battle(beast_id)
			return "[color=#ff6666]灵兽守护者出现了！[/color]"
	return ""

var pending_battle_beast: String = ""

func _close_for_battle(beast_id: String) -> void:
	pending_battle_beast = beast_id
	panel.visible = false
	get_tree().paused = false
	# secret_realm.gd will check pending_battle_beast

func _on_close() -> void:
	panel.visible = false
	get_tree().paused = false
	SecretRealmManager.on_node_complete()

func _unhandled_input(event: InputEvent) -> void:
	if not panel.visible:
		return
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
```

- [ ] **Step 2: Commit**

```bash
git add scripts/ui/realm_event_ui.gd
git commit -m "feat: add RealmEventUI for text choice events in secret realm"
```

---

### Task 5: Rewrite realm_ui.gd for node-completion flow

**Files:**
- Modify: `scripts/ui/realm_ui.gd`

Change from floor-completion to node-completion. Show node loot, total loot, and a "view map" button instead of "continue".

- [ ] **Step 1: Rewrite realm_ui.gd**

```gdscript
extends CanvasLayer

@onready var panel: PanelContainer = $Panel
@onready var title_label: Label = $Panel/MarginContainer/VBoxContainer/TitleLabel
@onready var floor_loot_label: RichTextLabel = $Panel/MarginContainer/VBoxContainer/ScrollContainer/LootVBox/FloorLootLabel
@onready var total_loot_label: RichTextLabel = $Panel/MarginContainer/VBoxContainer/ScrollContainer/LootVBox/TotalLootLabel
@onready var continue_btn: Button = $Panel/MarginContainer/VBoxContainer/ButtonRow/ContinueBtn
@onready var retreat_btn: Button = $Panel/MarginContainer/VBoxContainer/ButtonRow/RetreatBtn

func _ready() -> void:
	panel.visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	SecretRealmManager.node_completed.connect(_on_node_completed)
	continue_btn.pressed.connect(_on_continue)
	retreat_btn.pressed.connect(_on_retreat)

func _on_node_completed(node: Dictionary, layer_loot: Array) -> void:
	# Don't show this panel for event nodes (they have their own UI)
	if node["type"] == "event":
		return

	get_tree().paused = true
	var node_name: String = _node_type_name(node["type"])
	var layer_num: int = SecretRealmManager.current_layer + 1
	title_label.text = "第%d层 %s 完成" % [layer_num, node_name]

	if layer_loot.is_empty():
		floor_loot_label.text = "本次无收获"
	else:
		var text := "[color=#aaffaa]本次获得：[/color]\n"
		for entry in layer_loot:
			text += "  %s x%d\n" % [ItemDB.get_item_display_name(entry["item"]), int(entry["count"])]
		floor_loot_label.text = text

	if SecretRealmManager.realm_loot.is_empty():
		total_loot_label.text = ""
	else:
		var text := "[color=#aaaaff]累计获得：[/color]\n"
		for entry in SecretRealmManager.realm_loot:
			text += "  %s x%d\n" % [ItemDB.get_item_display_name(entry["item"]), int(entry["count"])]
		total_loot_label.text = text

	var is_final := SecretRealmManager.current_layer >= SecretRealmManager.get_total_layers() - 1
	if is_final:
		continue_btn.visible = false
		retreat_btn.text = "带着战利品离开"
	else:
		continue_btn.visible = true
		continue_btn.text = "查看地图"
		retreat_btn.text = "带着战利品离开"

	panel.visible = true

func _on_continue() -> void:
	panel.visible = false
	get_tree().paused = false
	# Show the map UI — it listens to node_completed and will show itself

func _on_retreat() -> void:
	panel.visible = false
	get_tree().paused = false
	SecretRealmManager.retreat()
	GameManager.change_scene("res://scenes/maps/wilderness.tscn", "spawn_from_homestead")

func _node_type_name(node_type: String) -> String:
	match node_type:
		"battle": return "战斗"
		"elite": return "精英战"
		"gather": return "采集"
		"spring": return "灵泉"
		"treasure": return "宝箱"
		"trap": return "陷阱"
		"boss": return "Boss"
		_: return "事件"

func _unhandled_input(event: InputEvent) -> void:
	if not panel.visible:
		return
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
```

- [ ] **Step 2: Commit**

```bash
git add scripts/ui/realm_ui.gd
git commit -m "feat: adapt realm_ui.gd to node-completion flow"
```

---

### Task 6: Rewrite secret_realm.gd as thin event dispatcher

**Files:**
- Modify: `scripts/maps/secret_realm.gd`

Simplify to: listen for `node_selected`, dispatch to event handlers. No more floor/event-index tracking.

- [ ] **Step 1: Rewrite secret_realm.gd**

```gdscript
extends Node2D

const GATHERABLE_SCENE := preload("res://scenes/maps/gatherable.tscn")
const BEAST_SCENE := preload("res://scenes/maps/beast_entity.tscn")

const GATHER_POSITIONS: Array = [
	Vector2(100, 140), Vector2(180, 100), Vector2(260, 180),
	Vector2(140, 220), Vector2(220, 260), Vector2(300, 140),
]

@onready var floor_label: Label = $FloorLabel
@onready var gather_points: Node2D = $GatherPoints
@onready var realm_event_ui: CanvasLayer = $RealmEventUI

var _pending_gather_count: int = 0

func _ready() -> void:
	GameManager.place_player_at_spawn()
	SecretRealmManager.node_selected.connect(_on_node_selected)
	SecretRealmManager.realm_exited.connect(_on_realm_exited)
	EventBus.battle_ended.connect(_on_battle_ended)
	get_tree().node_removed.connect(_on_node_removed)
	if not SecretRealmManager.realm_active:
		SecretRealmManager.enter_realm("lingquan")
		TimeManager.hour = mini(TimeManager.hour + 3, TimeManager.DAY_END_HOUR - 1)
		TimeManager.time_changed.emit(TimeManager.hour, TimeManager.minute)
		TimeManager.phase_changed.emit(TimeManager.get_phase())

func _on_node_selected(_layer: int, _index: int, node: Dictionary) -> void:
	var node_type: String = node["type"]
	var cfg: Dictionary = SecretRealmManager.get_layer_config_for(SecretRealmManager.current_layer)
	floor_label.text = "%s 第%d层" % [SecretRealmManager.realms[SecretRealmManager.current_realm]["name"], SecretRealmManager.current_layer + 1]
	_clear_dynamic_content()
	_reset_player_position()

	match node_type:
		"battle":
			_spawn_realm_beast(cfg, false)
		"elite":
			_spawn_realm_beast(cfg, true)
		"gather":
			_spawn_realm_gatherables(cfg)
		"spring":
			_do_spring_heal()
		"treasure":
			_do_treasure(cfg)
		"trap":
			_do_trap()
		"event":
			var event_id: String = node.get("event_id", "")
			if event_id != "" and realm_event_ui:
				realm_event_ui.show_event(event_id)
		"boss":
			_spawn_boss(node.get("boss_id", ""))

func _spawn_realm_beast(cfg: Dictionary, is_elite: bool) -> void:
	var beast_pool: Array = cfg["beast_pool"]
	var beast_id: String = beast_pool[randi() % beast_pool.size()]
	var beast := BEAST_SCENE.instantiate()
	gather_points.add_child(beast)
	beast.setup(beast_id, Vector2(200, 140))
	if is_elite:
		# Boost elite beast stats
		BattleManager.call_deferred("_apply_elite_boost")

func _on_battle_ended(victory: bool) -> void:
	if not SecretRealmManager.realm_active:
		return
	if victory:
		for child in get_tree().get_nodes_in_group("beast"):
			child.queue_free()
		# Check if this was triggered by an event's gamble penalty
		if realm_event_ui and realm_event_ui.pending_battle_beast != "":
			realm_event_ui.pending_battle_beast = ""
			SecretRealmManager.on_node_complete()
		else:
			SecretRealmManager.on_node_complete()

func _spawn_realm_gatherables(cfg: Dictionary) -> void:
	var gather_pool: Array = cfg["gather_pool"]
	var quality_min: int = int(cfg["gather_quality_min"])
	var quality_max: int = int(cfg["gather_quality_max"])
	var count := randi_range(2, 3)
	_pending_gather_count = count
	var positions := GATHER_POSITIONS.duplicate()
	positions.shuffle()
	for i in range(count):
		var herb_id: String = gather_pool[randi() % gather_pool.size()]
		var quality := randi_range(quality_min, quality_max)
		var quality_names := ["common", "good", "superior", "supreme"]
		var gatherable := GATHERABLE_SCENE.instantiate()
		gather_points.add_child(gatherable)
		gatherable.setup(herb_id, quality_names[quality], positions[i])
		gatherable.realm_mode = true

func _on_node_removed(node: Node) -> void:
	if not SecretRealmManager.realm_active:
		return
	if node.is_in_group("gatherable"):
		call_deferred("_check_gather_complete")

func _check_gather_complete() -> void:
	var remaining := get_tree().get_nodes_in_group("gatherable").size()
	if remaining <= 0:
		SecretRealmManager.on_node_complete()

func _do_spring_heal() -> void:
	var heal_amount := int(BattleManager.player_max_hp * 0.5)
	BattleManager.player_hp = mini(BattleManager.player_hp + heal_amount, BattleManager.player_max_hp)
	var player := get_tree().get_first_node_in_group("player")
	if player:
		EventBus.show_floating_text.emit("灵泉恢复！生命 +%d" % heal_amount, player.position - Vector2(0, 16), Color(0.4, 0.9, 1.0))
	var timer := get_tree().create_timer(1.0)
	timer.timeout.connect(func(): SecretRealmManager.on_node_complete())

func _do_treasure(cfg: Dictionary) -> void:
	var player := get_tree().get_first_node_in_group("player")
	var pos := player.position - Vector2(0, 16) if player else Vector2(200, 180)
	var roll := randf()
	if roll < 0.33:
		var amount := randi_range(20, 50)
		Inventory.add_gold(amount)
		EventBus.show_floating_text.emit("发现宝箱！获得 %d灵石" % amount, pos, Color(1.0, 0.9, 0.3))
	elif roll < 0.66:
		var gather_pool: Array = cfg.get("gather_pool", ["qingzhi"])
		var herb_id: String = gather_pool[randi() % gather_pool.size()]
		var seed_id := "seed_" + herb_id
		SecretRealmManager.add_loot(seed_id, 1)
		var herb := ItemDB.get_herb(herb_id)
		EventBus.show_floating_text.emit("发现宝箱！获得 %s种子" % herb.get("name", herb_id), pos, Color(1.0, 0.9, 0.3))
	else:
		var gather_pool: Array = cfg.get("gather_pool", ["qingzhi"])
		var herb_id: String = gather_pool[randi() % gather_pool.size()]
		var item_key := herb_id + ":2"
		SecretRealmManager.add_loot(item_key, 1)
		var herb := ItemDB.get_herb(herb_id)
		EventBus.show_floating_text.emit("发现宝箱！获得 %s(上品)" % herb.get("name", herb_id), pos, Color(1.0, 0.9, 0.3))
	var timer := get_tree().create_timer(1.0)
	timer.timeout.connect(func(): SecretRealmManager.on_node_complete())

func _do_trap() -> void:
	var roll := randf()
	var player := get_tree().get_first_node_in_group("player")
	var pos := player.position - Vector2(0, 16) if player else Vector2(200, 180)
	if roll < 0.15:
		# Lucky: find something instead
		var amount := randi_range(10, 30)
		Inventory.add_gold(amount)
		EventBus.show_floating_text.emit("虚惊一场！捡到 %d灵石" % amount, pos, Color(1.0, 0.9, 0.3))
	else:
		var damage := randi_range(15, 30)
		BattleManager.player_hp = maxi(BattleManager.player_hp - damage, 1)
		EventBus.show_floating_text.emit("触发陷阱！受到 %d 伤害" % damage, pos, Color(1.0, 0.3, 0.3))
	var timer := get_tree().create_timer(1.0)
	timer.timeout.connect(func(): SecretRealmManager.on_node_complete())

func _spawn_boss(boss_id: String) -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player:
		EventBus.show_floating_text.emit("Boss出现！", player.position - Vector2(0, 16), Color(1.0, 0.3, 0.3))
	var beast := BEAST_SCENE.instantiate()
	gather_points.add_child(beast)
	beast.setup(boss_id, Vector2(200, 140))

func _clear_dynamic_content() -> void:
	for child in gather_points.get_children():
		child.queue_free()
	for child in get_tree().get_nodes_in_group("gatherable"):
		child.queue_free()
	for child in get_tree().get_nodes_in_group("beast"):
		child.queue_free()

func _reset_player_position() -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player:
		player.position = Vector2(200, 200)

func _on_realm_exited(_loot: Array, _reason: String) -> void:
	GameManager.change_scene("res://scenes/maps/wilderness.tscn", "spawn_from_homestead")
```

- [ ] **Step 2: Commit**

```bash
git add scripts/maps/secret_realm.gd
git commit -m "feat: simplify secret_realm.gd to node-based event dispatcher"
```

---

### Task 7: Add elite beast support to BattleManager

**Files:**
- Modify: `scripts/systems/battle_manager.gd`

Add a method to boost enemy stats for elite fights (HP x1.5, ATK x1.5, double drops).

- [ ] **Step 1: Read BattleManager to find where enemy is initialized**

Find the `start_battle` or `init_battle` method that sets `enemy_hp`, `enemy_data`, etc.

- [ ] **Step 2: Add `_apply_elite_boost()` method**

Add this method to `battle_manager.gd` (at the end, before any closing bracket):

```gdscript
func _apply_elite_boost() -> void:
	# Called after battle starts for elite encounters
	enemy_hp = int(ceil(enemy_hp * 1.5))
	enemy_data["hp"] = enemy_hp
	enemy_data["atk"] = int(ceil(float(enemy_data["atk"]) * 1.5))
	# Double drop counts for elite
	if enemy_data.has("drops"):
		for drop in enemy_data["drops"]:
			drop["count_min"] = int(drop.get("count_min", 1)) * 2
			drop["count_max"] = int(drop.get("count_max", 1)) * 2
```

- [ ] **Step 3: Commit**

```bash
git add scripts/systems/battle_manager.gd
git commit -m "feat: add elite beast stat boost for secret realm"
```

---

### Task 8: Update secret_realm.tscn with new UI nodes

**Files:**
- Modify: `scenes/maps/secret_realm.tscn`

Add RealmMapUI and RealmEventUI CanvasLayer nodes to the scene tree. Both are script-only CanvasLayers with child panels built in GDScript or defined in the .tscn.

- [ ] **Step 1: Read the current .tscn to understand ext_resource IDs**

The current file uses IDs like `1_realm`, `2_player`, etc. We need to add new ext_resources for the two new scripts.

- [ ] **Step 2: Add RealmMapUI to the scene**

Add these ext_resources at the top of the .tscn (after existing ones):

```
[ext_resource type="Script" path="res://scripts/ui/realm_map_ui.gd" id="14_mapui"]
[ext_resource type="Script" path="res://scripts/ui/realm_event_ui.gd" id="15_eventui"]
```

Add the RealmMapUI node tree (after RealmUI section, before end of file):

```
[node name="RealmMapUI" type="CanvasLayer" parent="."]
layer = 20
process_mode = 3
script = ExtResource("14_mapui")

[node name="Panel" type="PanelContainer" parent="RealmMapUI"]
anchors_preset = 15
anchor_right = 1.0
anchor_bottom = 1.0
offset_left = 20.0
offset_top = 10.0
offset_right = -20.0
offset_bottom = -10.0

[node name="MarginContainer" type="MarginContainer" parent="RealmMapUI/Panel"]
layout_mode = 2
theme_override_constants/margin_left = 8
theme_override_constants/margin_top = 6
theme_override_constants/margin_right = 8
theme_override_constants/margin_bottom = 6

[node name="VBoxContainer" type="VBoxContainer" parent="RealmMapUI/Panel/MarginContainer"]
layout_mode = 2
theme_override_constants/separation = 4

[node name="TitleLabel" type="Label" parent="RealmMapUI/Panel/MarginContainer/VBoxContainer"]
layout_mode = 2
horizontal_alignment = 1

[node name="InfoLabel" type="Label" parent="RealmMapUI/Panel/MarginContainer/VBoxContainer"]
layout_mode = 2
horizontal_alignment = 1

[node name="MapArea" type="Control" parent="RealmMapUI/Panel/MarginContainer/VBoxContainer"]
layout_mode = 2
custom_minimum_size = Vector2(0, 240)
size_flags_vertical = 3

[node name="LootLabel" type="RichTextLabel" parent="RealmMapUI/Panel/MarginContainer/VBoxContainer"]
layout_mode = 2
bbcode_enabled = true
fit_content = true
custom_minimum_size = Vector2(0, 16)

[node name="RetreatBtn" type="Button" parent="RealmMapUI/Panel/MarginContainer/VBoxContainer"]
layout_mode = 2
text = "带着战利品离开"
```

Add the RealmEventUI node tree:

```
[node name="RealmEventUI" type="CanvasLayer" parent="."]
layer = 21
process_mode = 3
script = ExtResource("15_eventui")

[node name="Panel" type="PanelContainer" parent="RealmEventUI"]
anchors_preset = 8
anchor_left = 0.5
anchor_top = 0.5
anchor_right = 0.5
anchor_bottom = 0.5
offset_left = -150.0
offset_top = -100.0
offset_right = 150.0
offset_bottom = 100.0

[node name="MarginContainer" type="MarginContainer" parent="RealmEventUI/Panel"]
layout_mode = 2
theme_override_constants/margin_left = 12
theme_override_constants/margin_top = 8
theme_override_constants/margin_right = 12
theme_override_constants/margin_bottom = 8

[node name="VBoxContainer" type="VBoxContainer" parent="RealmEventUI/Panel/MarginContainer"]
layout_mode = 2
theme_override_constants/separation = 6

[node name="TitleLabel" type="Label" parent="RealmEventUI/Panel/MarginContainer/VBoxContainer"]
layout_mode = 2
horizontal_alignment = 1

[node name="DescLabel" type="RichTextLabel" parent="RealmEventUI/Panel/MarginContainer/VBoxContainer"]
layout_mode = 2
bbcode_enabled = true
fit_content = true
custom_minimum_size = Vector2(0, 40)

[node name="OptionsContainer" type="VBoxContainer" parent="RealmEventUI/Panel/MarginContainer/VBoxContainer"]
layout_mode = 2
theme_override_constants/separation = 4

[node name="ResultLabel" type="RichTextLabel" parent="RealmEventUI/Panel/MarginContainer/VBoxContainer"]
layout_mode = 2
bbcode_enabled = true
fit_content = true

[node name="CloseBtn" type="Button" parent="RealmEventUI/Panel/MarginContainer/VBoxContainer"]
layout_mode = 2
text = "继续"
```

- [ ] **Step 3: Commit**

```bash
git add scenes/maps/secret_realm.tscn
git commit -m "feat: add RealmMapUI and RealmEventUI nodes to secret realm scene"
```

---

### Task 9: Wire up RealmMapUI "continue" flow from RealmUI

**Files:**
- Modify: `scripts/ui/realm_ui.gd`

The "查看地图" button needs to actually trigger the map UI to show. Since both UIs live in the scene tree, realm_ui.gd's `_on_continue` must signal the map to appear. The map already listens to `node_completed`, but after the loot panel closes, we need to re-show the map.

- [ ] **Step 1: Update realm_ui.gd to signal map re-show**

In `_on_continue()`, after hiding panel and unpausing, emit `node_completed` again so the map shows. But this is redundant — a simpler approach: have RealmMapUI also listen for `_on_continue` by adding a custom signal.

Add to `secret_realm_manager.gd`:

```gdscript
signal show_map_requested
```

Update `realm_ui.gd`'s `_on_continue`:

```gdscript
func _on_continue() -> void:
	panel.visible = false
	get_tree().paused = false
	SecretRealmManager.show_map_requested.emit()
```

Update `realm_map_ui.gd`'s `_ready`:

```gdscript
SecretRealmManager.show_map_requested.connect(_on_show_map_requested)
```

Add to `realm_map_ui.gd`:

```gdscript
func _on_show_map_requested() -> void:
	_calculate_positions()
	_update_reachable()
	_update_loot_display()
	_show()
```

- [ ] **Step 2: Commit**

```bash
git add scripts/systems/secret_realm_manager.gd scripts/ui/realm_ui.gd scripts/ui/realm_map_ui.gd
git commit -m "feat: wire up map re-show after node loot panel"
```

---

### Task 10: Handle event node battle-from-gamble flow

**Files:**
- Modify: `scripts/maps/secret_realm.gd`

When an event gamble triggers a battle (e.g., spirit fruit tree guardian), `realm_event_ui.pending_battle_beast` is set. secret_realm.gd needs to detect this and spawn the beast.

- [ ] **Step 1: Add a process check in secret_realm.gd**

Add to `_process()` or use a deferred check. Simplest: check after event UI hides.

Add this method to `secret_realm.gd`:

```gdscript
func _process(_delta: float) -> void:
	if realm_event_ui and realm_event_ui.pending_battle_beast != "":
		var beast_id: String = realm_event_ui.pending_battle_beast
		realm_event_ui.pending_battle_beast = ""
		_clear_dynamic_content()
		var beast := BEAST_SCENE.instantiate()
		gather_points.add_child(beast)
		beast.setup(beast_id, Vector2(200, 140))
```

- [ ] **Step 2: Commit**

```bash
git add scripts/maps/secret_realm.gd
git commit -m "feat: handle event-triggered battle spawn in secret realm"
```

---

### Task 11: Remove old exit zone and add retreat via map only

**Files:**
- Modify: `scripts/maps/secret_realm.gd`

The old `_create_exit_zone()` method creates a physical exit on the right side. In the node map system, retreat is done via the map UI buttons. Remove the old exit zone.

- [ ] **Step 1: Remove `_create_exit_zone()` from secret_realm.gd**

Delete the `_create_exit_zone()` method and remove the call in `_ready()`.

- [ ] **Step 2: Commit**

```bash
git add scripts/maps/secret_realm.gd
git commit -m "refactor: remove physical exit zone, retreat via map UI only"
```

---

### Task 12: Manual testing and polish

**Files:** All modified files

- [ ] **Step 1: Open Godot editor, reload project**

Project → Reload Current Project (since autoloads/scripts changed).

- [ ] **Step 2: Enter secret realm from wilderness**

1. Walk to 秘境入口
2. Press interact
3. Verify: node map appears with 7 layers, bottom-to-top layout
4. Verify: layer 1 nodes are highlighted as reachable

- [ ] **Step 3: Test node selection**

1. Click a reachable node
2. Verify: map hides, event executes (battle/gather/etc.)
3. After event completes, verify: loot panel shows
4. Click "查看地图", verify: map re-shows with next layer nodes reachable
5. Verify: visited nodes appear dimmed

- [ ] **Step 4: Test event nodes**

1. Play until you encounter a ❓ event node
2. Verify: event UI shows description and options
3. Click an option, verify: result text appears
4. Click "继续", verify: returns to map

- [ ] **Step 5: Test elite battle**

1. Reach layer 4+ and select an elite node
2. Verify: beast has boosted stats (HP x1.5, ATK x1.5)
3. Win battle, verify: drops are doubled

- [ ] **Step 6: Test boss layer**

1. Navigate to layer 7
2. Verify: only 1 node (boss), auto-reachable
3. Click, verify: boss spawns
4. Win, verify: loot panel with retreat-only option

- [ ] **Step 7: Test retreat and defeat**

1. Mid-run, click "带着战利品离开" on map or loot panel
2. Verify: returns to wilderness with all loot
3. New run: lose a battle, verify: lose 50% loot, return to wilderness

- [ ] **Step 8: Fix any issues found, commit**

```bash
git add -A
git commit -m "fix: polish procedural realm based on playtesting"
```

---

### Task 13: Update progress tracker

**Files:**
- Modify: `docs/progress.md`

- [ ] **Step 1: Update progress.md**

Mark "程序化秘境（房间拼接式生成）" as completed in Layer 3. Update Layer 3 percentage from 75% to ~80%.

- [ ] **Step 2: Commit**

```bash
git add docs/progress.md
git commit -m "docs: update progress tracker for procedural realm completion"
```
