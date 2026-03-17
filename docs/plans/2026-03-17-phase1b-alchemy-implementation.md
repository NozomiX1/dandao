# Phase 1B: Alchemy System Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Add alchemy crafting system with recipe discovery, fire-control minigame, five-element modifiers, and herb shop selling.

**Architecture:** New AlchemyManager autoload handles recipe matching and quality calculation. Three new UI scenes (alchemy, fire minigame, herb shop) triggered by zone interaction via EventBus signals. Recipe data in JSON, recipe book state persisted in save file.

**Tech Stack:** Godot 4.6, GDScript (tab indentation), 320×180 viewport, CanvasLayer UIs, JSON data files.

**Existing systems to understand:**
- `scripts/systems/item_db.gd` — herb data loader, quality names/multipliers
- `scripts/systems/inventory.gd` — item storage (key→count), gold, herb compound keys `herb_id:quality`
- `scripts/systems/event_bus.gd` — global signals
- `scripts/systems/save_manager.gd` — JSON save/load
- `scripts/systems/game_manager.gd` — loads save data on ready
- `scripts/player/player.gd` — hotbar interaction, zone detection
- `scripts/maps/zone_area.gd` — Area2D zones emitting EventBus signals
- `scenes/ui/market.tscn` — reference UI layout pattern (CanvasLayer, PanelContainer, layer=20, process_mode=3)
- `data/herbs.json` — 6 herbs (wood, fire, water, earth elements)

---

### Task 1: Add metal-element herb and recipe data

**Files:**
- Modify: `data/herbs.json`
- Create: `data/recipes.json`

**Step 1:** Add 金锋叶 (jinfeng) to `data/herbs.json`:

```json
{
  "qingzhi": { "name": "青芝草", "element": "wood", "grow_days": 2, "seed_cost": 10, "base_sale": 25 },
  "chiyan": { "name": "赤焰花", "element": "fire", "grow_days": 3, "seed_cost": 20, "base_sale": 45 },
  "lingzhi": { "name": "灵芝", "element": "wood", "grow_days": 5, "seed_cost": 50, "base_sale": 120 },
  "yangyan": { "name": "阳炎菇", "element": "fire", "grow_days": 2, "seed_cost": 15, "base_sale": 30 },
  "yuehua": { "name": "月华草", "element": "water", "grow_days": 3, "seed_cost": 20, "base_sale": 40 },
  "houtu": { "name": "厚土根", "element": "earth", "grow_days": 4, "seed_cost": 25, "base_sale": 60 },
  "jinfeng": { "name": "金锋叶", "element": "metal", "grow_days": 3, "seed_cost": 25, "base_sale": 50 }
}
```

**Step 2:** Create `data/recipes.json`:

```json
{
  "peiyuan": {
    "name": "培元丹",
    "materials": ["qingzhi", "houtu"],
    "element_relation": "clash",
    "base_sale": 120,
    "fire_targets": [0.4, 0.7],
    "effect": ""
  },
  "cuihuo": {
    "name": "淬火丹",
    "materials": ["chiyan", "jinfeng"],
    "element_relation": "clash",
    "base_sale": 130,
    "fire_targets": [0.5, 0.8],
    "effect": ""
  },
  "shengxi": {
    "name": "生息丹",
    "materials": ["qingzhi", "chiyan"],
    "element_relation": "synergy",
    "base_sale": 150,
    "fire_targets": [0.3, 0.6],
    "effect": ""
  },
  "runze": {
    "name": "润泽丹",
    "materials": ["yuehua", "qingzhi"],
    "element_relation": "synergy",
    "base_sale": 140,
    "fire_targets": [0.35, 0.65],
    "effect": ""
  },
  "gutu": {
    "name": "固土丹",
    "materials": ["houtu", "jinfeng"],
    "element_relation": "synergy",
    "base_sale": 160,
    "fire_targets": [0.45, 0.75],
    "effect": ""
  }
}
```

`fire_targets` is an array of 2 normalized positions (0.0–1.0) for each stage's green zone center on the temperature bar.

**Step 3:** Commit:

```bash
git add data/herbs.json data/recipes.json
git commit -m "feat: add metal herb and 5 elixir recipes"
```

---

### Task 2: AlchemyManager autoload

**Files:**
- Create: `scripts/systems/alchemy_manager.gd`
- Modify: `project.godot` (add autoload)

**Step 1:** Create `scripts/systems/alchemy_manager.gd`:

