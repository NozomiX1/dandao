# Phase 2A: Cultivation System Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Add meditation-based cultivation with 4 realms, elixir consumption, and numeric bonuses.

**Architecture:** New CultivationManager autoload tracks EXP/realm. Meditation UI in bedroom zone lets player spend game-time for EXP. Elixirs consumable from hotbar for direct EXP. Realm bonuses modify speed, alchemy quality, and meditate rate.

**Tech Stack:** Godot 4.6, GDScript, JSON data files

---

### Task 1: Data Layer — cultivation.json + recipes.json effects

**Files:**
- Create: `data/cultivation.json`
- Modify: `data/recipes.json`

**Step 1:** Create `data/cultivation.json`:

```json
{
  "realms": [
    {"name": "炼气", "required_exp": 0, "speed_mult": 1.0, "alchemy_bonus": 0, "meditate_rate": 10},
    {"name": "筑基", "required_exp": 200, "speed_mult": 1.1, "alchemy_bonus": 0, "meditate_rate": 15},
    {"name": "金丹", "required_exp": 600, "speed_mult": 1.15, "alchemy_bonus": 1, "meditate_rate": 20},
    {"name": "元婴", "required_exp": 1500, "speed_mult": 1.2, "alchemy_bonus": 1, "meditate_rate": 30}
  ]
}
```

**Step 2:** Update `data/recipes.json` — fill in the `effect` field for all 5 recipes:

- peiyuan: `{"type": "cultivation", "base_exp": 40}`
- cuihuo: `{"type": "cultivation", "base_exp": 45}`
- shengxi: `{"type": "cultivation", "base_exp": 50}`
- runze: `{"type": "cultivation", "base_exp": 48}`
- gutu: `{"type": "cultivation", "base_exp": 55}`

**Step 3:** Commit

```bash
git add data/cultivation.json data/recipes.json
git commit -m "feat: add cultivation realm data and elixir effect fields"
```

---

### Task 2: CultivationManager Autoload

**Files:**
- Create: `scripts/systems/cultivation_manager.gd`
- Modify: `project.godot` — add autoload line after AlchemyManager

**Step 1:** Create `scripts/systems/cultivation_manager.gd`:

```gdscript
extends Node

signal level_up(level_name: String)

var realms: Array = []
var exp: int = 0
var level: int = 0

func _ready() -> void:
	_load_data()

func _load_data() -> void:
	var file := FileAccess.open("res://data/cultivation.json", FileAccess.READ)
	var data: Dictionary = JSON.parse_string(file.get_as_text())
	realms = data.get("realms", [])

func add_exp(amount: int) -> void:
	exp += amount
	_check_level_up()

func _check_level_up() -> void:
	while level < realms.size() - 1:
		var next_req: int = realms[level + 1].get("required_exp", 999999)
		if exp >= next_req:
			level += 1
			level_up.emit(get_level_name())
		else:
			break

func get_level_name() -> String:
	return realms[level].get("name", "???")

func get_next_threshold() -> int:
	if level >= realms.size() - 1:
		return realms[level].get("required_exp", 0)
	return realms[level + 1].get("required_exp", 0)

func get_progress() -> float:
	if level >= realms.size() - 1:
		return 1.0
	var current_req: int = realms[level].get("required_exp", 0)
	var next_req: int = realms[level + 1].get("required_exp", 1)
	var range_size := next_req - current_req
	if range_size <= 0:
		return 1.0
	return clampf(float(exp - current_req) / float(range_size), 0.0, 1.0)

func get_speed_multiplier() -> float:
	return realms[level].get("speed_mult", 1.0)

func get_alchemy_bonus() -> int:
	return realms[level].get("alchemy_bonus", 0)

func get_meditate_rate() -> int:
	return realms[level].get("meditate_rate", 10)

func get_save_data() -> Dictionary:
	return {"exp": exp, "level": level}

func load_save_data(data: Dictionary) -> void:
	exp = data.get("exp", 0)
	level = data.get("level", 0)
```

**Step 2:** Add autoload to `project.godot` after `AlchemyManager` line:

```
CultivationManager="*res://scripts/systems/cultivation_manager.gd"
```

**Step 3:** Commit

```bash
git add scripts/systems/cultivation_manager.gd project.godot
git commit -m "feat: CultivationManager autoload with realm system"
```

**Note:** Reload Godot editor after this step (Project → Reload Current Project).

---

### Task 3: EventBus Signals + Save/Load Integration

**Files:**
- Modify: `scripts/systems/event_bus.gd`
- Modify: `scripts/systems/save_manager.gd`
- Modify: `scripts/systems/game_manager.gd`

**Step 1:** Add signal to `scripts/systems/event_bus.gd`:

```gdscript
signal meditate_requested
```

Add after `herb_shop_requested` line.

**Step 2:** Add cultivation to `scripts/systems/save_manager.gd` save dict — add this key-value pair inside the `data` dictionary in `save_game()`:

```gdscript
"cultivation": CultivationManager.get_save_data(),
```

**Step 3:** Add cultivation load to `scripts/systems/game_manager.gd` `_ready()` — after AlchemyManager load line:

```gdscript
CultivationManager.load_save_data(data.get("cultivation", {}))
```

**Step 4:** Commit

```bash
git add scripts/systems/event_bus.gd scripts/systems/save_manager.gd scripts/systems/game_manager.gd
git commit -m "feat: cultivation save/load and meditate signal"
```

---

### Task 4: Meditation UI

**Files:**
- Create: `scenes/ui/meditate.tscn`
- Create: `scripts/ui/meditate_ui.gd`

**Step 1:** Create `scripts/ui/meditate_ui.gd`:

```gdscript
extends CanvasLayer

@onready var panel: PanelContainer = $Panel
@onready var realm_label: Label = $Panel/MarginContainer/VBoxContainer/RealmLabel
@onready var exp_label: Label = $Panel/MarginContainer/VBoxContainer/ExpLabel
@onready var progress_bar: ProgressBar = $Panel/MarginContainer/VBoxContainer/ProgressBar
@onready var rate_label: Label = $Panel/MarginContainer/VBoxContainer/RateLabel
@onready var result_label: Label = $Panel/MarginContainer/VBoxContainer/ResultLabel
@onready var btn_1h: Button = $Panel/MarginContainer/VBoxContainer/BtnRow/Btn1H
@onready var btn_2h: Button = $Panel/MarginContainer/VBoxContainer/BtnRow/Btn2H
@onready var btn_4h: Button = $Panel/MarginContainer/VBoxContainer/BtnRow/Btn4H
@onready var close_btn: Button = $Panel/MarginContainer/VBoxContainer/CloseBtn

func _ready() -> void:
	panel.visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	EventBus.meditate_requested.connect(_open)
	btn_1h.pressed.connect(func(): _meditate(1))
	btn_2h.pressed.connect(func(): _meditate(2))
	btn_4h.pressed.connect(func(): _meditate(4))
	close_btn.pressed.connect(_close)

func _open() -> void:
	TimeManager.paused = true
	get_tree().paused = true
	result_label.text = ""
	_refresh()
	panel.visible = true

func _close() -> void:
	panel.visible = false
	get_tree().paused = false
	TimeManager.paused = false

func _refresh() -> void:
	realm_label.text = "境界: %s" % CultivationManager.get_level_name()
	var threshold := CultivationManager.get_next_threshold()
	exp_label.text = "修为: %d / %d" % [CultivationManager.exp, threshold]
	progress_bar.value = CultivationManager.get_progress() * 100.0
	rate_label.text = "打坐效率: %d修为/时辰" % CultivationManager.get_meditate_rate()

func _meditate(hours: int) -> void:
	var remaining := TimeManager.DAY_END_HOUR - TimeManager.hour
	if remaining <= 0:
		result_label.text = "天色已晚"
		return
	var actual_hours := mini(hours, remaining)
	var rate := CultivationManager.get_meditate_rate()
	var gained := rate * actual_hours
	CultivationManager.add_exp(gained)
	TimeManager.hour += actual_hours
	TimeManager.minute = 0
	TimeManager.time_changed.emit(TimeManager.hour, TimeManager.minute)
	if TimeManager.hour >= TimeManager.DAY_END_HOUR:
		result_label.text = "获得 %d 修为（天黑了）" % gained
		_refresh()
		return
	result_label.text = "获得 %d 修为" % gained
	_refresh()
	var player := get_tree().get_first_node_in_group("player")
	if player:
		EventBus.show_floating_text.emit("+%d修为" % gained, player.position - Vector2(0, 16), Color(0.6, 0.8, 1.0))

func _unhandled_input(event: InputEvent) -> void:
	if not panel.visible:
		return
	if event.is_action_pressed("pause"):
		_close()
		get_viewport().set_input_as_handled()
```

