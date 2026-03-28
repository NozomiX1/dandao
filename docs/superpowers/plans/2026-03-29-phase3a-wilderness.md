# Phase 3A: Map System + Wilderness — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add scene transition between homestead and a new wilderness map where players explore to gather randomly-spawned herbs daily.

**Architecture:** New `WildernessManager` autoload handles daily herb spawning and collection state. `GameManager.change_scene()` provides scene transitions via exit zones. The wilderness map uses `Marker2D` candidate positions and spawns `Gatherable` nodes that reuse the zone interaction pattern.

**Tech Stack:** Godot 4.6, GDScript, 320x180 viewport, 16x16 tiles

---

### Task 1: Add `herb_collected` signal to EventBus

**Files:**
- Modify: `scripts/systems/event_bus.gd`

- [ ] **Step 1: Add the signal**

Add after the existing `game_saved` signal at line 11:

```gdscript
signal herb_collected(herb_id: String, quality: String)
```

The full file becomes:

```gdscript
extends Node

signal zone_entered(zone_name: String)
signal zone_exited(zone_name: String)
signal action_performed(action: String, tile: Vector2i)
signal market_requested
signal alchemy_requested
signal herb_shop_requested
signal meditate_requested
signal show_floating_text(text: String, world_pos: Vector2, color: Color)
signal game_saved
signal herb_collected(herb_id: String, quality: String)
```

- [ ] **Step 2: Commit**

```bash
git add scripts/systems/event_bus.gd
git commit -m "feat: add herb_collected signal to EventBus"
```

---

### Task 2: Add rare herbs to herbs.json

**Files:**
- Modify: `data/herbs.json`

- [ ] **Step 1: Add 3 rare herbs with `wild_only` flag**

Add these entries after the existing `jinfeng` entry in `data/herbs.json`:

```json
  "zi_lingzhi": {
    "name": "紫灵芝",
    "element": "wood",
    "grow_days": 0,
    "seed_cost": 0,
    "base_sale": 80,
    "seasons": ["spring", "summer"],
    "wild_only": true
  },
  "hanbinglian": {
    "name": "寒冰莲",
    "element": "water",
    "grow_days": 0,
    "seed_cost": 0,
    "base_sale": 90,
    "seasons": ["autumn", "winter"],
    "wild_only": true
  },
  "jiuyang": {
    "name": "九阳草",
    "element": "fire",
    "grow_days": 0,
    "seed_cost": 0,
    "base_sale": 100,
    "seasons": ["summer"],
    "wild_only": true
  }
```

`grow_days: 0` and `seed_cost: 0` because wild herbs cannot be planted. `wild_only: true` flags them as gather-only.

- [ ] **Step 2: Commit**

```bash
git add data/herbs.json
git commit -m "data: add 3 rare wild herbs (紫灵芝, 寒冰莲, 九阳草)"
```

---

### Task 3: Update ItemDB to handle wild herbs

**Files:**
- Modify: `scripts/systems/item_db.gd`

- [ ] **Step 1: Add helper methods for wild herbs**

Add these methods at the end of `scripts/systems/item_db.gd`:

```gdscript
func is_wild_only(herb_id: String) -> bool:
	var herb := get_herb(herb_id)
	return herb.get("wild_only", false)

func get_common_herb_ids() -> Array:
	var result: Array = []
	for herb_id in herbs:
		if not herbs[herb_id].get("wild_only", false):
			result.append(herb_id)
	return result

func get_rare_herb_ids() -> Array:
	var result: Array = []
	for herb_id in herbs:
		if herbs[herb_id].get("wild_only", false):
			result.append(herb_id)
	return result
```

- [ ] **Step 2: Commit**

```bash
git add scripts/systems/item_db.gd
git commit -m "feat: add wild herb helpers to ItemDB"
```

---

### Task 4: Create WildernessManager autoload

**Files:**
- Create: `scripts/systems/wilderness_manager.gd`
- Modify: `project.godot`

