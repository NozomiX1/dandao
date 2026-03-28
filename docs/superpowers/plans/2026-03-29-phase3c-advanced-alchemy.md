# Phase 3C: Advanced Alchemy — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add recipe unlock system and per-recipe proficiency that rewards repeated crafting with quality bonuses.

**Architecture:** `AlchemyManager` gains `unlocked_recipes` array (replacing `discovered` for gating) and `proficiency` dictionary. `alchemy_ui.gd` filters recipes by unlock status and shows proficiency level/progress. New `data/alchemy.json` defines proficiency thresholds. The 5 advanced recipes already exist in `recipes.json` with `locked: true`.

**Tech Stack:** Godot 4.6, GDScript

---

### Task 1: Create alchemy.json proficiency data

**Files:**
- Create: `data/alchemy.json`

- [ ] **Step 1: Create proficiency level definitions**

Create `data/alchemy.json`:

```json
{
  "proficiency_levels": [
    {"name": "初学", "required": 0, "bonus": 0},
    {"name": "小成", "required": 5, "bonus": 1},
    {"name": "大成", "required": 15, "bonus": 2},
    {"name": "登峰", "required": 30, "bonus": 3}
  ]
}
```

- [ ] **Step 2: Commit**

```bash
git add data/alchemy.json
git commit -m "data: add alchemy proficiency level definitions"
```

---

### Task 2: Add unlock and proficiency systems to AlchemyManager

**Files:**
- Modify: `scripts/systems/alchemy_manager.gd`

- [ ] **Step 1: Replace the full file**

Replace `scripts/systems/alchemy_manager.gd` with:

```gdscript
extends Node

var recipes: Dictionary = {}
var discovered: Dictionary = {}  # recipe_id -> true (legacy: tracks if player has ever crafted)
var unlocked_recipes: Array = []  # recipe IDs the player can craft
var proficiency: Dictionary = {}  # recipe_id -> craft count
var proficiency_levels: Array = []

const DEFAULT_UNLOCKED := ["peiyuan", "cuihuo", "shengxi", "runze", "gutu"]

func _ready() -> void:
	_load_recipes()
	_load_alchemy_data()

func _load_recipes() -> void:
	var file := FileAccess.open("res://data/recipes.json", FileAccess.READ)
	recipes = JSON.parse_string(file.get_as_text())

func _load_alchemy_data() -> void:
	var file := FileAccess.open("res://data/alchemy.json", FileAccess.READ)
	var data: Dictionary = JSON.parse_string(file.get_as_text())
	proficiency_levels = data.get("proficiency_levels", [])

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
	var realm_bonus := CultivationManager.get_alchemy_bonus()
	var prof_bonus := get_proficiency_bonus(recipe_id)
	var final_quality := roundi(avg_quality) + element_mod + fire_modifier + realm_bonus + prof_bonus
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

# --- Unlock system ---

func is_recipe_unlocked(recipe_id: String) -> bool:
	return recipe_id in unlocked_recipes

func unlock_recipe(recipe_id: String) -> void:
	if recipe_id not in unlocked_recipes:
		unlocked_recipes.append(recipe_id)

# --- Proficiency system ---

func add_proficiency(recipe_id: String) -> int:
	proficiency[recipe_id] = proficiency.get(recipe_id, 0) + 1
	var old_level := _get_level_for_count(proficiency[recipe_id] - 1)
	var new_level := _get_level_for_count(proficiency[recipe_id])
	if new_level > old_level:
		return new_level  # level up happened
	return -1  # no level change

func get_proficiency_count(recipe_id: String) -> int:
	return proficiency.get(recipe_id, 0)

func get_proficiency_level(recipe_id: String) -> int:
	return _get_level_for_count(get_proficiency_count(recipe_id))

func get_proficiency_bonus(recipe_id: String) -> int:
	var level := get_proficiency_level(recipe_id)
	if level < proficiency_levels.size():
		return int(proficiency_levels[level].get("bonus", 0))
	return 0

func get_proficiency_name(recipe_id: String) -> String:
	var level := get_proficiency_level(recipe_id)
	if level < proficiency_levels.size():
		return proficiency_levels[level].get("name", "")
	return ""

func get_next_proficiency_threshold(recipe_id: String) -> int:
	var level := get_proficiency_level(recipe_id)
	if level + 1 < proficiency_levels.size():
		return int(proficiency_levels[level + 1].get("required", 999))
	return int(proficiency_levels[level].get("required", 0))

func _get_level_for_count(count: int) -> int:
	var level := 0
	for i in range(proficiency_levels.size()):
		if count >= int(proficiency_levels[i].get("required", 0)):
			level = i
	return level

# --- Save/load ---

func get_save_data() -> Dictionary:
	return {
		"discovered": discovered.duplicate(),
		"unlocked_recipes": unlocked_recipes.duplicate(),
		"proficiency": proficiency.duplicate(),
	}

func load_save_data(data: Dictionary) -> void:
	discovered = data.get("discovered", {})
	unlocked_recipes = data.get("unlocked_recipes", [])
	if unlocked_recipes.is_empty():
		unlocked_recipes = DEFAULT_UNLOCKED.duplicate()
	proficiency = data.get("proficiency", {})
```

