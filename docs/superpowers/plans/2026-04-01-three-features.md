# 三功能实现计划：药材补齐 + 采集工具升级 + 变异丹药

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add 2 new herbs (reaching 12 total), a 3-tier gathering tool upgrade system, and a 2% mutant elixir mechanic.

**Architecture:** Data-driven — new herbs/recipes/tools defined in JSON, loaded by existing managers. Mutant elixir logic integrated into AlchemyManager's brew flow. Tool system mirrors the furnace upgrade pattern in WildernessManager.

**Tech Stack:** GDScript, JSON data files, Godot 4.6

---

### File Structure

| File | Operation | Responsibility |
|------|-----------|----------------|
| `data/herbs.json` | Modify | Add 2 new wild herbs (shenjinshi, wangyoucao) |
| `data/recipes.json` | Modify | Add 2 new recipes + mutant_effect to ALL recipes |
| `data/tools.json` | Create | Gathering tool tier definitions |
| `scripts/systems/wilderness_manager.gd` | Modify | Tool data loading, state, getters, purchase, quality/rare bonuses, save/load |
| `scripts/systems/alchemy_manager.gd` | Modify | Mutant elixir roll logic |
| `scripts/systems/item_db.gd` | Modify | Mutant elixir display name + sale price |
| `scripts/ui/alchemy_ui.gd` | Modify | Mutant result display (gold text) |
| `scripts/ui/material_shop_ui.gd` | Modify | Gathering tool purchase section |
| `scripts/systems/battle_manager.gd` | Modify | Mutant elixir enhanced effects in combat |
| `docs/progress.md` | Modify | Mark all 3 features complete |

---

### Task 1: Add 2 new herbs to data

**Files:**
- Modify: `data/herbs.json`

- [ ] **Step 1: Add shenjinshi and wangyoucao to herbs.json**

After the `jiuyang` entry (the last herb), add these two entries:

```json
  "shenjinshi": {
    "name": "深金石",
    "element": "metal",
    "grow_days": 0,
    "seed_cost": 0,
    "base_sale": 95,
    "seasons": ["autumn", "winter"],
    "wild_only": true
  },
  "wangyoucao": {
    "name": "忘忧草",
    "element": "earth",
    "grow_days": 0,
    "seed_cost": 0,
    "base_sale": 85,
    "seasons": ["spring", "summer"],
    "wild_only": true
  }
```

- [ ] **Step 2: Validate JSON**

Run: `python3 -c "import json; d=json.load(open('data/herbs.json')); print(len(d), 'herbs'); assert len(d)==12"`
Expected: `12 herbs`

- [ ] **Step 3: Commit**

```bash
git add data/herbs.json
git commit -m "feat: add shenjinshi and wangyoucao herbs (12 total)"
```

---

### Task 2: Add 2 new recipes + mutant_effect to all recipes

**Files:**
- Modify: `data/recipes.json`

- [ ] **Step 1: Add mutant_effect to every existing recipe**

For each existing recipe, add a `mutant_effect` field based on the effect type:

**cultivation type** recipes — double the base_exp:
- `peiyuan`: add `"mutant_effect": {"type": "cultivation", "base_exp": 80}`
- `cuihuo`: add `"mutant_effect": {"type": "cultivation", "base_exp": 90}`
- `shengxi`: add `"mutant_effect": {"type": "cultivation", "base_exp": 100}`
- `runze`: add `"mutant_effect": {"type": "cultivation", "base_exp": 96}`
- `gutu`: add `"mutant_effect": {"type": "cultivation", "base_exp": 110}`
- `ningshen`: add `"mutant_effect": {"type": "cultivation", "base_exp": 200}`
- `lieyan`: add `"mutant_effect": {"type": "cultivation", "base_exp": 240}`
- `xuanbing`: add `"mutant_effect": {"type": "cultivation", "base_exp": 200}`
- `tiandi`: add `"mutant_effect": {"type": "cultivation", "base_exp": 300}`
- `guiyuan`: add `"mutant_effect": {"type": "cultivation", "base_exp": 190}`
- `shouling`: add `"mutant_effect": {"type": "cultivation", "base_exp": 160}`
- `fengsui`: add `"mutant_effect": {"type": "cultivation", "base_exp": 260}`

**heal type** — double the amount:
- `huichun`: add `"mutant_effect": {"type": "heal", "amount": 60}`

**def_buff type** — double the amount:
- `cuiti`: add `"mutant_effect": {"type": "def_buff", "amount": 10, "turns": 3}`

**atk_buff type** — double the amount:
- `liegong`: add `"mutant_effect": {"type": "atk_buff", "amount": 10, "turns": 3, "element": "fire"}`

