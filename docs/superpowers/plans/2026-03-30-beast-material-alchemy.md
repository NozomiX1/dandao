# Beast Material Alchemy Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add 5 new alchemy recipes using beast materials, with 3 combat elixirs (heal/ATK buff/DEF buff) and 2 high-value cultivation elixirs, closing the combat-to-alchemy loop.

**Architecture:** Beast materials are treated as regular material IDs in the 2-ingredient recipe system. New effect types (heal, atk_buff, def_buff) are added to recipe data and handled by BattleManager. Alchemy UI is extended to show beast materials as selectable ingredients. Recipes auto-unlock when the player first obtains the corresponding beast material.

**Tech Stack:** Godot 4.6 + GDScript, JSON data files

---

### Task 1: Add new recipes to data/recipes.json

**Files:**
- Modify: `data/recipes.json`

- [ ] **Step 1: Add 5 new recipe entries**

Add after the existing `guiyuan` entry in `data/recipes.json`. The complete new file content:

```json
{
  "peiyuan": {
    "name": "培元丹",
    "materials": ["qingzhi", "houtu"],
    "element_relation": "clash",
    "base_sale": 120,
    "fire_targets": [0.4, 0.7],
    "effect": {"type": "cultivation", "base_exp": 40}
  },
  "cuihuo": {
    "name": "淬火丹",
    "materials": ["chiyan", "jinfeng"],
    "element_relation": "clash",
    "base_sale": 130,
    "fire_targets": [0.5, 0.8],
    "effect": {"type": "cultivation", "base_exp": 45}
  },
  "shengxi": {
    "name": "生息丹",
    "materials": ["qingzhi", "chiyan"],
    "element_relation": "synergy",
    "base_sale": 150,
    "fire_targets": [0.3, 0.6],
    "effect": {"type": "cultivation", "base_exp": 50}
  },
  "runze": {
    "name": "润泽丹",
    "materials": ["yuehua", "qingzhi"],
    "element_relation": "synergy",
    "base_sale": 140,
    "fire_targets": [0.35, 0.65],
    "effect": {"type": "cultivation", "base_exp": 48}
  },
  "gutu": {
    "name": "固土丹",
    "materials": ["houtu", "jinfeng"],
    "element_relation": "synergy",
    "base_sale": 160,
    "fire_targets": [0.45, 0.75],
    "effect": {"type": "cultivation", "base_exp": 55}
  },
  "ningshen": {
    "name": "凝神丹",
    "materials": ["zi_lingzhi", "yuehua"],
    "element_relation": "synergy",
    "base_sale": 300,
    "fire_targets": [0.42, 0.62],
    "effect": {"type": "cultivation", "base_exp": 100},
    "locked": true
  },
  "lieyan": {
    "name": "烈焰丹",
    "materials": ["jiuyang", "chiyan"],
    "element_relation": "synergy",
    "base_sale": 350,
    "fire_targets": [0.48, 0.68],
    "effect": {"type": "cultivation", "base_exp": 120},
    "locked": true
  },
  "xuanbing": {
    "name": "玄冰丹",
    "materials": ["hanbinglian", "jinfeng"],
    "element_relation": "clash",
    "base_sale": 320,
    "fire_targets": [0.50, 0.72],
    "effect": {"type": "cultivation", "base_exp": 100},
    "locked": true
  },
  "tiandi": {
    "name": "天地丹",
    "materials": ["zi_lingzhi", "jiuyang"],
    "element_relation": "clash",
    "base_sale": 500,
    "fire_targets": [0.52, 0.70],
    "effect": {"type": "cultivation", "base_exp": 150},
    "locked": true
  },
  "guiyuan": {
    "name": "归元丹",
    "materials": ["hanbinglian", "houtu"],
    "element_relation": "synergy",
    "base_sale": 280,
    "fire_targets": [0.40, 0.60],
    "effect": {"type": "cultivation", "base_exp": 95},
    "locked": true
  },
  "huichun": {
    "name": "回春丹",
    "materials": ["beast_lingtu_fur", "yuehua"],
    "element_relation": "synergy",
    "base_sale": 180,
    "fire_targets": [0.45, 0.65],
    "effect": {"type": "heal", "amount": 30},
    "locked": true
  },
  "cuiti": {
    "name": "淬体丹",
    "materials": ["beast_hangui_shell", "jinfeng"],
    "element_relation": "synergy",
    "base_sale": 200,
    "fire_targets": [0.50, 0.70],
    "effect": {"type": "def_buff", "amount": 5, "turns": 3},
    "locked": true
  },
  "liegong": {
    "name": "烈攻丹",
    "materials": ["beast_huoque_feather", "chiyan"],
    "element_relation": "neutral",
    "base_sale": 200,
    "fire_targets": [0.48, 0.68],
    "effect": {"type": "atk_buff", "amount": 5, "turns": 3},
    "locked": true
  },
  "shouling": {
    "name": "兽灵丹",
    "materials": ["beast_lingtu_fur", "houtu"],
    "element_relation": "clash",
    "base_sale": 250,
    "fire_targets": [0.46, 0.66],
    "effect": {"type": "cultivation", "base_exp": 80},
    "locked": true
  },
  "fengsui": {
    "name": "凤髓丹",
    "materials": ["beast_huoque_feather", "zi_lingzhi"],
    "element_relation": "synergy",
    "base_sale": 400,
    "fire_targets": [0.50, 0.65],
    "effect": {"type": "cultivation", "base_exp": 130},
    "locked": true
  }
}
```