```gdscript
extends Node

var recipes: Dictionary = {}
var discovered: Dictionary = {}  # recipe_id -> true

func _ready() -> void:
	_load_recipes()

func _load_recipes() -> void:
	var file := FileAccess.open("res://data/recipes.json", FileAccess.READ)
	recipes = JSON.parse_string(file.get_as_text())

func find_recipe(herb_a: String, herb_b: String) -> String:
	for recipe_id in recipes:
		var mats: Array = recipes[recipe_id]["materials"]
		if (mats[0] == herb_a and mats[1] == herb_b) or (mats[0] == herb_b and mats[1] == herb_a):
			return recipe_id
	return ""

func get_element_modifier(recipe_id: String) -> int:
	var relation: String = recipes[recipe_id].get("element_relation", "")
	match relation:
		"synergy": return 1
		"clash": return -1
		_: return 0

func calculate_quality(recipe_id: String, quality_a: int, quality_b: int, fire_modifier: int) -> int:
	var avg_quality: float = (quality_a + quality_b) / 2.0
	var element_mod := get_element_modifier(recipe_id)
	var final_quality := roundi(avg_quality) + element_mod + fire_modifier
	return clampi(final_quality, 0, 3)

func discover(recipe_id: String) -> bool:
	if discovered.has(recipe_id):
		return false
	discovered[recipe_id] = true
	return true

func is_discovered(recipe_id: String) -> bool:
	return discovered.has(recipe_id)

func get_recipe(recipe_id: String) -> Dictionary:
	return recipes.get(recipe_id, {})

func get_fire_targets(recipe_id: String) -> Array:
	return recipes[recipe_id].get("fire_targets", [0.5, 0.5])

func get_save_data() -> Dictionary:
	return {"discovered": discovered.duplicate()}

func load_save_data(data: Dictionary) -> void:
	discovered = data.get("discovered", {})
```

**Step 2:** Add autoload to `project.godot` — add this line after the FarmManager autoload entry:

```ini
AlchemyManager="*res://scripts/systems/alchemy_manager.gd"
```

**Step 3:** Commit:

```bash
git add scripts/systems/alchemy_manager.gd project.godot
git commit -m "feat: add AlchemyManager autoload with recipe matching"
```

---

### Task 3: Extend ItemDB and Inventory for elixirs

**Files:**
- Modify: `scripts/systems/item_db.gd`
- Modify: `scripts/systems/inventory.gd`

**Step 1:** Add elixir methods to `scripts/systems/item_db.gd`. After the existing `get_item_display_name` function, the file should handle elixir display names. Modify `get_item_display_name` to add elixir handling, and add a helper:

In `item_db.gd`, add after `_load_herbs()` in `_ready`:

```gdscript
func is_elixir(item_id: String) -> bool:
	return item_id.begins_with("elixir:")

func get_elixir_display_name(item_id: String) -> String:
	var parts: PackedStringArray = item_id.split(":")
	if parts.size() < 3:
		return item_id
	var recipe_id: String = parts[1]
	var quality := int(parts[2])
	var recipe := AlchemyManager.get_recipe(recipe_id)
	return "%s(%s)" % [recipe.get("name", recipe_id), get_quality_name(quality)]

func get_elixir_sale_price(recipe_id: String, quality: int) -> int:
	var recipe := AlchemyManager.get_recipe(recipe_id)
	var base: int = recipe.get("base_sale", 0)
	return int(base * QUALITY_MULTIPLIERS[clampi(quality, 0, 3)])
```

Update `get_item_display_name` to handle elixirs — add before the final `return item_id`:

```gdscript
	if is_elixir(item_id):
		return get_elixir_display_name(item_id)
```

**Step 2:** Add elixir helper to `scripts/systems/inventory.gd`. Add after `add_herb`:

```gdscript
func add_elixir(recipe_id: String, quality: int, count: int = 1) -> void:
	var key := "elixir:" + recipe_id + ":" + str(quality)
	add_item(key, count)
```

**Step 3:** Commit:

```bash
git add scripts/systems/item_db.gd scripts/systems/inventory.gd
git commit -m "feat: extend ItemDB and Inventory for elixir items"
```

---

### Task 4: EventBus signals and zone interaction

**Files:**
- Modify: `scripts/systems/event_bus.gd`
- Modify: `scripts/player/player.gd`

**Step 1:** Add new signals to `scripts/systems/event_bus.gd`:

```gdscript
signal alchemy_requested
signal herb_shop_requested
```

**Step 2:** Modify `scripts/player/player.gd` to detect zone-based interaction. Add a variable to track current zone:

```gdscript
var _current_zone: String = ""
```

In `_ready`, connect zone signals:

```gdscript
	EventBus.zone_entered.connect(func(z: String): _current_zone = z)
	EventBus.zone_exited.connect(func(z: String):
		if _current_zone == z: _current_zone = "")
```

In `_use_hotbar_item`, add zone interaction at the very beginning before the match statement — if player is in a special zone with empty hand, trigger zone UI instead:

```gdscript
func _use_hotbar_item() -> void:
	var item_id := Hotbar.get_selected_item()
	var tile := get_faced_tile()

	# Zone-specific interactions (empty hand)
	if item_id == "":
		match _current_zone:
			"丹房":
				EventBus.alchemy_requested.emit()
				return
			"药铺":
				EventBus.herb_shop_requested.emit()
				return

	match item_id:
		"hoe":
			# ... (rest unchanged)
```

Note: keep the existing harvest logic for empty hand in herb garden — the zone check above only triggers for 丹房 and 药铺, not 药田. The existing `elif item_id == ""` harvest block in the `_` match arm should be wrapped with an else condition. Actually, simpler: move the zone check to happen first; if it returns, the rest doesn't run. The existing `elif item_id == "":` harvest block will only be reached when `_current_zone` is NOT 丹房 or 药铺 (because those cases return early).

**Step 3:** Commit:

```bash
git add scripts/systems/event_bus.gd scripts/player/player.gd
git commit -m "feat: zone interaction signals for alchemy and herb shop"
```

---

### Task 5: Save/load integration

**Files:**
- Modify: `scripts/systems/save_manager.gd`
- Modify: `scripts/systems/game_manager.gd`

**Step 1:** Add alchemy to `save_manager.gd`. In `save_game`, add to the data dictionary:

```gdscript
		"alchemy": AlchemyManager.get_save_data(),
```

**Step 2:** Add alchemy load to `game_manager.gd`. In `_ready`, after loading Hotbar:

```gdscript
		AlchemyManager.load_save_data(data.get("alchemy", {}))
```

**Step 3:** Commit:

```bash
git add scripts/systems/save_manager.gd scripts/systems/game_manager.gd
git commit -m "feat: persist alchemy recipe book in save file"
```

---

### Task 6: Fire minigame UI

**Files:**
- Create: `scripts/ui/fire_minigame.gd`
- Create: `scenes/ui/fire_minigame.tscn`

**Step 1:** Create `scripts/ui/fire_minigame.gd`:

```gdscript
extends CanvasLayer

signal minigame_finished(fire_modifier: int)

const BAR_HEIGHT: float = 100.0
const BAR_WIDTH: float = 12.0
const GREEN_SIZE: float = 0.15
const YELLOW_SIZE: float = 0.10
const SPEED_GENTLE: float = 0.4
const SPEED_FIERCE: float = 0.8

@onready var panel: PanelContainer = $Panel
@onready var bar_bg: ColorRect = $Panel/MarginContainer/VBoxContainer/BarArea/BarBG
@onready var flame_indicator: ColorRect = $Panel/MarginContainer/VBoxContainer/BarArea/Flame
@onready var green_zone: ColorRect = $Panel/MarginContainer/VBoxContainer/BarArea/GreenZone
@onready var yellow_zone_top: ColorRect = $Panel/MarginContainer/VBoxContainer/BarArea/YellowTop
@onready var yellow_zone_bot: ColorRect = $Panel/MarginContainer/VBoxContainer/BarArea/YellowBot
@onready var stage_label: Label = $Panel/MarginContainer/VBoxContainer/StageLabel
@onready var hint_label: Label = $Panel/MarginContainer/VBoxContainer/HintLabel

var _fire_targets: Array = [0.5, 0.5]
var _current_stage: int = 0  # 0 = gentle, 1 = fierce
var _flame_pos: float = 0.0  # 0.0 (bottom) to 1.0 (top)
var _active: bool = false
var _stage_results: Array[int] = []

func start(fire_targets: Array) -> void:
	_fire_targets = fire_targets
	_current_stage = 0
	_flame_pos = 0.0
	_stage_results = []
	_active = true
	panel.visible = true
	_setup_stage()

func _setup_stage() -> void:
	var target: float = _fire_targets[_current_stage]
	_flame_pos = 0.0

	# Position green zone
	var green_top := target + GREEN_SIZE / 2.0
	var green_bot := target - GREEN_SIZE / 2.0
	green_zone.position.y = (1.0 - green_top) * BAR_HEIGHT
	green_zone.size.y = GREEN_SIZE * BAR_HEIGHT

	# Yellow zones
	yellow_zone_top.position.y = (1.0 - green_top - YELLOW_SIZE) * BAR_HEIGHT
	yellow_zone_top.size.y = YELLOW_SIZE * BAR_HEIGHT
	yellow_zone_bot.position.y = (1.0 - green_bot) * BAR_HEIGHT
	yellow_zone_bot.size.y = YELLOW_SIZE * BAR_HEIGHT

	# Update label
	if _current_stage == 0:
		stage_label.text = "文火"
	else:
		stage_label.text = "武火"
	hint_label.text = "按空格定火"

	# Reset flame
	flame_indicator.position.y = BAR_HEIGHT - 2

func _process(delta: float) -> void:
	if not _active:
		return
	var speed := SPEED_GENTLE if _current_stage == 0 else SPEED_FIERCE
	_flame_pos += speed * delta
	_flame_pos = minf(_flame_pos, 1.0)
	flame_indicator.position.y = (1.0 - _flame_pos) * BAR_HEIGHT - 1

	if _flame_pos >= 1.0:
		_lock_fire()

func _unhandled_input(event: InputEvent) -> void:
	if not _active:
		return
	if event.is_action_pressed("interact"):
		_lock_fire()
		get_viewport().set_input_as_handled()

func _lock_fire() -> void:
	var target: float = _fire_targets[_current_stage]
	var dist := absf(_flame_pos - target)
	var result: int
	if dist <= GREEN_SIZE / 2.0:
		result = 1
		hint_label.text = "妙！"
	elif dist <= GREEN_SIZE / 2.0 + YELLOW_SIZE:
		result = 0
		hint_label.text = "尚可"
	else:
		result = -1
		hint_label.text = "失误..."

	_stage_results.append(result)
	_active = false

	if _current_stage == 0:
		# Move to stage 2 after brief pause
		_current_stage = 1
		get_tree().create_timer(0.8).timeout.connect(func():
			_active = true
			_setup_stage()
		)
	else:
		# Both stages done
		var total_modifier: int = _stage_results[0] + _stage_results[1]
		get_tree().create_timer(0.8).timeout.connect(func():
			panel.visible = false
			minigame_finished.emit(total_modifier)
		)
```