- [ ] **Step 1: Create the WildernessManager script**

Create `scripts/systems/wilderness_manager.gd`:

```gdscript
extends Node

signal items_refreshed

var active_items: Dictionary = {}  # "x,y" -> {herb_id: String, quality: String}
var collected_today: Array = []

const SPAWN_MIN: int = 4
const SPAWN_MAX: int = 6
const RARE_CHANCE: float = 0.3

const QUALITY_WEIGHTS := {
	"common": 0.50,
	"good": 0.30,
	"superior": 0.15,
	"supreme": 0.05,
}

func _ready() -> void:
	TimeManager.day_changed.connect(_on_day_changed)

func refresh(candidate_positions: Array) -> void:
	active_items.clear()
	collected_today.clear()
	var positions := candidate_positions.duplicate()
	positions.shuffle()
	var count := randi_range(SPAWN_MIN, SPAWN_MAX)
	var current_season := TimeManager.get_season()
	for i in range(mini(count, positions.size())):
		var pos: Vector2 = positions[i]
		var key := _pos_key(pos)
		var roll := randf()
		var herb_id: String
		var quality: String
		if roll < RARE_CHANCE:
			herb_id = _random_rare_herb(current_season)
			if herb_id == "":
				herb_id = _random_common_herb()
				quality = _random_quality()
			else:
				quality = "good"
		else:
			herb_id = _random_common_herb()
			quality = _random_quality()
		active_items[key] = {"herb_id": herb_id, "quality": quality}
	items_refreshed.emit()

func collect(pos: Vector2) -> Dictionary:
	var key := _pos_key(pos)
	if not active_items.has(key):
		return {}
	var item: Dictionary = active_items[key]
	active_items.erase(key)
	collected_today.append(key)
	var quality_index := _quality_name_to_index(item.quality)
	Inventory.add_herb(item.herb_id, quality_index)
	EventBus.herb_collected.emit(item.herb_id, item.quality)
	return item

func has_item_at(pos: Vector2) -> bool:
	return active_items.has(_pos_key(pos))

func get_item_at(pos: Vector2) -> Dictionary:
	return active_items.get(_pos_key(pos), {})

func _random_common_herb() -> String:
	var ids := ItemDB.get_common_herb_ids()
	return ids[randi() % ids.size()]

func _random_rare_herb(season: String) -> String:
	var ids := ItemDB.get_rare_herb_ids()
	var in_season: Array = []
	for herb_id in ids:
		var herb := ItemDB.get_herb(herb_id)
		var seasons: Array = herb.get("seasons", [])
		if seasons.has(season):
			in_season.append(herb_id)
	if in_season.is_empty():
		return ""
	return in_season[randi() % in_season.size()]

func _random_quality() -> String:
	var roll := randf()
	var cumulative := 0.0
	for q in QUALITY_WEIGHTS:
		cumulative += QUALITY_WEIGHTS[q]
		if roll <= cumulative:
			return q
	return "common"

func _quality_name_to_index(quality_name: String) -> int:
	match quality_name:
		"common": return 0
		"good": return 1
		"superior": return 2
		"supreme": return 3
		_: return 0

func _pos_key(pos: Vector2) -> String:
	return "%d,%d" % [int(pos.x), int(pos.y)]

func _on_day_changed(_day: int) -> void:
	# Refresh is triggered by the wilderness map script which passes candidate positions
	# We just clear here; the map script calls refresh() when it's loaded
	pass

func get_save_data() -> Dictionary:
	return {
		"active_items": active_items.duplicate(true),
		"collected_today": collected_today.duplicate(),
	}

func load_save_data(data: Dictionary) -> void:
	active_items = data.get("active_items", {})
	collected_today = data.get("collected_today", [])
```

- [ ] **Step 2: Register autoload in project.godot**

Add this line to the `[autoload]` section of `project.godot`, after the CultivationManager line:

```
WildernessManager="*res://scripts/systems/wilderness_manager.gd"
```

- [ ] **Step 3: Commit**

```bash
git add scripts/systems/wilderness_manager.gd project.godot
git commit -m "feat: add WildernessManager autoload for wilderness gathering"
```

---

### Task 5: Integrate WildernessManager into save/load

**Files:**
- Modify: `scripts/systems/save_manager.gd`
- Modify: `scripts/systems/game_manager.gd`

- [ ] **Step 1: Add wilderness to save_game()**

In `scripts/systems/save_manager.gd`, add `"wilderness"` to the data dictionary in `save_game()`. The full function becomes:

```gdscript
func save_game() -> void:
	var data := {
		"time": TimeManager.get_save_data(),
		"scene": GameManager.current_scene_path,
		"player": _get_player_data(),
		"inventory": Inventory.get_save_data(),
		"farm": FarmManager.get_save_data(),
		"hotbar": Hotbar.get_save_data(),
		"alchemy": AlchemyManager.get_save_data(),
		"cultivation": CultivationManager.get_save_data(),
		"wilderness": WildernessManager.get_save_data(),
	}
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify(data, "\t"))
	EventBus.game_saved.emit()
```

- [ ] **Step 2: Add wilderness to load in game_manager.gd**

In `scripts/systems/game_manager.gd`, add wilderness loading in `_ready()`. The full function becomes:

```gdscript
func _ready() -> void:
	if SaveManager.has_save():
		var data := SaveManager.load_game()
		TimeManager.load_save_data(data.get("time", {}))
		Inventory.load_save_data(data.get("inventory", {}))
		FarmManager.load_save_data(data.get("farm", {}))
		Hotbar.load_save_data(data.get("hotbar", {}))
		AlchemyManager.load_save_data(data.get("alchemy", {}))
		CultivationManager.load_save_data(data.get("cultivation", {}))
		WildernessManager.load_save_data(data.get("wilderness", {}))
```

- [ ] **Step 3: Commit**

```bash
git add scripts/systems/save_manager.gd scripts/systems/game_manager.gd
git commit -m "feat: integrate WildernessManager into save/load system"
```

---

### Task 6: Upgrade scene transition in GameManager

**Files:**
- Modify: `scripts/systems/game_manager.gd`

- [ ] **Step 1: Add spawn_id support to change_scene()**

Replace the existing `change_scene()` method and add a `pending_spawn_id` variable. The full file becomes:

```gdscript
extends Node

signal scene_changed(scene_name: String)

var current_scene_path: String = ""
var pending_spawn_id: String = ""

func _ready() -> void:
	if SaveManager.has_save():
		var data := SaveManager.load_game()
		TimeManager.load_save_data(data.get("time", {}))
		Inventory.load_save_data(data.get("inventory", {}))
		FarmManager.load_save_data(data.get("farm", {}))
		Hotbar.load_save_data(data.get("hotbar", {}))
		AlchemyManager.load_save_data(data.get("alchemy", {}))
		CultivationManager.load_save_data(data.get("cultivation", {}))
		WildernessManager.load_save_data(data.get("wilderness", {}))

func change_scene(path: String, spawn_id: String = "") -> void:
	pending_spawn_id = spawn_id
	current_scene_path = path
	get_tree().change_scene_to_file(path)
	scene_changed.emit(path)

func place_player_at_spawn() -> void:
	if pending_spawn_id == "":
		return
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		return
	var spawns := get_tree().get_first_node_in_group("spawns")
	if spawns == null:
		return
	var spawn := spawns.get_node_or_null(pending_spawn_id)
	if spawn:
		player.position = spawn.global_position
	pending_spawn_id = ""
```

`place_player_at_spawn()` is called from each map's `_ready()` — this avoids timing issues with `change_scene_to_file()` which defers the actual scene swap.

- [ ] **Step 2: Commit**

```bash
git add scripts/systems/game_manager.gd
git commit -m "feat: add spawn point support to GameManager scene transitions"
```