- [ ] **Step 2: Commit**

```bash
git add data/recipes.json
git commit -m "feat: add 5 beast material alchemy recipes"
```

---

### Task 2: Add beast material names to ItemDB

**Files:**
- Modify: `scripts/systems/item_db.gd`

Beast materials need display names in ItemDB so the alchemy UI and recipe book can show Chinese names. Currently `get_item_display_name()` falls through to returning the raw ID for beast materials.

- [ ] **Step 1: Add BEAST_NAMES constant and update get_item_display_name()**

In `scripts/systems/item_db.gd`, add after line 6 (after `QUALITY_MULTIPLIERS`):

```gdscript
const BEAST_MATERIAL_NAMES := {
	"beast_lingtu_fur": "灵兔毛",
	"beast_huoque_feather": "火雀羽",
	"beast_hangui_shell": "龟甲片",
}
```

In `get_item_display_name()` (line 38), add a beast material check. Insert after the `if item_id == "watering_can":` block (after line 47) and before the `if is_elixir(item_id):` line:

```gdscript
	if BEAST_MATERIAL_NAMES.has(item_id):
		return BEAST_MATERIAL_NAMES[item_id]
```

Also add a helper to check if an item is a beast material:

```gdscript
func is_beast_material(item_id: String) -> bool:
	return item_id.begins_with("beast_")
```

- [ ] **Step 2: Commit**

```bash
git add scripts/systems/item_db.gd
git commit -m "feat: add beast material display names to ItemDB"
```

---

### Task 3: Extend alchemy UI to show beast materials as ingredients

**Files:**
- Modify: `scripts/ui/alchemy_ui.gd`

Currently `_show_herb_picker()` (line 59) only shows items matching `":" in item_id and not item_id.begins_with("elixir:")` — this filters for herb items like `qingzhi:2`. Beast materials use flat IDs like `beast_lingtu_fur` with no `:`, so they're excluded. We need to also show beast materials.

Additionally, `_update_slots()` (line 46) calls `ItemDB.get_herb()` for display, which returns empty dict for beast materials. And `_start_brew()` builds `key_a` / `key_b` as `herb_id + ":" + quality` — for beast materials, the key format is just the flat ID (no quality suffix). Same applies to `_auto_fill_recipe()`.

- [ ] **Step 1: Update _show_herb_picker() to include beast materials**