**Step 2:** Create `scenes/ui/fire_minigame.tscn`:

```
[gd_scene format=3]

[ext_resource type="Script" path="res://scripts/ui/fire_minigame.gd" id="1_fire"]

[node name="FireMinigame" type="CanvasLayer"]
layer = 25
process_mode = 3
script = ExtResource("1_fire")

[node name="Panel" type="PanelContainer" parent="."]
visible = false
anchors_preset = 8
anchor_left = 0.5
anchor_top = 0.5
anchor_right = 0.5
anchor_bottom = 0.5
offset_left = -40.0
offset_top = -65.0
offset_right = 40.0
offset_bottom = 65.0
grow_horizontal = 2
grow_vertical = 2

[node name="MarginContainer" type="MarginContainer" parent="Panel"]
layout_mode = 2
theme_override_constants/margin_left = 6
theme_override_constants/margin_top = 4
theme_override_constants/margin_right = 6
theme_override_constants/margin_bottom = 4

[node name="VBoxContainer" type="VBoxContainer" parent="Panel/MarginContainer"]
layout_mode = 2
theme_override_constants/separation = 3

[node name="StageLabel" type="Label" parent="Panel/MarginContainer/VBoxContainer"]
layout_mode = 2
theme_override_font_sizes/font_size = 7
text = "文火"
horizontal_alignment = 1

[node name="BarArea" type="Control" parent="Panel/MarginContainer/VBoxContainer"]
layout_mode = 2
custom_minimum_size = Vector2(60, 100)

[node name="BarBG" type="ColorRect" parent="Panel/MarginContainer/VBoxContainer/BarArea"]
position = Vector2(24, 0)
size = Vector2(12, 100)
color = Color(0.2, 0.2, 0.2, 1)

[node name="GreenZone" type="ColorRect" parent="Panel/MarginContainer/VBoxContainer/BarArea"]
position = Vector2(24, 35)
size = Vector2(12, 15)
color = Color(0.2, 0.8, 0.2, 0.7)

[node name="YellowTop" type="ColorRect" parent="Panel/MarginContainer/VBoxContainer/BarArea"]
position = Vector2(24, 25)
size = Vector2(12, 10)
color = Color(0.9, 0.8, 0.2, 0.5)

[node name="YellowBot" type="ColorRect" parent="Panel/MarginContainer/VBoxContainer/BarArea"]
position = Vector2(24, 50)
size = Vector2(12, 10)
color = Color(0.9, 0.8, 0.2, 0.5)

[node name="Flame" type="ColorRect" parent="Panel/MarginContainer/VBoxContainer/BarArea"]
position = Vector2(22, 98)
size = Vector2(16, 3)
color = Color(1, 0.4, 0.1, 1)

[node name="HintLabel" type="Label" parent="Panel/MarginContainer/VBoxContainer"]
layout_mode = 2
theme_override_font_sizes/font_size = 6
text = "按空格定火"
horizontal_alignment = 1
```

**Step 3:** Commit:

```bash
git add scripts/ui/fire_minigame.gd scenes/ui/fire_minigame.tscn
git commit -m "feat: fire control minigame with two-stage charge and lock"
```

---

### Task 7: Alchemy UI

**Files:**
- Create: `scripts/ui/alchemy_ui.gd`
- Create: `scenes/ui/alchemy.tscn`

