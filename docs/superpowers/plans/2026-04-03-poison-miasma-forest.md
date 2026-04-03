# 毒瘴林 (Poison Miasma Forest) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add the second secret realm "毒瘴林" with a unique miasma accumulation mechanic, 3 new beasts + boss, 3 new herbs, 3 new recipes, and 3 realm-specific events.

**Architecture:** Data-driven approach — the existing procedural realm system reads from `realms.json`, so adding a new realm is primarily a data task. The one new system is miasma tracking in `SecretRealmManager` with debuff application in `BattleManager`. The wilderness scene gets a second entrance gated by `CultivationManager.level >= 2` (金丹).

**Tech Stack:** GDScript (Godot 4.6), JSON data files

**Note on unlock condition:** The design spec says "练气7层" but the actual cultivation system has 4 levels: 0=炼气, 1=筑基, 2=金丹, 3=元婴. We use `level >= 2` (金丹) as the unlock gate.

---

### Task 1: Add new beasts to beasts.json

**Files:**
- Modify: `data/beasts.json`

- [ ] **Step 1: Add 3 new beasts + boss to beasts.json**

Append these entries after the `"duzhangchan"` entry:

```json
  "wugong": {
    "name": "瘴气蜈蚣",
    "element": "wood",
    "hp": 55,
    "atk": 12,
    "def": 5,
    "drops": [
      {"item": "beast_wugong_leg", "chance": 1.0, "count_min": 1, "count_max": 2}
    ],
    "exp": 22,
    "stones_min": 15,
    "stones_max": 30
  },
  "fugufu": {
    "name": "腐骨蝠",
    "element": "water",
    "hp": 70,
    "atk": 15,
    "def": 5,
    "drops": [
      {"item": "beast_fugufu_wing", "chance": 1.0, "count_min": 1, "count_max": 2}
    ],
    "exp": 32,
    "stones_min": 25,
    "stones_max": 45
  },
  "duxie": {
    "name": "剧毒蝎",
    "element": "metal",
    "hp": 80,
    "atk": 17,
    "def": 8,
    "drops": [
      {"item": "beast_duxie_tail", "chance": 1.0, "count_min": 1, "count_max": 2}
    ],
    "exp": 38,
    "stones_min": 30,
    "stones_max": 55
  },
  "dujiao": {
    "name": "毒蛟",
    "element": "water",
    "hp": 160,
    "atk": 20,
    "def": 12,
    "drops": [
      {"item": "recipe_fragment", "chance": 1.0, "count_min": 1, "count_max": 1},
      {"item": "beast_dujiao_scale", "chance": 1.0, "count_min": 1, "count_max": 2}
    ],
    "exp": 80,
    "stones_min": 60,
    "stones_max": 100
  }
```

- [ ] **Step 2: Register new beast materials in ItemDB**

In `scripts/systems/item_db.gd`, add to the `BEAST_MATERIAL_NAMES` dictionary (after line 16):

```gdscript
	"beast_wugong_leg": "蜈蚣足",
	"beast_fugufu_wing": "腐蝠翼",
	"beast_duxie_tail": "蝎尾针",
	"beast_dujiao_scale": "毒蛟鳞",
```

- [ ] **Step 3: Commit**

```bash
git add data/beasts.json scripts/systems/item_db.gd
git commit -m "feat: add poison miasma forest beasts and materials"
```

---

### Task 2: Add new herbs to herbs.json

**Files:**
- Modify: `data/herbs.json`

- [ ] **Step 1: Add 3 new herbs**

Append these entries to `herbs.json`:

```json
  "duteng": {
    "name": "毒藤蔓",
    "element": "wood",
    "grow_days": 0,
    "seed_cost": 0,
    "base_sale": 55,
    "seasons": ["spring", "summer"],
    "wild_only": true
  },
  "youminggu": {
    "name": "幽冥菇",
    "element": "water",
    "grow_days": 0,
    "seed_cost": 0,
    "base_sale": 85,
    "seasons": ["autumn", "winter"],
    "wild_only": true
  },
  "xuechan": {
    "name": "血蟾草",
    "element": "wood",
    "grow_days": 0,
    "seed_cost": 0,
    "base_sale": 110,
    "seasons": ["summer", "autumn"],
    "wild_only": true
  }
```