**Step 2:** Create `scenes/ui/meditate.tscn`:

```
[gd_scene format=3]

[ext_resource type="Script" path="res://scripts/ui/meditate_ui.gd" id="1_meditate"]

[node name="Meditate" type="CanvasLayer"]
layer = 20
process_mode = 3
script = ExtResource("1_meditate")

[node name="Panel" type="PanelContainer" parent="."]
visible = false
anchors_preset = 8
anchor_left = 0.5
anchor_top = 0.5
anchor_right = 0.5
anchor_bottom = 0.5
offset_left = -90.0
offset_top = -60.0
offset_right = 90.0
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

[node name="TitleLabel" type="Label" parent="Panel/MarginContainer/VBoxContainer"]
layout_mode = 2
theme_override_font_sizes/font_size = 10
text = "— 修 炼 —"
horizontal_alignment = 1

[node name="RealmLabel" type="Label" parent="Panel/MarginContainer/VBoxContainer"]
layout_mode = 2
theme_override_font_sizes/font_size = 9
text = "境界: 炼气"
horizontal_alignment = 1

[node name="ExpLabel" type="Label" parent="Panel/MarginContainer/VBoxContainer"]
layout_mode = 2
theme_override_font_sizes/font_size = 8
text = "修为: 0 / 200"
horizontal_alignment = 1

[node name="ProgressBar" type="ProgressBar" parent="Panel/MarginContainer/VBoxContainer"]
layout_mode = 2
custom_minimum_size = Vector2(0, 8)
max_value = 100.0
value = 0.0
show_percentage = false

[node name="RateLabel" type="Label" parent="Panel/MarginContainer/VBoxContainer"]
layout_mode = 2
theme_override_font_sizes/font_size = 8
text = "打坐效率: 10修为/时辰"
horizontal_alignment = 1

[node name="ResultLabel" type="Label" parent="Panel/MarginContainer/VBoxContainer"]
layout_mode = 2
theme_override_font_sizes/font_size = 9
theme_override_colors/font_color = Color(0.6, 0.8, 1.0, 1)
text = ""
horizontal_alignment = 1

[node name="BtnRow" type="HBoxContainer" parent="Panel/MarginContainer/VBoxContainer"]
layout_mode = 2
theme_override_constants/separation = 4
alignment = 1

[node name="Btn1H" type="Button" parent="Panel/MarginContainer/VBoxContainer/BtnRow"]
layout_mode = 2
theme_override_font_sizes/font_size = 8
text = "打坐1时辰"

[node name="Btn2H" type="Button" parent="Panel/MarginContainer/VBoxContainer/BtnRow"]
layout_mode = 2
theme_override_font_sizes/font_size = 8
text = "打坐2时辰"

[node name="Btn4H" type="Button" parent="Panel/MarginContainer/VBoxContainer/BtnRow"]
layout_mode = 2
theme_override_font_sizes/font_size = 8
text = "打坐4时辰"

[node name="CloseBtn" type="Button" parent="Panel/MarginContainer/VBoxContainer"]
layout_mode = 2
theme_override_font_sizes/font_size = 9
text = "关闭"
```

**Step 3:** Commit

```bash
git add scripts/ui/meditate_ui.gd scenes/ui/meditate.tscn
git commit -m "feat: meditation UI with time skip and EXP gain"
```

---

### Task 5: Player Integration — Bedroom, Elixir Consumption, Speed