---

### Task 7: Create map exit zone script (generalized)

**Files:**
- Create: `scripts/maps/map_exit_zone.gd`

- [ ] **Step 1: Create the generalized map exit zone script**

The current `exit_zone.gd` hardcodes `market_requested`. Create a new generic version at `scripts/maps/map_exit_zone.gd`:

```gdscript
extends Area2D

@export var target_scene: String = ""
@export var target_spawn: String = ""
@export var label_text: String = ""
@export var label_direction: String = "↓"

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	_draw_visual()

func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		if target_scene != "":
			GameManager.change_scene(target_scene, target_spawn)

func _draw_visual() -> void:
	for child in get_children():
		if child is CollisionShape2D and child.shape is RectangleShape2D:
			var shape := child.shape as RectangleShape2D
			var bg := ColorRect.new()
			bg.size = shape.size
			bg.position = child.position - shape.size / 2
			bg.color = Color(0.8, 0.6, 0.2, 0.5)
			add_child(bg)
			var label := Label.new()
			label.text = label_text + " " + label_direction
			label.add_theme_font_size_override("font_size", 9)
			label.add_theme_color_override("font_color", Color.WHITE)
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			label.position = child.position - shape.size / 2 + Vector2(shape.size.x / 2 - 24, 1)
			add_child(label)
```

- [ ] **Step 2: Commit**

```bash
git add scripts/maps/map_exit_zone.gd
git commit -m "feat: create generalized map_exit_zone for scene transitions"
```

---

### Task 8: Create Gatherable node scene and script

**Files:**
- Create: `scripts/maps/gatherable.gd`
- Create: `scenes/maps/gatherable.tscn`

- [ ] **Step 1: Create the gatherable script**

Create `scripts/maps/gatherable.gd`:

```gdscript
extends Area2D

var herb_id: String = ""
var quality: String = ""
var world_pos: Vector2 = Vector2.ZERO

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_animate()

func setup(p_herb_id: String, p_quality: String, pos: Vector2) -> void:
	herb_id = p_herb_id
	quality = p_quality
	world_pos = pos
	position = pos
	var herb := ItemDB.get_herb(herb_id)
	var herb_name: String = herb.get("name", herb_id)
	var is_rare: bool = herb.get("wild_only", false)
	# Color sprite by rarity
	if is_rare:
		$Sprite2D.modulate = Color(0.8, 0.6, 1.0)  # purple tint for rare
	else:
		$Sprite2D.modulate = Color(0.6, 0.9, 0.5)  # green tint for common

func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		var herb := ItemDB.get_herb(herb_id)
		var herb_name: String = herb.get("name", herb_id)
		var is_rare: bool = herb.get("wild_only", false)
		var suffix := " (稀有)" if is_rare else ""
		EventBus.zone_entered.emit("采集:" + herb_name + suffix)

func _on_body_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		var herb := ItemDB.get_herb(herb_id)
		var herb_name: String = herb.get("name", herb_id)
		var is_rare: bool = herb.get("wild_only", false)
		var suffix := " (稀有)" if is_rare else ""
		EventBus.zone_exited.emit("采集:" + herb_name + suffix)

func interact() -> void:
	var item := WildernessManager.collect(world_pos)
	if item.is_empty():
		return
	var herb := ItemDB.get_herb(item.herb_id)
	var herb_name: String = herb.get("name", herb_id)
	var quality_name := ItemDB.get_quality_name(WildernessManager._quality_name_to_index(item.quality))
	var is_rare: bool = herb.get("wild_only", false)
	var color := Color(0.7, 0.5, 1.0) if is_rare else Color(0.5, 0.9, 0.4)
	EventBus.show_floating_text.emit("采集 %s(%s)" % [herb_name, quality_name], position - Vector2(0, 8), color)
	EventBus.zone_exited.emit("采集:" + herb_name)
	queue_free()

func _animate() -> void:
	var tween := create_tween().set_loops()
	tween.tween_property($Sprite2D, "position:y", -2.0, 0.8).set_trans(Tween.TRANS_SINE)
	tween.tween_property($Sprite2D, "position:y", 0.0, 0.8).set_trans(Tween.TRANS_SINE)
```