- [ ] **Step 2: Commit**

```bash
git add data/herbs.json
git commit -m "feat: add poison miasma forest herbs"
```

---

### Task 3: Add new recipes to recipes.json

**Files:**
- Modify: `data/recipes.json`

- [ ] **Step 1: Add 3 new recipes**

Append these entries to `recipes.json`:

```json
  "jiezhang": {
    "name": "解瘴丹",
    "materials": ["duteng", "qingzhi"],
    "element_relation": "synergy",
    "base_sale": 130,
    "fire_targets": [0.35, 0.65],
    "effect": {"type": "clear_miasma", "amount": 20},
    "mutant_effect": {"type": "clear_miasma", "amount": 40},
    "locked": true
  },
  "baidu": {
    "name": "百毒抗性丹",
    "materials": ["youminggu", "houtu"],
    "element_relation": "clash",
    "base_sale": 200,
    "fire_targets": [0.45, 0.70],
    "effect": {"type": "miasma_immunity", "turns": 3},
    "mutant_effect": {"type": "miasma_immunity", "turns": 5},
    "locked": true
  },
  "jiaolong": {
    "name": "蛟龙精血丹",
    "materials": ["xuechan", "beast_dujiao_scale"],
    "element_relation": "synergy",
    "base_sale": 450,
    "fire_targets": [0.50, 0.68],
    "effect": {"type": "heal_and_atk", "heal": 40, "atk_amount": 8, "turns": 3},
    "mutant_effect": {"type": "heal_and_atk", "heal": 80, "atk_amount": 16, "turns": 3},
    "locked": true
  }
```

- [ ] **Step 2: Commit**

```bash
git add data/recipes.json
git commit -m "feat: add poison miasma forest recipes"
```

---

### Task 4: Add realm events to realm_events.json

**Files:**
- Modify: `data/realm_events.json`

- [ ] **Step 1: Add 3 new events**

Append these entries to `realm_events.json`:

```json
  "poison_spring": {
    "name": "毒泉",
    "description": "一汪泛着紫色光芒的泉水，散发着诡异的气息。",
    "options": [
      {
        "text": "饮用泉水",
        "type": "gamble",
        "success_chance": 0.6,
        "success_reward": {"type": "heal", "percent": 30},
        "fail_penalty": {"type": "miasma", "amount": 15}
      },
      {
        "text": "采集泉水",
        "type": "item",
        "reward": {"type": "random_herb", "count": 1}
      },
      {
        "text": "离开",
        "type": "nothing"
      }
    ]
  },
  "rotten_garden": {
    "name": "腐朽药园",
    "description": "林中发现一片荒废的药园，杂草丛生，但隐约能辨认出一些药材。",
    "options": [
      {
        "text": "深入搜寻",
        "type": "gamble",
        "success_chance": 0.7,
        "success_reward": {"type": "random_herb", "count": 1},
        "fail_penalty": {"type": "miasma", "amount": 10}
      },
      {
        "text": "仔细辨认采集",
        "type": "item",
        "reward": {"type": "random_herb", "count": 1}
      },
      {
        "text": "离开",
        "type": "nothing"
      }
    ]
  },
  "poisoned_cultivator": {
    "name": "中毒的修士",
    "description": "一名修士倒在路边，面色发紫，中了瘴毒。",
    "options": [
      {
        "text": "给予解瘴丹救治",
        "type": "spend_item",
        "cost": {"type": "any_elixir", "count": 1},
        "reward": {"type": "recipe_fragment", "count": 1}
      },
      {
        "text": "搜身",
        "type": "reward",
        "reward": {"type": "gold", "amount_min": 30, "amount_max": 50, "miasma": 15}
      },
      {
        "text": "离开",
        "type": "nothing"
      }
    ]
  }
```

- [ ] **Step 2: Commit**

```bash
git add data/realm_events.json
git commit -m "feat: add poison miasma forest events"
```

---

### Task 5: Add duzhanglin realm config to realms.json

**Files:**
- Modify: `data/realms.json`

- [ ] **Step 1: Add realm definition**

Add a new `"duzhanglin"` entry alongside `"lingquan"`:

