# Shop Management System Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add apothecary shop management where the player opens shop in homestead, customers arrive with symptoms, and the player recommends matching elixirs for revenue and reputation.

**Architecture:** ShopManager autoload handles reputation, daily demand generation, customer queue creation, and match logic. A separate ShopUI (CanvasLayer) handles the sequential customer-by-customer interaction flow. Data files define symptoms and demand events.

**Tech Stack:** Godot 4.6, GDScript, JSON data files

**Important note on recipe IDs:** The spec's symptom table referenced recipe IDs that don't exist in `data/recipes.json`. This plan maps symptoms to actual existing recipe IDs:
- `huichun` (回春丹, heal), `shengxi` (生息丹, cultivation), `peiyuan` (培元丹, cultivation)
- `cuiti` (淬体丹, def_buff), `liegong` (烈攻丹, atk_buff)
- `ningshen` (凝神丹, cultivation), `lieyan` (烈焰丹, cultivation)
- `guiyuan` (归元丹, cultivation), `fengsui` (凤髓丹, cultivation)
- Element buffs: `muling`, `shuijing`, `houtu_dan`, `jinfeng_dan`

---

## File Structure

| File | Purpose |
|------|---------|
| `data/shop_demands.json` | Symptom table: id, description, perfect/related recipe matches, category |
| `data/shop_events.json` | Daily demand events: id, description, boosted categories, weight |
| `scripts/systems/shop_manager.gd` | Autoload: reputation, daily demands, customer generation, match judgment |
| `scripts/ui/shop_ui.gd` | CanvasLayer UI: customer display, elixir selection list, result feedback |
| `scenes/ui/shop.tscn` | UI scene for shop_ui.gd |
| `scripts/systems/event_bus.gd` | Add `shop_manage_requested` signal (modify) |
| `scripts/player/player.gd` | Change yapu zone to emit `shop_manage_requested` (modify) |
| `scripts/systems/save_manager.gd` | Add shop data to save (modify) |
| `scripts/systems/game_manager.gd` | Add shop data to load (modify) |
| `scripts/ui/day_summary.gd` | Add shop demand preview to day summary (modify) |
| `project.godot` | Register ShopManager autoload (modify) |

---

### Task 1: Data Files

**Files:**
- Create: `data/shop_demands.json`
- Create: `data/shop_events.json`

- [ ] **Step 1: Create symptom table**

Create `data/shop_demands.json` with symptoms mapped to existing recipe IDs:

```json
[
  {
    "id": "injury",
    "description": "我受了内伤，疼得厉害",
    "perfect_match": ["huichun"],
    "related_match": ["shengxi", "peiyuan"],
    "category": "healing"
  },
  {
    "id": "weak_body",
    "description": "身体虚弱，吃饭都没力气",
    "perfect_match": ["peiyuan", "shengxi"],
    "related_match": ["huichun", "runze"],
    "category": "healing"
  },
  {
    "id": "cultivation_block",
    "description": "修炼遇到瓶颈，灵力停滞不前",
    "perfect_match": ["ningshen", "peiyuan"],
    "related_match": ["shengxi", "guiyuan"],
    "category": "qi"
  },
  {
    "id": "spiritual_depletion",
    "description": "灵力耗尽，急需恢复",
    "perfect_match": ["guiyuan", "runze"],
    "related_match": ["peiyuan", "shengxi"],
    "category": "qi"
  },
  {
    "id": "preparing_fight",
    "description": "明天要打一场，需要增强实力",
    "perfect_match": ["cuiti", "liegong"],
    "related_match": ["huichun"],
    "category": "combat"
  },
  {
    "id": "beast_expedition",
    "description": "要进秘境，怕遇到灵兽",
    "perfect_match": ["cuiti", "liegong"],
    "related_match": ["huichun"],
    "category": "beast"
  },
  {
    "id": "defense_need",
    "description": "需要一个护体的丹药",
    "perfect_match": ["cuiti"],
    "related_match": ["liegong", "huichun"],
    "category": "defense"
  },
  {
    "id": "fire_aspiration",
    "description": "想修炼火系功法，需要助力",
    "perfect_match": ["lieyan", "liegong"],
    "related_match": ["fengsui"],
    "category": "combat"
  },
  {
    "id": "breakthrough_prep",
    "description": "即将突破境界，需要好丹药",
    "perfect_match": ["ningshen", "fengsui"],
    "related_match": ["peiyuan", "guiyuan"],
    "category": "qi"
  },
  {
    "id": "element_training",
    "description": "在练五行术法，想增强属性",
    "perfect_match": ["muling", "shuijing", "houtu_dan", "jinfeng_dan"],
    "related_match": ["liegong"],
    "category": "combat"
  }
]
```

