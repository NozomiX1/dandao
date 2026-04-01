# 炉鼎升级系统 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add a 4-tier furnace upgrade system (石炉→铜炉→银炉→金炉) that provides quality bonuses and wider fire minigame green zones.

**Architecture:** Data-driven design — furnace tiers defined in JSON, loaded by AlchemyManager. Quality calculation and fire minigame read furnace stats dynamically. Furnaces purchased in the material shop, gated by cultivation level.

**Tech Stack:** GDScript, JSON data files, Godot 4.6

---

### File Structure

| File | Operation | Responsibility |
|------|-----------|----------------|
| `data/furnaces.json` | Create | Furnace tier definitions (stats, costs, unlock requirements) |
| `scripts/systems/alchemy_manager.gd` | Modify | Load furnace data, track current furnace, provide bonus/green_size getters, save/load |
| `scripts/ui/fire_minigame.gd` | Modify | Replace `GREEN_SIZE` constant with dynamic value from AlchemyManager |
| `scripts/ui/alchemy_ui.gd` | Modify | Display current furnace name in title |
| `scripts/ui/material_shop_ui.gd` | Modify | Add furnace purchase section |
| `docs/progress.md` | Modify | Mark furnace upgrade complete |

---

### Task 1: Create furnace data file

**Files:**
- Create: `data/furnaces.json`

- [ ] **Step 1: Create furnaces.json**

```json
{
  "stone":  {"name": "石炉", "quality_bonus": 0, "green_size": 0.15, "required_realm": 0, "cost": 0},
  "copper": {"name": "铜炉", "quality_bonus": 0, "green_size": 0.18, "required_realm": 1, "cost": 500},
  "silver": {"name": "银炉", "quality_bonus": 1, "green_size": 0.21, "required_realm": 2, "cost": 1200},
  "gold":   {"name": "金炉", "quality_bonus": 1, "green_size": 0.25, "required_realm": 3, "cost": 2500}
}
```

Fields:
- `required_realm`: maps to `CultivationManager.level` (0=炼气, 1=筑基, 2=金丹, 3=元婴)
- `green_size`: replaces the fire minigame's `GREEN_SIZE` constant (default 0.15)
- `quality_bonus`: added to the alchemy quality formula (0 or 1)
- `cost`:灵石 price in material shop

- [ ] **Step 2: Validate JSON**

Run: `python3 -c "import json; json.load(open('data/furnaces.json')); print('OK')"`
Expected: `OK`

- [ ] **Step 3: Commit**

```bash
git add data/furnaces.json
git commit -m "feat: add furnace tier data definitions"
```

---

### Task 2: Add furnace logic to AlchemyManager

**Files:**
- Modify: `scripts/systems/alchemy_manager.gd`

This task adds: furnace data loading, current furnace tracking, bonus/green_size getters, purchase method, auto-upgrade logic, and save/load integration.

- [ ] **Step 1: Add furnace state variables and tier order**

After line 7 (`var proficiency_levels: Array = []`), add:

```gdscript
var furnace_data: Dictionary = {}
var current_furnace: String = "stone"
const FURNACE_ORDER := ["stone", "copper", "silver", "gold"]
```

- [ ] **Step 2: Add furnace data loading**

After line 13 (`_load_alchemy_data()`), add a call to the new loader:

```gdscript
	_load_furnace_data()
```

Then after the `_load_alchemy_data()` function (after line 22), add:

```gdscript
func _load_furnace_data() -> void:
	var file := FileAccess.open("res://data/furnaces.json", FileAccess.READ)
	furnace_data = JSON.parse_string(file.get_as_text())
```

- [ ] **Step 3: Add furnace getter functions**

After the new `_load_furnace_data()` function, add:

```gdscript
func get_furnace_bonus() -> int:
	return int(furnace_data[current_furnace].get("quality_bonus", 0))

func get_green_size() -> float:
	return float(furnace_data[current_furnace].get("green_size", 0.15))

func get_furnace_name() -> String:
	return furnace_data[current_furnace].get("name", "石炉")

func can_buy_furnace(furnace_id: String) -> bool:
	if furnace_id == current_furnace:
		return false
	if furnace_id not in furnace_data:
		return false
	var req_realm: int = int(furnace_data[furnace_id].get("required_realm", 0))
	if CultivationManager.level < req_realm:
		return false
	# Check if already owned (current furnace is same tier or higher)
	var current_idx: int = FURNACE_ORDER.find(current_furnace)
	var target_idx: int = FURNACE_ORDER.find(furnace_id)
	return target_idx > current_idx

func buy_furnace(furnace_id: String) -> bool:
	if not can_buy_furnace(furnace_id):
		return false
	var cost: int = int(furnace_data[furnace_id].get("cost", 0))
	if not Inventory.spend_gold(cost):
		return false
	current_furnace = furnace_id
	return true
```

- [ ] **Step 4: Hook furnace bonus into quality calculation**

In `calculate_quality()` (currently line 38-44), change line 43 from:

```gdscript
	var final_quality := roundi(avg_quality) + element_mod + fire_modifier + realm_bonus + prof_bonus
```

to:

```gdscript
	var furnace_bonus := get_furnace_bonus()
	var final_quality := roundi(avg_quality) + element_mod + fire_modifier + realm_bonus + prof_bonus + furnace_bonus
```

- [ ] **Step 5: Update save/load**

In `get_save_data()` (currently line 119-124), add `current_furnace` to the returned dictionary. Change to:

```gdscript
func get_save_data() -> Dictionary:
	return {
		"discovered": discovered.duplicate(),
		"unlocked_recipes": unlocked_recipes.duplicate(),
		"proficiency": proficiency.duplicate(),
		"current_furnace": current_furnace,
	}
```

In `load_save_data()` (currently line 126-131), add after the proficiency line:

```gdscript
	current_furnace = data.get("current_furnace", "stone")
```

- [ ] **Step 6: Commit**

```bash
git add scripts/systems/alchemy_manager.gd
git commit -m "feat: add furnace upgrade logic to AlchemyManager"
```

---

### Task 3: Make fire minigame use dynamic green size

**Files:**
- Modify: `scripts/ui/fire_minigame.gd`

- [ ] **Step 1: Replace GREEN_SIZE constant with dynamic getter**

Remove line 7:
```gdscript
const GREEN_SIZE: float = 0.15
```

Add a variable that's set on each game start. After line 10 (`const SPEED_FIERCE: float = 0.8`), add:

```gdscript
var green_size: float = 0.15
```

- [ ] **Step 2: Set green_size at start of each minigame**

In the `start()` function (line 27), add as the first line inside the function:

```gdscript
	green_size = AlchemyManager.get_green_size()
```

- [ ] **Step 3: Replace all GREEN_SIZE references with green_size**

In `_setup_stage()` (line 36-56), replace all `GREEN_SIZE` with `green_size`:

Line 40: `var green_top := target + green_size / 2.0`
Line 41: `var green_bot := target - green_size / 2.0`
Line 43: `green_zone.size.y = green_size * BAR_HEIGHT`

In `_lock_fire()` (line 76-88), replace:

Line 80: `if dist <= green_size / 2.0:`
Line 83: `elif dist <= green_size / 2.0 + YELLOW_SIZE:`

- [ ] **Step 4: Commit**

```bash
git add scripts/ui/fire_minigame.gd
git commit -m "feat: fire minigame uses dynamic green zone size from furnace tier"
```

---

### Task 4: Display furnace name in alchemy UI

**Files:**
- Modify: `scripts/ui/alchemy_ui.gd`

- [ ] **Step 1: Add title_label reference**

After line 9 (`@onready var close_btn: Button = ...`), add:

```gdscript
@onready var title_label: Label = $Panel/MarginContainer/VBoxContainer/TitleLabel
```

- [ ] **Step 2: Update title in _open()**

In `_open()` (line 28), add after `result_label.text = ""` (line 35):