```json
  "duzhanglin": {
    "name": "毒瘴林",
    "layers": 7,
    "boss_id": "dujiao",
    "nodes_per_layer": [2, 3, 3, 3, 2, 2, 1],
    "miasma": true,
    "miasma_per_layer": 8,
    "miasma_per_node": {
      "battle": 5,
      "elite": 5,
      "gather": 3,
      "trap": 10,
      "spring": 0,
      "treasure": 0,
      "event": 0,
      "boss": 5
    },
    "layer_config": [
      {
        "beast_pool": ["wugong", "duzhangchan"],
        "gather_pool": ["duteng"],
        "gather_quality_min": 0,
        "gather_quality_max": 1,
        "allowed_types": ["battle", "gather", "event", "spring", "treasure"]
      },
      {
        "beast_pool": ["fugufu", "youmingshe"],
        "gather_pool": ["duteng", "youminggu"],
        "gather_quality_min": 1,
        "gather_quality_max": 2,
        "allowed_types": ["battle", "gather", "event", "spring", "treasure", "trap", "elite"]
      },
      {
        "beast_pool": ["duxie", "fugufu"],
        "gather_pool": ["youminggu", "xuechan"],
        "gather_quality_min": 2,
        "gather_quality_max": 3,
        "allowed_types": ["battle", "gather", "event", "trap", "elite"]
      }
    ]
  }
```

- [ ] **Step 2: Commit**

```bash
git add data/realms.json
git commit -m "feat: add duzhanglin realm configuration"
```

---

### Task 6: Implement miasma system in SecretRealmManager

**Files:**
- Modify: `scripts/systems/secret_realm_manager.gd`

- [ ] **Step 1: Add miasma state variables**

After line 22 (`const MAX_SPRINGS := 2`), add:

```gdscript
# --- Miasma state ---
signal miasma_changed(value: int)
var miasma: int = 0
var miasma_enabled: bool = false
```

- [ ] **Step 2: Initialize miasma on realm entry**

In `enter_realm()` (line 38), after `realm_active = true` (line 46), add:

```gdscript
	var realm: Dictionary = realms[realm_id]
	miasma = 0
	miasma_enabled = realm.get("miasma", false)
	miasma_changed.emit(0)
```

And remove the duplicate `var realm: Dictionary = realms[realm_id]` that was on line 49.

- [ ] **Step 3: Add miasma accumulation functions**

After the `get_layer_config_for()` function (after line 123), add:

```gdscript
func add_miasma_for_layer() -> void:
	if not miasma_enabled:
		return
	var realm: Dictionary = realms[current_realm]
	var amount: int = int(realm.get("miasma_per_layer", 0))
	_add_miasma(amount)

func add_miasma_for_node(node_type: String) -> void:
	if not miasma_enabled:
		return
	var realm: Dictionary = realms[current_realm]
	var per_node: Dictionary = realm.get("miasma_per_node", {})
	var amount: int = int(per_node.get(node_type, 0))
	_add_miasma(amount)

func reduce_miasma(amount: int) -> void:
	miasma = maxi(miasma - amount, 0)
	miasma_changed.emit(miasma)

func get_miasma_atk_penalty() -> float:
	if miasma >= 90:
		return 0.30
	elif miasma >= 60:
		return 0.20
	elif miasma >= 30:
		return 0.10
	return 0.0

func get_miasma_hp_tick_percent() -> float:
	if miasma >= 90:
		return 0.10
	elif miasma >= 60:
		return 0.05
	return 0.0

func _add_miasma(amount: int) -> void:
	if amount <= 0:
		return
	miasma = mini(miasma + amount, 100)
	miasma_changed.emit(miasma)
```

- [ ] **Step 4: Call miasma accumulation on node selection**

In `select_node()` (line 81), after `node_selected.emit(layer, index, node)` (line 87), add:

```gdscript
	# Miasma: layer accumulation if entering a new layer
	if miasma_enabled:
		add_miasma_for_layer()
```

- [ ] **Step 5: Reset miasma on realm exit**

In `_reset()` (line 290), add before the closing of the function:

```gdscript
	miasma = 0
	miasma_enabled = false
```

- [ ] **Step 6: Add spring miasma reduction**

We need to hook this into the spring heal in `secret_realm.gd`. This will be done in Task 8.

- [ ] **Step 7: Commit**

```bash
git add scripts/systems/secret_realm_manager.gd
git commit -m "feat: add miasma tracking system to SecretRealmManager"
```