- [ ] **Step 2: Create daily demand events**

Create `data/shop_events.json`:

```json
[
  {
    "id": "plague",
    "description": "镇上闹疫病",
    "boosted_categories": ["healing"],
    "weight": 1
  },
  {
    "id": "martial_meet",
    "description": "散修比武在即",
    "boosted_categories": ["combat", "defense"],
    "weight": 1
  },
  {
    "id": "season_change",
    "description": "换季体虚",
    "boosted_categories": ["healing", "qi"],
    "weight": 1
  },
  {
    "id": "realm_opening",
    "description": "秘境开放在即",
    "boosted_categories": ["defense", "beast"],
    "weight": 1
  },
  {
    "id": "cultivation_surge",
    "description": "灵气充盈，修士争相突破",
    "boosted_categories": ["qi"],
    "weight": 1
  }
]
```

- [ ] **Step 3: Commit data files**

```bash
git add data/shop_demands.json data/shop_events.json
git commit -m "feat: add shop symptom and demand event data files"
```

---

### Task 2: ShopManager Autoload

**Files:**
- Create: `scripts/systems/shop_manager.gd`
- Modify: `project.godot:35` (add autoload after RandomEventManager)
- Modify: `scripts/systems/event_bus.gd:47` (add signal)

- [ ] **Step 1: Add EventBus signal**

Add to end of `scripts/systems/event_bus.gd`:

```gdscript
@warning_ignore("unused_signal")
signal shop_manage_requested
```

- [ ] **Step 2: Create ShopManager**

Create `scripts/systems/shop_manager.gd`:

