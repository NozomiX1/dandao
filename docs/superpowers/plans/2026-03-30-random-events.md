# Random Events System Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add a daily random event system with 3 event types (灵气潮汐, 散修来访, 药瘟) that breaks gameplay routine, previewed as "明日预兆" in the day summary.

**Architecture:** RandomEventManager autoload handles event rolling (40% chance, 3-day guarantee), state tracking, and activation. Events are previewed in day_summary at day_ending and take effect at day_changed. Each event type hooks into existing systems: WildernessManager for herb yields, ItemDB for elixir prices, FarmManager for crop blight.

**Tech Stack:** Godot 4.6 + GDScript, JSON data files

---

### Task 1: Create RandomEventManager autoload

**Files:**
- Create: `scripts/systems/random_event_manager.gd`
- Modify: `project.godot`

- [ ] **Step 1: Create RandomEventManager**

Create `scripts/systems/random_event_manager.gd`:

```gdscript
extends Node

var active_event: Dictionary = {}
var pending_event: Dictionary = {}
var days_since_event: int = 0

const EVENT_CHANCE := 0.4
const GUARANTEE_DAYS := 3

const ELEMENT_NAMES := {"wood": "木", "fire": "火", "water": "水", "earth": "土", "metal": "金"}
const ELEMENTS := ["wood", "fire", "water", "earth", "metal"]

func roll_next_event() -> void:
	var should_trigger := randf() < EVENT_CHANCE or days_since_event >= GUARANTEE_DAYS
	if not should_trigger:
		days_since_event += 1
		pending_event = {}
		return

	days_since_event = 0
	var event_types := ["lingqi_tide", "sanxiu_visit", "yaoen"]
	var picked: String = event_types[randi() % event_types.size()]

	match picked:
		"lingqi_tide":
			var element: String = ELEMENTS[randi() % ELEMENTS.size()]
			pending_event = {
				"type": "lingqi_tide",
				"element": element,
			}
		"sanxiu_visit":
			var recipe_id := _random_unlocked_recipe()
			if recipe_id == "":
				pending_event = {}
				days_since_event += 1
				return
			pending_event = {
				"type": "sanxiu_visit",
				"recipe_id": recipe_id,
			}
		"yaoen":
			pending_event = {
				"type": "yaoen",
				"count": randi_range(1, 2),
			}

func _random_unlocked_recipe() -> String:
	var recipes: Array = AlchemyManager.unlocked_recipes
	if recipes.is_empty():
		return ""
	return recipes[randi() % recipes.size()]

func activate_pending() -> void:
	active_event = pending_event.duplicate(true)
	pending_event = {}
	if active_event.get("type", "") == "yaoen":
		_apply_yaoen()

func _apply_yaoen() -> void:
	var planted_positions: Array = []
	for pos in FarmManager.tiles:
		var tile: Dictionary = FarmManager.tiles[pos]
		if tile["state"] == FarmManager.TileState.PLANTED:
			planted_positions.append(pos)
	if planted_positions.is_empty():
		return
	planted_positions.shuffle()
	var count: int = int(active_event.get("count", 1))
	for i in range(mini(count, planted_positions.size())):
		var pos: Vector2i = planted_positions[i]
		FarmManager.tiles[pos]["state"] = FarmManager.TileState.TILLED
		FarmManager.tiles[pos]["herb_id"] = ""
		FarmManager.tiles[pos]["growth_day"] = 0.0
		FarmManager.tiles[pos]["missed_days"] = 0
		FarmManager.tiles[pos]["watered_today"] = false
		FarmManager.tile_updated.emit(pos, FarmManager.tiles[pos])

func clear_active() -> void:
	active_event = {}

func get_preview_text() -> String:
	if pending_event.is_empty():
		return ""
	match pending_event.get("type", ""):
		"lingqi_tide":
			var elem_name: String = ELEMENT_NAMES.get(pending_event["element"], "")
			return "灵气潮汐（%s）— %s系灵草产量翻倍" % [elem_name, elem_name]
		"sanxiu_visit":
			var recipe := AlchemyManager.get_recipe(pending_event["recipe_id"])
			var recipe_name: String = recipe.get("name", pending_event["recipe_id"])
			return "散修来访 — %s需求大增，售价三倍" % recipe_name
		"yaoen":
			return "药瘟将至 — 部分田地作物将枯萎"
		_:
			return ""

func get_preview_color() -> Color:
	match pending_event.get("type", ""):
		"lingqi_tide":
			return Color(0.4, 1.0, 0.4)
		"sanxiu_visit":
			return Color(1.0, 0.9, 0.3)
		"yaoen":
			return Color(1.0, 0.4, 0.4)
		_:
			return Color.WHITE

func is_lingqi_tide_active(element: String) -> bool:
	return active_event.get("type", "") == "lingqi_tide" and active_event.get("element", "") == element

func is_sanxiu_visit_active(recipe_id: String) -> bool:
	return active_event.get("type", "") == "sanxiu_visit" and active_event.get("recipe_id", "") == recipe_id

func get_save_data() -> Dictionary:
	return {
		"active_event": active_event.duplicate(true),
		"pending_event": pending_event.duplicate(true),
		"days_since_event": days_since_event,
	}

func load_save_data(data: Dictionary) -> void:
	active_event = data.get("active_event", {})
	pending_event = data.get("pending_event", {})
	days_since_event = data.get("days_since_event", 0)
```

