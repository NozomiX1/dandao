# Phase 1A: Farming System + Market — Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Build Stardew Valley-style farming with hotbar tools, herb growing over multiple days, quality system, and a menu-based market for buying seeds and selling herbs.

**Architecture:** New FarmManager autoload tracks farm tile states. Hotbar UI manages tool/item selection. Player interact key dispatches to current hotbar item. Farm TileMapLayer renders crop visuals. TimeManager day_changed signal drives growth. Market is a full-screen CanvasLayer UI.

**Tech Stack:** Godot 4.6, GDScript, TileMapLayer, CanvasLayer UI, JSON data files

---

### Task 1: Herb Data + Item Database

**Files:**
- Create: `data/herbs.json`
- Create: `scripts/systems/item_db.gd`

**Step 1: Create herb data file**

```json
{
  "qingzhi": {
    "name": "青芝草",
    "element": "wood",
    "grow_days": 2,
    "seed_cost": 10,
    "base_sale": 25
  },
  "chiyan": {
    "name": "赤焰花",
    "element": "fire",
    "grow_days": 3,
    "seed_cost": 20,
    "base_sale": 45
  },
  "lingzhi": {
    "name": "灵芝",
    "element": "wood",
    "grow_days": 5,
    "seed_cost": 50,
    "base_sale": 120
  },
  "yangyan": {
    "name": "阳炎菇",
    "element": "fire",
    "grow_days": 2,
    "seed_cost": 15,
    "base_sale": 30
  },
  "yuehua": {
    "name": "月华草",
    "element": "water",
    "grow_days": 3,
    "seed_cost": 20,
    "base_sale": 40
  },
  "houtu": {
    "name": "厚土根",
    "element": "earth",
    "grow_days": 4,
    "seed_cost": 25,
    "base_sale": 60
  }
}
```

**Step 2: Create ItemDB autoload**

```gdscript
# scripts/systems/item_db.gd
extends Node

var herbs: Dictionary = {}

const QUALITY_NAMES := ["凡品", "良品", "上品", "极品"]
const QUALITY_MULTIPLIERS := [0.5, 0.75, 1.0, 1.5]

func _ready() -> void:
	_load_herbs()

func _load_herbs() -> void:
	var file := FileAccess.open("res://data/herbs.json", FileAccess.READ)
	herbs = JSON.parse_string(file.get_as_text())

func get_herb(herb_id: String) -> Dictionary:
	return herbs.get(herb_id, {})

func get_seed_id(herb_id: String) -> String:
	return "seed_" + herb_id

func get_herb_id_from_seed(seed_id: String) -> String:
	return seed_id.trim_prefix("seed_")

func is_seed(item_id: String) -> bool:
	return item_id.begins_with("seed_")

func get_quality_index(missed_days: int) -> int:
	# 0 missed = 3 (极品), 1 = 2 (上品), 2 = 1 (良品), 3+ = 0 (凡品)
	return clampi(3 - missed_days, 0, 3)

func get_quality_name(quality: int) -> String:
	return QUALITY_NAMES[clampi(quality, 0, 3)]

func get_sale_price(herb_id: String, quality: int) -> int:
	var herb := get_herb(herb_id)
	var base: int = herb.get("base_sale", 0)
	return int(base * QUALITY_MULTIPLIERS[clampi(quality, 0, 3)])

func get_item_display_name(item_id: String) -> String:
	if is_seed(item_id):
		var herb := get_herb(get_herb_id_from_seed(item_id))
		return herb.get("name", item_id) + "种子"
	if herbs.has(item_id):
		return herbs[item_id].get("name", item_id)
	if item_id == "hoe":
		return "锄头"
	if item_id == "watering_can":
		return "浇水壶"
	return item_id
```

**Step 3: Register ItemDB as autoload in project.godot**

Add: `ItemDB="*res://scripts/systems/item_db.gd"`

**Step 4: Commit**

```bash
git add data/herbs.json scripts/systems/item_db.gd project.godot
git commit -m "feat: add herb data and ItemDB autoload"
```

---

### Task 2: Inventory Rework + Spirit Stones