**atk_element_buff type** — extend turns to 5:
- `muling`: add `"mutant_effect": {"type": "atk_element_buff", "element": "wood", "turns": 5}`
- `shuijing`: add `"mutant_effect": {"type": "atk_element_buff", "element": "water", "turns": 5}`
- `houtu_dan`: add `"mutant_effect": {"type": "atk_element_buff", "element": "earth", "turns": 5}`
- `jinfeng_dan`: add `"mutant_effect": {"type": "atk_element_buff", "element": "metal", "turns": 5}`

- [ ] **Step 2: Add 2 new recipes at end of recipes.json**

After `jinfeng_dan` (the last recipe), add:

```json
  "jinsui": {
    "name": "金髓丹",
    "materials": ["shenjinshi", "jinfeng"],
    "element_relation": "synergy",
    "base_sale": 320,
    "fire_targets": [0.48, 0.70],
    "effect": {"type": "cultivation", "base_exp": 110},
    "mutant_effect": {"type": "cultivation", "base_exp": 220},
    "locked": true
  },
  "diling": {
    "name": "地灵丹",
    "materials": ["wangyoucao", "houtu"],
    "element_relation": "synergy",
    "base_sale": 320,
    "fire_targets": [0.44, 0.68],
    "effect": {"type": "cultivation", "base_exp": 110},
    "mutant_effect": {"type": "cultivation", "base_exp": 220},
    "locked": true
  }
```

- [ ] **Step 3: Validate JSON**

Run: `python3 -c "import json; d=json.load(open('data/recipes.json')); print(len(d), 'recipes'); assert all('mutant_effect' in v for v in d.values()), 'missing mutant_effect'"`
Expected: `21 recipes`

- [ ] **Step 4: Commit**

```bash
git add data/recipes.json
git commit -m "feat: add jinsui/diling recipes and mutant_effect to all recipes"
```

---

### Task 3: Create gathering tool data file

**Files:**
- Create: `data/tools.json`

- [ ] **Step 1: Create tools.json**

```json
{
  "iron_sickle":   {"name": "铁镰",   "quality_bonus": 0, "rare_bonus": 0.0,  "required_realm": 0, "cost": 0},
  "silver_sickle": {"name": "灵银镰", "quality_bonus": 1, "rare_bonus": 0.0,  "required_realm": 1, "cost": 600},
  "dark_sickle":   {"name": "玄铁镰", "quality_bonus": 1, "rare_bonus": 0.15, "required_realm": 2, "cost": 1500}
}
```

- [ ] **Step 2: Validate JSON**

Run: `python3 -c "import json; json.load(open('data/tools.json')); print('OK')"`
Expected: `OK`

- [ ] **Step 3: Commit**

```bash
git add data/tools.json
git commit -m "feat: add gathering tool tier data definitions"
```

---

### Task 4: Add tool logic to WildernessManager

**Files:**
- Modify: `scripts/systems/wilderness_manager.gd`

Current file is 170 lines. This task adds: tool data loading, current tool tracking, bonus getters, purchase method, and save/load integration. Mirrors the furnace upgrade pattern in AlchemyManager.

- [ ] **Step 1: Add tool state variables**

After line 9 (`var defeated_today: Array = []`), add:

```gdscript
var tool_data: Dictionary = {}
var current_tool: String = "iron_sickle"
const TOOL_ORDER := ["iron_sickle", "silver_sickle", "dark_sickle"]
```

- [ ] **Step 2: Add tool data loading**

After line 26 (`TimeManager.day_changed.connect(_on_day_changed)`), add:

```gdscript
	_load_tool_data()
```

After the `_on_day_changed` function (after line 155), add:

```gdscript
func _load_tool_data() -> void:
	var file := FileAccess.open("res://data/tools.json", FileAccess.READ)
	tool_data = JSON.parse_string(file.get_as_text())
```

- [ ] **Step 3: Add tool getter functions**

After `_load_tool_data()`, add:

```gdscript
func get_tool_bonus() -> int:
	return int(tool_data[current_tool].get("quality_bonus", 0))

func get_rare_bonus() -> float:
	return float(tool_data[current_tool].get("rare_bonus", 0.0))

func get_tool_name() -> String:
	return tool_data[current_tool].get("name", "铁镰")

func can_buy_tool(tool_id: String) -> bool:
	if tool_id == current_tool:
		return false
	if tool_id not in tool_data:
		return false
	var req_realm: int = int(tool_data[tool_id].get("required_realm", 0))
	if CultivationManager.level < req_realm:
		return false
	var current_idx: int = TOOL_ORDER.find(current_tool)
	var target_idx: int = TOOL_ORDER.find(tool_id)
	return target_idx > current_idx

func buy_tool(tool_id: String) -> bool:
	if not can_buy_tool(tool_id):
		return false
	var cost: int = int(tool_data[tool_id].get("cost", 0))
	if not Inventory.spend_gold(cost):
		return false
	current_tool = tool_id
	return true
```