---

### Task 7: Integrate miasma into BattleManager

**Files:**
- Modify: `scripts/systems/battle_manager.gd`

- [ ] **Step 1: Apply miasma ATK penalty at battle start**

In `start_battle()` (line 45), after `_calc_player_stats()` (line 49), add:

```gdscript
	# Apply miasma ATK penalty
	if SecretRealmManager.miasma_enabled:
		var penalty: float = SecretRealmManager.get_miasma_atk_penalty()
		if penalty > 0.0:
			player_atk = int(player_atk * (1.0 - penalty))
```

- [ ] **Step 2: Add miasma HP tick at start of each player turn**

We need a new variable to track miasma immunity. Add after line 24 (`var atk_element_turns: int = 0`):

```gdscript
var miasma_immune_turns: int = 0
```

In `start_battle()`, after the new miasma ATK penalty code, add:

```gdscript
	miasma_immune_turns = 0
```

In `enemy_act()` (line 222), after `_tick_buffs()` (line 234), and before the `player_hp <= 0` check (line 235), add:

```gdscript
		# Miasma HP tick
		if SecretRealmManager.miasma_enabled and miasma_immune_turns <= 0:
			var tick_percent: float = SecretRealmManager.get_miasma_hp_tick_percent()
			if tick_percent > 0.0:
				var miasma_dmg := maxi(int(player_max_hp * tick_percent), 1)
				player_hp -= miasma_dmg
				action_resolved.emit("瘴气侵蚀！受到 %d 伤害" % miasma_dmg, Color(0.6, 0.2, 0.8))
```

- [ ] **Step 3: Handle miasma immunity buff tick**

In `_tick_buffs()` (line 244), at the end of the function (after the atk_element_turns block), add:

```gdscript
		if miasma_immune_turns > 0:
			miasma_immune_turns -= 1
			if miasma_immune_turns <= 0:
				action_resolved.emit("抗瘴效果消退", Color(0.6, 0.6, 0.6))
```

- [ ] **Step 4: Handle new elixir effect types in player_use_elixir**

In `player_use_elixir()` (line 134), in the `match effect_type:` block (line 158), before the `_:` case (line 185), add these new cases:

```gdscript
		"clear_miasma":
			var amount := int(int(effect.get("amount", 20)) * mult)
			SecretRealmManager.reduce_miasma(amount)
			action_resolved.emit("服用%s！瘴气值 -%d" % [recipe_name, amount], Color(0.5, 1.0, 0.8))
		"miasma_immunity":
			miasma_immune_turns = int(effect.get("turns", 3))
			action_resolved.emit("服用%s！免疫瘴气伤害（%d回合）" % [recipe_name, miasma_immune_turns], Color(0.5, 1.0, 0.8))
		"heal_and_atk":
			var heal := int(int(effect.get("heal", 0)) * mult)
			player_hp = mini(player_hp + heal, player_max_hp)
			atk_buff = int(int(effect.get("atk_amount", 0)) * mult)
			atk_buff_turns = int(effect.get("turns", 3))
			action_resolved.emit("服用%s！恢复 %d 生命，攻击力 +%d（%d回合）" % [recipe_name, heal, atk_buff, atk_buff_turns], Color(1.0, 0.8, 0.3))
```

- [ ] **Step 5: Commit**

```bash
git add scripts/systems/battle_manager.gd
git commit -m "feat: integrate miasma debuffs into battle system"
```

---

### Task 8: Update secret_realm.gd for multi-realm support + miasma

**Files:**
- Modify: `scripts/maps/secret_realm.gd`

- [ ] **Step 1: Support entering either realm**

Replace the hardcoded `enter_realm("lingquan")` (line 24) with a dynamic check. Replace lines 23-27:

```gdscript
	if not SecretRealmManager.realm_active:
		# Realm should already be entered from wilderness; fallback to lingquan
		SecretRealmManager.enter_realm("lingquan")
		TimeManager.hour = mini(TimeManager.hour + 3, TimeManager.DAY_END_HOUR - 1)
		TimeManager.time_changed.emit(TimeManager.hour, TimeManager.minute)
		TimeManager.phase_changed.emit(TimeManager.get_phase())
```

This stays the same — the realm ID is set by wilderness.gd before scene change. The fallback is fine.