**Files:**
- Modify: `scripts/systems/inventory.gd`

**Step 1: Rework Inventory to support stacked items with quality**

The current Inventory uses simple `item_id -> count`. We need to support herbs with quality. Approach: herbs with quality are stored as `herb_id:quality_index` compound keys (e.g. `"qingzhi:3"` for 极品青芝草). Tools and seeds stay as simple IDs.

```gdscript
# scripts/systems/inventory.gd
extends Node

signal inventory_changed
signal gold_changed(amount: int)

var items: Dictionary = {}  # item_id -> count (seeds: "seed_qingzhi", herbs: "qingzhi:2")
var gold: int = 100  # 灵石, start with 100

func add_item(item_id: String, count: int = 1) -> void:
	items[item_id] = items.get(item_id, 0) + count
	inventory_changed.emit()

func remove_item(item_id: String, count: int = 1) -> bool:
	if items.get(item_id, 0) < count:
		return false
	items[item_id] -= count
	if items[item_id] <= 0:
		items.erase(item_id)
	inventory_changed.emit()
	return true

func get_count(item_id: String) -> int:
	return items.get(item_id, 0)

func has_item(item_id: String, count: int = 1) -> bool:
	return get_count(item_id) >= count

func add_herb(herb_id: String, quality: int, count: int = 1) -> void:
	var key := herb_id + ":" + str(quality)
	add_item(key, count)

func add_gold(amount: int) -> void:
	gold += amount
	gold_changed.emit(gold)

func spend_gold(amount: int) -> bool:
	if gold < amount:
		return false
	gold -= amount
	gold_changed.emit(gold)
	return true

func get_all_items() -> Dictionary:
	return items.duplicate()

func get_save_data() -> Dictionary:
	return {"items": items.duplicate(), "gold": gold}

func load_save_data(data: Dictionary) -> void:
	items = data.get("items", {})
	gold = data.get("gold", 100)
```

**Step 2: Update SaveManager to include inventory**

Read `scripts/systems/save_manager.gd`, edit `save_game()` to add:
```gdscript
"inventory": Inventory.get_save_data(),
```

And in GameManager `_ready()`, add after TimeManager load:
```gdscript
Inventory.load_save_data(data.get("inventory", {}))
```

**Step 3: Commit**

```bash
git add scripts/systems/inventory.gd scripts/systems/save_manager.gd scripts/systems/game_manager.gd
git commit -m "feat: rework inventory with quality herbs and spirit stones"
```

---

### Task 3: Hotbar System

**Files:**
- Create: `scripts/systems/hotbar.gd`
- Create: `scenes/ui/hotbar.tscn`
- Create: `scripts/ui/hotbar_ui.gd`

**Step 1: Create Hotbar autoload (data model)**

```gdscript
# scripts/systems/hotbar.gd
extends Node

signal selection_changed(index: int)
signal slot_changed(index: int, item_id: String)

const SLOT_COUNT: int = 8

var slots: Array[String] = []
var selected: int = 0

func _ready() -> void:
	slots.resize(SLOT_COUNT)
	slots.fill("")
	# Default tools
	slots[0] = "hoe"
	slots[1] = "watering_can"

func _unhandled_input(event: InputEvent) -> void:
	# Number keys 1-8
	for i in range(SLOT_COUNT):
		if event.is_action_pressed("hotbar_%d" % (i + 1)):
			select(i)
			return
	# Scroll wheel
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
	# Check if already in hotbar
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
	for i in range(mini(saved_slots.size(), SLOT_COUNT)):
		slots[i] = saved_slots[i]
	selected = data.get("selected", 0)
```

**Step 2: Create Hotbar UI scene**

```gdscript
# scripts/ui/hotbar_ui.gd
extends CanvasLayer

const SLOT_SIZE: int = 18
const SLOT_GAP: int = 2
const MARGIN: int = 4

@onready var container: HBoxContainer = $MarginContainer/HBoxContainer

func _ready() -> void:
	_build_slots()
	Hotbar.selection_changed.connect(_on_selection_changed)
	Hotbar.slot_changed.connect(_on_slot_changed)
	Inventory.inventory_changed.connect(_refresh_counts)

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

func _refresh_counts() -> void:
	_refresh_all()
```