- [ ] **Step 4: Hook tool bonus into collect() quality**

In `collect()` (line 63-82), after line 74 (the rain quality boost):

```gdscript
		if rain_herb.get("element", "") == "water":
			quality_index = mini(quality_index + 1, 3)
```

Add tool bonus right after (after line 74, before `Inventory.add_herb`):

```gdscript
	quality_index = clampi(quality_index + get_tool_bonus(), 0, 3)
```

Note: This line should be OUTSIDE the `if WeatherManager.is_rainy():` block, at the same indent level as that if-block. It goes right before `Inventory.add_herb(item.herb_id, quality_index)`.

- [ ] **Step 5: Hook tool rare bonus into refresh() spawn**

In `refresh()` (line 28-61), after line 35 (`var rare_chance := RARE_CHANCE`), add:

```gdscript
	rare_chance += get_rare_bonus()
```

This goes right after the initial assignment, before the weather modifiers.

- [ ] **Step 6: Update save/load**

In `get_save_data()` (line 157-164), add to the returned dictionary:

```gdscript
		"current_tool": current_tool,
```

In `load_save_data()` (line 166-170), add after the last line:

```gdscript
	current_tool = data.get("current_tool", "iron_sickle")
```

- [ ] **Step 7: Commit**

```bash
git add scripts/systems/wilderness_manager.gd
git commit -m "feat: add gathering tool upgrade logic to WildernessManager"
```

---

### Task 5: Add tool purchase to material shop

**Files:**
- Modify: `scripts/ui/material_shop_ui.gd`

This task adds a "— 采集工具 —" section after the furnace section in `_refresh()`, and a `_buy_tool()` method. The pattern is identical to the furnace purchase code.

- [ ] **Step 1: Add tool section at end of _refresh()**

At the end of `_refresh()`, after the furnace section (after the `item_list.add_child(row)` that ends the furnace loop), add:

```gdscript
	# Gathering tool upgrades
	var has_tool_section := false
	for tool_id in WildernessManager.TOOL_ORDER:
		if tool_id == "iron_sickle":
			continue
		var tdata: Dictionary = WildernessManager.tool_data.get(tool_id, {})
		var req_realm: int = int(tdata.get("required_realm", 0))
		if CultivationManager.level < req_realm:
			continue
		if not has_tool_section:
			has_tool_section = true
			item_list.add_child(HSeparator.new())
			var header := Label.new()
			header.text = "— 采集工具 —"
			header.add_theme_font_size_override("font_size", UIConfig.font_small)
			header.add_theme_color_override("font_color", Color(0.3, 0.9, 0.6))
			header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			item_list.add_child(header)

		var tname: String = tdata.get("name", tool_id)
		var cost: int = int(tdata.get("cost", 0))
		var can_buy := WildernessManager.can_buy_tool(tool_id)

		var row := HBoxContainer.new()
		var name_label := Label.new()
		name_label.text = tname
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
			var tid: String = tool_id
			btn.pressed.connect(func(): _buy_tool(tid))
			row.add_child(btn)

		item_list.add_child(row)
```

- [ ] **Step 2: Add _buy_tool method**

After `_buy_furnace()`, add:

```gdscript
func _buy_tool(tool_id: String) -> void:
	if not WildernessManager.buy_tool(tool_id):
		return
	var tname: String = WildernessManager.get_tool_name()
	var player := get_tree().get_first_node_in_group("player")
	if player:
		EventBus.show_floating_text.emit("获得 %s" % tname, player.position - Vector2(0, 16), Color(0.3, 0.9, 0.6))
	_refresh()
```

- [ ] **Step 3: Commit**

```bash
git add scripts/ui/material_shop_ui.gd
git commit -m "feat: add gathering tool purchase section to material shop"
```

---

### Task 6: Add mutant elixir logic to AlchemyManager

**Files:**
- Modify: `scripts/systems/alchemy_manager.gd`

This task adds a mutation roll function that the alchemy UI will call after normal quality calculation.

- [ ] **Step 1: Add mutation constants and roll function**

After the `FURNACE_ORDER` const (line 10), add:

```gdscript
const MUTANT_CHANCE := 0.02
```

After `buy_furnace()` (the last furnace function), add:

```gdscript
func roll_mutation() -> String:
	if randf() >= MUTANT_CHANCE:
		return "none"
	if randf() < 0.5:
		return "quality"
	return "special"

func get_mutant_effect(recipe_id: String) -> Dictionary:
	var recipe: Dictionary = recipes.get(recipe_id, {})
	return recipe.get("mutant_effect", recipe.get("effect", {}))
```

- [ ] **Step 2: Commit**

```bash
git add scripts/systems/alchemy_manager.gd
git commit -m "feat: add mutant elixir roll logic to AlchemyManager"
```

---

### Task 7: Update ItemDB for mutant elixir display

**Files:**
- Modify: `scripts/systems/item_db.gd`

Mutant elixirs use the key format `elixir:<recipe_id>:mutant`. ItemDB needs to recognize this and display "丹药名·异" with appropriate sale price.

- [ ] **Step 1: Update get_elixir_display_name()**

Replace the current `get_elixir_display_name()` function (lines 79-86) with:

```gdscript
func get_elixir_display_name(item_id: String) -> String:
	var parts: PackedStringArray = item_id.split(":")
	if parts.size() < 3:
		return item_id
	var recipe_id: String = parts[1]
	var quality_str: String = parts[2]
	var recipe := AlchemyManager.get_recipe(recipe_id)
	if quality_str == "mutant":
		return "%s·异" % recipe.get("name", recipe_id)
	var quality := int(quality_str)
	return "%s(%s)" % [recipe.get("name", recipe_id), get_quality_name(quality)]
```

- [ ] **Step 2: Update get_elixir_sale_price()**

Replace the current `get_elixir_sale_price()` function (lines 88-94) with:

```gdscript
func get_elixir_sale_price(recipe_id: String, quality: int) -> int:
	var recipe := AlchemyManager.get_recipe(recipe_id)
	var base: int = recipe.get("base_sale", 0)
	var price := int(base * QUALITY_MULTIPLIERS[clampi(quality, 0, 3)])
	if RandomEventManager.is_sanxiu_visit_active(recipe_id):
		price *= 3
	return price

func get_mutant_sale_price(recipe_id: String) -> int:
	var recipe := AlchemyManager.get_recipe(recipe_id)
	var base: int = recipe.get("base_sale", 0)
	var price := base * 2
	if RandomEventManager.is_sanxiu_visit_active(recipe_id):
		price *= 3
	return price
```

- [ ] **Step 3: Commit**

```bash
git add scripts/systems/item_db.gd
git commit -m "feat: add mutant elixir display name and sale price to ItemDB"
```

---

### Task 8: Update alchemy UI for mutant result display

**Files:**
- Modify: `scripts/ui/alchemy_ui.gd`

In `_on_fire_finished()`, after the normal quality calculation, add mutation roll and handle results.

- [ ] **Step 1: Add mutation logic to _on_fire_finished()**

Replace the current `_on_fire_finished()` function (lines 131-158) with:

```gdscript
func _on_fire_finished(fire_modifier: int) -> void:
	var recipe_id := AlchemyManager.find_recipe(_slot_a, _slot_b)
	var qa: int = _quality_a if _quality_a >= 0 else 2
	var qb: int = _quality_b if _quality_b >= 0 else 2
	var quality := AlchemyManager.calculate_quality(recipe_id, qa, qb, fire_modifier)
	var recipe := AlchemyManager.get_recipe(recipe_id)
	var recipe_name: String = recipe.get("name", recipe_id)

	var mutation := AlchemyManager.roll_mutation()
	var is_mutant_special := false

	if mutation == "quality":
		quality = 3
	elif mutation == "special":
		is_mutant_special = true

	if is_mutant_special:
		Inventory.add_item("elixir:" + recipe_id + ":mutant")
		Hotbar.add_to_hotbar("elixir:" + recipe_id + ":mutant")
	else:
		Inventory.add_elixir(recipe_id, quality)
		Hotbar.add_to_hotbar("elixir:" + recipe_id + ":" + str(quality))

	CodexManager.record_brew(recipe_id)
	EventBus.action_performed.emit("brew", Vector2i.ZERO)
	var is_new := AlchemyManager.discover(recipe_id)
	var prof_level_up := AlchemyManager.add_proficiency(recipe_id)

	if is_mutant_special:
		_set_result("变异！%s·异" % recipe_name, Color(1.0, 0.85, 0.2))
	elif mutation == "quality":
		var quality_name := ItemDB.get_quality_name(quality)
		_set_result("变异！极品 %s" % recipe_name, Color(1.0, 0.85, 0.2))
	elif is_new:
		var quality_name := ItemDB.get_quality_name(quality)
		_set_result("新丹方！%s(%s)" % [recipe_name, quality_name], Color(1, 0.9, 0.3))
	elif prof_level_up >= 0:
		var prof_name := AlchemyManager.get_proficiency_name(recipe_id)
		var quality_name := ItemDB.get_quality_name(quality)
		_set_result("丹术精进：%s！%s(%s)" % [prof_name, recipe_name, quality_name], Color(0.6, 0.9, 1.0))
	else:
		var quality_name := ItemDB.get_quality_name(quality)
		_set_result("炼成 %s(%s)" % [recipe_name, quality_name], Color(0.4, 1, 0.5))

	var player := get_tree().get_first_node_in_group("player")
	if player:
		if mutation != "none":
			EventBus.show_floating_text.emit("变异！", player.position - Vector2(0, 16), Color(1.0, 0.85, 0.2))
		else:
			EventBus.show_floating_text.emit("炼成 %s" % recipe_name, player.position - Vector2(0, 16), Color(0.9, 0.6, 1.0))
	_slot_a = ""
	_slot_b = ""
	_update_slots()
	_update_recipe_book()
```