Replace `_show_herb_picker()` at line 59:

```gdscript
func _show_herb_picker(slot: String) -> void:
	_selecting_slot = slot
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
			btn.add_theme_font_size_override("font_size", UIConfig.font_small)
			btn.pressed.connect(func(): _pick_herb(herb_id, quality))
			recipe_list.add_child(btn)
		elif ItemDB.is_beast_material(item_id):
			var count: int = Inventory.get_count(item_id)
			var display_name: String = ItemDB.get_item_display_name(item_id)
			var btn := Button.new()
			btn.text = "%s x%d" % [display_name, count]
			btn.add_theme_font_size_override("font_size", UIConfig.font_small)
			var mat_id: String = item_id
			btn.pressed.connect(func(): _pick_herb(mat_id, -1))
			recipe_list.add_child(btn)
```

Note: beast materials use `quality = -1` as a sentinel to distinguish them from herbs.

- [ ] **Step 2: Update _update_slots() to handle beast materials**

Replace `_update_slots()` at line 46:

```gdscript
func _update_slots() -> void:
	if _slot_a == "":
		slot_a_btn.text = "[材料1]"
	elif ItemDB.is_beast_material(_slot_a):
		slot_a_btn.text = ItemDB.get_item_display_name(_slot_a)
	else:
		var herb := ItemDB.get_herb(_slot_a)
		slot_a_btn.text = "%s(%s)" % [herb.get("name", ""), ItemDB.get_quality_name(_quality_a)]
	if _slot_b == "":
		slot_b_btn.text = "[材料2]"
	elif ItemDB.is_beast_material(_slot_b):
		slot_b_btn.text = ItemDB.get_item_display_name(_slot_b)
	else:
		var herb := ItemDB.get_herb(_slot_b)
		slot_b_btn.text = "%s(%s)" % [herb.get("name", ""), ItemDB.get_quality_name(_quality_b)]
	brew_btn.disabled = (_slot_a == "" or _slot_b == "")
```

- [ ] **Step 3: Update _start_brew() to handle beast material inventory keys**

Replace `_start_brew()` at line 87. Beast materials use flat ID (e.g. `beast_lingtu_fur`), herbs use `herb_id:quality`:

```gdscript
func _start_brew() -> void:
	var key_a: String = _slot_a if _quality_a == -1 else _slot_a + ":" + str(_quality_a)
	var key_b: String = _slot_b if _quality_b == -1 else _slot_b + ":" + str(_quality_b)
	if key_a == key_b:
		if not Inventory.has_item(key_a, 2):
			_set_result("材料不足！", Color(1, 0.4, 0.4))
			return
	else:
		if not Inventory.has_item(key_a) or not Inventory.has_item(key_b):
			_set_result("材料不足！", Color(1, 0.4, 0.4))
			return

	var recipe_id := AlchemyManager.find_recipe(_slot_a, _slot_b)
	if recipe_id == "":
		Inventory.remove_item(key_a)
		Inventory.remove_item(key_b)
		_set_result("炼丹失败…配方不对", Color(1, 0.4, 0.4))
		var player := get_tree().get_first_node_in_group("player")
		if player:
			EventBus.show_floating_text.emit("炼丹失败！", player.position - Vector2(0, 16), Color(1, 0.4, 0.4))
		_slot_a = ""
		_slot_b = ""
		_update_slots()
		return

	Inventory.remove_item(key_a)
	Inventory.remove_item(key_b)

	var targets := AlchemyManager.get_fire_targets(recipe_id)
	fire_minigame.start(targets)
```

- [ ] **Step 4: Update _on_fire_finished() quality calculation for beast materials**

Beast materials have no quality (sentinel -1). When calculating quality, treat beast material quality as 2 (上品 baseline):

Replace `_on_fire_finished()` at line 118:

```gdscript
func _on_fire_finished(fire_modifier: int) -> void:
	var recipe_id := AlchemyManager.find_recipe(_slot_a, _slot_b)
	var qa: int = _quality_a if _quality_a >= 0 else 2
	var qb: int = _quality_b if _quality_b >= 0 else 2
	var quality := AlchemyManager.calculate_quality(recipe_id, qa, qb, fire_modifier)
	Inventory.add_elixir(recipe_id, quality)
	var elixir_key := "elixir:" + recipe_id + ":" + str(quality)
	Hotbar.add_to_hotbar(elixir_key)
	EventBus.action_performed.emit("brew", Vector2i.ZERO)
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
	var player := get_tree().get_first_node_in_group("player")
	if player:
		EventBus.show_floating_text.emit("炼成 %s" % recipe.get("name", ""), player.position - Vector2(0, 16), Color(0.9, 0.6, 1.0))
	_slot_a = ""
	_slot_b = ""
	_update_slots()
	_update_recipe_book()
```

- [ ] **Step 5: Update _update_recipe_book() to display beast material names**

In `_update_recipe_book()` at line 148, the recipe book displays material names via `ItemDB.get_herb()`. For beast materials this returns empty dict. Replace lines 162-164:

```gdscript
		var mats: Array = recipe["materials"]
		var name_a: String = ItemDB.get_item_display_name(mats[0]) if ItemDB.is_beast_material(mats[0]) else ItemDB.get_herb(mats[0]).get("name", "?")
		var name_b: String = ItemDB.get_item_display_name(mats[1]) if ItemDB.is_beast_material(mats[1]) else ItemDB.get_herb(mats[1]).get("name", "?")
```

And update the button text to use `name_a`/`name_b` instead of `herb_a.get("name", "")` / `herb_b.get("name", "")`:

```gdscript
		if AlchemyManager.is_discovered(recipe_id):
			btn.text = "%s [%s] = %s + %s" % [recipe.get("name", ""), prof_name, name_a, name_b]
		else:
			btn.text = "%s [%s] = ??? + ???" % [recipe.get("name", ""), prof_name]
```

- [ ] **Step 6: Update _auto_fill_recipe() to handle beast materials**

Replace `_auto_fill_recipe()` at line 177. Beast materials don't have `:` in their inventory key, so the current herb-only scan skips them:

```gdscript
func _auto_fill_recipe(recipe_id: String) -> void:
	var recipe := AlchemyManager.get_recipe(recipe_id)
	var mats: Array = recipe["materials"]
	_slot_a = ""
	_slot_b = ""
	for item_id in Inventory.get_all_items():
		if ItemDB.is_beast_material(item_id):
			if item_id == mats[0] and _slot_a == "":
				_slot_a = item_id
				_quality_a = -1
			elif item_id == mats[1] and _slot_b == "":
				_slot_b = item_id
				_quality_b = -1
		elif ":" in item_id and not item_id.begins_with("elixir:"):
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
```

- [ ] **Step 7: Commit**

```bash
git add scripts/ui/alchemy_ui.gd
git commit -m "feat: extend alchemy UI to support beast materials as ingredients"
```

---

### Task 4: Add combat elixir effects to BattleManager

**Files:**
- Modify: `scripts/systems/battle_manager.gd`

Currently `player_use_elixir()` (line 83) treats ALL elixirs as heal-only using `base_exp` as heal amount. We need to:
1. Add buff state tracking
2. Route elixir effects by type (heal / atk_buff / def_buff / cultivation-as-heal)
3. Apply buffs to attack/defense calculations
4. Tick buff durations each round

- [ ] **Step 1: Add buff state variables**

After `player_defending` (line 18) in `scripts/systems/battle_manager.gd`, add:

```gdscript
var atk_buff: int = 0
var atk_buff_turns: int = 0
var def_buff: int = 0
var def_buff_turns: int = 0
```

- [ ] **Step 2: Reset buffs in start_battle()**

In `start_battle()` at line 39, add after `_calc_player_stats()` (after line 43):