Hotbar UI scene (scenes/ui/hotbar.tscn):
```
CanvasLayer (layer=10, script=hotbar_ui.gd)
└── MarginContainer (anchors_preset=7, bottom-center, margin_bottom=-4)
    └── HBoxContainer (separation=2)
```

**Step 3: Add input actions for hotbar_1 through hotbar_8**

Add to project.godot [input] section: hotbar_1 (key 1/49) through hotbar_8 (key 8/56).

**Step 4: Register Hotbar as autoload, add HotbarUI to homestead scene**

**Step 5: Commit**

```bash
git add scripts/systems/hotbar.gd scripts/ui/hotbar_ui.gd scenes/ui/hotbar.tscn project.godot scenes/maps/homestead.tscn
git commit -m "feat: add hotbar system with tool/item selection"
```

---

### Task 4: FarmManager Autoload

**Files:**
- Create: `scripts/systems/farm_manager.gd`

**Step 1: Create FarmManager**

```gdscript
# scripts/systems/farm_manager.gd
extends Node

signal tile_updated(pos: Vector2i, data: Dictionary)

# Farm tile states
enum TileState { NONE, TILLED, PLANTED, MATURE }

# pos -> {state, herb_id, growth_day, missed_days, watered_today}
var tiles: Dictionary = {}

func _ready() -> void:
	TimeManager.day_changed.connect(_on_day_changed)

func is_farmable(pos: Vector2i) -> bool:
	# Check if position is within herb garden zone
	# Will be called by player before tilling
	var world_pos := Vector2(pos.x * 16 + 8, pos.y * 16 + 8)
	var herb_garden := _get_herb_garden()
	if herb_garden == null:
		return false
	# Check if point is inside the Area2D
	for child in herb_garden.get_children():
		if child is CollisionShape2D:
			var shape := child.shape as RectangleShape2D
			var rect := Rect2(
				herb_garden.global_position + child.position - shape.size / 2,
				shape.size
			)
			return rect.has_point(world_pos)
	return false

func _get_herb_garden() -> Area2D:
	var zones := get_tree().get_first_node_in_group("herb_garden")
	return zones

func get_tile(pos: Vector2i) -> Dictionary:
	return tiles.get(pos, {})

func get_tile_state(pos: Vector2i) -> int:
	return tiles.get(pos, {}).get("state", TileState.NONE)

func till(pos: Vector2i) -> bool:
	if not is_farmable(pos):
		return false
	if get_tile_state(pos) != TileState.NONE:
		return false
	tiles[pos] = {"state": TileState.TILLED, "herb_id": "", "growth_day": 0, "missed_days": 0, "watered_today": false}
	tile_updated.emit(pos, tiles[pos])
	return true

func plant(pos: Vector2i, herb_id: String) -> bool:
	if get_tile_state(pos) != TileState.TILLED:
		return false
	var seed_id := ItemDB.get_seed_id(herb_id)
	if not Inventory.has_item(seed_id):
		return false
	Inventory.remove_item(seed_id)
	tiles[pos]["state"] = TileState.PLANTED
	tiles[pos]["herb_id"] = herb_id
	tiles[pos]["growth_day"] = 0
	tiles[pos]["missed_days"] = 0
	tiles[pos]["watered_today"] = false
	tile_updated.emit(pos, tiles[pos])
	return true

func water(pos: Vector2i) -> bool:
	var state := get_tile_state(pos)
	if state != TileState.PLANTED and state != TileState.MATURE:
		return false
	if tiles[pos]["watered_today"]:
		return false
	tiles[pos]["watered_today"] = true
	tile_updated.emit(pos, tiles[pos])
	return true

func harvest(pos: Vector2i) -> Dictionary:
	if get_tile_state(pos) != TileState.MATURE:
		return {}
	var tile_data: Dictionary = tiles[pos]
	var herb_id: String = tile_data["herb_id"]
	var quality := ItemDB.get_quality_index(tile_data["missed_days"])
	Inventory.add_herb(herb_id, quality)
	# Reset to tilled
	tiles[pos] = {"state": TileState.TILLED, "herb_id": "", "growth_day": 0, "missed_days": 0, "watered_today": false}
	tile_updated.emit(pos, tiles[pos])
	return {"herb_id": herb_id, "quality": quality}

func _on_day_changed(_day: int) -> void:
	for pos in tiles:
		var tile: Dictionary = tiles[pos]
		if tile["state"] == TileState.PLANTED:
			if not tile["watered_today"]:
				tile["missed_days"] += 1
			tile["growth_day"] += 1
			tile["watered_today"] = false
			# Check if mature
			var herb := ItemDB.get_herb(tile["herb_id"])
			if tile["growth_day"] >= herb.get("grow_days", 999):
				tile["state"] = TileState.MATURE
			tile_updated.emit(pos, tile)

func get_save_data() -> Dictionary:
	var save := {}
	for pos in tiles:
		var key := "%d,%d" % [pos.x, pos.y]
		save[key] = tiles[pos].duplicate()
	return save

func load_save_data(data: Dictionary) -> void:
	tiles.clear()
	for key in data:
		var parts := (key as String).split(",")
		var pos := Vector2i(int(parts[0]), int(parts[1]))
		tiles[pos] = data[key]
		tile_updated.emit(pos, tiles[pos])
```