- [ ] **Step 2: Commit**

```bash
git add scripts/ui/alchemy_ui.gd
git commit -m "feat: add mutant elixir display to alchemy UI"
```

---

### Task 9: Update BattleManager for mutant elixir effects

**Files:**
- Modify: `scripts/systems/battle_manager.gd`

In `player_use_elixir()`, detect mutant elixirs and use `mutant_effect` instead of normal `effect`.

- [ ] **Step 1: Update player_use_elixir() to handle mutant elixirs**

Replace lines 141-149 (the parts parsing and effect lookup section) of `player_use_elixir()`:

Current code:
```gdscript
	var parts: PackedStringArray = item_id.split(":")
	var recipe_id: String = parts[1]
	var quality := int(parts[2])
	var recipe := AlchemyManager.get_recipe(recipe_id)
	var effect: Dictionary = recipe.get("effect", {})
	var effect_type: String = effect.get("type", "cultivation")
	var recipe_name: String = recipe.get("name", recipe_id)
	var quality_mult := [0.5, 0.75, 1.0, 1.5]
	var mult: float = quality_mult[clampi(quality, 0, 3)]
```

Replace with:
```gdscript
	var parts: PackedStringArray = item_id.split(":")
	var recipe_id: String = parts[1]
	var quality_str: String = parts[2]
	var is_mutant := quality_str == "mutant"
	var recipe := AlchemyManager.get_recipe(recipe_id)
	var effect: Dictionary
	if is_mutant:
		effect = AlchemyManager.get_mutant_effect(recipe_id)
	else:
		effect = recipe.get("effect", {})
	var effect_type: String = effect.get("type", "cultivation")
	var recipe_name: String = recipe.get("name", recipe_id)
	if is_mutant:
		recipe_name += "·异"
	var quality_mult := [0.5, 0.75, 1.0, 1.5]
	var mult: float = 1.5 if is_mutant else quality_mult[clampi(int(quality_str), 0, 3)]
```

- [ ] **Step 2: Commit**

```bash
git add scripts/systems/battle_manager.gd
git commit -m "feat: support mutant elixir effects in battle"
```

---

### Task 10: Update progress tracker

**Files:**
- Modify: `docs/progress.md`

- [ ] **Step 1: Mark features complete**

In Layer 1 section, change:
```markdown
- [ ] 变异丹药（2%概率产出未知丹药）
- [ ] 药材补齐至 12 种
```
to:
```markdown
- [x] 变异丹药（2%概率产出变异丹药）
- [x] 药材补齐至 12 种
```

In Layer 2 section, change:
```markdown
- [ ] 采集工具升级（铁镰→灵银镰）
```
to:
```markdown
- [x] 采集工具升级（铁镰→灵银镰→玄铁镰）
```

Update overview table:
- Layer 1: `95%` → `100%` and description to `完成`
- Layer 2: `95%` → `100%` and description to `完成`

In the priority table, update the low priority row:
Old: `| 低 | ~~炉鼎升级~~、工具升级 | 装备成长线 |`
New: `| 低 | ~~炉鼎升级~~、~~工具升级~~ | 装备成长线 |`

Old: `| 低 | 小地图、变异丹药 | 锦上添花 |`
New: `| 低 | 小地图、~~变异丹药~~ | 锦上添花 |`

- [ ] **Step 2: Commit**

```bash
git add docs/progress.md
git commit -m "docs: mark herb completion, mutant elixirs, and tool upgrade complete"
```