**Step 1:** Create `scripts/ui/alchemy_ui.gd`:

```gdscript
extends CanvasLayer

@onready var panel: PanelContainer = $Panel
@onready var slot_a_btn: Button = $Panel/MarginContainer/VBoxContainer/MaterialRow/SlotA
@onready var slot_b_btn: Button = $Panel/MarginContainer/VBoxContainer/MaterialRow/SlotB
@onready var brew_btn: Button = $Panel/MarginContainer/VBoxContainer/BrewBtn
@onready var result_label: Label = $Panel/MarginContainer/VBoxContainer/ResultLabel
@onready var recipe_list: VBoxContainer = $Panel/MarginContainer/VBoxContainer/ScrollContainer/RecipeList
@onready var close_btn: Button = $Panel/MarginContainer/VBoxContainer/CloseBtn
@onready var fire_minigame: CanvasLayer = $FireMinigame

var _slot_a: String = ""  # herb_id
var _slot_b: String = ""
var _quality_a: int = 0
var _quality_b: int = 0
var _selecting_slot: String = ""  # "a" or "b"

func _ready() -> void:
	panel.visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	EventBus.alchemy_requested.connect(_open)
	slot_a_btn.pressed.connect(func(): _show_herb_picker("a"))
	slot_b_btn.pressed.connect(func(): _show_herb_picker("b"))
	brew_btn.pressed.connect(_start_brew)
	close_btn.pressed.connect(_close)
	fire_minigame.minigame_finished.connect(_on_fire_finished)

func _open() -> void:
	TimeManager.paused = true
	get_tree().paused = true
	_slot_a = ""
	_slot_b = ""
	_quality_a = 0
	_quality_b = 0
	result_label.text = ""
	_update_slots()
	_update_recipe_book()
	panel.visible = true

func _close() -> void:
	panel.visible = false
	get_tree().paused = false
	TimeManager.paused = false

func _update_slots() -> void:
	if _slot_a == "":
		slot_a_btn.text = "[药草1]"
	else:
		var herb := ItemDB.get_herb(_slot_a)
		slot_a_btn.text = "%s(%s)" % [herb.get("name", ""), ItemDB.get_quality_name(_quality_a)]
	if _slot_b == "":
		slot_b_btn.text = "[药草2]"
	else:
		var herb := ItemDB.get_herb(_slot_b)
		slot_b_btn.text = "%s(%s)" % [herb.get("name", ""), ItemDB.get_quality_name(_quality_b)]
	brew_btn.disabled = (_slot_a == "" or _slot_b == "")

func _show_herb_picker(slot: String) -> void:
	_selecting_slot = slot
	# Clear recipe list and repurpose as herb picker
	for child in recipe_list.get_children():
		child.queue_free()
	for item_id in Inventory.get_all_items():
		if ":" in item_id and not item_id.begins_with("elixir:"):
			var parts: PackedStringArray = item_id.split(":")
			var herb_id: String = parts[0]
			var quality := int(parts[1])
			var count: int = Inventory.get_count(item_id)
			var herb := ItemDB.get_herb(herb_id)
			var btn := Button.new()
			btn.text = "%s(%s) x%d" % [herb.get("name", ""), ItemDB.get_quality_name(quality), count]
			btn.add_theme_font_size_override("font_size", 6)
			btn.pressed.connect(func(): _pick_herb(herb_id, quality))
			recipe_list.add_child(btn)

func _pick_herb(herb_id: String, quality: int) -> void:
	if _selecting_slot == "a":
		_slot_a = herb_id
		_quality_a = quality
	else:
		_slot_b = herb_id
		_quality_b = quality
	_selecting_slot = ""
	_update_slots()
	_update_recipe_book()

func _start_brew() -> void:
	# Verify materials still in inventory
	var key_a := _slot_a + ":" + str(_quality_a)
	var key_b := _slot_b + ":" + str(_quality_b)
	# Handle same herb+quality: need 2
	if key_a == key_b:
		if not Inventory.has_item(key_a, 2):
			result_label.text = "材料不足！"
			return
	else:
		if not Inventory.has_item(key_a) or not Inventory.has_item(key_b):
			result_label.text = "材料不足！"
			return

	var recipe_id := AlchemyManager.find_recipe(_slot_a, _slot_b)
	if recipe_id == "":
		# No matching recipe — consume materials, produce nothing
		Inventory.remove_item(key_a)
		Inventory.remove_item(key_b)
		result_label.text = "炼丹失败…配方不对"
		_slot_a = ""
		_slot_b = ""
		_update_slots()
		return

	# Consume materials
	Inventory.remove_item(key_a)
	Inventory.remove_item(key_b)

	# Start fire minigame
	var targets := AlchemyManager.get_fire_targets(recipe_id)
	fire_minigame.start(targets)

func _on_fire_finished(fire_modifier: int) -> void:
	var recipe_id := AlchemyManager.find_recipe(_slot_a, _slot_b)
	var quality := AlchemyManager.calculate_quality(recipe_id, _quality_a, _quality_b, fire_modifier)
	Inventory.add_elixir(recipe_id, quality)
	var is_new := AlchemyManager.discover(recipe_id)
	var recipe := AlchemyManager.get_recipe(recipe_id)
	var quality_name := ItemDB.get_quality_name(quality)
	if is_new:
		result_label.text = "新丹方！%s(%s)" % [recipe.get("name", ""), quality_name]
	else:
		result_label.text = "炼成 %s(%s)" % [recipe.get("name", ""), quality_name]
	_slot_a = ""
	_slot_b = ""
	_update_slots()
	_update_recipe_book()

func _update_recipe_book() -> void:
	if _selecting_slot != "":
		return  # Don't overwrite herb picker
	for child in recipe_list.get_children():
		child.queue_free()
	var title := Label.new()
	title.text = "— 丹方册 —"
	title.add_theme_font_size_override("font_size", 7)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	recipe_list.add_child(title)
	for recipe_id in AlchemyManager.recipes:
		var label := Label.new()
		label.add_theme_font_size_override("font_size", 6)
		if AlchemyManager.is_discovered(recipe_id):
			var recipe := AlchemyManager.get_recipe(recipe_id)
			var mats: Array = recipe["materials"]
			var herb_a := ItemDB.get_herb(mats[0])
			var herb_b := ItemDB.get_herb(mats[1])
			label.text = "%s = %s + %s" % [recipe.get("name", ""), herb_a.get("name", ""), herb_b.get("name", "")]
			# Make it clickable to auto-fill
			var btn := Button.new()
			btn.text = label.text
			btn.add_theme_font_size_override("font_size", 6)
			var rid := recipe_id  # capture for lambda
			btn.pressed.connect(func(): _auto_fill_recipe(rid))
			recipe_list.add_child(btn)
			label.queue_free()
		else:
			label.text = "???"
			recipe_list.add_child(label)

func _auto_fill_recipe(recipe_id: String) -> void:
	var recipe := AlchemyManager.get_recipe(recipe_id)
	var mats: Array = recipe["materials"]
	# Find best quality available for each material
	_slot_a = ""
	_slot_b = ""
	for item_id in Inventory.get_all_items():
		if ":" in item_id and not item_id.begins_with("elixir:"):
			var parts: PackedStringArray = item_id.split(":")
			var herb_id: String = parts[0]
			var quality := int(parts[1])
			if herb_id == mats[0] and _slot_a == "":
				_slot_a = herb_id
				_quality_a = quality
			elif herb_id == mats[1] and _slot_b == "":
				_slot_b = herb_id
				_quality_b = quality
	_update_slots()

func _unhandled_input(event: InputEvent) -> void:
	if not panel.visible:
		return
	if event.is_action_pressed("pause"):
		_close()
		get_viewport().set_input_as_handled()
```