**Step 2: Register FarmManager as autoload**

**Step 3: Commit**

```bash
git add scripts/systems/farm_manager.gd project.godot
git commit -m "feat: add FarmManager with till/plant/water/harvest logic"
```

---

### Task 5: Player Tool Interaction

**Files:**
- Modify: `scripts/player/player.gd`

**Step 1: Rework player interaction to use hotbar**

Replace the `_try_interact` method and add tool usage:

```gdscript
extends CharacterBody2D

const SPEED: float = 80.0
const TILE_SIZE: int = 16

@onready var sprite: Sprite2D = $Sprite2D
@onready var raycast: RayCast2D = $InteractionRaycast
@onready var tile_highlight: Sprite2D = $TileHighlight

var facing: Vector2 = Vector2.DOWN

func _ready() -> void:
	add_to_group("player")
	var save_data := SaveManager.load_game()
	var player_data: Dictionary = save_data.get("player", {})
	if player_data.has("x"):
		position = Vector2(player_data["x"], player_data["y"])

func _physics_process(_delta: float) -> void:
	var input := Vector2.ZERO
	input.x = Input.get_axis("move_left", "move_right")
	input.y = Input.get_axis("move_up", "move_down")

	if input != Vector2.ZERO:
		input = input.normalized()
		_update_facing(input)
		velocity = input * SPEED
	else:
		velocity = Vector2.ZERO

	move_and_slide()
	_update_tile_highlight()

func _update_facing(input: Vector2) -> void:
	if abs(input.x) > abs(input.y):
		facing = Vector2.RIGHT if input.x > 0 else Vector2.LEFT
	else:
		facing = Vector2.DOWN if input.y > 0 else Vector2.UP
	raycast.target_position = facing * TILE_SIZE

func get_faced_tile() -> Vector2i:
	var face_pos := position + facing * TILE_SIZE
	return Vector2i(
		int(floor(face_pos.x / TILE_SIZE)),
		int(floor(face_pos.y / TILE_SIZE))
	)

func _update_tile_highlight() -> void:
	var tile := get_faced_tile()
	tile_highlight.global_position = Vector2(tile.x * TILE_SIZE + TILE_SIZE / 2, tile.y * TILE_SIZE + TILE_SIZE / 2)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact"):
		_use_hotbar_item()

func _use_hotbar_item() -> void:
	var item_id := Hotbar.get_selected_item()
	var tile := get_faced_tile()

	match item_id:
		"hoe":
			if FarmManager.till(tile):
				EventBus.action_performed.emit("till", tile)
		"watering_can":
			if FarmManager.water(tile):
				EventBus.action_performed.emit("water", tile)
		_:
			if ItemDB.is_seed(item_id):
				var herb_id := ItemDB.get_herb_id_from_seed(item_id)
				if FarmManager.plant(tile, herb_id):
					EventBus.action_performed.emit("plant", tile)
			elif item_id == "":
				# Empty hand — try harvest
				var result := FarmManager.harvest(tile)
				if not result.is_empty():
					EventBus.action_performed.emit("harvest", tile)
			else:
				# Try object interaction (raycast)
				raycast.force_raycast_update()
				if raycast.is_colliding():
					var collider := raycast.get_collider()
					if collider.has_method("interact"):
						collider.interact()
```

