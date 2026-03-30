# Phase B: Five-Element Combat + New Beasts Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add five-element weakness system to combat (1.5x/0.75x multipliers), spell attack popup, 2 new beasts (earth/metal), and 4 elemental ATK buff elixirs.

**Architecture:** Element multiplier calculation added to BattleManager. Attack button opens a spell list popup (reusing ElixirList pattern). New `player_atk_element` state tracks element buff from elixirs. All beasts already have element data; we add the damage calculation that uses it. New beasts and recipes are data-only additions.

**Tech Stack:** Godot 4.6 + GDScript, JSON data files

---

### Task 1: Add 2 new beasts to data files

**Files:**
- Modify: `data/beasts.json`
- Modify: `data/realms.json`

- [ ] **Step 1: Add tulingsu and jinfeng to beasts.json**

Read `data/beasts.json`, then add two new entries after `hangui`:

```json
  "tulingsu": {
    "name": "土灵鼠",
    "element": "earth",
    "hp": 45,
    "atk": 10,
    "def": 5,
    "drops": [
      {"item": "beast_tulingsu_whisker", "chance": 1.0, "count_min": 1, "count_max": 2},
      {"item": "seed_houtu", "chance": 0.15, "count_min": 1, "count_max": 1}
    ],
    "exp": 20,
    "stones_min": 15,
    "stones_max": 30
  },
  "jinfeng": {
    "name": "金翅蜂群",
    "element": "metal",
    "hp": 50,
    "atk": 14,
    "def": 3,
    "drops": [
      {"item": "beast_jinfeng_honey", "chance": 1.0, "count_min": 1, "count_max": 2},
      {"item": "seed_jinfeng", "chance": 0.15, "count_min": 1, "count_max": 1}
    ],
    "exp": 28,
    "stones_min": 20,
    "stones_max": 40
  }
```

- [ ] **Step 2: Update realms.json floor beast_pools**

Read `data/realms.json`, update the floor_config to include new beasts:

Floor 1: `"beast_pool": ["lingtu", "tulingsu"]`
Floor 2: `"beast_pool": ["lingtu", "huoque", "tulingsu"]`
Floor 3: `"beast_pool": ["huoque", "hangui", "jinfeng"]`

- [ ] **Step 3: Commit**

```bash
git add data/beasts.json data/realms.json
git commit -m "feat: add earth and metal beasts (土灵鼠, 金翅蜂群)"
```

---

### Task 2: Add new beast material names and wilderness weights

**Files:**
- Modify: `scripts/systems/item_db.gd`
- Modify: `scripts/systems/wilderness_manager.gd`

- [ ] **Step 1: Add beast material names to ItemDB**

Read `scripts/systems/item_db.gd`. Add to the `BEAST_MATERIAL_NAMES` constant (around line 8):

```gdscript
const BEAST_MATERIAL_NAMES := {
	"beast_lingtu_fur": "灵兔毛",
	"beast_huoque_feather": "火雀羽",
	"beast_hangui_shell": "龟甲片",
	"beast_tulingsu_whisker": "灵鼠须",
	"beast_jinfeng_honey": "金蜂蜜",
}
```

- [ ] **Step 2: Update BEAST_WEIGHTS in WildernessManager**

Read `scripts/systems/wilderness_manager.gd`. Replace `BEAST_WEIGHTS` constant (line 16):

```gdscript
const BEAST_WEIGHTS := {"lingtu": 0.35, "huoque": 0.2, "hangui": 0.15, "tulingsu": 0.2, "jinfeng": 0.1}
```

- [ ] **Step 3: Commit**

```bash
git add scripts/systems/item_db.gd scripts/systems/wilderness_manager.gd
git commit -m "feat: add new beast material names and wilderness spawn weights"
```

---

### Task 3: Add 4 elemental elixir recipes and modify liegong

**Files:**
- Modify: `data/recipes.json`

- [ ] **Step 1: Add 4 new recipes and modify liegong**

Read `data/recipes.json`.

Modify `liegong` entry — change its effect to include element:
```json
  "liegong": {
    "name": "烈攻丹",
    "materials": ["beast_huoque_feather", "chiyan"],
    "element_relation": "neutral",
    "base_sale": 200,
    "fire_targets": [0.48, 0.68],
    "effect": {"type": "atk_buff", "amount": 5, "turns": 3, "element": "fire"},
    "locked": true
  }
```

Add 4 new recipes after `fengsui`:

```json
  "muling": {
    "name": "木灵丹",
    "materials": ["beast_lingtu_fur", "qingzhi"],
    "element_relation": "neutral",
    "base_sale": 190,
    "fire_targets": [0.46, 0.66],
    "effect": {"type": "atk_element_buff", "element": "wood", "turns": 3},
    "locked": true
  },
  "shuijing": {
    "name": "水晶丹",
    "materials": ["beast_hangui_shell", "yuehua"],
    "element_relation": "neutral",
    "base_sale": 190,
    "fire_targets": [0.46, 0.66],
    "effect": {"type": "atk_element_buff", "element": "water", "turns": 3},
    "locked": true
  },
  "houtu_dan": {
    "name": "厚土丹",
    "materials": ["beast_tulingsu_whisker", "houtu"],
    "element_relation": "neutral",
    "base_sale": 190,
    "fire_targets": [0.46, 0.66],
    "effect": {"type": "atk_element_buff", "element": "earth", "turns": 3},
    "locked": true
  },
  "jinfeng_dan": {
    "name": "金锋丹",
    "materials": ["beast_jinfeng_honey", "jinfeng"],
    "element_relation": "neutral",
    "base_sale": 190,
    "fire_targets": [0.46, 0.66],
    "effect": {"type": "atk_element_buff", "element": "metal", "turns": 3},
    "locked": true
  }
```

- [ ] **Step 2: Commit**

```bash
git add data/recipes.json
git commit -m "feat: add 4 elemental ATK buff elixirs, add fire element to liegong"
```

---

### Task 4: Add element damage calculation and spell attack to BattleManager

**Files:**
- Modify: `scripts/systems/battle_manager.gd`

This is the core task. Adds element state, element multiplier calculation, spell attack method, and element buff handling.

- [ ] **Step 1: Add element state variables**

In `scripts/systems/battle_manager.gd`, after `def_buff_turns` (line 22), add:

```gdscript
var player_atk_element: String = ""
var atk_element_turns: int = 0
```

- [ ] **Step 2: Reset element state in start_battle()**

In `start_battle()`, after the existing buff resets (line 51), add:

```gdscript
	player_atk_element = ""
	atk_element_turns = 0
```

- [ ] **Step 3: Add element multiplier calculation method**

Add after `_calc_player_stats()`:

```gdscript
func _calc_element_multiplier(atk_element: String) -> float:
	if atk_element == "":
		return 1.0
	var enemy_element: String = enemy_data.get("element", "")
	if enemy_element == "":
		return 1.0
	if ELEMENT_OVERCOME.get(atk_element, "") == enemy_element:
		return 1.5
	if ELEMENT_OVERCOME.get(enemy_element, "") == atk_element:
		return 0.75
	return 1.0
```

- [ ] **Step 4: Add spell attack method**

Add after `player_attack()`:

```gdscript
func player_spell_attack(element: String) -> void:
	if state != State.PLAYER_TURN:
		return
	if player_sp < 15:
		return
	state = State.PLAYER_ACTION
	player_sp -= 15
	var atk := player_atk + atk_buff
	var multiplier := _calc_element_multiplier(element)
	var damage := maxi(int(atk * multiplier) - int(enemy_data["def"]), 1)
	enemy_hp -= damage
	var element_names := {"wood": "木灵术", "fire": "火焰术", "water": "水流术", "earth": "土石术", "metal": "金刃术"}
	var spell_name: String = element_names.get(element, "术法")
	var text := "%s！造成 %d 伤害" % [spell_name, damage]
	if multiplier > 1.0:
		text += "（克制！）"
	elif multiplier < 1.0:
		text += "（被克…）"
	var color := Color(0.5, 1.0, 0.5) if multiplier > 1.0 else Color(1, 0.9, 0.5)
	action_resolved.emit(text, color)
	_check_enemy_dead()
```

- [ ] **Step 5: Modify player_attack() to apply element buff**

Replace `player_attack()` (line 65):

```gdscript
func player_attack() -> void:
	if state != State.PLAYER_TURN:
		return
	state = State.PLAYER_ACTION
	var atk := player_atk + atk_buff
	if player_sp >= 10:
		player_sp -= 10
	else:
		atk = int((player_atk + atk_buff) * 0.5)
	var multiplier := _calc_element_multiplier(player_atk_element)
	var damage := maxi(int(atk * multiplier) - int(enemy_data["def"]), 1)
	enemy_hp -= damage
	var text := "攻击！造成 %d 伤害" % damage
	if player_sp < 10:
		text += "（灵力不足，威力减半）"
	if multiplier > 1.0:
		text += "（克制！）"
	elif multiplier < 1.0:
		text += "（被克…）"
	action_resolved.emit(text, Color(1, 0.9, 0.5))
	_check_enemy_dead()
```