**Step 2:** Create `scenes/ui/alchemy.tscn`:

```
[gd_scene format=3]

[ext_resource type="Script" path="res://scripts/ui/alchemy_ui.gd" id="1_alchemy"]
[ext_resource type="PackedScene" path="res://scenes/ui/fire_minigame.tscn" id="2_fire"]

[node name="Alchemy" type="CanvasLayer"]
layer = 20
process_mode = 3
script = ExtResource("1_alchemy")

[node name="Panel" type="PanelContainer" parent="."]
visible = false
anchors_preset = 8
anchor_left = 0.5
anchor_top = 0.5
anchor_right = 0.5
anchor_bottom = 0.5
offset_left = -100.0
offset_top = -70.0
offset_right = 100.0
offset_bottom = 70.0
grow_horizontal = 2
grow_vertical = 2

[node name="MarginContainer" type="MarginContainer" parent="Panel"]
layout_mode = 2
theme_override_constants/margin_left = 6
theme_override_constants/margin_top = 4
theme_override_constants/margin_right = 6
theme_override_constants/margin_bottom = 4

[node name="VBoxContainer" type="VBoxContainer" parent="Panel/MarginContainer"]
layout_mode = 2
theme_override_constants/separation = 3

[node name="TitleLabel" type="Label" parent="Panel/MarginContainer/VBoxContainer"]
layout_mode = 2
theme_override_font_sizes/font_size = 8
text = "炼丹炉"
horizontal_alignment = 1

[node name="MaterialRow" type="HBoxContainer" parent="Panel/MarginContainer/VBoxContainer"]
layout_mode = 2
theme_override_constants/separation = 4

[node name="SlotA" type="Button" parent="Panel/MarginContainer/VBoxContainer/MaterialRow"]
layout_mode = 2
size_flags_horizontal = 3
theme_override_font_sizes/font_size = 6
text = "[药草1]"

[node name="PlusLabel" type="Label" parent="Panel/MarginContainer/VBoxContainer/MaterialRow"]
layout_mode = 2
theme_override_font_sizes/font_size = 7
text = "+"

[node name="SlotB" type="Button" parent="Panel/MarginContainer/VBoxContainer/MaterialRow"]
layout_mode = 2
size_flags_horizontal = 3
theme_override_font_sizes/font_size = 6
text = "[药草2]"

[node name="BrewBtn" type="Button" parent="Panel/MarginContainer/VBoxContainer"]
layout_mode = 2
theme_override_font_sizes/font_size = 7
text = "开炉炼丹"
disabled = true

[node name="ResultLabel" type="Label" parent="Panel/MarginContainer/VBoxContainer"]
layout_mode = 2
theme_override_font_sizes/font_size = 7
text = ""
horizontal_alignment = 1

[node name="HSeparator" type="HSeparator" parent="Panel/MarginContainer/VBoxContainer"]
layout_mode = 2

[node name="ScrollContainer" type="ScrollContainer" parent="Panel/MarginContainer/VBoxContainer"]
layout_mode = 2
size_flags_vertical = 3
horizontal_scroll_mode = 0

[node name="RecipeList" type="VBoxContainer" parent="Panel/MarginContainer/VBoxContainer/ScrollContainer"]
layout_mode = 2
size_flags_horizontal = 3
theme_override_constants/separation = 2

[node name="CloseBtn" type="Button" parent="Panel/MarginContainer/VBoxContainer"]
layout_mode = 2
theme_override_font_sizes/font_size = 7
text = "关闭"

[node name="FireMinigame" parent="." instance=ExtResource("2_fire")]
```