**Step 2: Add action_performed signal to EventBus**

Add to `scripts/systems/event_bus.gd`:
```gdscript
signal action_performed(action: String, tile: Vector2i)
```

**Step 3: Commit**

```bash
git add scripts/player/player.gd scripts/systems/event_bus.gd
git commit -m "feat: player uses hotbar tools on faced tile"
```

---

### Task 6: Farm Tile Visuals

**Files:**
- Create: `scripts/maps/farm_tiles.gd`

**Step 1: Create farm tile visual manager**

This script goes on a new TileMapLayer in the homestead scene, dedicated to showing crop states. It listens to FarmManager.tile_updated and updates tile appearances.

Since we don't have art yet, use different colored PlaceholderTexture2D rects or simple draw calls. The practical approach: use a TileMapLayer with a TileSet that has tile sources for each state (tilled, planted stages, watered indicator, mature).

Simpler approach for placeholder: use a Node2D that creates colored sprites per farm tile.

```gdscript
# scripts/maps/farm_tiles.gd
extends Node2D

const TILE_SIZE: int = 16

const STATE_COLORS := {
	FarmManager.TileState.TILLED: Color(0.45, 0.3, 0.15),     # brown
	FarmManager.TileState.PLANTED: Color(0.3, 0.5, 0.2),      # dark green
	FarmManager.TileState.MATURE: Color(0.2, 0.8, 0.3),       # bright green
}
const WATERED_TINT := Color(0.3, 0.25, 0.12)  # darker brown when watered

var _sprites: Dictionary = {}  # Vector2i -> Sprite2D

func _ready() -> void:
	FarmManager.tile_updated.connect(_on_tile_updated)

func _on_tile_updated(pos: Vector2i, data: Dictionary) -> void:
	var state: int = data.get("state", FarmManager.TileState.NONE)
	if state == FarmManager.TileState.NONE:
		_remove_sprite(pos)
		return
	_ensure_sprite(pos)
	var spr: Sprite2D = _sprites[pos]
	var base_color: Color = STATE_COLORS.get(state, Color.WHITE)
	if state == FarmManager.TileState.PLANTED and data.get("watered_today", false):
		base_color = WATERED_TINT
	spr.modulate = base_color

func _ensure_sprite(pos: Vector2i) -> void:
	if _sprites.has(pos):
		return
	var spr := Sprite2D.new()
	var tex := PlaceholderTexture2D.new()
	tex.size = Vector2(TILE_SIZE, TILE_SIZE)
	spr.texture = tex
	spr.position = Vector2(pos.x * TILE_SIZE + TILE_SIZE / 2, pos.y * TILE_SIZE + TILE_SIZE / 2)
	add_child(spr)
	_sprites[pos] = spr

func _remove_sprite(pos: Vector2i) -> void:
	if _sprites.has(pos):
		_sprites[pos].queue_free()
		_sprites.erase(pos)
```

**Step 2: Add FarmTiles node to homestead scene**

Add a Node2D named "FarmTiles" to homestead.tscn with this script attached. Place it above Ground but below Zones in the tree so tiles render on top of ground.

**Step 3: Commit**

```bash
git add scripts/maps/farm_tiles.gd scenes/maps/homestead.tscn
git commit -m "feat: add farm tile visual rendering with placeholder colors"
```

---

### Task 7: HerbGarden Zone Setup

**Files:**
- Modify: `scripts/maps/zone_area.gd` (add group for herb garden)
- Modify: `scenes/maps/homestead.tscn` (add group to HerbGarden node)

**Step 1: Add HerbGarden to "herb_garden" group**