- [ ] **Step 6: Add atk_element_buff handling to player_use_elixir()**

In `player_use_elixir()`, add a new case in the `match effect_type:` block (after the "def_buff" case, before `_:`):

```gdscript
		"atk_element_buff":
			player_atk_element = effect.get("element", "")
			atk_element_turns = int(effect.get("turns", 3))
			var elem_names := {"wood": "木", "fire": "火", "water": "水", "earth": "土", "metal": "金"}
			var elem_name: String = elem_names.get(player_atk_element, "")
			action_resolved.emit("服用%s！攻击附带%s属性（%d回合）" % [recipe_name, elem_name, atk_element_turns], Color(0.9, 0.7, 1.0))
```

Also modify the existing "atk_buff" case to set element if present in effect data. Replace the "atk_buff" case:

```gdscript
		"atk_buff":
			atk_buff = int(int(effect.get("amount", 0)) * mult)
			atk_buff_turns = int(effect.get("turns", 3))
			var buff_element: String = effect.get("element", "")
			if buff_element != "":
				player_atk_element = buff_element
				atk_element_turns = atk_buff_turns
				var elem_names := {"wood": "木", "fire": "火", "water": "水", "earth": "土", "metal": "金"}
				var elem_name: String = elem_names.get(buff_element, "")
				action_resolved.emit("服用%s！攻击力 +%d，附带%s属性（%d回合）" % [recipe_name, atk_buff, elem_name, atk_buff_turns], Color(1.0, 0.8, 0.3))
			else:
				action_resolved.emit("服用%s！攻击力 +%d（%d回合）" % [recipe_name, atk_buff, atk_buff_turns], Color(1.0, 0.8, 0.3))
```

- [ ] **Step 7: Add element buff to _tick_buffs()**

In `_tick_buffs()`, add after the def_buff block:

```gdscript
	if atk_element_turns > 0:
		atk_element_turns -= 1
		if atk_element_turns <= 0:
			player_atk_element = ""
			action_resolved.emit("属性附魔消退", Color(0.6, 0.6, 0.6))
```

- [ ] **Step 8: Commit**

```bash
git add scripts/systems/battle_manager.gd
git commit -m "feat: add five-element damage calculation, spell attacks, and element buffs"
```

---

### Task 5: Add spell list popup to BattleUI

**Files:**
- Modify: `scripts/ui/battle_ui.gd`
- Modify: `scenes/ui/battle.tscn`

- [ ] **Step 1: Add SpellList node to battle.tscn**

Read `scenes/ui/battle.tscn`. Add a SpellList VBoxContainer after ElixirList (after line 104):

```
[node name="SpellList" type="VBoxContainer" parent="Panel/MarginContainer/VBoxContainer"]
visible = false
layout_mode = 2
theme_override_constants/separation = 4
```

- [ ] **Step 2: Add spell_list @onready and modify _on_attack**

Read `scripts/ui/battle_ui.gd`. Add after the `elixir_list` @onready (line 14):

```gdscript
@onready var spell_list: VBoxContainer = $Panel/MarginContainer/VBoxContainer/SpellList
```

Replace `_on_attack()` (line 98) to toggle spell list instead of attacking directly:

```gdscript
func _on_attack() -> void:
	spell_list.visible = not spell_list.visible
	elixir_list.visible = false
	if not spell_list.visible:
		return
	_build_spell_list()
```

- [ ] **Step 3: Add _build_spell_list() method**

Add this method to battle_ui.gd:

```gdscript
func _build_spell_list() -> void:
	for child in spell_list.get_children():
		child.queue_free()
	var enemy_element: String = BattleManager.enemy_data.get("element", "")

	# Normal attack option
	var normal_btn := Button.new()
	normal_btn.text = "普通攻击（无属性）"
	normal_btn.add_theme_font_size_override("font_size", UIConfig.font_small)
	normal_btn.pressed.connect(func():
		spell_list.visible = false
		_set_buttons_enabled(false)
		BattleManager.player_attack())
	spell_list.add_child(normal_btn)

	# Elemental spells
	var spells := [
		{"element": "wood", "name": "木灵术"},
		{"element": "fire", "name": "火焰术"},
		{"element": "water", "name": "水流术"},
		{"element": "earth", "name": "土石术"},
		{"element": "metal", "name": "金刃术"},
	]
	for spell in spells:
		var elem: String = spell["element"]
		var spell_name: String = spell["name"]
		var hint := _element_hint(elem, enemy_element)
		var btn := Button.new()
		btn.text = "%s（灵力15）%s" % [spell_name, hint]
		btn.add_theme_font_size_override("font_size", UIConfig.font_small)
		btn.disabled = BattleManager.player_sp < 15
		var e: String = elem
		btn.pressed.connect(func():
			spell_list.visible = false
			_set_buttons_enabled(false)
			BattleManager.player_spell_attack(e))
		spell_list.add_child(btn)

func _element_hint(atk_element: String, enemy_element: String) -> String:
	if enemy_element == "":
		return ""
	if BattleManager.ELEMENT_OVERCOME.get(atk_element, "") == enemy_element:
		return " [color=#66ff77]克制！[/color]"
	if BattleManager.ELEMENT_OVERCOME.get(enemy_element, "") == atk_element:
		return " [color=#ff6666]被克[/color]"
	return ""
```

