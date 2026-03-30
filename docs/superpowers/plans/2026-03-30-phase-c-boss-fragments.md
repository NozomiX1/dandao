# Phase C: Boss + Fragments + Special Events Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add a fixed Boss fight on floor 3 (石魔傀), recipe fragment collection/exchange system, and two new event types (treasure chest, trap) to the secret realm.

**Architecture:** SecretRealmManager gains boss_pending state and new event types in the weighted pool. secret_realm.gd handles treasure/trap/boss event execution. Recipe fragment exchange is added as a button in alchemy_ui.gd. Boss is a normal beast entry with higher stats.

**Tech Stack:** Godot 4.6 + GDScript, JSON data files

---

### Task 1: Add Boss beast and update realm config

**Files:**
- Modify: `data/beasts.json`
- Modify: `data/realms.json`

- [ ] **Step 1: Add shimoguai to beasts.json**

Read `data/beasts.json`. Add after the last entry:

```json
  "shimoguai": {
    "name": "石魔傀",
    "element": "earth",
    "hp": 120,
    "atk": 16,
    "def": 10,
    "drops": [
      {"item": "recipe_fragment", "chance": 1.0, "count_min": 1, "count_max": 1},
      {"item": "beast_shimoguai_core", "chance": 1.0, "count_min": 1, "count_max": 2}
    ],
    "exp": 60,
    "stones_min": 50,
    "stones_max": 80
  }
```

- [ ] **Step 2: Add boss_id to realms.json**

Read `data/realms.json`. Add `"boss_id": "shimoguai"` to the lingquan realm (after `"floors": 3`):

```json
{
  "lingquan": {
    "name": "灵泉山",
    "floors": 3,
    "boss_id": "shimoguai",
    "floor_config": [...]
  }
}
```

- [ ] **Step 3: Commit**

```bash
git add data/beasts.json data/realms.json
git commit -m "feat: add Boss beast (石魔傀) and realm boss_id config"
```

---

### Task 2: Add item display names for new items

**Files:**
- Modify: `scripts/systems/item_db.gd`

- [ ] **Step 1: Add recipe_fragment and beast_shimoguai_core names**

Read `scripts/systems/item_db.gd`. Add to `BEAST_MATERIAL_NAMES` constant:

```gdscript
const BEAST_MATERIAL_NAMES := {
	"beast_lingtu_fur": "灵兔毛",
	"beast_huoque_feather": "火雀羽",
	"beast_hangui_shell": "龟甲片",
	"beast_tulingsu_whisker": "灵鼠须",
	"beast_jinfeng_honey": "金蜂蜜",
	"beast_shimoguai_core": "灵石矿",
}
```

Also add recipe_fragment to `get_item_display_name()`. Find the `if BEAST_MATERIAL_NAMES.has(item_id):` check and add before it:

```gdscript
	if item_id == "recipe_fragment":
		return "丹方碎片"
```

- [ ] **Step 2: Commit**

```bash
git add scripts/systems/item_db.gd
git commit -m "feat: add display names for recipe fragment and boss material"
```

---

### Task 3: Add treasure/trap events and boss logic to SecretRealmManager

**Files:**
- Modify: `scripts/systems/secret_realm_manager.gd`

This is the core task. Changes:
1. Add treasure/trap to event pool
2. Add boss_pending state
3. Modify start_next_event to handle boss after normal events on final floor

- [ ] **Step 1: Add boss_pending state variable**

After `battle_occurred` (line 22), add:

```gdscript
var boss_pending: bool = false
```

- [ ] **Step 2: Update generate_events() with new event types and weights**

Replace `generate_events()` (line 52-86):

```gdscript
func generate_events(floor_index: int) -> Array:
	var events: Array = []
	var pool: Array = []
	pool.append({"type": "battle", "weight": 35})
	pool.append({"type": "gather", "weight": 30})
	if not spring_used:
		pool.append({"type": "spring", "weight": 15})
	pool.append({"type": "treasure", "weight": 10})
	pool.append({"type": "trap", "weight": 10})

	for i in range(2):
		var picked := _weighted_pick(pool)
		events.append({"type": picked})
		if picked == "spring":
			spring_used = true
			pool = pool.filter(func(e: Dictionary): return e["type"] != "spring")

	if current_floor >= max_floors and not battle_occurred:
		var has_battle := false
		for e in events:
			if e["type"] == "battle":
				has_battle = true
				break
		if not has_battle:
			events[0] = {"type": "battle"}

	for e in events:
		if e["type"] == "battle":
			battle_occurred = true
			break

	var realm: Dictionary = realms[current_realm]
	var floor_cfg: Dictionary = realm["floor_config"][floor_index]
	for e in events:
		e["floor_config"] = floor_cfg

	return events
```