The FarmManager needs to find the HerbGarden Area2D. Edit homestead.tscn to add the HerbGarden node to the "herb_garden" group.

In the .tscn file, add after the HerbGarden node definition:
```
[node name="HerbGarden" type="Area2D" parent="Zones" groups=["herb_garden"]]
```

**Step 2: Commit**

```bash
git add scenes/maps/homestead.tscn
git commit -m "feat: add herb_garden group for FarmManager zone detection"
```

---

### Task 8: Market UI

**Files:**
- Create: `scripts/ui/market_ui.gd`
- Create: `scenes/ui/market.tscn`
- Create: `scripts/maps/exit_zone.gd`

**Step 1: Create exit zone script**

```gdscript
# scripts/maps/exit_zone.gd
extends Area2D

func _ready() -> void:
	body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		EventBus.market_requested.emit()
```

Add to EventBus:
```gdscript
signal market_requested
```

**Step 2: Create Market UI**

```gdscript
# scripts/ui/market_ui.gd
extends CanvasLayer

@onready var shop_panel: PanelContainer = $ShopPanel
@onready var item_list: VBoxContainer = $ShopPanel/MarginContainer/VBoxContainer/ItemList
@onready var gold_label: Label = $ShopPanel/MarginContainer/VBoxContainer/TopBar/GoldLabel
@onready var tab_buy: Button = $ShopPanel/MarginContainer/VBoxContainer/TopBar/BuyTab
@onready var tab_sell: Button = $ShopPanel/MarginContainer/VBoxContainer/TopBar/SellTab

var _mode: String = "buy"  # "buy" or "sell"

func _ready() -> void:
	shop_panel.visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	EventBus.market_requested.connect(_open_market)
	tab_buy.pressed.connect(func(): _switch_mode("buy"))
	tab_sell.pressed.connect(func(): _switch_mode("sell"))

func _open_market() -> void:
	TimeManager.paused = true
	get_tree().paused = true
	shop_panel.visible = true
	_switch_mode("buy")

func _close_market() -> void:
	shop_panel.visible = false
	get_tree().paused = false
	TimeManager.paused = false

func _switch_mode(mode: String) -> void:
	_mode = mode
	tab_buy.modulate = Color(1, 1, 0.5) if mode == "buy" else Color.WHITE
	tab_sell.modulate = Color(1, 1, 0.5) if mode == "sell" else Color.WHITE
	_refresh_list()

func _refresh_list() -> void:
	# Clear existing items
	for child in item_list.get_children():
		child.queue_free()

	_update_gold()

	if _mode == "buy":
		for herb_id in ItemDB.herbs:
			var herb: Dictionary = ItemDB.herbs[herb_id]
			var seed_cost: int = herb.get("seed_cost", 0)
			var row := _create_row(
				herb.get("name", "") + "种子",
				"%d灵石" % seed_cost,
				func(): _buy_seed(herb_id, seed_cost)
			)
			item_list.add_child(row)
	else:
		# Sell mode — list all herbs in inventory
		for item_id in Inventory.get_all_items():
			if ":" in item_id:  # herb with quality
				var parts := item_id.split(":")
				var herb_id := parts[0]
				var quality := int(parts[1])
				var count: int = Inventory.get_count(item_id)
				var price := ItemDB.get_sale_price(herb_id, quality)
				var herb := ItemDB.get_herb(herb_id)
				var display := "%s(%s) x%d" % [herb.get("name", ""), ItemDB.get_quality_name(quality), count]
				var row := _create_row(
					display,
					"%d灵石" % price,
					func(): _sell_herb(item_id, price)
				)
				item_list.add_child(row)

func _create_row(item_name: String, price_text: String, on_press: Callable) -> HBoxContainer:
	var row := HBoxContainer.new()
	var name_label := Label.new()
	name_label.text = item_name
	name_label.add_theme_font_size_override("font_size", 7)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_label)
	var price_label := Label.new()
	price_label.text = price_text
	price_label.add_theme_font_size_override("font_size", 7)
	row.add_child(price_label)
	var btn := Button.new()
	btn.text = "购买" if _mode == "buy" else "出售"
	btn.add_theme_font_size_override("font_size", 6)
	btn.pressed.connect(on_press)
	row.add_child(btn)
	return row

func _buy_seed(herb_id: String, cost: int) -> void:
	if Inventory.spend_gold(cost):
		var seed_id := ItemDB.get_seed_id(herb_id)
		Inventory.add_item(seed_id)
		Hotbar.add_to_hotbar(seed_id)
		_refresh_list()

func _sell_herb(item_id: String, price: int) -> void:
	if Inventory.remove_item(item_id):
		Inventory.add_gold(price)
		_refresh_list()

func _update_gold() -> void:
	gold_label.text = "灵石: %d" % Inventory.gold

func _unhandled_input(event: InputEvent) -> void:
	if not shop_panel.visible:
		return
	if event.is_action_pressed("pause") or event.is_action_pressed("interact"):
		_close_market()
		get_viewport().set_input_as_handled()
```