- [ ] **Step 2: Add miasma accumulation on node selection**

In `_on_node_selected()` (line 38), after `_clear_dynamic_content()` (line 42), add:

```gdscript
	# Miasma: node type accumulation
	SecretRealmManager.add_miasma_for_node(node_type)
```

- [ ] **Step 3: Enhance spring heal to also reduce miasma**

In `_do_spring_heal()` (line 112), after the HP heal logic (line 114), add:

```gdscript
	if SecretRealmManager.miasma_enabled:
		SecretRealmManager.reduce_miasma(30)
```

And update the floating text to include miasma info. Replace the floating text emit (line 117):

```gdscript
	if player:
		var text := "灵泉恢复！生命 +%d" % heal_amount
		if SecretRealmManager.miasma_enabled and SecretRealmManager.miasma > 0:
			text += " 瘴气 -30"
		EventBus.show_floating_text.emit(text, player.position - Vector2(0, 16), Color(0.4, 0.9, 1.0))
```

- [ ] **Step 4: Add miasma penalty to trap nodes**

The trap miasma is handled by `add_miasma_for_node("trap")` in step 2 — no extra code needed since the `miasma_per_node` config handles it.

- [ ] **Step 5: Commit**

```bash
git add scripts/maps/secret_realm.gd
git commit -m "feat: update secret realm scene for miasma integration"
```

---

### Task 9: Add miasma penalty to realm_event_ui.gd

**Files:**
- Modify: `scripts/ui/realm_event_ui.gd`

- [ ] **Step 1: Handle miasma penalty type**

In `_resolve_penalty()` (line 145), add a new case before the closing `return ""` (line 162):

```gdscript
		"miasma":
			var amount: int = int(penalty.get("amount", 10))
			SecretRealmManager._add_miasma(amount)
			return "[color=#9944cc]瘴气值 +%d[/color]" % amount
```

- [ ] **Step 2: Handle miasma on gold reward (搜身 event)**

In `_resolve_item_reward()` (line 100), in the `"gold"` case (line 132), after `Inventory.add_gold(amount)` (line 136), add miasma handling:

```gdscript
			var miasma_amount: int = int(reward.get("miasma", 0))
			if miasma_amount > 0:
				SecretRealmManager._add_miasma(miasma_amount)
				return "[color=#ffdd55]获得 %d 灵石[/color] [color=#9944cc]瘴气 +%d[/color]" % [amount, miasma_amount]
```

And change the existing return line to an else:

```gdscript
			return "[color=#ffdd55]获得 %d 灵石[/color]" % amount
```

Full replacement for the gold case (lines 132-137):

```gdscript
		"gold":
			var amount_min: int = int(reward.get("amount_min", reward.get("amount", 20)))
			var amount_max: int = int(reward.get("amount_max", reward.get("amount", 50)))
			var amount := randi_range(amount_min, amount_max)
			Inventory.add_gold(amount)
			var miasma_amount: int = int(reward.get("miasma", 0))
			if miasma_amount > 0:
				SecretRealmManager._add_miasma(miasma_amount)
				return "[color=#ffdd55]获得 %d 灵石[/color] [color=#9944cc]瘴气 +%d[/color]" % [amount, miasma_amount]
			return "[color=#ffdd55]获得 %d 灵石[/color]" % amount
```

- [ ] **Step 3: Commit**

```bash
git add scripts/ui/realm_event_ui.gd
git commit -m "feat: add miasma penalty handling to realm events"
```

---

### Task 10: Add miasma display to realm_map_ui.gd

**Files:**
- Modify: `scripts/ui/realm_map_ui.gd`

- [ ] **Step 1: Add miasma label reference**

After the `loot_label` onready var (line 37), the miasma display will use the existing `info_label`. We'll update `_show()` to include miasma info.

In `_show()` (line 69), replace the info_label assignment (lines 70-73):

```gdscript
	var info_text := ""
	if SecretRealmManager.current_layer >= 0:
		info_text = "第%d层完成 — 选择下一个节点" % (SecretRealmManager.current_layer + 1)
	else:
		info_text = "选择起始节点"
	if SecretRealmManager.miasma_enabled and SecretRealmManager.miasma > 0:
		var miasma_color := "#9944cc"
		if SecretRealmManager.miasma >= 90:
			miasma_color = "#ff2222"
		elif SecretRealmManager.miasma >= 60:
			miasma_color = "#ff6644"
		elif SecretRealmManager.miasma >= 30:
			miasma_color = "#cc8844"
		info_text += "  瘴气: %d/100" % SecretRealmManager.miasma
	info_label.text = info_text
```