- [ ] **Step 3: Modify start_next_event() to handle boss after normal events**

Replace `start_next_event()` (line 100-106):

```gdscript
func start_next_event() -> void:
	current_event_index += 1
	if current_event_index >= floor_events.size():
		# Check if boss should happen on final floor
		if is_final_floor() and not boss_pending:
			var realm: Dictionary = realms[current_realm]
			var boss_id: String = realm.get("boss_id", "")
			if boss_id != "":
				boss_pending = true
				var boss_event := {"type": "boss", "boss_id": boss_id}
				event_started.emit(boss_event)
				return
		floor_completed.emit(current_floor, floor_loot)
		return
	var event: Dictionary = floor_events[current_event_index]
	event_started.emit(event)
```

- [ ] **Step 4: Add boss_pending to _reset()**

In `_reset()` (line 162), add after `battle_occurred = false`:

```gdscript
	boss_pending = false
```

- [ ] **Step 5: Commit**

```bash
git add scripts/systems/secret_realm_manager.gd
git commit -m "feat: add treasure/trap events and boss logic to SecretRealmManager"
```

---

### Task 4: Handle new events in secret_realm.gd

**Files:**
- Modify: `scripts/maps/secret_realm.gd`

Add handling for treasure, trap, and boss event types.

- [ ] **Step 1: Add treasure, trap, and boss to _on_event_started()**

Replace `_on_event_started()` (line 37-46):

```gdscript
func _on_event_started(event: Dictionary) -> void:
	var event_type: String = event["type"]
	var floor_cfg: Dictionary = event.get("floor_config", {})
	match event_type:
		"battle":
			_spawn_realm_beast(floor_cfg)
		"gather":
			_spawn_realm_gatherables(floor_cfg)
		"spring":
			_do_spring_heal()
		"treasure":
			_do_treasure(floor_cfg)
		"trap":
			_do_trap()
		"boss":
			_spawn_boss(event.get("boss_id", ""))
```

- [ ] **Step 2: Add _do_treasure() method**

Add after `_do_spring_heal()`:

```gdscript
func _do_treasure(floor_cfg: Dictionary) -> void:
	var player := get_tree().get_first_node_in_group("player")
	var pos := player.position - Vector2(0, 16) if player else Vector2(200, 180)
	var roll := randf()
	if roll < 0.33:
		# Stones
		var amount := randi_range(20, 50)
		SecretRealmManager.add_loot("__stones__", amount)
		Inventory.add_gold(amount)
		EventBus.show_floating_text.emit("发现宝箱！获得 %d灵石" % amount, pos, Color(1.0, 0.9, 0.3))
	elif roll < 0.66:
		# Seed
		var gather_pool: Array = floor_cfg.get("gather_pool", ["qingzhi"])
		var herb_id: String = gather_pool[randi() % gather_pool.size()]
		var seed_id := "seed_" + herb_id
		SecretRealmManager.add_loot(seed_id, 1)
		var herb := ItemDB.get_herb(herb_id)
		EventBus.show_floating_text.emit("发现宝箱！获得 %s种子" % herb.get("name", herb_id), pos, Color(1.0, 0.9, 0.3))
	else:
		# Herb
		var gather_pool: Array = floor_cfg.get("gather_pool", ["qingzhi"])
		var herb_id: String = gather_pool[randi() % gather_pool.size()]
		var item_key := herb_id + ":2"
		SecretRealmManager.add_loot(item_key, 1)
		var herb := ItemDB.get_herb(herb_id)
		EventBus.show_floating_text.emit("发现宝箱！获得 %s(上品)" % herb.get("name", herb_id), pos, Color(1.0, 0.9, 0.3))
	var timer := get_tree().create_timer(1.0)
	timer.timeout.connect(func(): SecretRealmManager.on_event_complete())
```

Note: Stones from treasure are granted immediately via `Inventory.add_gold()` since they're not physical items. The `__stones__` loot entry is just for display in RealmUI. We also need to handle this in `_grant_loot` — but actually stones should NOT be in realm_loot (they'd be duplicated on exit). Let's simplify: just grant stones directly, don't add to loot.

Replace the stones section:

```gdscript
	if roll < 0.33:
		var amount := randi_range(20, 50)
		Inventory.add_gold(amount)
		EventBus.show_floating_text.emit("发现宝箱！获得 %d灵石" % amount, pos, Color(1.0, 0.9, 0.3))
```

- [ ] **Step 3: Add _do_trap() method**

Add after `_do_treasure()`:

```gdscript
func _do_trap() -> void:
	var damage := 25
	BattleManager.player_hp = maxi(BattleManager.player_hp - damage, 1)
	var player := get_tree().get_first_node_in_group("player")
	var pos := player.position - Vector2(0, 16) if player else Vector2(200, 180)
	EventBus.show_floating_text.emit("触发陷阱！受到 %d 伤害" % damage, pos, Color(1.0, 0.3, 0.3))
	var timer := get_tree().create_timer(1.0)
	timer.timeout.connect(func(): SecretRealmManager.on_event_complete())
```

- [ ] **Step 4: Add _spawn_boss() method**

Add after `_do_trap()`:

```gdscript
func _spawn_boss(boss_id: String) -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player:
		EventBus.show_floating_text.emit("Boss出现！", player.position - Vector2(0, 16), Color(1.0, 0.3, 0.3))
	var beast := BEAST_SCENE.instantiate()
	gather_points.add_child(beast)
	beast.setup(boss_id, Vector2(200, 140))
```

Boss uses the same beast_entity scene and battle system as normal beasts — just with higher stats. The `_on_battle_ended` handler already handles beast cleanup and calls `on_event_complete()`.

- [ ] **Step 5: Commit**

```bash
git add scripts/maps/secret_realm.gd
git commit -m "feat: handle treasure, trap, and boss events in secret realm scene"
```

---

### Task 5: Add recipe fragment exchange to Alchemy UI

**Files:**
- Modify: `scripts/ui/alchemy_ui.gd`

Add a "兑换丹方" button in the recipe book section that exchanges 3 fragments for a random locked recipe.

- [ ] **Step 1: Add exchange button in _update_recipe_book()**

Read `scripts/ui/alchemy_ui.gd`. In `_update_recipe_book()` (line 163), add after the recipe book title label (after `recipe_list.add_child(title)` at line 172) and before the recipe iteration loop:

```gdscript
	# Fragment exchange button
	var fragment_count: int = Inventory.get_count("recipe_fragment")
	if fragment_count > 0:
		var exchange_btn := Button.new()
		exchange_btn.text = "兑换丹方（碎片 %d/3）" % fragment_count
		exchange_btn.add_theme_font_size_override("font_size", UIConfig.font_small)
		if fragment_count < 3:
			exchange_btn.disabled = true
		else:
			exchange_btn.pressed.connect(_exchange_fragment)
		if fragment_count >= 3:
			exchange_btn.add_theme_color_override("font_color", Color(1.0, 0.9, 0.3))
		recipe_list.add_child(exchange_btn)
```

- [ ] **Step 2: Add _exchange_fragment() method**

Add to alchemy_ui.gd:

```gdscript
func _exchange_fragment() -> void:
	if not Inventory.has_item("recipe_fragment", 3):
		return
	# Find locked recipes
	var locked: Array = []
	for recipe_id in AlchemyManager.recipes:
		if not AlchemyManager.is_recipe_unlocked(recipe_id):
			locked.append(recipe_id)
	if locked.is_empty():
		_set_result("已全部解锁！", Color(0.6, 0.6, 0.6))
		return
	Inventory.remove_item("recipe_fragment", 3)
	var picked: String = locked[randi() % locked.size()]
	AlchemyManager.unlock_recipe(picked)
	var recipe := AlchemyManager.get_recipe(picked)
	_set_result("解锁新丹方：%s！" % recipe.get("name", picked), Color(1.0, 0.9, 0.3))
	_update_recipe_book()
```

- [ ] **Step 3: Commit**

```bash
git add scripts/ui/alchemy_ui.gd
git commit -m "feat: add recipe fragment exchange button to alchemy UI"
```

---

### Task 6: Verify and test in Godot editor

**Files:** (no changes, verification only)

- [ ] **Step 1: Test the full flow**

1. Enter secret realm → floor 1 and 2 may have treasure/trap events
2. **Treasure**: "发现宝箱！获得XXX" floating text, item in loot
3. **Trap**: "触发陷阱！受到25伤害" floating text, HP decreases
4. Floor 3 → normal events execute → then Boss "石魔傀" appears
5. Boss fight: HP=120, ATK=16, DEF=10, earth element
6. Defeat boss → get recipe_fragment + 灵石矿
7. Floor complete panel shows after boss
8. Exit realm → check inventory for 丹方碎片
9. Go to alchemy room → recipe book shows "兑换丹方（碎片 X/3）"
10. With 3+ fragments: click → random locked recipe unlocked
11. Boss defeat (player loses): 50% loot lost, exit to wilderness

- [ ] **Step 2: Fix any issues and commit**