**Files:**
- Modify: `scripts/player/player.gd`

**Step 1:** Add bedroom zone interaction in the empty-hand `match _current_zone:` block — add a new case after "药铺":

```gdscript
			"卧房":
				EventBus.meditate_requested.emit()
				return
```

**Step 2:** Add elixir consumption in the `_:` match arm. After the `elif item_id == "":` branch (harvest) and before the `else:` (raycast interact), add:

```gdscript
			elif ItemDB.is_elixir(item_id):
				_consume_elixir(item_id, tile_world)
```

**Step 3:** Add the `_consume_elixir` function at the end of the file:

```gdscript
func _consume_elixir(item_id: String, tile_world: Vector2) -> void:
	if not Inventory.remove_item(item_id):
		return
	var parts: PackedStringArray = item_id.split(":")
	var recipe_id: String = parts[1]
	var quality := int(parts[2])
	var recipe := AlchemyManager.get_recipe(recipe_id)
	var effect: Dictionary = recipe.get("effect", {})
	if effect.get("type", "") == "cultivation":
		var base_exp: int = effect.get("base_exp", 0)
		var multipliers := [0.5, 0.75, 1.0, 1.5]
		var gained := int(base_exp * multipliers[clampi(quality, 0, 3)])
		CultivationManager.add_exp(gained)
		EventBus.show_floating_text.emit("+%d修为" % gained, tile_world, Color(0.7, 0.5, 1.0))
```

**Step 4:** Update speed calculation in `_physics_process` — change the velocity line from:

```gdscript
		velocity = input * SPEED
```

to:

```gdscript
		velocity = input * SPEED * CultivationManager.get_speed_multiplier()
```

**Step 5:** Commit

```bash
git add scripts/player/player.gd
git commit -m "feat: bedroom meditation, elixir consumption, realm speed bonus"
```

---

### Task 6: Alchemy Quality Bonus

**Files:**
- Modify: `scripts/systems/alchemy_manager.gd`

**Step 1:** In `calculate_quality`, add realm bonus. Change:

```gdscript
	var final_quality := roundi(avg_quality) + element_mod + fire_modifier
```

to:

```gdscript
	var realm_bonus := CultivationManager.get_alchemy_bonus()
	var final_quality := roundi(avg_quality) + element_mod + fire_modifier + realm_bonus
```

**Step 2:** Commit

```bash
git add scripts/systems/alchemy_manager.gd
git commit -m "feat: realm alchemy quality bonus in calculate_quality"
```

---

### Task 7: HUD Realm Display

**Files:**
- Modify: `scenes/ui/hud.tscn`
- Modify: `scripts/ui/hud.gd`

**Step 1:** Add a realm label to `scenes/ui/hud.tscn`. Between TimeLabel and GoldLabel in the HBoxContainer, add:

```
[node name="RealmLabel" type="Label" parent="MarginContainer/HBoxContainer"]
layout_mode = 2
size_flags_horizontal = 3
theme_override_font_sizes/font_size = 10
text = "炼气 0/200"
horizontal_alignment = 1
```

**Step 2:** Update `scripts/ui/hud.gd`:

- Add `@onready var realm_label: Label = $MarginContainer/HBoxContainer/RealmLabel`
- Add `var _realm_tween: Tween`
- Connect `CultivationManager.level_up` signal in `_ready()`:
  ```gdscript
  CultivationManager.level_up.connect(_on_level_up)
  ```
- Add to `_update()`:
  ```gdscript
  _update_realm()
  ```
- Add `_update_realm` function:
  ```gdscript
  func _update_realm() -> void:
  	var threshold := CultivationManager.get_next_threshold()
  	realm_label.text = "%s %d/%d" % [CultivationManager.get_level_name(), CultivationManager.exp, threshold]
  ```