- [ ] **Step 2: Commit**

```bash
git add scripts/ui/realm_map_ui.gd
git commit -m "feat: show miasma level in realm map UI"
```

---

### Task 11: Support clear_miasma elixir use outside battle

**Files:**
- Modify: `scripts/maps/secret_realm.gd`

The 解瘴丹 should also be usable from the hotbar outside of battle. Currently, elixirs are only consumed via `BattleManager.player_use_elixir()`. We need to handle `clear_miasma` type elixirs when used outside combat in the realm.

- [ ] **Step 1: Add hotbar elixir handling in secret_realm.gd**

After the `_ready()` function (line 27), add:

```gdscript
func _unhandled_input(event: InputEvent) -> void:
	if not SecretRealmManager.realm_active:
		return
	if not SecretRealmManager.miasma_enabled:
		return
	if BattleManager.state != BattleManager.State.IDLE:
		return
	# Check for hotbar elixir use (number keys 1-5)
	for i in range(5):
		if event.is_action_pressed("hotbar_%d" % (i + 1)):
			var item_id: String = Hotbar.get_slot(i)
			if item_id == "" or not item_id.begins_with("elixir:"):
				continue
			var parts: PackedStringArray = item_id.split(":")
			if parts.size() < 3:
				continue
			var recipe_id: String = parts[1]
			var recipe := AlchemyManager.get_recipe(recipe_id)
			var effect: Dictionary = recipe.get("effect", {})
			if effect.get("type", "") == "clear_miasma":
				if Inventory.has_item(item_id):
					Inventory.remove_item(item_id)
					var quality_str: String = parts[2]
					var is_mutant := quality_str == "mutant"
					var eff: Dictionary = recipe.get("mutant_effect", effect) if is_mutant else effect
					var mult: float = 1.5 if is_mutant else [0.5, 0.75, 1.0, 1.5][clampi(int(quality_str), 0, 3)]
					var amount := int(int(eff.get("amount", 20)) * mult)
					SecretRealmManager.reduce_miasma(amount)
					var player := get_tree().get_first_node_in_group("player")
					if player:
						EventBus.show_floating_text.emit("瘴气 -%d" % amount, player.position - Vector2(0, 16), Color(0.5, 1.0, 0.8))
				get_viewport().set_input_as_handled()
				return
```

- [ ] **Step 2: Verify hotbar action names exist**

Check if `hotbar_0` through `hotbar_4` are the correct action names. Look at `scripts/ui/hotbar_ui.gd` for the pattern used. If different action names, adjust accordingly.

- [ ] **Step 3: Commit**

```bash
git add scripts/maps/secret_realm.gd
git commit -m "feat: allow clear_miasma elixirs to be used outside battle"
```

---

### Task 12: Add wilderness entrance for 毒瘴林

**Files:**
- Modify: `scripts/maps/wilderness.gd`

- [ ] **Step 1: Add 毒瘴林 entrance creation**

After `_create_realm_entrance()` call (line 17), add:

```gdscript
	_create_duzhanglin_entrance()
```

Add the new function after `_create_realm_entrance()` (after line 52):

```gdscript
func _create_duzhanglin_entrance() -> void:
	var entrance := Area2D.new()
	entrance.position = Vector2(60, 130)
	entrance.collision_layer = 0
	entrance.collision_mask = 1
	add_child(entrance)

	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(40, 32)
	shape.shape = rect
	entrance.add_child(shape)

	var bg := ColorRect.new()
	bg.size = Vector2(40, 32)
	bg.position = Vector2(-20, -16)
	bg.color = Color(0.4, 0.2, 0.5, 0.5)
	entrance.add_child(bg)

	var label := Label.new()
	label.text = "毒瘴林"
	label.add_theme_font_size_override("font_size", UIConfig.font_small)
	label.add_theme_color_override("font_color", Color(0.7, 0.4, 0.9))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.position = Vector2(-20, -28)
	label.size = Vector2(40, 12)
	entrance.add_child(label)

	entrance.body_entered.connect(func(body: Node2D):
		if body.is_in_group("player"):
			EventBus.zone_entered.emit("秘境:毒瘴林"))
	entrance.body_exited.connect(func(body: Node2D):
		if body.is_in_group("player"):
			EventBus.zone_exited.emit("秘境:毒瘴林"))
```