**Step 3:** Commit:

```bash
git add scripts/ui/alchemy_ui.gd scenes/ui/alchemy.tscn
git commit -m "feat: alchemy UI with material selection and recipe book"
```

---

### Task 8: Herb shop UI

**Files:**
- Create: `scripts/ui/herb_shop_ui.gd`
- Create: `scenes/ui/herb_shop.tscn`

**Step 1:** Create `scripts/ui/herb_shop_ui.gd`:

```gdscript
extends CanvasLayer

@onready var panel: PanelContainer = $Panel
@onready var item_list: VBoxContainer = $Panel/MarginContainer/VBoxContainer/ScrollContainer/ItemList
@onready var gold_label: Label = $Panel/MarginContainer/VBoxContainer/TopBar/GoldLabel
@onready var close_btn: Button = $Panel/MarginContainer/VBoxContainer/CloseBtn

func _ready() -> void:
	panel.visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	EventBus.herb_shop_requested.connect(_open)
	close_btn.pressed.connect(_close)

func _open() -> void:
	TimeManager.paused = true
	get_tree().paused = true
	panel.visible = true
	_refresh_list()

func _close() -> void:
	panel.visible = false
	get_tree().paused = false
	TimeManager.paused = false

func _refresh_list() -> void:
	for child in item_list.get_children():
		child.queue_free()
	gold_label.text = "灵石: %d" % Inventory.gold

	for item_id in Inventory.get_all_items():
		if not item_id.begins_with("elixir:"):
			continue
		var parts: PackedStringArray = item_id.split(":")
		var recipe_id: String = parts[1]
		var quality := int(parts[2])
		var count: int = Inventory.get_count(item_id)
		var recipe := AlchemyManager.get_recipe(recipe_id)
		var price := ItemDB.get_elixir_sale_price(recipe_id, quality)
		var display := "%s(%s) x%d" % [recipe.get("name", ""), ItemDB.get_quality_name(quality), count]

		var row := HBoxContainer.new()
		var name_label := Label.new()
		name_label.text = display
		name_label.add_theme_font_size_override("font_size", 7)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_label)
		var price_label := Label.new()
		price_label.text = "%d灵石" % price
		price_label.add_theme_font_size_override("font_size", 7)
		row.add_child(price_label)
		var btn := Button.new()
		btn.text = "出售"
		btn.add_theme_font_size_override("font_size", 6)
		var iid := item_id  # capture
		var p := price  # capture
		btn.pressed.connect(func(): _sell(iid, p))
		row.add_child(btn)
		item_list.add_child(row)

func _sell(item_id: String, price: int) -> void:
	if Inventory.remove_item(item_id):
		Inventory.add_gold(price)
		_refresh_list()

func _unhandled_input(event: InputEvent) -> void:
	if not panel.visible:
		return
	if event.is_action_pressed("pause"):
		_close()
		get_viewport().set_input_as_handled()
```