**Step 3: Create market.tscn scene**

```
CanvasLayer (layer=20, process_mode=ALWAYS, script=market_ui.gd)
└── ShopPanel (PanelContainer, centered, visible=false)
    └── MarginContainer (margins=6)
        └── VBoxContainer
            ├── TopBar (HBoxContainer)
            │   ├── BuyTab (Button, text="购买种子")
            │   ├── SellTab (Button, text="出售药材")
            │   └── GoldLabel (Label, text="灵石: 100")
            ├── HSeparator
            ├── ItemList (VBoxContainer, size_flags_vertical=EXPAND_FILL)
            └── CloseBtn (Button, text="返回药庄")
```

CloseBtn connects to `_close_market`.

**Step 4: Add exit zone + market to homestead scene**

- Add an Area2D "ExitZone" at the map edge with exit_zone.gd script
- Instance market.tscn in homestead

**Step 5: Commit**

```bash
git add scripts/ui/market_ui.gd scenes/ui/market.tscn scripts/maps/exit_zone.gd scripts/systems/event_bus.gd scenes/maps/homestead.tscn
git commit -m "feat: add market UI with seed buying and herb selling"
```

---

### Task 9: Day-End Summary

**Files:**
- Create: `scripts/ui/day_summary.gd`
- Create: `scenes/ui/day_summary.tscn`
- Modify: `scripts/systems/time_manager.gd`

**Step 1: Add day_ending signal to TimeManager**

The current `_end_day()` immediately advances. We need to pause and show summary first.

Edit time_manager.gd:
```gdscript
signal day_ending  # new signal, fired before day advances

func _advance_minute() -> void:
	minute += 1
	if minute >= 60:
		minute = 0
		hour += 1
		if hour >= DAY_END_HOUR:
			_trigger_day_end()
			return
	time_changed.emit(hour, minute)
	var new_phase := get_phase()
	phase_changed.emit(new_phase)

func _trigger_day_end() -> void:
	paused = true
	day_ending.emit()

func advance_to_next_day() -> void:
	day += 1
	hour = DAY_START_HOUR
	minute = 0
	_accumulated = 0.0
	paused = false
	day_changed.emit(day)
	time_changed.emit(hour, minute)
	phase_changed.emit(get_phase())
```

Remove old `_end_day()` method.

**Step 2: Create day summary UI**

```gdscript
# scripts/ui/day_summary.gd
extends CanvasLayer

@onready var panel: PanelContainer = $Panel
@onready var summary_label: RichTextLabel = $Panel/MarginContainer/VBoxContainer/SummaryLabel
@onready var continue_btn: Button = $Panel/MarginContainer/VBoxContainer/ContinueBtn

func _ready() -> void:
	panel.visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	TimeManager.day_ending.connect(_show_summary)
	continue_btn.pressed.connect(_on_continue)

func _show_summary() -> void:
	get_tree().paused = true
	var text := "[center]第%d天结束[/center]\n\n" % TimeManager.day
	# Farm status
	var planted := 0
	var mature := 0
	for pos in FarmManager.tiles:
		var tile: Dictionary = FarmManager.tiles[pos]
		if tile["state"] == FarmManager.TileState.PLANTED:
			planted += 1
		elif tile["state"] == FarmManager.TileState.MATURE:
			mature += 1
	text += "种植中: %d 块\n" % planted
	text += "已成熟: %d 块\n" % mature
	text += "灵石: %d\n" % Inventory.gold
	summary_label.text = text
	panel.visible = true

func _on_continue() -> void:
	panel.visible = false
	get_tree().paused = false
	TimeManager.advance_to_next_day()
```