- [ ] **Step 2: Handle interaction for 毒瘴林 zone**

The zone interaction system uses `_current_zone` in the player script, matching the "秘境:" prefix. We need to check how the existing realm entrance interaction works. In the player script, zone interaction likely detects `_current_zone == "秘境:灵泉山"` and enters the realm.

Search for where `"秘境:灵泉山"` is handled to understand the interaction pattern. The handler should already exist in the player or game_manager — we need to extend it for `"秘境:毒瘴林"`.

Find the interaction handler:

```bash
grep -rn "秘境" scripts/
```

The handler likely lives in the player script. Add a parallel check for `"秘境:毒瘴林"` with the level gate:

```gdscript
	elif _current_zone == "秘境:毒瘴林":
		if CultivationManager.level < 2:
			EventBus.show_floating_text.emit("瘴气太浓，修为不足以抵御", player.position - Vector2(0, 16), Color(1.0, 0.5, 0.5))
			return
		SecretRealmManager.enter_realm("duzhanglin")
		GameManager.change_scene("res://scenes/maps/secret_realm.tscn")
```

The exact code depends on how the existing interaction is structured. Follow the same pattern as the `"秘境:灵泉山"` handler.

- [ ] **Step 3: Commit**

```bash
git add scripts/maps/wilderness.gd scripts/player/player.gd
git commit -m "feat: add poison miasma forest entrance in wilderness"
```

---

### Task 13: Auto-unlock 解瘴丹 recipe on first realm entry

**Files:**
- Modify: `scripts/systems/secret_realm_manager.gd`

- [ ] **Step 1: Unlock recipe on entering duzhanglin**

In `enter_realm()`, after `EventBus.realm_entered.emit(realm_id)` (line 48 area), add:

```gdscript
	# Auto-unlock 解瘴丹 recipe on first entry to duzhanglin
	if realm_id == "duzhanglin":
		AlchemyManager.unlock_recipe("jiezhang")
```

This assumes `AlchemyManager` has an `unlock_recipe()` method. Check if it does; if the unlock system works differently (e.g., via recipe_fragment redemption), adapt accordingly.

- [ ] **Step 2: Commit**

```bash
git add scripts/systems/secret_realm_manager.gd
git commit -m "feat: auto-unlock jiezhang recipe on first duzhanglin entry"
```

---

### Task 14: Update progress.md and codex

**Files:**
- Modify: `docs/progress.md`

- [ ] **Step 1: Mark second realm as complete**

In `docs/progress.md`, change:
```
- [ ] 第二秘境（毒瘴林）
```
to:
```
- [x] 第二秘境（毒瘴林）
```

- [ ] **Step 2: Check if CodexManager needs updating**

If `CodexManager` tracks beasts/herbs, the new entries should auto-register since the codex reads from `beasts.json` and `herbs.json`. Verify by checking `CodexManager`'s data loading logic.

- [ ] **Step 3: Commit**

```bash
git add docs/progress.md
git commit -m "docs: mark poison miasma forest complete"
```

---

## Task Dependency Graph

```
Task 1 (beasts) ─┐
Task 2 (herbs)  ─┤
Task 3 (recipes) ┤── All data tasks are independent
Task 4 (events)  ┤
Task 5 (realm)  ─┘
                  │
Task 6 (miasma system) ── depends on Task 5 (realm config)
                  │
Task 7 (battle)  ── depends on Task 6 (miasma API)
Task 8 (scene)   ── depends on Task 6 (miasma API)
Task 9 (event UI) ── depends on Task 6 (miasma API)
Task 10 (map UI) ── depends on Task 6 (miasma API)
Task 11 (hotbar) ── depends on Task 3 (recipes) + Task 6
Task 12 (entrance) ── depends on Task 5 (realm config)
Task 13 (unlock) ── depends on Task 3 (recipes)
Task 14 (docs)   ── last, after all tasks
```

Tasks 1-5 can be done in parallel. Tasks 6-13 have dependencies on data + miasma system.