**Step 2:** Create `scenes/ui/herb_shop.tscn`:

```
[gd_scene format=3]

[ext_resource type="Script" path="res://scripts/ui/herb_shop_ui.gd" id="1_shop"]

[node name="HerbShop" type="CanvasLayer"]
layer = 20
process_mode = 3
script = ExtResource("1_shop")

[node name="Panel" type="PanelContainer" parent="."]
visible = false
anchors_preset = 8
anchor_left = 0.5
anchor_top = 0.5
anchor_right = 0.5
anchor_bottom = 0.5
offset_left = -100.0
offset_top = -60.0
offset_right = 100.0
offset_bottom = 60.0
grow_horizontal = 2
grow_vertical = 2

[node name="MarginContainer" type="MarginContainer" parent="Panel"]
layout_mode = 2
theme_override_constants/margin_left = 6
theme_override_constants/margin_top = 4
theme_override_constants/margin_right = 6
theme_override_constants/margin_bottom = 4

[node name="VBoxContainer" type="VBoxContainer" parent="Panel/MarginContainer"]
layout_mode = 2
theme_override_constants/separation = 3

[node name="TopBar" type="HBoxContainer" parent="Panel/MarginContainer/VBoxContainer"]
layout_mode = 2

[node name="TitleLabel" type="Label" parent="Panel/MarginContainer/VBoxContainer/TopBar"]
layout_mode = 2
theme_override_font_sizes/font_size = 8
text = "药铺"

[node name="GoldLabel" type="Label" parent="Panel/MarginContainer/VBoxContainer/TopBar"]
layout_mode = 2
size_flags_horizontal = 10
theme_override_font_sizes/font_size = 7
text = "灵石: 100"

[node name="HSeparator" type="HSeparator" parent="Panel/MarginContainer/VBoxContainer"]
layout_mode = 2

[node name="ScrollContainer" type="ScrollContainer" parent="Panel/MarginContainer/VBoxContainer"]
layout_mode = 2
size_flags_vertical = 3
horizontal_scroll_mode = 0

[node name="ItemList" type="VBoxContainer" parent="Panel/MarginContainer/VBoxContainer/ScrollContainer"]
layout_mode = 2
size_flags_horizontal = 3
theme_override_constants/separation = 2

[node name="CloseBtn" type="Button" parent="Panel/MarginContainer/VBoxContainer"]
layout_mode = 2
theme_override_font_sizes/font_size = 7
text = "关闭"
```

**Step 3:** Commit:

```bash
git add scripts/ui/herb_shop_ui.gd scenes/ui/herb_shop.tscn
git commit -m "feat: herb shop UI for selling elixirs"
```

---

### Task 9: Wire everything into the homestead scene

**Files:**
- Modify: `scenes/maps/homestead.tscn`

**Step 1:** Add alchemy and herb shop scene instances to `homestead.tscn`. Add two ext_resources and two instance nodes.

Add to ext_resources section:

```
[ext_resource type="PackedScene" path="res://scenes/ui/alchemy.tscn" id="14_alchemy"]
[ext_resource type="PackedScene" path="res://scenes/ui/herb_shop.tscn" id="15_herbshop"]
```

Add nodes at the end (after DaySummary):

```
[node name="Alchemy" parent="." instance=ExtResource("14_alchemy")]

[node name="HerbShop" parent="." instance=ExtResource("15_herbshop")]
```

**Step 2:** Commit:

```bash
git add scenes/maps/homestead.tscn
git commit -m "feat: wire alchemy and herb shop UIs into homestead"
```

---

### Task 10: Verification and polish

**Step 1:** Run the game via Godot MCP `editor` tool with `run` action. Check for errors with `get_log_messages`.

**Step 2:** Verify the full flow:
1. Walk to 药田, till soil, plant seeds (including new 金锋叶 from market)
2. Water crops, wait for day-end, harvest herbs
3. Walk to 丹房, press interact with empty hand → alchemy UI opens
4. Select two herbs, press "开炉" → fire minigame plays
5. Lock fire twice → elixir produced, recipe discovered
6. Check recipe book shows discovered recipe
7. Walk to 药铺, press interact → herb shop opens, elixir listed
8. Sell elixir → gold increases
9. Save and reload → recipe book persists

**Step 3:** Fix any issues found during verification.

**Step 4:** Commit any fixes:

```bash
git add -A
git commit -m "fix: phase 1B verification fixes"
```

---

Plan complete and saved to `docs/plans/2026-03-17-phase1b-alchemy-implementation.md`. Two execution options:

**1. Subagent-Driven (this session)** — I dispatch fresh subagent per task, review between tasks, fast iteration

**2. Parallel Session (separate)** — Open new session with executing-plans, batch execution with checkpoints

Which approach?