```gdscript
	atk_buff = 0
	atk_buff_turns = 0
	def_buff = 0
	def_buff_turns = 0
```

- [ ] **Step 3: Rewrite player_use_elixir() to handle effect types**

Replace `player_use_elixir()` at line 83:

```gdscript
func player_use_elixir(item_id: String) -> void:
	if state != State.PLAYER_TURN:
		return
	if not Inventory.has_item(item_id):
		return
	state = State.PLAYER_ACTION
	Inventory.remove_item(item_id)
	var parts: PackedStringArray = item_id.split(":")
	var recipe_id: String = parts[1]
	var quality := int(parts[2])
	var recipe := AlchemyManager.get_recipe(recipe_id)
	var effect: Dictionary = recipe.get("effect", {})
	var effect_type: String = effect.get("type", "cultivation")
	var recipe_name: String = recipe.get("name", recipe_id)
	var quality_mult := [0.5, 0.75, 1.0, 1.5]
	var mult: float = quality_mult[clampi(quality, 0, 3)]

	match effect_type:
		"heal":
			var amount := int(int(effect.get("amount", 0)) * mult)
			player_hp = mini(player_hp + amount, player_max_hp)
			action_resolved.emit("服用%s！恢复 %d 生命" % [recipe_name, amount], Color(0.5, 1.0, 0.5))
		"atk_buff":
			atk_buff = int(int(effect.get("amount", 0)) * mult)
			atk_buff_turns = int(effect.get("turns", 3))
			action_resolved.emit("服用%s！攻击力 +%d（%d回合）" % [recipe_name, atk_buff, atk_buff_turns], Color(1.0, 0.8, 0.3))
		"def_buff":
			def_buff = int(int(effect.get("amount", 0)) * mult)
			def_buff_turns = int(effect.get("turns", 3))
			action_resolved.emit("服用%s！防御力 +%d（%d回合）" % [recipe_name, def_buff, def_buff_turns], Color(0.3, 0.8, 1.0))
		_:
			# cultivation elixirs used in battle -> heal based on base_exp
			var base_exp: int = int(effect.get("base_exp", 0))
			var heal := int(base_exp * mult)
			player_hp = mini(player_hp + heal, player_max_hp)
			action_resolved.emit("服用%s！恢复 %d 生命" % [recipe_name, heal], Color(0.5, 1.0, 0.5))
	_start_enemy_turn()
```

- [ ] **Step 4: Apply ATK buff in player_attack()**

In `player_attack()` at line 57, modify the damage calculation. Change line 61:

```gdscript
	var atk := player_atk + atk_buff
```

(was `var atk := player_atk`)

- [ ] **Step 5: Apply DEF buff in enemy_act()**

In `enemy_act()` at line 131, modify the damage calculation. Change line 136:

```gdscript
	var damage := maxi(enemy_atk - (player_def + def_buff), 1)
```

(was `var damage := maxi(enemy_atk - player_def, 1)`)

- [ ] **Step 6: Add buff tick function and call it each round**

Add after `enemy_act()` function:

```gdscript
func _tick_buffs() -> void:
	if atk_buff_turns > 0:
		atk_buff_turns -= 1
		if atk_buff_turns <= 0:
			atk_buff = 0
			action_resolved.emit("攻击增幅消退", Color(0.6, 0.6, 0.6))
	if def_buff_turns > 0:
		def_buff_turns -= 1
		if def_buff_turns <= 0:
			def_buff = 0
			action_resolved.emit("防御增幅消退", Color(0.6, 0.6, 0.6))
```

Call `_tick_buffs()` at the end of `enemy_act()`, right before the player_hp <= 0 check. Insert after line 142 (`action_resolved.emit(...)`) and before `if player_hp <= 0:`:

```gdscript
	_tick_buffs()
```

- [ ] **Step 7: Commit**