Key changes from the original:
- Added `unlocked_recipes` array (default 5 basic recipes)
- Added `proficiency` dictionary and level calculation
- `calculate_quality` now includes `prof_bonus`
- `unlock_recipe()` for recipe shop / quest rewards (replaces the old `discover()` usage for unlock gating)
- `discover()` kept for "first time crafted" detection
- Save/load includes all new fields

- [ ] **Step 2: Commit**

```bash
git add scripts/systems/alchemy_manager.gd
git commit -m "feat: add recipe unlock and proficiency systems to AlchemyManager"
```

---

### Task 3: Update recipe shop to use unlock_recipe

**Files:**
- Modify: `scripts/ui/recipe_shop_ui.gd`

- [ ] **Step 1: Change _buy to use unlock_recipe instead of discover**

In `scripts/ui/recipe_shop_ui.gd`, read the file, then change `_buy()` and `_refresh()`:

In `_refresh()`, change the `owned` check from:
```gdscript
		var owned := AlchemyManager.is_discovered(recipe_id)
```
to:
```gdscript
		var owned := AlchemyManager.is_recipe_unlocked(recipe_id)
```

In `_buy()`, change:
```gdscript
	AlchemyManager.discover(recipe_id)
```
to:
```gdscript
	AlchemyManager.unlock_recipe(recipe_id)
```

- [ ] **Step 2: Commit**

```bash
git add scripts/ui/recipe_shop_ui.gd
git commit -m "feat: recipe shop uses unlock_recipe instead of discover"
```

---

### Task 4: Update quest reward to use unlock_recipe

**Files:**
- Modify: `scripts/systems/quest_manager.gd`

- [ ] **Step 1: Change _grant_reward recipe_unlock**

In `scripts/systems/quest_manager.gd`, read the file, find `_grant_reward()`. Change:
```gdscript
		"recipe_unlock":
			AlchemyManager.discover(str(rvalue))
```
to:
```gdscript
		"recipe_unlock":
			AlchemyManager.unlock_recipe(str(rvalue))
```

- [ ] **Step 2: Commit**

```bash
git add scripts/systems/quest_manager.gd
git commit -m "feat: quest rewards use unlock_recipe for recipe_unlock type"
```

---

### Task 5: Update Alchemy UI — filter by unlocked, show proficiency

**Files:**
- Modify: `scripts/ui/alchemy_ui.gd`

- [ ] **Step 1: Update _update_recipe_book to filter by unlocked and show proficiency**

In `scripts/ui/alchemy_ui.gd`, replace the `_update_recipe_book()` function with:

```gdscript
func _update_recipe_book() -> void:
	if _selecting_slot != "":
		return
	for child in recipe_list.get_children():
		child.queue_free()
	var title := Label.new()
	title.text = "— 丹方册 —"
	title.add_theme_font_size_override("font_size", 9)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	recipe_list.add_child(title)
	for recipe_id in AlchemyManager.recipes:
		if not AlchemyManager.is_recipe_unlocked(recipe_id):
			continue
		var recipe := AlchemyManager.get_recipe(recipe_id)
		var mats: Array = recipe["materials"]
		var herb_a := ItemDB.get_herb(mats[0])
		var herb_b := ItemDB.get_herb(mats[1])
		var prof_name := AlchemyManager.get_proficiency_name(recipe_id)
		var btn := Button.new()
		if AlchemyManager.is_discovered(recipe_id):
			btn.text = "%s [%s] = %s + %s" % [recipe.get("name", ""), prof_name, herb_a.get("name", ""), herb_b.get("name", "")]
		else:
			btn.text = "%s [%s] = ??? + ???" % [recipe.get("name", ""), prof_name]
		btn.add_theme_font_size_override("font_size", 8)
		var rid: String = recipe_id
		if AlchemyManager.is_discovered(recipe_id):
			btn.pressed.connect(func(): _auto_fill_recipe(rid))
		recipe_list.add_child(btn)
```