```gdscript
extends Node

var reputation: int = 20
var today_demands: Array = []

var _demands_data: Array = []
var _events_data: Array = []

const CUSTOMER_TYPE_NORMAL := "normal"
const CUSTOMER_TYPE_RICH := "rich"

const QUALITY_PRICE_MULT := [0.7, 1.0, 1.3, 1.6]
const QUALITY_REP_BONUS := [-1, 0, 1, 2]

func _ready() -> void:
	_load_data()
	TimeManager.day_changed.connect(_on_day_changed)

func _load_data() -> void:
	var demands_file := FileAccess.open("res://data/shop_demands.json", FileAccess.READ)
	_demands_data = JSON.parse_string(demands_file.get_as_text())
	var events_file := FileAccess.open("res://data/shop_events.json", FileAccess.READ)
	_events_data = JSON.parse_string(events_file.get_as_text())

func _on_day_changed(_day: int) -> void:
	reputation = maxi(reputation - 1, 0)
	roll_today_demands()

func roll_today_demands() -> void:
	today_demands.clear()
	var count := randi_range(1, 2)
	var pool: Array = _events_data.duplicate()
	pool.shuffle()
	for i in range(mini(count, pool.size())):
		today_demands.append(pool[i]["id"])

func get_boosted_categories() -> Array:
	var categories: Array = []
	for event_id in today_demands:
		for event in _events_data:
			if event["id"] == event_id:
				for cat in event["boosted_categories"]:
					if cat not in categories:
						categories.append(cat)
	return categories

func get_demand_descriptions() -> Array:
	var descs: Array = []
	for event_id in today_demands:
		for event in _events_data:
			if event["id"] == event_id:
				descs.append(event["description"])
	return descs

func can_open_shop() -> bool:
	return TimeManager.hour < 19

func generate_customers() -> Array:
	var count: int
	var rich_chance: float
	if reputation <= 30:
		count = randi_range(2, 3)
		rich_chance = 0.0
	elif reputation <= 60:
		count = randi_range(3, 4)
		rich_chance = 0.2
	else:
		count = randi_range(4, 5)
		rich_chance = 0.4

	if RandomEventManager.active_event.get("type", "") == "sanxiu_visit":
		count += 2

	var boosted := get_boosted_categories()
	var customers: Array = []

	if RandomEventManager.active_event.get("type", "") == "sanxiu_visit":
		var sanxiu := _make_customer(CUSTOMER_TYPE_RICH, boosted)
		sanxiu["name"] = "散修"
		customers.append(sanxiu)

	while customers.size() < count:
		var ctype: String = CUSTOMER_TYPE_RICH if randf() < rich_chance else CUSTOMER_TYPE_NORMAL
		customers.append(_make_customer(ctype, boosted))
	return customers

func _make_customer(ctype: String, boosted: Array) -> Dictionary:
	var symptom := _pick_symptom(boosted)
	var names_normal := ["村民", "农夫", "樵夫", "旅人", "药童"]
	var names_rich := ["商人", "门派弟子", "富家少爷", "江湖侠客"]
	var name_pool: Array = names_rich if ctype == CUSTOMER_TYPE_RICH else names_normal
	return {
		"name": name_pool[randi() % name_pool.size()],
		"type": ctype,
		"symptom_id": symptom["id"],
		"symptom_desc": symptom["description"],
		"perfect_match": symptom["perfect_match"],
		"related_match": symptom["related_match"],
		"category": symptom["category"],
	}

func _pick_symptom(boosted: Array) -> Dictionary:
	var weighted: Array = []
	for s in _demands_data:
		var w: int = 3 if s["category"] in boosted else 1
		for i in range(w):
			weighted.append(s)
	return weighted[randi() % weighted.size()]

func judge_match(customer: Dictionary, recipe_id: String, quality: int) -> Dictionary:
	var perfect: Array = customer["perfect_match"]
	var related: Array = customer["related_match"]
	var boosted := get_boosted_categories()
	var is_boosted: bool = customer["category"] in boosted
	var customer_mult: float = 1.5 if customer["type"] == CUSTOMER_TYPE_RICH else 1.0

	var base_price: int = ItemDB.get_elixir_sale_price(recipe_id, 2)

	if recipe_id in perfect:
		var demand_bonus: float = 1.5 if is_boosted else 1.0
		var quality_mult: float = QUALITY_PRICE_MULT[clampi(quality, 0, 3)]
		var price := int(base_price * customer_mult * demand_bonus * quality_mult)
		var rep: int = 3 + QUALITY_REP_BONUS[clampi(quality, 0, 3)]
		return {"tier": "perfect", "price": price, "rep_change": rep}
	elif recipe_id in related:
		var quality_mult: float = QUALITY_PRICE_MULT[clampi(quality, 0, 3)]
		var price := int(base_price * 0.6 * customer_mult * quality_mult)
		var rep: int = 1 + QUALITY_REP_BONUS[clampi(quality, 0, 3)]
		return {"tier": "related", "price": price, "rep_change": rep}
	else:
		return {"tier": "mismatch", "price": 0, "rep_change": -2}

func apply_result(result: Dictionary) -> void:
	if result["price"] > 0:
		Inventory.add_gold(result["price"])
	reputation = clampi(reputation + result["rep_change"], 0, 100)

func advance_shop_time() -> void:
	TimeManager.hour = mini(TimeManager.hour + 3, TimeManager.DAY_END_HOUR)
	TimeManager.minute = 0
	TimeManager.time_changed.emit(TimeManager.hour, TimeManager.minute)

func get_save_data() -> Dictionary:
	return {
		"reputation": reputation,
		"today_demands": today_demands.duplicate(),
	}

func load_save_data(data: Dictionary) -> void:
	reputation = data.get("reputation", 20)
	today_demands = data.get("today_demands", [])
```