```bash
git add scripts/systems/battle_manager.gd
git commit -m "feat: add combat elixir effects (heal, ATK/DEF buffs) to battle system"
```

---

### Task 5: Auto-unlock recipes on beast material acquisition

**Files:**
- Modify: `scripts/systems/battle_manager.gd` (in `_grant_rewards()`)
- Modify: `scripts/systems/alchemy_manager.gd`

When the player first obtains a beast material from combat, check if any locked recipes use that material and unlock them.

- [ ] **Step 1: Add recipe unlock check to AlchemyManager**

Add to the end of `scripts/systems/alchemy_manager.gd` (before `get_save_data()`):

```gdscript
func check_material_unlocks(material_id: String) -> Array:
	var newly_unlocked: Array = []
	for recipe_id in recipes:
		if recipe_id in unlocked_recipes:
			continue
		var mats: Array = recipes[recipe_id].get("materials", [])
		if material_id in mats:
			unlock_recipe(recipe_id)
			newly_unlocked.append(recipe_id)
	return newly_unlocked
```

- [ ] **Step 2: Call unlock check from _grant_rewards() in BattleManager**

In `scripts/systems/battle_manager.gd`, modify `_grant_rewards()` at line 163. After adding the item to inventory (line 173: `Inventory.add_item(item_id, count)`), add the unlock check:

```gdscript
func _grant_rewards(rewards: Dictionary) -> void:
	Inventory.add_gold(int(rewards["stones"]))
	CultivationManager.add_exp(int(rewards["exp"]))
	for drop in rewards["items"]:
		var item_id: String = drop["item"]
		var count: int = drop["count"]
		if item_id.begins_with("seed_"):
			Inventory.add_item(item_id, count)
			Hotbar.add_to_hotbar(item_id)
		else:
			Inventory.add_item(item_id, count)
			if ItemDB.is_beast_material(item_id):
				var unlocked := AlchemyManager.check_material_unlocks(item_id)
				for rid in unlocked:
					var recipe := AlchemyManager.get_recipe(rid)
					action_resolved.emit("领悟新丹方：%s！" % recipe.get("name", rid), Color(1.0, 0.9, 0.3))
```

- [ ] **Step 3: Commit**

```bash
git add scripts/systems/alchemy_manager.gd scripts/systems/battle_manager.gd
git commit -m "feat: auto-unlock beast material recipes on first material drop"
```

---

### Task 6: Handle element_relation "neutral" in AlchemyManager

**Files:**
- Modify: `scripts/systems/alchemy_manager.gd`

The 烈攻丹 recipe uses `"element_relation": "neutral"` (same element, no bonus/penalty). The existing `get_element_modifier()` already returns 0 for unknown values via the `_:` match arm, so "neutral" is already handled correctly. No code change needed — this task is a verification step.

- [ ] **Step 1: Verify neutral is handled**

Read `scripts/systems/alchemy_manager.gd` line 31-36 and confirm the `_:` match arm returns 0 for "neutral". Already correct — no change needed.

- [ ] **Step 2: Skip (no commit needed)**

---

### Task 7: Verify and test in Godot editor

**Files:** (no changes)

- [ ] **Step 1: Run the game in Godot and verify:**

1. Fight a beast in wilderness, collect beast materials
2. Check that "领悟新丹方" message appears on first material drop
3. Open alchemy UI — beast materials should appear in material picker
4. Select beast material + herb, brew a combat elixir
5. Recipe book should show new recipes with beast material names
6. Auto-fill recipe should work for beast material recipes
7. Enter combat with a combat elixir in hotbar
8. Use 回春丹 — should heal 30 HP (scaled by quality)
9. Use 烈攻丹 — should show ATK buff message, damage should increase
10. Use 淬体丹 — should show DEF buff message, damage taken should decrease
11. After 3 turns, buff should expire with "消退" message
12. Brew 兽灵丹 or 凤髓丹 — should give cultivation exp as normal

- [ ] **Step 2: Final commit if any fixes needed**