Changes:
- Filters by `is_recipe_unlocked` instead of showing "???" for all undiscovered
- Only shows unlocked recipes (locked ones are completely hidden)
- Shows proficiency level name in brackets: "培元丹 [小成]"
- Undiscovered but unlocked recipes show name but hide materials

- [ ] **Step 2: Update _on_fire_finished to track proficiency**

In `_on_fire_finished()`, add proficiency tracking after `var is_new := AlchemyManager.discover(recipe_id)`:

Find:
```gdscript
	var is_new := AlchemyManager.discover(recipe_id)
	var recipe := AlchemyManager.get_recipe(recipe_id)
	var quality_name := ItemDB.get_quality_name(quality)
	if is_new:
		_set_result("新丹方！%s(%s)" % [recipe.get("name", ""), quality_name], Color(1, 0.9, 0.3))
	else:
		_set_result("炼成 %s(%s)" % [recipe.get("name", ""), quality_name], Color(0.4, 1, 0.5))
```

Replace with:
```gdscript
	var is_new := AlchemyManager.discover(recipe_id)
	var prof_level_up := AlchemyManager.add_proficiency(recipe_id)
	var recipe := AlchemyManager.get_recipe(recipe_id)
	var quality_name := ItemDB.get_quality_name(quality)
	if is_new:
		_set_result("新丹方！%s(%s)" % [recipe.get("name", ""), quality_name], Color(1, 0.9, 0.3))
	elif prof_level_up >= 0:
		var prof_name := AlchemyManager.get_proficiency_name(recipe_id)
		_set_result("丹术精进：%s！%s(%s)" % [prof_name, recipe.get("name", ""), quality_name], Color(0.6, 0.9, 1.0))
	else:
		_set_result("炼成 %s(%s)" % [recipe.get("name", ""), quality_name], Color(0.4, 1, 0.5))
```

- [ ] **Step 3: Commit**

```bash
git add scripts/ui/alchemy_ui.gd
git commit -m "feat: alchemy UI filters by unlocked recipes and shows proficiency"
```

---

### Task 6: Add recipe_unlocked signal and alchemy_ui.gd notification

**Files:**
- Modify: `scripts/systems/event_bus.gd`
- Modify: `scripts/systems/alchemy_manager.gd`

- [ ] **Step 1: Add signal to EventBus**

In `scripts/systems/event_bus.gd`, add after the last signal:

```gdscript
@warning_ignore("unused_signal")
signal recipe_unlocked(recipe_id: String)
```

- [ ] **Step 2: Emit signal in unlock_recipe**

In `scripts/systems/alchemy_manager.gd`, update `unlock_recipe()`:

```gdscript
func unlock_recipe(recipe_id: String) -> void:
	if recipe_id not in unlocked_recipes:
		unlocked_recipes.append(recipe_id)
		EventBus.recipe_unlocked.emit(recipe_id)
```

- [ ] **Step 3: Commit**

```bash
git add scripts/systems/event_bus.gd scripts/systems/alchemy_manager.gd
git commit -m "feat: emit recipe_unlocked signal when new recipe is unlocked"
```

---

### Task 7: Manual testing

**Files:** None (manual testing)

- [ ] **Step 1: Reload Godot editor**

- [ ] **Step 2: Test recipe unlock**
1. Go to town, open recipe shop (方老)
2. Buy a recipe → should show "获得丹方"
3. Return to homestead, open alchemy (丹房)
4. Verify: purchased recipe appears in recipe book
5. Verify: locked recipes do NOT appear

- [ ] **Step 3: Test proficiency**
1. Craft the same recipe 5 times
2. After 5th craft → should show "丹术精进：小成！"
3. Verify: recipe book shows "[小成]" next to that recipe
4. Verify: quality of crafted elixirs improves (proficiency bonus +1)

- [ ] **Step 4: Test quest unlock reward**
1. Talk to elder (无名道人), complete the realm quest (main_02)
2. Reward should unlock "凝神丹" recipe
3. Verify it appears in alchemy recipe book

- [ ] **Step 5: Test save/load**
1. Unlock recipes, gain proficiency
2. Save, quit, reload
3. Verify: unlocked recipes and proficiency preserved

- [ ] **Step 6: Commit**

```bash
git add -A
git commit -m "feat: Phase 3C complete — recipe unlock and proficiency systems"
```