- [ ] **Step 3: Register autoload in project.godot**

Add after the `RandomEventManager` line in `project.godot` (before UIConfig):

```
ShopManager="*res://scripts/systems/shop_manager.gd"
```

- [ ] **Step 4: Commit ShopManager**

```bash
git add scripts/systems/shop_manager.gd scripts/systems/event_bus.gd project.godot
git commit -m "feat: add ShopManager autoload with reputation, demand, and match logic"
```

---

### Task 3: Shop UI

**Files:**
- Create: `scripts/ui/shop_ui.gd`
- Create: `scenes/ui/shop.tscn`

- [ ] **Step 1: Create shop_ui.gd**

Create `scripts/ui/shop_ui.gd`:

```gdscript
extends CanvasLayer

@onready var panel: PanelContainer = $Panel
@onready var customer_label: RichTextLabel = $Panel/MarginContainer/VBoxContainer/CustomerLabel
@onready var elixir_list: VBoxContainer = $Panel/MarginContainer/VBoxContainer/ScrollContainer/ElixirList
@onready var skip_btn: Button = $Panel/MarginContainer/VBoxContainer/BottomBar/SkipBtn
@onready var close_btn: Button = $Panel/MarginContainer/VBoxContainer/BottomBar/CloseBtn
@onready var gold_label: Label = $Panel/MarginContainer/VBoxContainer/TopBar/GoldLabel
@onready var rep_label: Label = $Panel/MarginContainer/VBoxContainer/TopBar/RepLabel
@onready var result_label: RichTextLabel = $Panel/MarginContainer/VBoxContainer/ResultLabel

var _customers: Array = []
var _current_index: int = 0
var _showing_result: bool = false
var _total_earned: int = 0

func _ready() -> void:
	panel.visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	EventBus.shop_manage_requested.connect(_on_shop_requested)
	skip_btn.pressed.connect(_on_skip)
	close_btn.pressed.connect(_close)

func _on_shop_requested() -> void:
	if not ShopManager.can_open_shop():
		var player := get_tree().get_first_node_in_group("player")
		if player:
			EventBus.show_floating_text.emit("天色已晚，明日再开铺", player.position - Vector2(0, 16), Color(1.0, 0.4, 0.4))
		return
	_open()

func _open() -> void:
	TimeManager.paused = true
	get_tree().paused = true
	_customers = ShopManager.generate_customers()
	_current_index = 0
	_total_earned = 0
	_showing_result = false
	panel.visible = true
	close_btn.visible = false
	_show_current_customer()

func _close() -> void:
	panel.visible = false
	get_tree().paused = false
	TimeManager.paused = false
	ShopManager.advance_shop_time()
	if _total_earned > 0:
		var player := get_tree().get_first_node_in_group("player")
		if player:
			EventBus.show_floating_text.emit("营业结束 +%d灵石" % _total_earned, player.position - Vector2(0, 16), Color(0.5, 1.0, 0.5))

func _show_current_customer() -> void:
	_showing_result = false
	result_label.visible = false
	_update_top_bar()
	if _current_index >= _customers.size():
		_show_session_end()
		return
	var c: Dictionary = _customers[_current_index]
	var type_text: String = "[color=#ffdd66]富[/color] " if c["type"] == ShopManager.CUSTOMER_TYPE_RICH else ""
	customer_label.text = "%s[b]%s[/b]（第%d/%d位客人）\n\n「%s」" % [
		type_text, c["name"], _current_index + 1, _customers.size(), c["symptom_desc"]
	]
	skip_btn.visible = true
	skip_btn.text = "没有合适的"
	close_btn.visible = false
	_refresh_elixir_list()

func _refresh_elixir_list() -> void:
	for child in elixir_list.get_children():
		child.queue_free()

	var has_elixirs := false
	for item_id in Inventory.get_all_items():
		if not item_id.begins_with("elixir:"):
			continue
		has_elixirs = true
		var parts: PackedStringArray = item_id.split(":")
		var recipe_id: String = parts[1]
		var quality := int(parts[2])
		var count: int = Inventory.get_count(item_id)
		var recipe := AlchemyManager.get_recipe(recipe_id)
		var display := "%s(%s) x%d" % [recipe.get("name", ""), ItemDB.get_quality_name(quality), count]

		var row := HBoxContainer.new()
		var name_label := Label.new()
		name_label.text = display
		name_label.add_theme_font_size_override("font_size", UIConfig.font_normal)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_label)
		var btn := Button.new()
		btn.text = "推荐"
		btn.add_theme_font_size_override("font_size", UIConfig.font_small)
		var iid: String = item_id
		btn.pressed.connect(func(): _recommend(iid))
		row.add_child(btn)
		elixir_list.add_child(row)

	if not has_elixirs:
		var empty := Label.new()
		empty.text = "（没有丹药可推荐）"
		empty.add_theme_font_size_override("font_size", UIConfig.font_normal)
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		elixir_list.add_child(empty)

func _recommend(item_id: String) -> void:
	if _showing_result:
		return
	var parts: PackedStringArray = item_id.split(":")
	var recipe_id: String = parts[1]
	var quality := int(parts[2])
	var customer: Dictionary = _customers[_current_index]
	var result := ShopManager.judge_match(customer, recipe_id, quality)

	if result["tier"] == "mismatch":
		_show_result("[color=#ff6666]%s摇了摇头：「这不是我要的……」[/color]\n口碑 %d" % [customer["name"], result["rep_change"]], result)
	else:
		Inventory.remove_item(item_id)
		var tier_text: String = "完美对症" if result["tier"] == "perfect" else "勉强对症"
		var color: String = "#66ff77" if result["tier"] == "perfect" else "#ffdd66"
		_show_result("[color=%s]%s! %s满意地付了钱[/color]\n+%d灵石  口碑 +%d" % [
			color, tier_text, customer["name"], result["price"], result["rep_change"]
		], result)
		_total_earned += result["price"]

	ShopManager.apply_result(result)

func _on_skip() -> void:
	if _showing_result:
		_current_index += 1
		_show_current_customer()
		return
	_current_index += 1
	_show_current_customer()

func _show_result(text: String, _result: Dictionary) -> void:
	_showing_result = true
	result_label.text = text
	result_label.visible = true
	skip_btn.text = "下一位"
	skip_btn.visible = true
	# Hide recommend buttons
	for child in elixir_list.get_children():
		child.queue_free()
	_update_top_bar()

func _show_session_end() -> void:
	customer_label.text = "[center][b]今日营业结束[/b][/center]\n\n共接待 %d 位客人\n收入 [color=#66ff77]%d 灵石[/color]\n当前口碑: %d" % [
		_customers.size(), _total_earned, ShopManager.reputation
	]
	for child in elixir_list.get_children():
		child.queue_free()
	skip_btn.visible = false
	close_btn.visible = true
	close_btn.text = "关门"

func _update_top_bar() -> void:
	gold_label.text = "灵石: %d" % Inventory.gold
	rep_label.text = "口碑: %d" % ShopManager.reputation

func _unhandled_input(event: InputEvent) -> void:
	if not panel.visible:
		return
	if event.is_action_pressed("pause"):
		if _current_index >= _customers.size():
			_close()
		get_viewport().set_input_as_handled()
```