Note: Button.text doesn't support BBCode, so the color hints won't render in plain Button text. Use a simpler approach:

```gdscript
func _element_hint(atk_element: String, enemy_element: String) -> String:
	if enemy_element == "":
		return ""
	if BattleManager.ELEMENT_OVERCOME.get(atk_element, "") == enemy_element:
		return " 克制！"
	if BattleManager.ELEMENT_OVERCOME.get(enemy_element, "") == atk_element:
		return " 被克"
	return ""
```

And color the button text for overcome/overcome-by:

```gdscript
	for spell in spells:
		var elem: String = spell["element"]
		var spell_name: String = spell["name"]
		var hint := _element_hint(elem, enemy_element)
		var btn := Button.new()
		btn.text = "%s（灵力15）%s" % [spell_name, hint]
		btn.add_theme_font_size_override("font_size", UIConfig.font_small)
		if hint == " 克制！":
			btn.add_theme_color_override("font_color", Color(0.4, 1.0, 0.4))
		elif hint == " 被克":
			btn.add_theme_color_override("font_color", Color(1.0, 0.5, 0.5))
		btn.disabled = BattleManager.player_sp < 15
		var e: String = elem
		btn.pressed.connect(func():
			spell_list.visible = false
			_set_buttons_enabled(false)
			BattleManager.player_spell_attack(e))
		spell_list.add_child(btn)
```

- [ ] **Step 4: Hide spell_list in existing handlers**

Add `spell_list.visible = false` in these functions:

In `_on_battle_requested()` (line 32), after `elixir_list.visible = false`:
```gdscript
	spell_list.visible = false
```

In `_on_turn_started()` (line 45), in the `if is_player:` block after `elixir_list.visible = false`:
```gdscript
		spell_list.visible = false
```

In `_on_show_elixirs()` (line 113), at the start:
```gdscript
	spell_list.visible = false
```

In `_on_defend()` (line 103), after `elixir_list.visible = false`:
```gdscript
	spell_list.visible = false
```

In `_on_flee()` (line 108), after `elixir_list.visible = false`:
```gdscript
	spell_list.visible = false
```

In `_on_battle_over()` (line 65), after `elixir_list.visible = false`:
```gdscript
	spell_list.visible = false
```

- [ ] **Step 5: Commit**

```bash
git add scripts/ui/battle_ui.gd scenes/ui/battle.tscn
git commit -m "feat: add spell attack popup with element effectiveness hints"
```

---

### Task 6: Verify and test in Godot editor

**Files:** (no changes, verification only)

- [ ] **Step 1: Test the full flow**

1. Go to wilderness — see new beasts (土灵鼠, 金翅蜂群) spawning
2. Fight a beast — click "攻击" → spell list pops up with 6 options
3. Use normal attack — works as before
4. Use a spell that overcomes the enemy — shows "克制！", 1.5x damage
5. Use a spell that is overcome — shows "被克…", 0.75x damage
6. Use a neutral spell — normal damage
7. Check SP consumption: normal attack 10 SP, spell 15 SP
8. Try spell with SP < 15 — button should be disabled
9. Enter secret realm — new beasts appear in floor pools
10. Brew 木灵丹 (beast_lingtu_fur + qingzhi) — should work
11. Use 木灵丹 in battle — "攻击附带木属性（3回合）"
12. Normal attacks now deal element damage for 3 turns
13. After 3 turns — "属性附魔消退"
14. Use 烈攻丹 — should give ATK+5 AND fire element
15. Kill 土灵鼠 — get 灵鼠须, recipe unlock notification
16. Kill 金翅蜂群 — get 金蜂蜜, recipe unlock notification

- [ ] **Step 2: Fix any issues and commit**