```gdscript
	title_label.text = "炼丹炉 [%s]" % AlchemyManager.get_furnace_name()
```

- [ ] **Step 3: Commit**

```bash
git add scripts/ui/alchemy_ui.gd
git commit -m "feat: show current furnace name in alchemy UI title"
```

---

### Task 5: Add furnace purchase to material shop

**Files:**
- Modify: `scripts/ui/material_shop_ui.gd`

- [ ] **Step 1: Add furnace section to _refresh()**

At the end of `_refresh()` (after the exclusive seeds section, before the function ends — after line 131), add the furnace purchase section:

```gdscript
	# Furnace upgrades
	var has_furnace_section := false
	for furnace_id in AlchemyManager.FURNACE_ORDER:
		if furnace_id == "stone":
			continue
		var fdata: Dictionary = AlchemyManager.furnace_data.get(furnace_id, {})
		var req_realm: int = int(fdata.get("required_realm", 0))
		if CultivationManager.level < req_realm:
			continue
		if not has_furnace_section:
			has_furnace_section = true
			item_list.add_child(HSeparator.new())
			var header := Label.new()
			header.text = "— 炉鼎 —"
			header.add_theme_font_size_override("font_size", UIConfig.font_small)
			header.add_theme_color_override("font_color", Color(1.0, 0.7, 0.3))
			header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			item_list.add_child(header)

		var fname: String = fdata.get("name", furnace_id)
		var cost: int = int(fdata.get("cost", 0))
		var can_buy := AlchemyManager.can_buy_furnace(furnace_id)

		var row := HBoxContainer.new()
		var name_label := Label.new()
		name_label.text = fname
		name_label.add_theme_font_size_override("font_size", UIConfig.font_normal)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_label)

		var price_label := Label.new()
		if not can_buy:
			price_label.text = "已拥有"
			price_label.add_theme_color_override("font_color", Color(0.6, 0.6, 0.6))
		else:
			price_label.text = "%d灵石" % cost
		price_label.add_theme_font_size_override("font_size", UIConfig.font_normal)
		row.add_child(price_label)

		if can_buy:
			var btn := Button.new()
			btn.text = "购买"
			btn.add_theme_font_size_override("font_size", UIConfig.font_small)
			btn.disabled = Inventory.gold < cost
			var fid: String = furnace_id
			btn.pressed.connect(func(): _buy_furnace(fid))
			row.add_child(btn)

		item_list.add_child(row)
```

- [ ] **Step 2: Add _buy_furnace method**

After `_buy_seed()` (after line 154), add:

```gdscript
func _buy_furnace(furnace_id: String) -> void:
	if not AlchemyManager.buy_furnace(furnace_id):
		return
	var fname: String = AlchemyManager.get_furnace_name()
	var player := get_tree().get_first_node_in_group("player")
	if player:
		EventBus.show_floating_text.emit("获得 %s" % fname, player.position - Vector2(0, 16), Color(1.0, 0.7, 0.3))
	_refresh()
```

- [ ] **Step 3: Commit**

```bash
git add scripts/ui/material_shop_ui.gd
git commit -m "feat: add furnace purchase section to material shop"
```

---

### Task 6: Update progress tracker

**Files:**
- Modify: `docs/progress.md`

- [ ] **Step 1: Mark furnace upgrade complete**

Change line 43:
```markdown
- [ ] 炉鼎品质升级（石炉→铜炉→银炉→金炉）
```
to:
```markdown
- [x] 炉鼎品质升级（石炉→铜炉→银炉→金炉）
```

Update Layer 1 progress from `90%` to `95%` in the overview table (line 10).

In the priority table, change the 炉鼎升级 row to strikethrough:
Old: `| 低 | 炉鼎升级、工具升级 | 装备成长线 |`
New: `| 低 | ~~炉鼎升级~~、工具升级 | 装备成长线 |`

- [ ] **Step 2: Commit**

```bash
git add docs/progress.md
git commit -m "docs: mark furnace upgrade complete in progress tracker"
```