- [ ] **Step 2: Create the gatherable scene**

Create `scenes/maps/gatherable.tscn`. This must be built in the Godot editor since .tscn files are complex. The structure:

```
Gatherable (Area2D) — script: res://scripts/maps/gatherable.gd
  ├── Sprite2D — 4x4 white square texture (placeholder, positioned at origin)
  ├── CollisionShape2D — CircleShape2D, radius=6
```

Alternatively, create it programmatically with this minimal .tscn:

```tscn
[gd_scene load_steps=3 format=3]

[ext_resource type="Script" path="res://scripts/maps/gatherable.gd" id="1"]

[sub_resource type="CircleShape2D" id="1"]
radius = 6.0

[sub_resource type="PlaceholderTexture2D" id="2"]
size = Vector2(6, 6)

[node name="Gatherable" type="Area2D"]
collision_layer = 0
collision_mask = 1
script = ExtResource("1")

[node name="Sprite2D" type="Sprite2D" parent="."]
texture = SubResource("2")

[node name="CollisionShape2D" type="CollisionShape2D" parent="."]
shape = SubResource("1")
```

- [ ] **Step 3: Commit**

```bash
git add scripts/maps/gatherable.gd scenes/maps/gatherable.tscn
git commit -m "feat: create Gatherable node for wilderness herb collection"
```

---

### Task 9: Handle gatherable interaction in player.gd

**Files:**
- Modify: `scripts/player/player.gd`

- [ ] **Step 1: Add gather zone interaction**

In `player.gd`, the player already handles zone interactions for empty hand at line 103-113. The gatherable uses the zone_entered/exited pattern but needs a direct `interact()` call. The player already has raycast interaction at lines 149-151 that calls `interact()` on colliders. However, gatherables are `Area2D` not physics bodies, so raycasts won't hit them.

Instead, add a gathering check in the empty-hand zone interaction block. Modify the `_use_hotbar_item()` function's zone match (lines 103-113) to handle gather zones:

```gdscript
	# Zone-specific interactions (empty hand)
	if item_id == "":
		if _current_zone.begins_with("采集:"):
			_collect_nearby_gatherable()
			return
		match _current_zone:
			"丹房":
				EventBus.alchemy_requested.emit()
				return
			"药铺":
				EventBus.herb_shop_requested.emit()
				return
			"卧房":
				EventBus.meditate_requested.emit()
				return
```

Then add the `_collect_nearby_gatherable()` helper at the end of the file:

```gdscript
func _collect_nearby_gatherable() -> void:
	var gatherables := get_tree().get_nodes_in_group("gatherable")
	for g in gatherables:
		if g.has_method("interact") and position.distance_to(g.position) < 20.0:
			g.interact()
			return
```

- [ ] **Step 2: Update gatherable.gd to add to group**

In `scripts/maps/gatherable.gd`, add to the `_ready()` function after the existing lines:

```gdscript
func _ready() -> void:
	add_to_group("gatherable")
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_animate()
```

- [ ] **Step 3: Commit**

```bash
git add scripts/player/player.gd scripts/maps/gatherable.gd
git commit -m "feat: player can interact with gatherables via zone detection"
```

---

### Task 10: Create wilderness map script

**Files:**
- Create: `scripts/maps/wilderness.gd`

- [ ] **Step 1: Create the wilderness map script**

Create `scripts/maps/wilderness.gd`:

```gdscript
extends Node2D

const GATHERABLE_SCENE := preload("res://scenes/maps/gatherable.tscn")

var _candidate_positions: Array = []

func _ready() -> void:
	_load_candidate_positions()
	GameManager.place_player_at_spawn()
	_spawn_gatherables()
	TimeManager.day_changed.connect(_on_day_changed)
	WildernessManager.items_refreshed.connect(_spawn_gatherables)

func _load_candidate_positions() -> void:
	_candidate_positions.clear()
	var markers := $GatherPoints
	if markers == null:
		return
	for child in markers.get_children():
		if child is Marker2D:
			_candidate_positions.append(child.global_position)

func _spawn_gatherables() -> void:
	# Clear existing gatherables
	for child in get_tree().get_nodes_in_group("gatherable"):
		if child.is_inside_tree():
			child.queue_free()
	# If no active items, do initial refresh
	if WildernessManager.active_items.is_empty() and WildernessManager.collected_today.is_empty():
		WildernessManager.refresh(_candidate_positions)
		return  # refresh emits items_refreshed which calls this again
	# Spawn nodes for active items
	for key in WildernessManager.active_items:
		var parts: PackedStringArray = key.split(",")
		var pos := Vector2(float(parts[0]), float(parts[1]))
		var item: Dictionary = WildernessManager.active_items[key]
		var gatherable := GATHERABLE_SCENE.instantiate()
		add_child(gatherable)
		gatherable.setup(item.herb_id, item.quality, pos)

func _on_day_changed(_day: int) -> void:
	WildernessManager.refresh(_candidate_positions)
```

- [ ] **Step 2: Commit**

```bash
git add scripts/maps/wilderness.gd
git commit -m "feat: wilderness map script manages gatherable spawning"
```

---

### Task 11: Create wilderness map scene

**Files:**
- Create: `scenes/maps/wilderness.tscn`

- [ ] **Step 1: Create the wilderness scene in Godot editor**

This task must be done in the Godot editor. Create `scenes/maps/wilderness.tscn` with this structure:

```
Wilderness (Node2D) — script: res://scripts/maps/wilderness.gd
  ├── Background (ColorRect) — size 400x320, color #1a3320 (dark forest green)
  ├── Ground (TileMapLayer) — 25x20 tiles of grass/dirt/water terrain
  ├── Objects (TileMapLayer) — trees, rocks, bushes with collision
  ├── Above (TileMapLayer) — canopy overlay, z_index=1
  ├── GatherPoints (Node2D) — container for Marker2D candidate positions
  │   ├── Point1 (Marker2D) — position (48, 32)
  │   ├── Point2 (Marker2D) — position (112, 48)
  │   ├── Point3 (Marker2D) — position (176, 72)
  │   ├── Point4 (Marker2D) — position (240, 40)
  │   ├── Point5 (Marker2D) — position (304, 80)
  │   ├── Point6 (Marker2D) — position (64, 112)
  │   ├── Point7 (Marker2D) — position (144, 128)
  │   ├── Point8 (Marker2D) — position (208, 160)
  │   ├── Point9 (Marker2D) — position (288, 144)
  │   ├── Point10 (Marker2D) — position (352, 112)
  │   ├── Point11 (Marker2D) — position (80, 192)
  │   ├── Point12 (Marker2D) — position (160, 208)
  │   ├── Point13 (Marker2D) — position (240, 224)
  │   ├── Point14 (Marker2D) — position (320, 200)
  │   ├── Point15 (Marker2D) — position (48, 264)
  │   ├── Point16 (Marker2D) — position (128, 272)
  │   ├── Point17 (Marker2D) — position (208, 288)
  │   └── Point18 (Marker2D) — position (336, 272)
  ├── Spawns (Node2D) — group: "spawns"
  │   └── spawn_from_homestead (Marker2D) — position (376, 160) (right side)
  ├── ExitToHomestead (Area2D) — script: res://scripts/maps/map_exit_zone.gd
  │   │  exports: target_scene="res://scenes/maps/homestead.tscn"
  │   │           target_spawn="spawn_from_wilderness"
  │   │           label_text="回家"
  │   │           label_direction="→"
  │   └── CollisionShape2D — RectangleShape2D size(16, 320), position(400, 160)
  ├── Player (instance of res://scenes/player/player.tscn)
  ├── Camera2D (on Player, zoom=1, limits matching map size)
  ├── DayNight (CanvasModulate) — script: res://scripts/maps/day_night.gd
  ├── UI nodes — copy same UI layer structure as homestead:
  │   ├── HUD, ZoneLabel, DialogBox, PauseMenu, HotbarUI
  │   ├── DaySummary, FloatingText
  │   └── (NO Market, Alchemy, HerbShop, Meditate — not available in wilderness)
```