**Step 3: Create day_summary.tscn**

```
CanvasLayer (layer=25, process_mode=ALWAYS, script=day_summary.gd)
└── Panel (PanelContainer, centered, visible=false)
    └── MarginContainer (margins=8)
        └── VBoxContainer (separation=4)
            ├── SummaryLabel (RichTextLabel, bbcode_enabled=true, fit_content=true, font_size=7)
            └── ContinueBtn (Button, text="进入下一天", font_size=7)
```

**Step 4: Add day_summary to homestead scene**

**Step 5: Commit**

```bash
git add scripts/ui/day_summary.gd scenes/ui/day_summary.tscn scripts/systems/time_manager.gd scenes/maps/homestead.tscn
git commit -m "feat: add day-end summary screen with farm status"
```

---

### Task 10: Save/Load Integration

**Files:**
- Modify: `scripts/systems/save_manager.gd`
- Modify: `scripts/systems/game_manager.gd`

**Step 1: Add farm and hotbar to save/load**

In save_manager.gd `save_game()`, add:
```gdscript
"farm": FarmManager.get_save_data(),
"hotbar": Hotbar.get_save_data(),
"inventory": Inventory.get_save_data(),
```

In game_manager.gd `_ready()`, add loading for all:
```gdscript
func _ready() -> void:
	if SaveManager.has_save():
		var data := SaveManager.load_game()
		TimeManager.load_save_data(data.get("time", {}))
		Inventory.load_save_data(data.get("inventory", {}))
		FarmManager.load_save_data(data.get("farm", {}))
		Hotbar.load_save_data(data.get("hotbar", {}))
```

**Step 2: Commit**

```bash
git add scripts/systems/save_manager.gd scripts/systems/game_manager.gd
git commit -m "feat: save/load farm state, hotbar, and inventory"
```

---

### Task 11: Gold Display in HUD

**Files:**
- Modify: `scripts/ui/hud.gd`
- Modify: `scenes/ui/hud.tscn`

**Step 1: Add gold display to HUD**

Add a second label to the HUD showing spirit stones. Update hud.gd:
```gdscript
@onready var gold_label: Label = $MarginContainer/HBoxContainer/GoldLabel

func _ready() -> void:
	TimeManager.time_changed.connect(_on_time_changed)
	Inventory.gold_changed.connect(_on_gold_changed)
	_update()

func _on_gold_changed(_amount: int) -> void:
	gold_label.text = "灵石:%d" % Inventory.gold

func _update() -> void:
	time_label.text = TimeManager.get_time_string()
	gold_label.text = "灵石:%d" % Inventory.gold
```

Modify hud.tscn to use HBoxContainer with TimeLabel and GoldLabel.

**Step 2: Commit**

```bash
git add scripts/ui/hud.gd scenes/ui/hud.tscn
git commit -m "feat: show spirit stones in HUD"
```

---

### Task 12: Final Integration + Verification

**Step 1: Run through completion criteria**

- [ ] Hotbar visible at bottom, tool switching works (1-8 keys, scroll wheel)
- [ ] Can till soil in herb garden area with hoe
- [ ] Can plant seeds on tilled soil (buy seeds first from market)
- [ ] Can water planted crops with watering can
- [ ] Crops grow over multiple days, visual states change
- [ ] Harvest yields herbs with quality based on watering
- [ ] Walk to exit → market opens → buy seeds → sell herbs
- [ ] Day-end summary shows and advances farm state
- [ ] Save/load preserves all farm state

**Step 2: Fix any issues found**

**Step 3: Commit**

```bash
git add -A
git commit -m "chore: phase 1A farming system complete"
```