- [ ] **Step 2: Register autoload in project.godot**

Add after the SecretRealmManager line in the `[autoload]` section:

```
RandomEventManager="*res://scripts/systems/random_event_manager.gd"
```

- [ ] **Step 3: Commit**

```bash
git add scripts/systems/random_event_manager.gd project.godot
git commit -m "feat: add RandomEventManager autoload with 3 event types"
```

---

### Task 2: Integrate events into day summary and day transition

**Files:**
- Modify: `scripts/ui/day_summary.gd`

The day summary shows the event preview, and triggers event rolling/activation at the right times.

- [ ] **Step 1: Modify _show_summary() to roll and display events**

Read `scripts/ui/day_summary.gd`. In `_show_summary()`, add after the final `text += "\n"` line (line 80) and before `summary_label.text = text`:

```gdscript
	# Clear today's event and roll tomorrow's
	RandomEventManager.clear_active()
	RandomEventManager.roll_next_event()
	var preview := RandomEventManager.get_preview_text()
	if preview != "":
		var preview_color := RandomEventManager.get_preview_color()
		text += "\n[color=#%s]明日预兆：%s[/color]\n" % [preview_color.to_html(false), preview]
```

- [ ] **Step 2: Modify _on_new_day() to activate pending event**

In `_on_new_day()` (line 24), add at the end of the function:

```gdscript
	RandomEventManager.activate_pending()
```

- [ ] **Step 3: Commit**

```bash
git add scripts/ui/day_summary.gd
git commit -m "feat: show event preview in day summary and activate on new day"
```

---

### Task 3: Implement lingqi_tide effect (herb yield doubling)

**Files:**
- Modify: `scripts/systems/wilderness_manager.gd`
- Modify: `scripts/maps/gatherable.gd`

- [ ] **Step 1: Double herb yield in WildernessManager.collect()**

Read `scripts/systems/wilderness_manager.gd`. In `collect()` (line 54), after `Inventory.add_herb(item.herb_id, quality_index)` (line 62), add the tide check:

```gdscript
	var herb := ItemDB.get_herb(item.herb_id)
	var herb_element: String = herb.get("element", "")
	if RandomEventManager.is_lingqi_tide_active(herb_element):
		Inventory.add_herb(item.herb_id, quality_index)
```

This adds a second copy of the same herb when the tide is active for that element.

- [ ] **Step 2: Double realm gathering yield in gatherable._interact_realm()**

Read `scripts/maps/gatherable.gd`. In `_interact_realm()`, after `SecretRealmManager.add_loot(item_key, 1)` (around line 68), add:

```gdscript
	var herb_data := ItemDB.get_herb(herb_id)
	var herb_element: String = herb_data.get("element", "")
	if RandomEventManager.is_lingqi_tide_active(herb_element):
		SecretRealmManager.add_loot(item_key, 1)
```

- [ ] **Step 3: Commit**

```bash
git add scripts/systems/wilderness_manager.gd scripts/maps/gatherable.gd
git commit -m "feat: implement lingqi_tide herb yield doubling in wilderness and realm"
```

---

### Task 4: Implement sanxiu_visit effect (elixir price tripling)

**Files:**
- Modify: `scripts/systems/item_db.gd`

- [ ] **Step 1: Add sanxiu_visit price multiplier to get_elixir_sale_price()**