- [ ] **Step 2: Create shop.tscn scene**

Create `scenes/ui/shop.tscn`. This follows the same CanvasLayer + PanelContainer pattern as other UIs:

```
[gd_scene load_steps=2 format=3]

[ext_resource type="Script" path="res://scripts/ui/shop_ui.gd" id="1"]

[node name="ShopUI" type="CanvasLayer"]
layer = 20
process_mode = 3
script = ExtResource("1")

[node name="Panel" type="PanelContainer" parent="."]
anchors_preset = 8
anchor_left = 0.5
anchor_top = 0.5
anchor_right = 0.5
anchor_bottom = 0.5
offset_left = -220.0
offset_top = -150.0
offset_right = 220.0
offset_bottom = 150.0
grow_horizontal = 2
grow_vertical = 2

[node name="MarginContainer" type="MarginContainer" parent="Panel"]
layout_mode = 2
theme_override_constants/margin_left = 12
theme_override_constants/margin_top = 8
theme_override_constants/margin_right = 12
theme_override_constants/margin_bottom = 8

[node name="VBoxContainer" type="VBoxContainer" parent="Panel/MarginContainer"]
layout_mode = 2

[node name="TopBar" type="HBoxContainer" parent="Panel/MarginContainer/VBoxContainer"]
layout_mode = 2

[node name="GoldLabel" type="Label" parent="Panel/MarginContainer/VBoxContainer/TopBar"]
layout_mode = 2
size_flags_horizontal = 3
text = "灵石: 0"

[node name="RepLabel" type="Label" parent="Panel/MarginContainer/VBoxContainer/TopBar"]
layout_mode = 2
text = "口碑: 20"

[node name="CustomerLabel" type="RichTextLabel" parent="Panel/MarginContainer/VBoxContainer"]
layout_mode = 2
custom_minimum_size = Vector2(0, 60)
bbcode_enabled = true
fit_content = true
text = ""

[node name="ResultLabel" type="RichTextLabel" parent="Panel/MarginContainer/VBoxContainer"]
layout_mode = 2
custom_minimum_size = Vector2(0, 30)
bbcode_enabled = true
fit_content = true
visible = false
text = ""

[node name="ScrollContainer" type="ScrollContainer" parent="Panel/MarginContainer/VBoxContainer"]
layout_mode = 2
size_flags_vertical = 3
custom_minimum_size = Vector2(0, 100)

[node name="ElixirList" type="VBoxContainer" parent="Panel/MarginContainer/VBoxContainer/ScrollContainer"]
layout_mode = 2
size_flags_horizontal = 3

[node name="BottomBar" type="HBoxContainer" parent="Panel/MarginContainer/VBoxContainer"]
layout_mode = 2
alignment = 1

[node name="SkipBtn" type="Button" parent="Panel/MarginContainer/VBoxContainer/BottomBar"]
layout_mode = 2
text = "没有合适的"

[node name="CloseBtn" type="Button" parent="Panel/MarginContainer/VBoxContainer/BottomBar"]
layout_mode = 2
visible = false
text = "关门"
```