- Add `_on_level_up` function:
  ```gdscript
  func _on_level_up(level_name: String) -> void:
  	_update_realm()
  	if _realm_tween:
  		_realm_tween.kill()
  	realm_label.add_theme_color_override("font_color", Color(1, 0.9, 0.3))
  	_realm_tween = create_tween()
  	_realm_tween.tween_property(realm_label, "scale", Vector2(1.3, 1.3), 0.15)
  	_realm_tween.tween_property(realm_label, "scale", Vector2.ONE, 0.25)
  	_realm_tween.tween_interval(1.0)
  	_realm_tween.tween_callback(func(): realm_label.remove_theme_color_override("font_color"))
  	var player := get_tree().get_first_node_in_group("player")
  	if player:
  		EventBus.show_floating_text.emit("突破！%s境" % level_name, player.position - Vector2(0, 24), Color(1, 0.85, 0.2))
  ```
- Call `_update_realm()` in `_on_gold_changed` is NOT needed — instead add a general refresh. The simplest: connect `EventBus.action_performed` and any meditate event to update realm. Actually the cleanest approach: just update realm in `_process` or when the CultivationManager changes. Simplest: call `_update_realm()` in an interval or connect to level_up + a new exp_changed signal.

  Simplest approach: just update realm display whenever gold or time changes (those already fire frequently), by adding `_update_realm()` to `_update()`.

**Step 3:** Commit

```bash
git add scenes/ui/hud.tscn scripts/ui/hud.gd
git commit -m "feat: HUD realm display with breakthrough flash"
```

---

### Task 8: Day Summary EXP Tracking + Zone Hint

**Files:**
- Modify: `scripts/ui/day_summary.gd`
- Modify: `scripts/ui/zone_label.gd`

**Step 1:** In `scripts/ui/day_summary.gd`, add EXP tracking:

- Add `var _exp_start: int = 0` at the top with other vars
- In `_ready()` add: `_exp_start = CultivationManager.exp`
- In `_on_new_day()` add: `_exp_start = CultivationManager.exp`
- In `_show_summary()`, after the brew line, add:
  ```gdscript
  var exp_gained: int = CultivationManager.exp - _exp_start
  if exp_gained > 0:
  	text += "修为: +%d\n" % exp_gained
  text += "境界: %s\n" % CultivationManager.get_level_name()
  ```

**Step 2:** In `scripts/ui/zone_label.gd`, add bedroom hint to `ZONE_HINTS`:

```gdscript
"卧房": "空手按空格 — 修炼",
```

**Step 3:** Commit

```bash
git add scripts/ui/day_summary.gd scripts/ui/zone_label.gd
git commit -m "feat: day summary EXP tracking and bedroom zone hint"
```

---

### Task 9: Wire Meditation UI into Homestead

**Files:**
- Modify: `scenes/maps/homestead.tscn`

**Step 1:** Add ext_resource for meditate scene:

```
[ext_resource type="PackedScene" path="res://scenes/ui/meditate.tscn" id="17_meditate"]
```

**Step 2:** Add node instance at the end (before FloatingText):

```
[node name="Meditate" parent="." instance=ExtResource("17_meditate")]
```

**Step 3:** Commit

```bash
git add scenes/maps/homestead.tscn
git commit -m "feat: wire meditation UI into homestead scene"
```

---

### Task 10: Elixir Hotbar Support

**Files:**
- Modify: `scripts/ui/hotbar_ui.gd`

**Step 1:** In `_update_slot()`, the `else:` fallback currently shows `item_id.left(1)`. Add elixir handling before it:

Replace the `else:` branch at the end of the item_id checks:

```gdscript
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
```

**Step 2:** In `scripts/ui/herb_shop_ui.gd` — currently elixirs are only sold. To let players keep elixirs and put them in hotbar, no change needed here. Players get elixirs from alchemy crafting — they go into inventory. We need to let players add elixirs to hotbar.

Add to `scripts/ui/alchemy_ui.gd` in `_on_fire_finished`, after `Inventory.add_elixir(recipe_id, quality)`:

```gdscript
	var elixir_key := "elixir:" + recipe_id + ":" + str(quality)
	Hotbar.add_to_hotbar(elixir_key)
```

**Step 3:** Commit

```bash
git add scripts/ui/hotbar_ui.gd scripts/ui/alchemy_ui.gd
git commit -m "feat: elixir display in hotbar and auto-add after crafting"
```