Read `scripts/systems/item_db.gd`. Replace `get_elixir_sale_price()` (line 83):

```gdscript
func get_elixir_sale_price(recipe_id: String, quality: int) -> int:
	var recipe := AlchemyManager.get_recipe(recipe_id)
	var base: int = recipe.get("base_sale", 0)
	var price := int(base * QUALITY_MULTIPLIERS[clampi(quality, 0, 3)])
	if RandomEventManager.is_sanxiu_visit_active(recipe_id):
		price *= 3
	return price
```

- [ ] **Step 2: Commit**

```bash
git add scripts/systems/item_db.gd
git commit -m "feat: implement sanxiu_visit elixir price tripling"
```

---

### Task 5: Add save/load integration

**Files:**
- Modify: `scripts/systems/save_manager.gd`
- Modify: `scripts/systems/game_manager.gd`

- [ ] **Step 1: Add RandomEventManager to save_game()**

Read `scripts/systems/save_manager.gd`. In `save_game()`, add to the data dictionary (after the "quests" line):

```gdscript
		"random_events": RandomEventManager.get_save_data(),
```

- [ ] **Step 2: Add RandomEventManager to load in game_manager.gd**

Read `scripts/systems/game_manager.gd`. In `_ready()`, in the `if SaveManager.has_save():` block, add after `QuestManager.load_save_data(...)` (line 22):

```gdscript
		RandomEventManager.load_save_data(data.get("random_events", {}))
```

- [ ] **Step 3: Commit**

```bash
git add scripts/systems/save_manager.gd scripts/systems/game_manager.gd
git commit -m "feat: add RandomEventManager save/load integration"
```

---

### Task 6: Add new-day floating text reminder

**Files:**
- Modify: `scripts/ui/day_summary.gd`

When a new day starts with an active event, show a floating text reminder above the player.

- [ ] **Step 1: Add event reminder in _on_new_day()**

In `scripts/ui/day_summary.gd`, in `_on_new_day()`, add after `RandomEventManager.activate_pending()`:

```gdscript
	if not RandomEventManager.active_event.is_empty():
		var event_names := {
			"lingqi_tide": "灵气潮汐",
			"sanxiu_visit": "散修来访",
			"yaoen": "药瘟",
		}
		var event_type: String = RandomEventManager.active_event.get("type", "")
		var event_name: String = event_names.get(event_type, "")
		if event_name != "":
			var player := get_tree().get_first_node_in_group("player")
			if player:
				var color := RandomEventManager.get_preview_color()
				EventBus.show_floating_text.emit("天道：%s" % event_name, player.position - Vector2(0, 24), color)
```

Note: `get_preview_color()` reads from `pending_event` which is now empty after `activate_pending()`. We need to use the active event's type instead. Let's add a helper to RandomEventManager.

- [ ] **Step 2: Add get_active_color() to RandomEventManager**

In `scripts/systems/random_event_manager.gd`, add:

```gdscript
func get_active_color() -> Color:
	match active_event.get("type", ""):
		"lingqi_tide":
			return Color(0.4, 1.0, 0.4)
		"sanxiu_visit":
			return Color(1.0, 0.9, 0.3)
		"yaoen":
			return Color(1.0, 0.4, 0.4)
		_:
			return Color.WHITE
```

Then update the day_summary code to use it:

```gdscript
				var color := RandomEventManager.get_active_color()
```

- [ ] **Step 3: Commit**

```bash
git add scripts/ui/day_summary.gd scripts/systems/random_event_manager.gd
git commit -m "feat: show floating text reminder when daily event activates"
```

---

### Task 7: Verify and test in Godot editor

**Files:** (no changes, verification only)

- [ ] **Step 1: Test the full flow**

1. Play through a few days — day summary should sometimes show "明日预兆" in colored text
2. After 3 consecutive eventless days, event should be guaranteed
3. **灵气潮汐**: Go to wilderness, collect herbs of the matching element — should get 2x quantity. Check inventory.
4. **散修来访**: Check herb shop / sale prices — the specified elixir should show 3x price
5. **药瘟**: After day summary warns, next day 1-2 planted tiles should revert to tilled state. Check farm.
6. Save and reload — events should persist correctly
7. Floating text "天道：XXX" should appear above player on event days

- [ ] **Step 2: Fix any issues and commit**