- [ ] **Step 3: Commit Shop UI**

```bash
git add scripts/ui/shop_ui.gd scenes/ui/shop.tscn
git commit -m "feat: add shop management UI with customer interaction flow"
```

---

### Task 4: Integration — Player, Save, Day Summary

**Files:**
- Modify: `scripts/player/player.gd:121-122`
- Modify: `scripts/systems/save_manager.gd:6-18`
- Modify: `scripts/systems/game_manager.gd:13-23`
- Modify: `scripts/ui/day_summary.gd:24-30,96-101`

- [ ] **Step 1: Change player yapu zone interaction**

In `scripts/player/player.gd`, change line 121-122 from:

```gdscript
			"药铺":
				EventBus.herb_shop_requested.emit()
```

to:

```gdscript
			"药铺":
				EventBus.shop_manage_requested.emit()
```

- [ ] **Step 2: Add shop data to SaveManager**

In `scripts/systems/save_manager.gd`, add `"shop": ShopManager.get_save_data(),` to the save data dictionary in `save_game()`, after the `"random_events"` line (line 17):

```gdscript
		"random_events": RandomEventManager.get_save_data(),
		"shop": ShopManager.get_save_data(),
```

- [ ] **Step 3: Add shop data loading to GameManager**

In `scripts/systems/game_manager.gd`, add after the `RandomEventManager.load_save_data` line (line 23):