Key points:
- The 18 `Marker2D` gather points are spread across the map avoiding obstacle positions
- Exit zone on right edge leads back to homestead
- Player starts at right side (from homestead entrance) if spawning
- Camera limits: left=0, top=0, right=400, bottom=320
- The Spawns node must be in the "spawns" group for `GameManager.place_player_at_spawn()` to find it

- [ ] **Step 2: Commit**

```bash
git add scenes/maps/wilderness.tscn
git commit -m "feat: create wilderness map scene with gather points and exit zone"
```

---

### Task 12: Add exit zone to homestead for wilderness

**Files:**
- Modify: `scenes/maps/homestead.tscn`

- [ ] **Step 1: Add nodes to homestead in Godot editor**

Open `scenes/maps/homestead.tscn` in the editor and add:

1. **ExitToWilderness** (Area2D) under the root node:
   - Script: `res://scripts/maps/map_exit_zone.gd`
   - Export `target_scene`: `"res://scenes/maps/wilderness.tscn"`
   - Export `target_spawn`: `"spawn_from_homestead"`
   - Export `label_text`: `"灵山"`
   - Export `label_direction`: `"←"`
   - Child: `CollisionShape2D` with `RectangleShape2D` size (16, the height of the map), positioned at the **left edge** of the map

2. **Spawns** (Node2D) — add to group "spawns":
   - Child: `spawn_from_wilderness` (Marker2D) — positioned near the left edge of the map (where player appears when coming from wilderness)

3. Also add a `spawn_from_town` (Marker2D) under Spawns for future use — positioned near the right edge

- [ ] **Step 2: Update homestead script to call place_player_at_spawn**

The homestead scene likely doesn't have a dedicated script. Add a simple script or add the spawn placement call. If `scenes/maps/homestead.tscn` already has a script on the root node, add to its `_ready()`:

```gdscript
func _ready() -> void:
	GameManager.place_player_at_spawn()
```

If it doesn't have a script, create `scripts/maps/homestead.gd`:

```gdscript
extends Node2D

func _ready() -> void:
	GameManager.place_player_at_spawn()
```

And attach it to the root node of `homestead.tscn`.

- [ ] **Step 3: Commit**

```bash
git add scenes/maps/homestead.tscn scripts/maps/homestead.gd
git commit -m "feat: add wilderness exit zone and spawn points to homestead"
```

---

### Task 13: Handle save/load of current map

**Files:**
- Modify: `scripts/systems/save_manager.gd`
- Modify: `scripts/player/player.gd`

- [ ] **Step 1: Ensure current scene is saved**

The save_manager already saves `"scene": GameManager.current_scene_path`. Verify that `GameManager.current_scene_path` is set correctly. Currently it's only set in `change_scene()`, so on first load it will be `""`.

In `scripts/systems/game_manager.gd`, update `_ready()` to set the initial scene path if not loaded from save:

Add at the end of `_ready()`:

```gdscript
func _ready() -> void:
	if SaveManager.has_save():
		var data := SaveManager.load_game()
		TimeManager.load_save_data(data.get("time", {}))
		Inventory.load_save_data(data.get("inventory", {}))
		FarmManager.load_save_data(data.get("farm", {}))
		Hotbar.load_save_data(data.get("hotbar", {}))
		AlchemyManager.load_save_data(data.get("alchemy", {}))
		CultivationManager.load_save_data(data.get("cultivation", {}))
		WildernessManager.load_save_data(data.get("wilderness", {}))
		var saved_scene: String = data.get("scene", "")
		if saved_scene != "" and saved_scene != "res://scenes/maps/homestead.tscn":
			# Defer scene change to after tree is ready
			call_deferred("change_scene", saved_scene, "")
		else:
			current_scene_path = "res://scenes/maps/homestead.tscn"
	else:
		current_scene_path = "res://scenes/maps/homestead.tscn"
```

- [ ] **Step 2: Commit**

```bash
git add scripts/systems/game_manager.gd
git commit -m "feat: restore saved scene on game load"
```

---

### Task 14: Update ItemDB display name for wild herbs

**Files:**
- Modify: `scripts/systems/item_db.gd`

- [ ] **Step 1: Handle wild herb display in get_item_display_name**

The existing `get_item_display_name` already handles herbs via `if herbs.has(item_id)`. Wild herbs stored as `herb_id:quality` will also need handling. Currently herb items in inventory use the format `herb_id:quality_index` (e.g., `"zi_lingzhi:1"`). The existing code checks `herbs.has(item_id)` which won't match `"zi_lingzhi:1"`.

Check how `Inventory.add_herb()` works — it likely stores as `herb_id:quality`. The display name function needs to parse this. Looking at the existing code, herb items are stored as `herb_id:quality_index` format. The `get_item_display_name` function handles `herb_id` directly but not the compound key.

This should already work because the market UI and hotbar handle the compound key elsewhere. No changes needed if the existing pattern handles it. Verify by checking that `get_item_display_name` handles the `herb_id:quality` compound key format used by inventory.

If it doesn't, add handling. But since the existing system already displays herbs in hotbar and market, this should be fine.

- [ ] **Step 2: Commit (if changes were needed)**

```bash
git add scripts/systems/item_db.gd
git commit -m "feat: wild herb display names in ItemDB"
```

---

### Task 15: Test the full wilderness flow

**Files:** None (manual testing)

- [ ] **Step 1: Reload project in Godot editor**

Since new autoloads were added to `project.godot`, reload the project: Project → Reload Current Project.

- [ ] **Step 2: Test scene transition**

1. Run the game from homestead
2. Walk to the left edge of the homestead map
3. Verify: scene transitions to wilderness
4. Verify: player appears at the right side of wilderness (spawn_from_homestead position)

- [ ] **Step 3: Test gathering**

1. In wilderness, walk around to find glowing herb nodes
2. Walk near one — verify zone label shows herb name
3. Press interact with empty hand — verify herb is collected
4. Verify: floating text shows herb name and quality
5. Verify: herb appears in inventory
6. Verify: gatherable node disappears

- [ ] **Step 4: Test return**

1. Walk to the right edge of wilderness
2. Verify: scene transitions back to homestead
3. Verify: player appears at the left side of homestead

- [ ] **Step 5: Test daily refresh**

1. Collect all herbs in wilderness
2. Return to homestead, sleep (end day)
3. Go to wilderness again
4. Verify: new herbs have spawned at different positions

- [ ] **Step 6: Test save/load**

1. Collect some herbs in wilderness (not all)
2. Save game
3. Quit and reload
4. Go to wilderness
5. Verify: previously collected herbs are gone, uncollected ones remain

- [ ] **Step 7: Test rare herbs**

1. Play through multiple days, collecting herbs
2. Verify: approximately 30% of spawns are rare herbs (purple tint)
3. Verify: rare herbs are always "良品" quality
4. Verify: rare herbs respect seasonal availability

- [ ] **Step 8: Commit any fixes**

```bash
git add -A
git commit -m "fix: wilderness testing fixes"
```

- [ ] **Step 9: Final commit**

```bash
git add -A
git commit -m "feat: Phase 3A complete — wilderness map with random herb gathering"
```