```gdscript
		ShopManager.load_save_data(data.get("shop", {}))
```

- [ ] **Step 4: Add demand preview to day_summary.gd**

In `scripts/ui/day_summary.gd`, in the `_show_summary()` function, after the random event preview block (after line 101), add shop demand preview:

```gdscript
	# Shop demand preview for tomorrow
	ShopManager.roll_today_demands()
	var demand_descs := ShopManager.get_demand_descriptions()
	if not demand_descs.is_empty():
		text += "[color=#ffcc66]明日药铺行情：%s[/color]\n" % "、".join(demand_descs)
```

- [ ] **Step 5: Initialize demands on new day in day_summary**

In `scripts/ui/day_summary.gd`, in `_on_new_day()` (around line 24), the ShopManager already rolls demands via its own `day_changed` connection. No additional code needed here — the ShopManager handles this in `_on_day_changed`.

However, we need to ensure demands are rolled on the first day too. In ShopManager's `_ready()`, add after `_load_data()`:

In `scripts/systems/shop_manager.gd`, update `_ready()`:

```gdscript
func _ready() -> void:
	_load_data()
	TimeManager.day_changed.connect(_on_day_changed)
	if today_demands.is_empty():
		roll_today_demands()
```

- [ ] **Step 6: Commit integration changes**

```bash
git add scripts/player/player.gd scripts/systems/save_manager.gd scripts/systems/game_manager.gd scripts/ui/day_summary.gd scripts/systems/shop_manager.gd
git commit -m "feat: integrate shop system with player, save, and day summary"
```

---

### Task 5: Scene Registration and Cleanup

**Files:**
- Modify: `scenes/maps/homestead.tscn` (add shop UI instance)
- Modify: `project.godot` (autoload already added in Task 2)

- [ ] **Step 1: Add shop UI to homestead scene**

The shop UI needs to be instanced in the homestead scene, same as other UIs. Check the homestead scene to find where other UIs are instanced, then add:

```
[ext_resource type="PackedScene" path="res://scenes/ui/shop.tscn" id="shop_ui"]
```

And add a node:
```
[node name="ShopUI" parent="." instance=ExtResource("shop_ui")]
```

Note: The exact ext_resource ID number must be one higher than the current max in the file. Read the homestead.tscn file to determine the correct ID.

- [ ] **Step 2: Verify the yapu zone exists in homestead**

The homestead scene should already have a "药铺" zone. Verify it exists by reading `scenes/maps/homestead.tscn`. If it doesn't exist, the zone needs to be added (but per memory it should already be there since `herb_shop_requested` was being emitted from it).

- [ ] **Step 3: Run the game to verify**

Open the Godot editor (or reload project). Navigate to homestead, walk to the 药铺 zone, interact. Expected:
- If before 19:00: shop UI opens with customers
- If after 19:00: floating text "天色已晚，明日再开铺"

- [ ] **Step 4: Commit scene changes**

```bash
git add scenes/maps/homestead.tscn
git commit -m "feat: add shop UI instance to homestead scene"
```

---

### Task 6: Day Summary Demand Preview Refinement

**Files:**
- Modify: `scripts/ui/day_summary.gd`
- Modify: `scripts/systems/shop_manager.gd`

The day summary currently shows random event preview via `RandomEventManager.roll_next_event()`. The shop demand preview was added in Task 4, but there's a timing issue: `roll_today_demands()` is called in `_show_summary()` to preview tomorrow's demands, but it will get overwritten when `day_changed` fires the next morning.

- [ ] **Step 1: Add separate preview demands to ShopManager**

In `scripts/systems/shop_manager.gd`, add a preview mechanism similar to RandomEventManager's pending_event pattern:

```gdscript
var preview_demands: Array = []

func roll_preview_demands() -> void:
	preview_demands.clear()
	var count := randi_range(1, 2)
	var pool: Array = _events_data.duplicate()
	pool.shuffle()
	for i in range(mini(count, pool.size())):
		preview_demands.append(pool[i]["id"])

func get_preview_descriptions() -> Array:
	var descs: Array = []
	for event_id in preview_demands:
		for event in _events_data:
			if event["id"] == event_id:
				descs.append(event["description"])
	return descs

func activate_preview_demands() -> void:
	today_demands = preview_demands.duplicate()
	preview_demands.clear()
```

- [ ] **Step 2: Update day_summary to use preview pattern**

In `scripts/ui/day_summary.gd`, replace the shop demand preview code added in Task 4 with:

```gdscript
	# Shop demand preview for tomorrow
	ShopManager.roll_preview_demands()
	var demand_descs := ShopManager.get_preview_descriptions()
	if not demand_descs.is_empty():
		text += "[color=#ffcc66]明日药铺行情：%s[/color]\n" % "、".join(demand_descs)
```

- [ ] **Step 3: Activate preview on new day**

In `scripts/ui/day_summary.gd`, in `_on_new_day()`, after `RandomEventManager.activate_pending()`:

```gdscript
	ShopManager.activate_preview_demands()
```

- [ ] **Step 4: Remove duplicate roll from ShopManager._on_day_changed**

In `scripts/systems/shop_manager.gd`, update `_on_day_changed` to only handle reputation decay (demands are now activated from day_summary):

```gdscript
func _on_day_changed(_day: int) -> void:
	reputation = maxi(reputation - 1, 0)
```

Remove the `roll_today_demands()` call from `_on_day_changed`. Keep the `_ready()` initialization for the first day.

- [ ] **Step 5: Save/load preview demands**

In `scripts/systems/shop_manager.gd`, update save/load to include preview:

```gdscript
func get_save_data() -> Dictionary:
	return {
		"reputation": reputation,
		"today_demands": today_demands.duplicate(),
		"preview_demands": preview_demands.duplicate(),
	}

func load_save_data(data: Dictionary) -> void:
	reputation = data.get("reputation", 20)
	today_demands = data.get("today_demands", [])
	preview_demands = data.get("preview_demands", [])
```

- [ ] **Step 6: Commit demand preview refinement**

```bash
git add scripts/systems/shop_manager.gd scripts/ui/day_summary.gd
git commit -m "feat: add preview/activate pattern for shop demand events"
```

---

### Task 7: Final Polish and Edge Cases

**Files:**
- Modify: `scripts/ui/shop_ui.gd`
- Modify: `scripts/systems/shop_manager.gd`

- [ ] **Step 1: Handle mismatch — don't consume elixir**

Verify in `shop_ui.gd` `_recommend()`: on mismatch, the elixir is NOT removed from inventory (customer refuses). Current code already handles this — `Inventory.remove_item` is only called in the non-mismatch branch. Confirm this is correct.

- [ ] **Step 2: Handle edge case — all customers served with no elixirs left**

In `shop_ui.gd`, `_refresh_elixir_list()` already handles empty inventory with a "没有丹药可推荐" message. The player can still skip. No additional code needed.

- [ ] **Step 3: Add shop earnings tracking to day_summary**

In `scripts/ui/day_summary.gd`, add a counter for shop earnings. Add a variable:

```gdscript
var _shop_earned: int = 0
```

In `_on_new_day()`, reset it:
```gdscript
	_shop_earned = 0
```

Connect to gold changes from shop by tracking in shop_ui. Instead, a simpler approach: in `_show_summary()`, add a line if reputation > 0 or shop was used today. Actually, the gold_diff already captures shop earnings. The existing gold change display is sufficient.

No additional code needed — skip this step.

- [ ] **Step 4: Commit final version**

```bash
git add scripts/ui/shop_ui.gd scripts/systems/shop_manager.gd
git commit -m "feat: complete shop management system implementation"
```
