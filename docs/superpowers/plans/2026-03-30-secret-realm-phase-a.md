# Secret Realm Phase A Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add the first secret realm "灵泉山" with 3 floors, random events (battle/gather/spring), and risk/reward retreat mechanics.

**Architecture:** SecretRealmManager autoload manages realm state (floor, loot, events). A single `secret_realm.tscn` scene handles all floors by clearing and regenerating content on floor transitions (no scene changes between floors). RealmUI shows floor-complete panel with continue/retreat buttons. BattleManager routes rewards to realm loot when inside a realm. Entry from wilderness via interaction zone.

**Tech Stack:** Godot 4.6 + GDScript, JSON data files

---

### Task 1: Create realm data file

**Files:**
- Create: `data/realms.json`

- [ ] **Step 1: Create the realm data file**

```json
{
  "lingquan": {
    "name": "灵泉山",
    "floors": 3,
    "floor_config": [
      {
        "beast_pool": ["lingtu"],
        "gather_pool": ["qingzhi", "chiyan"],
        "gather_quality_min": 1,
        "gather_quality_max": 2
      },
      {
        "beast_pool": ["lingtu", "huoque"],
        "gather_pool": ["chiyan", "houtu", "zi_lingzhi"],
        "gather_quality_min": 2,
        "gather_quality_max": 3
      },
      {
        "beast_pool": ["huoque", "hangui"],
        "gather_pool": ["zi_lingzhi", "jiuyang", "hanbinglian"],
        "gather_quality_min": 2,
        "gather_quality_max": 3
      }
    ]
  }
}
```

- [ ] **Step 2: Commit**

```bash
git add data/realms.json
git commit -m "feat: add realm configuration data for Spirit Spring Mountain"
```

---

### Task 2: Create SecretRealmManager autoload

**Files:**
- Create: `scripts/systems/secret_realm_manager.gd`
- Modify: `project.godot`

This is the core state machine for realm runs. It manages: which realm/floor, accumulated loot, event generation, and exit flows.

- [ ] **Step 1: Create SecretRealmManager**

Create `scripts/systems/secret_realm_manager.gd`:

```gdscript
extends Node

signal floor_started(floor_num: int, floor_name: String)
signal event_started(event: Dictionary)
signal event_completed
signal floor_completed(floor_num: int, floor_loot: Array)
signal realm_exited(loot: Array, reason: String)

var realms: Dictionary = {}

var realm_active: bool = false
var current_realm: String = ""
var current_floor: int = 0
var max_floors: int = 0
var realm_loot: Array = []
var floor_loot: Array = []

var floor_events: Array = []
var current_event_index: int = -1
var spring_used: bool = false
var battle_occurred: bool = false

func _ready() -> void:
	_load_data()

func _load_data() -> void:
	var file := FileAccess.open("res://data/realms.json", FileAccess.READ)
	realms = JSON.parse_string(file.get_as_text())

func enter_realm(realm_id: String) -> void:
	current_realm = realm_id
	var realm: Dictionary = realms[realm_id]
	max_floors = int(realm["floors"])
	current_floor = 0
	realm_loot = []
	spring_used = false
	battle_occurred = false
	realm_active = true
	advance_floor()

func advance_floor() -> void:
	current_floor += 1
	floor_loot = []
	floor_events = generate_events(current_floor - 1)
	current_event_index = -1
	var realm: Dictionary = realms[current_realm]
	var floor_name := "%s 第%d层" % [realm["name"], current_floor]
	floor_started.emit(current_floor, floor_name)

func generate_events(floor_index: int) -> Array:
	var events: Array = []
	var pool: Array = []
	# Build weighted pool
	pool.append({"type": "battle", "weight": 40})
	pool.append({"type": "gather", "weight": 35})
	if not spring_used:
		pool.append({"type": "spring", "weight": 25})

	# Draw 2 events
	for i in range(2):
		var picked := _weighted_pick(pool)
		events.append({"type": picked})
		# Remove spring from pool after picking once
		if picked == "spring":
			spring_used = true
			pool = pool.filter(func(e: Dictionary): return e["type"] != "spring")

	# Constraint: force battle on floor 3 if none occurred yet
	if current_floor >= max_floors and not battle_occurred:
		var has_battle := false
		for e in events:
			if e["type"] == "battle":
				has_battle = true
				break
		if not has_battle:
			events[0] = {"type": "battle"}

	# Mark if battle exists
	for e in events:
		if e["type"] == "battle":
			battle_occurred = true
			break

	# Attach floor-specific data to each event
	var realm: Dictionary = realms[current_realm]
	var floor_cfg: Dictionary = realm["floor_config"][floor_index]
	for e in events:
		e["floor_config"] = floor_cfg

	return events

func _weighted_pick(pool: Array) -> String:
	var total_weight: int = 0
	for entry in pool:
		total_weight += int(entry["weight"])
	var roll := randi() % total_weight
	var cumulative: int = 0
	for entry in pool:
		cumulative += int(entry["weight"])
		if roll < cumulative:
			return entry["type"]
	return pool[0]["type"]

func start_next_event() -> void:
	current_event_index += 1
	if current_event_index >= floor_events.size():
		# All events done for this floor
		floor_completed.emit(current_floor, floor_loot)
		return
	var event: Dictionary = floor_events[current_event_index]
	event_started.emit(event)

func on_event_complete() -> void:
	start_next_event()

func add_loot(item_id: String, count: int = 1) -> void:
	# Check if item already in floor_loot
	for entry in floor_loot:
		if entry["item"] == item_id:
			entry["count"] += count
			_add_to_realm_loot(item_id, count)
			return
	floor_loot.append({"item": item_id, "count": count})
	_add_to_realm_loot(item_id, count)

func _add_to_realm_loot(item_id: String, count: int) -> void:
	for entry in realm_loot:
		if entry["item"] == item_id:
			entry["count"] += count
			return
	realm_loot.append({"item": item_id, "count": count})

func retreat() -> void:
	_grant_loot(realm_loot)
	var loot_copy := realm_loot.duplicate(true)
	_reset()
	realm_exited.emit(loot_copy, "retreat")

func on_defeat() -> void:
	# Remove 50% of realm loot randomly
	var total_items: int = 0
	for entry in realm_loot:
		total_items += int(entry["count"])
	var to_remove := int(ceil(total_items * 0.5))
	var indices: Array = []
	for i in range(realm_loot.size()):
		for j in range(int(realm_loot[i]["count"])):
			indices.append(i)
	indices.shuffle()
	for k in range(mini(to_remove, indices.size())):
		var idx: int = indices[k]
		realm_loot[idx]["count"] -= 1
	# Clean up zero-count entries
	realm_loot = realm_loot.filter(func(e: Dictionary): return int(e["count"]) > 0)
	_grant_loot(realm_loot)
	var loot_copy := realm_loot.duplicate(true)
	_reset()
	realm_exited.emit(loot_copy, "defeat")

func _grant_loot(loot: Array) -> void:
	for entry in loot:
		var item_id: String = entry["item"]
		var count: int = int(entry["count"])
		Inventory.add_item(item_id, count)
		if ItemDB.is_beast_material(item_id):
			AlchemyManager.check_material_unlocks(item_id)

func _reset() -> void:
	realm_active = false
	current_realm = ""
	current_floor = 0
	max_floors = 0
	realm_loot = []
	floor_loot = []
	floor_events = []
	current_event_index = -1
	spring_used = false
	battle_occurred = false

func is_final_floor() -> bool:
	return current_floor >= max_floors
```

- [ ] **Step 2: Register autoload in project.godot**

Add after the BattleManager line in the `[autoload]` section:

```
SecretRealmManager="*res://scripts/systems/secret_realm_manager.gd"
```

- [ ] **Step 3: Commit**

```bash
git add scripts/systems/secret_realm_manager.gd project.godot
git commit -m "feat: add SecretRealmManager autoload for realm state management"
```

---

### Task 3: Create RealmUI (floor-complete panel)

**Files:**
- Create: `scripts/ui/realm_ui.gd`
- Create: `scenes/ui/realm_ui.tscn`

This UI panel appears after all events on a floor complete. Shows loot and offers continue/retreat choices.

- [ ] **Step 1: Create realm_ui.gd**

Create `scripts/ui/realm_ui.gd`:

```gdscript
extends CanvasLayer

@onready var panel: PanelContainer = $Panel
@onready var title_label: Label = $Panel/MarginContainer/VBoxContainer/TitleLabel
@onready var floor_loot_label: RichTextLabel = $Panel/MarginContainer/VBoxContainer/FloorLootLabel
@onready var total_loot_label: RichTextLabel = $Panel/MarginContainer/VBoxContainer/TotalLootLabel
@onready var continue_btn: Button = $Panel/MarginContainer/VBoxContainer/ButtonRow/ContinueBtn
@onready var retreat_btn: Button = $Panel/MarginContainer/VBoxContainer/ButtonRow/RetreatBtn

func _ready() -> void:
	panel.visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	SecretRealmManager.floor_completed.connect(_on_floor_completed)
	continue_btn.pressed.connect(_on_continue)
	retreat_btn.pressed.connect(_on_retreat)

func _on_floor_completed(floor_num: int, floor_loot: Array) -> void:
	get_tree().paused = true
	title_label.text = "%s 第%d层 完成" % [SecretRealmManager.realms[SecretRealmManager.current_realm]["name"], floor_num]

	# Floor loot
	if floor_loot.is_empty():
		floor_loot_label.text = "本层无收获"
	else:
		var text := "[color=#aaffaa]本层获得：[/color]\n"
		for entry in floor_loot:
			text += "  %s x%d\n" % [_item_name(entry["item"]), int(entry["count"])]
		floor_loot_label.text = text

	# Total loot
	if SecretRealmManager.realm_loot.is_empty():
		total_loot_label.text = ""
	else:
		var text := "[color=#aaaaff]累计获得：[/color]\n"
		for entry in SecretRealmManager.realm_loot:
			text += "  %s x%d\n" % [_item_name(entry["item"]), int(entry["count"])]
		total_loot_label.text = text

	# Button visibility
	if SecretRealmManager.is_final_floor():
		continue_btn.visible = false
		retreat_btn.text = "带着战利品离开"
	else:
		continue_btn.visible = true
		continue_btn.text = "继续深入（第%d层）" % (floor_num + 1)
		retreat_btn.text = "带着战利品离开"

	panel.visible = true

func _on_continue() -> void:
	panel.visible = false
	get_tree().paused = false
	SecretRealmManager.advance_floor()

func _on_retreat() -> void:
	panel.visible = false
	get_tree().paused = false
	SecretRealmManager.retreat()
	GameManager.change_scene("res://scenes/maps/wilderness.tscn", "spawn_from_homestead")

func _item_name(item_id: String) -> String:
	return ItemDB.get_item_display_name(item_id)

func _unhandled_input(event: InputEvent) -> void:
	if not panel.visible:
		return
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
```

- [ ] **Step 2: Create realm_ui.tscn**

Create `scenes/ui/realm_ui.tscn`. Follow existing UI pattern (CanvasLayer + PanelContainer):

```
[gd_scene load_steps=2 format=3]

[ext_resource type="Script" path="res://scripts/ui/realm_ui.gd" id="1"]

[node name="RealmUI" type="CanvasLayer"]
layer = 20
process_mode = 3
script = ExtResource("1")

[node name="Panel" type="PanelContainer" parent="."]
anchors_preset = 8
anchor_left = 0.5
anchor_top = 0.5
anchor_right = 0.5
anchor_bottom = 0.5
offset_left = -140.0
offset_top = -100.0
offset_right = 140.0
offset_bottom = 100.0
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
theme_override_constants/separation = 6

[node name="TitleLabel" type="Label" parent="Panel/MarginContainer/VBoxContainer"]
layout_mode = 2
horizontal_alignment = 1
text = "灵泉山 第1层 完成"

[node name="FloorLootLabel" type="RichTextLabel" parent="Panel/MarginContainer/VBoxContainer"]
layout_mode = 2
custom_minimum_size = Vector2(0, 50)
bbcode_enabled = true
fit_content = true
text = "本层获得："

[node name="TotalLootLabel" type="RichTextLabel" parent="Panel/MarginContainer/VBoxContainer"]
layout_mode = 2
custom_minimum_size = Vector2(0, 50)
bbcode_enabled = true
fit_content = true
text = "累计获得："

[node name="ButtonRow" type="HBoxContainer" parent="Panel/MarginContainer/VBoxContainer"]
layout_mode = 2
alignment = 1
theme_override_constants/separation = 12

[node name="ContinueBtn" type="Button" parent="Panel/MarginContainer/VBoxContainer/ButtonRow"]
layout_mode = 2
text = "继续深入"

[node name="RetreatBtn" type="Button" parent="Panel/MarginContainer/VBoxContainer/ButtonRow"]
layout_mode = 2
text = "带着战利品离开"
```

- [ ] **Step 3: Commit**

```bash
git add scripts/ui/realm_ui.gd scenes/ui/realm_ui.tscn
git commit -m "feat: create RealmUI panel for floor-complete choices"
```

---

### Task 4: Create secret realm scene and controller

**Files:**
- Create: `scripts/maps/secret_realm.gd`
- Create: `scenes/maps/secret_realm.tscn`

The main scene for secret realm exploration. Handles floor rendering, event execution, gatherable spawning, battle triggering, and spring healing.

- [ ] **Step 1: Create secret_realm.gd**

Create `scripts/maps/secret_realm.gd`:

```gdscript
extends Node2D

const GATHERABLE_SCENE := preload("res://scenes/maps/gatherable.tscn")
const BEAST_SCENE := preload("res://scenes/maps/beast_entity.tscn")

const GATHER_POSITIONS: Array = [
	Vector2(100, 140), Vector2(180, 100), Vector2(260, 180),
	Vector2(140, 220), Vector2(220, 260), Vector2(300, 140),
]

@onready var floor_label: Label = $FloorLabel
@onready var gather_points: Node2D = $GatherPoints

var _pending_gather_count: int = 0

func _ready() -> void:
	GameManager.place_player_at_spawn()
	SecretRealmManager.floor_started.connect(_on_floor_started)
	SecretRealmManager.event_started.connect(_on_event_started)
	SecretRealmManager.realm_exited.connect(_on_realm_exited)
	EventBus.battle_ended.connect(_on_battle_ended)
	# Start the realm if not already active (first entry)
	if not SecretRealmManager.realm_active:
		SecretRealmManager.enter_realm("lingquan")
		TimeManager.hour = mini(TimeManager.hour + 3, TimeManager.DAY_END_HOUR - 1)
		TimeManager.time_changed.emit(TimeManager.hour, TimeManager.minute)
		TimeManager.phase_changed.emit(TimeManager.get_phase())

func _on_floor_started(floor_num: int, floor_name: String) -> void:
	floor_label.text = floor_name
	_clear_dynamic_content()
	_reset_player_position()
	# Brief delay then start first event
	var timer := get_tree().create_timer(0.5)
	timer.timeout.connect(func(): SecretRealmManager.start_next_event())

func _on_event_started(event: Dictionary) -> void:
	var event_type: String = event["type"]
	var floor_cfg: Dictionary = event["floor_config"]
	match event_type:
		"battle":
			_spawn_realm_beast(floor_cfg)
		"gather":
			_spawn_realm_gatherables(floor_cfg)
		"spring":
			_do_spring_heal()

func _spawn_realm_beast(floor_cfg: Dictionary) -> void:
	var beast_pool: Array = floor_cfg["beast_pool"]
	var beast_id: String = beast_pool[randi() % beast_pool.size()]
	var beast := BEAST_SCENE.instantiate()
	gather_points.add_child(beast)
	beast.setup(beast_id, Vector2(200, 140))

func _on_battle_ended(victory: bool) -> void:
	if not SecretRealmManager.realm_active:
		return
	if victory:
		# Remove beaten beast from scene
		for child in get_tree().get_nodes_in_group("beast"):
			child.queue_free()
		# Loot is handled via BattleManager integration (Task 5)
		SecretRealmManager.on_event_complete()
	else:
		# Defeat — SecretRealmManager handles penalty, scene exit happens via realm_exited signal

func _spawn_realm_gatherables(floor_cfg: Dictionary) -> void:
	var gather_pool: Array = floor_cfg["gather_pool"]
	var quality_min: int = int(floor_cfg["gather_quality_min"])
	var quality_max: int = int(floor_cfg["gather_quality_max"])
	var count := randi_range(2, 3)
	_pending_gather_count = count
	var positions := GATHER_POSITIONS.duplicate()
	positions.shuffle()
	for i in range(count):
		var herb_id: String = gather_pool[randi() % gather_pool.size()]
		var quality := randi_range(quality_min, quality_max)
		var quality_names := ["common", "good", "superior", "supreme"]
		var gatherable := GATHERABLE_SCENE.instantiate()
		gather_points.add_child(gatherable)
		gatherable.setup(herb_id, quality_names[quality], positions[i])

func _check_gather_complete() -> void:
	# Count remaining gatherables
	var remaining := get_tree().get_nodes_in_group("gatherable").size()
	if remaining <= 0:
		SecretRealmManager.on_event_complete()

func _do_spring_heal() -> void:
	var heal_amount := int(BattleManager.player_max_hp * 0.5)
	BattleManager.player_hp = mini(BattleManager.player_hp + heal_amount, BattleManager.player_max_hp)
	var player := get_tree().get_first_node_in_group("player")
	if player:
		EventBus.show_floating_text.emit("灵泉恢复！生命 +%d" % heal_amount, player.position - Vector2(0, 16), Color(0.4, 0.9, 1.0))
	# Auto-complete after brief delay
	var timer := get_tree().create_timer(1.0)
	timer.timeout.connect(func(): SecretRealmManager.on_event_complete())

func _clear_dynamic_content() -> void:
	for child in gather_points.get_children():
		child.queue_free()
	for child in get_tree().get_nodes_in_group("gatherable"):
		child.queue_free()
	for child in get_tree().get_nodes_in_group("beast"):
		child.queue_free()

func _reset_player_position() -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player:
		player.position = Vector2(200, 200)

func _on_realm_exited(_loot: Array, _reason: String) -> void:
	GameManager.change_scene("res://scenes/maps/wilderness.tscn", "spawn_from_homestead")
```

- [ ] **Step 2: Create secret_realm.tscn**

Create `scenes/maps/secret_realm.tscn`:

```
[gd_scene load_steps=5 format=3]

[ext_resource type="Script" path="res://scripts/maps/secret_realm.gd" id="1"]
[ext_resource type="PackedScene" path="res://scenes/player/player.tscn" id="2"]
[ext_resource type="Script" path="res://scripts/maps/day_night.gd" id="3"]
[ext_resource type="Script" path="res://scripts/ui/realm_ui.gd" id="4"]

[node name="SecretRealm" type="Node2D"]
script = ExtResource("1")

[node name="Background" type="ColorRect" parent="."]
offset_right = 400.0
offset_bottom = 320.0
color = Color(0.08, 0.15, 0.2, 1)

[node name="FloorLabel" type="Label" parent="."]
offset_left = 120.0
offset_top = 8.0
offset_right = 280.0
offset_bottom = 24.0
horizontal_alignment = 1
text = "灵泉山 第1层"

[node name="GatherPoints" type="Node2D" parent="."]

[node name="Spawns" type="Node2D" parent="."]

[node name="default_spawn" type="Marker2D" parent="Spawns"]
position = Vector2(200, 200)

[node name="Player" parent="." instance=ExtResource("2")]
position = Vector2(200, 200)

[node name="Camera2D" type="Camera2D" parent="Player"]
position_smoothing_enabled = true
position_smoothing_speed = 8.0
limit_left = 0
limit_top = 0
limit_right = 400
limit_bottom = 320

[node name="DayNight" type="CanvasModulate" parent="."]
script = ExtResource("3")

[node name="RealmUI" type="CanvasLayer" parent="."]
layer = 20
process_mode = 3
script = ExtResource("4")

[node name="Panel" type="PanelContainer" parent="RealmUI"]
anchors_preset = 8
anchor_left = 0.5
anchor_top = 0.5
anchor_right = 0.5
anchor_bottom = 0.5
offset_left = -140.0
offset_top = -100.0
offset_right = 140.0
offset_bottom = 100.0
grow_horizontal = 2
grow_vertical = 2

[node name="MarginContainer" type="MarginContainer" parent="RealmUI/Panel"]
layout_mode = 2
theme_override_constants/margin_left = 12
theme_override_constants/margin_top = 8
theme_override_constants/margin_right = 12
theme_override_constants/margin_bottom = 8

[node name="VBoxContainer" type="VBoxContainer" parent="RealmUI/Panel/MarginContainer"]
layout_mode = 2
theme_override_constants/separation = 6

[node name="TitleLabel" type="Label" parent="RealmUI/Panel/MarginContainer/VBoxContainer"]
layout_mode = 2
horizontal_alignment = 1
text = "灵泉山 第1层 完成"

[node name="FloorLootLabel" type="RichTextLabel" parent="RealmUI/Panel/MarginContainer/VBoxContainer"]
layout_mode = 2
custom_minimum_size = Vector2(0, 50)
bbcode_enabled = true
fit_content = true

[node name="TotalLootLabel" type="RichTextLabel" parent="RealmUI/Panel/MarginContainer/VBoxContainer"]
layout_mode = 2
custom_minimum_size = Vector2(0, 50)
bbcode_enabled = true
fit_content = true

[node name="ButtonRow" type="HBoxContainer" parent="RealmUI/Panel/MarginContainer/VBoxContainer"]
layout_mode = 2
alignment = 1
theme_override_constants/separation = 12

[node name="ContinueBtn" type="Button" parent="RealmUI/Panel/MarginContainer/VBoxContainer/ButtonRow"]
layout_mode = 2
text = "继续深入"

[node name="RetreatBtn" type="Button" parent="RealmUI/Panel/MarginContainer/VBoxContainer/ButtonRow"]
layout_mode = 2
text = "带着战利品离开"
```

Note: RealmUI is embedded directly in the scene rather than a separate .tscn instance, following the same pattern as BattleUI in wilderness.tscn. The script references `$Panel/MarginContainer/VBoxContainer/...` nodes.

- [ ] **Step 3: Commit**

```bash
git add scripts/maps/secret_realm.gd scenes/maps/secret_realm.tscn
git commit -m "feat: create secret realm scene with floor management and event system"
```

---

### Task 5: Integrate BattleManager with realm loot system

**Files:**
- Modify: `scripts/systems/battle_manager.gd`

When a battle occurs inside a secret realm, rewards should go to `SecretRealmManager.realm_loot` instead of directly to `Inventory`. Gold and exp are still granted immediately (they're not physical items that can be "lost").

- [ ] **Step 1: Modify _grant_rewards() to check realm context**

Replace `_grant_rewards()` in `scripts/systems/battle_manager.gd` (currently at line 202):

```gdscript
func _grant_rewards(rewards: Dictionary) -> void:
	Inventory.add_gold(int(rewards["stones"]))
	CultivationManager.add_exp(int(rewards["exp"]))
	for drop in rewards["items"]:
		var item_id: String = drop["item"]
		var count: int = drop["count"]
		if SecretRealmManager.realm_active:
			SecretRealmManager.add_loot(item_id, count)
		else:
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

- [ ] **Step 2: Modify defeat handling for realm context**

In `enemy_act()`, after `state = State.DEFEAT` (the block starting at line 170), the defeat flow emits `battle_over(false, {})` and `EventBus.battle_ended.emit(false)`. We need to also trigger realm defeat. But this is better handled in the battle UI's `_on_result_close()` — see Task 6.

No change needed in battle_manager.gd for defeat. The existing `apply_defeat_penalty()` is called by battle_ui.gd only when `state == DEFEAT`. We'll add realm-specific handling in battle_ui.gd instead.

- [ ] **Step 3: Commit**

```bash
git add scripts/systems/battle_manager.gd
git commit -m "feat: route battle rewards to realm loot when inside secret realm"
```

---

### Task 6: Update BattleUI for realm defeat handling

**Files:**
- Modify: `scripts/ui/battle_ui.gd`

When player is defeated inside a realm, call `SecretRealmManager.on_defeat()` instead of `BattleManager.apply_defeat_penalty()`. The realm manager handles loot penalty and scene exit.

- [ ] **Step 1: Modify _on_result_close() for realm context**

In `scripts/ui/battle_ui.gd`, replace `_on_result_close()` (currently at line 84):

```gdscript
func _on_result_close() -> void:
	if BattleManager.state == BattleManager.State.DEFEAT:
		if SecretRealmManager.realm_active:
			SecretRealmManager.on_defeat()
		else:
			BattleManager.apply_defeat_penalty()
	BattleManager.state = BattleManager.State.IDLE
	panel.visible = false
	get_tree().paused = false
	TimeManager.paused = false
```

- [ ] **Step 2: Update defeat message for realm context**

In `_on_battle_over()` (line 65), update the defeat text to be context-appropriate:

```gdscript
func _on_battle_over(victory: bool, rewards: Dictionary) -> void:
	action_box.visible = false
	elixir_list.visible = false
	result_box.visible = true
	if victory:
		var text := "[color=#66ff77]战斗胜利！[/color]\n"
		text += "+%d灵石  +%d修为\n" % [int(rewards.get("stones", 0)), int(rewards.get("exp", 0))]
		for drop in rewards.get("items", []):
			text += "获得 %s x%d\n" % [_item_display_name(str(drop["item"])), int(drop["count"])]
		result_label.text = text
		result_btn.text = "继续"
	else:
		if BattleManager.state == BattleManager.State.DEFEAT:
			if SecretRealmManager.realm_active:
				result_label.text = "[color=#ff6666]战败！失去部分秘境收获…[/color]"
			else:
				result_label.text = "[color=#ff6666]战败！失去部分采集物…[/color]"
			result_btn.text = "返回"
		else:
			result_label.text = "成功逃离战斗"
			result_btn.text = "继续"
```

- [ ] **Step 3: Commit**

```bash
git add scripts/ui/battle_ui.gd
git commit -m "feat: handle realm defeat in battle UI with SecretRealmManager integration"
```

---

### Task 7: Add realm gathering integration

**Files:**
- Modify: `scripts/maps/gatherable.gd`
- Modify: `scripts/maps/secret_realm.gd`

When gathering inside a realm, items should go to `SecretRealmManager.add_loot()` instead of `WildernessManager.collect()`. The gatherable needs a realm-aware mode.

- [ ] **Step 1: Add realm mode to gatherable.gd**

In `scripts/maps/gatherable.gd`, add a `realm_mode` flag and modify `interact()`:

Replace the entire file:

```gdscript
extends Area2D

var herb_id: String = ""
var quality: String = ""
var world_pos: Vector2 = Vector2.ZERO
var realm_mode: bool = false

func _ready() -> void:
	add_to_group("gatherable")
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_animate()

func setup(p_herb_id: String, p_quality: String, pos: Vector2) -> void:
	herb_id = p_herb_id
	quality = p_quality
	world_pos = pos
	position = pos
	var herb := ItemDB.get_herb(herb_id)
	var is_rare: bool = herb.get("wild_only", false)
	if is_rare:
		$Sprite2D.modulate = Color(0.8, 0.6, 1.0)
	else:
		$Sprite2D.modulate = Color(0.6, 0.9, 0.5)

func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		var herb := ItemDB.get_herb(herb_id)
		var herb_name: String = herb.get("name", herb_id)
		var is_rare: bool = herb.get("wild_only", false)
		var suffix := " (稀有)" if is_rare else ""
		EventBus.zone_entered.emit("采集:" + herb_name + suffix)

func _on_body_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		var herb := ItemDB.get_herb(herb_id)
		var herb_name: String = herb.get("name", herb_id)
		var is_rare: bool = herb.get("wild_only", false)
		var suffix := " (稀有)" if is_rare else ""
		EventBus.zone_exited.emit("采集:" + herb_name + suffix)

func interact() -> void:
	if realm_mode:
		_interact_realm()
	else:
		_interact_wilderness()

func _interact_wilderness() -> void:
	var item := WildernessManager.collect(world_pos)
	if item.is_empty():
		return
	var herb := ItemDB.get_herb(item["herb_id"])
	var herb_name: String = herb.get("name", herb_id)
	var quality_idx := WildernessManager._quality_name_to_index(item["quality"])
	var quality_name := ItemDB.get_quality_name(quality_idx)
	var is_rare: bool = herb.get("wild_only", false)
	var color := Color(0.7, 0.5, 1.0) if is_rare else Color(0.5, 0.9, 0.4)
	EventBus.show_floating_text.emit("采集 %s(%s)" % [herb_name, quality_name], position - Vector2(0, 8), color)
	EventBus.zone_exited.emit("采集:" + herb_name)
	queue_free()

func _interact_realm() -> void:
	var quality_names := ["common", "good", "superior", "supreme"]
	var quality_idx: int = quality_names.find(quality)
	if quality_idx < 0:
		quality_idx = 0
	var item_key := herb_id + ":" + str(quality_idx)
	SecretRealmManager.add_loot(item_key, 1)
	var herb := ItemDB.get_herb(herb_id)
	var herb_name: String = herb.get("name", herb_id)
	var quality_name := ItemDB.get_quality_name(quality_idx)
	var is_rare: bool = herb.get("wild_only", false)
	var color := Color(0.7, 0.5, 1.0) if is_rare else Color(0.5, 0.9, 0.4)
	EventBus.show_floating_text.emit("采集 %s(%s)" % [herb_name, quality_name], position - Vector2(0, 8), color)
	EventBus.zone_exited.emit("采集:" + herb_name)
	queue_free()

func _animate() -> void:
	var tween := create_tween().set_loops()
	tween.tween_property($Sprite2D, "position:y", -2.0, 0.8).set_trans(Tween.TRANS_SINE)
	tween.tween_property($Sprite2D, "position:y", 0.0, 0.8).set_trans(Tween.TRANS_SINE)
```

- [ ] **Step 2: Set realm_mode in secret_realm.gd**

In `scripts/maps/secret_realm.gd`, update `_spawn_realm_gatherables()` to set `realm_mode = true` on each gatherable after instantiation. Add the line after `gatherable.setup(...)`:

```gdscript
func _spawn_realm_gatherables(floor_cfg: Dictionary) -> void:
	var gather_pool: Array = floor_cfg["gather_pool"]
	var quality_min: int = int(floor_cfg["gather_quality_min"])
	var quality_max: int = int(floor_cfg["gather_quality_max"])
	var count := randi_range(2, 3)
	_pending_gather_count = count
	var positions := GATHER_POSITIONS.duplicate()
	positions.shuffle()
	for i in range(count):
		var herb_id: String = gather_pool[randi() % gather_pool.size()]
		var quality := randi_range(quality_min, quality_max)
		var quality_names := ["common", "good", "superior", "supreme"]
		var gatherable := GATHERABLE_SCENE.instantiate()
		gather_points.add_child(gatherable)
		gatherable.setup(herb_id, quality_names[quality], positions[i])
		gatherable.realm_mode = true
```

Also add a mechanism to detect when all gatherables on a floor are collected. Add to `_ready()`:

```gdscript
	get_tree().node_removed.connect(_on_node_removed)
```

And add the callback:

```gdscript
func _on_node_removed(node: Node) -> void:
	if not SecretRealmManager.realm_active:
		return
	if node.is_in_group("gatherable"):
		# Use call_deferred to let the node fully exit
		call_deferred("_check_gather_complete")
```

- [ ] **Step 3: Commit**

```bash
git add scripts/maps/gatherable.gd scripts/maps/secret_realm.gd
git commit -m "feat: add realm-mode gathering with loot routing to SecretRealmManager"
```

---

### Task 8: Add realm entrance to wilderness

**Files:**
- Modify: `scenes/maps/wilderness.tscn`
- Modify: `scripts/maps/wilderness.gd`

Add a visible "秘境入口" zone in the wilderness map that the player can interact with to enter the secret realm.

- [ ] **Step 1: Add realm entrance zone to wilderness.tscn**

This follows the same pattern as the existing ExitToHomestead zone. Add a new zone area on the left side of the wilderness map. We'll use a zone_area.gd interaction zone (not map_exit_zone) because entry requires a time check and shouldn't be automatic on body_entered.

Add to `scenes/maps/wilderness.tscn`, as a child of the root Wilderness node:

```
[node name="RealmEntrance" type="Area2D" parent="."]
position = Vector2(60, 60)
collision_layer = 0
collision_mask = 1

[node name="CollisionShape2D" type="CollisionShape2D" parent="RealmEntrance"]
shape = SubResource("realm_entrance_shape")

[node name="Visual" type="ColorRect" parent="RealmEntrance"]
offset_left = -20.0
offset_top = -16.0
offset_right = 20.0
offset_bottom = 16.0
color = Color(0.2, 0.4, 0.6, 0.5)

[node name="Label" type="Label" parent="RealmEntrance"]
offset_left = -20.0
offset_top = -28.0
offset_right = 20.0
offset_bottom = -16.0
horizontal_alignment = 1
text = "秘境入口"
```

Since adding SubResources to .tscn manually is fragile, it's better to create this zone programmatically. Instead, modify `wilderness.gd` to create the entrance zone in `_ready()`.

- [ ] **Step 2: Create realm entrance programmatically in wilderness.gd**

In `scripts/maps/wilderness.gd`, add a realm entrance zone. Add after `_spawn_beasts()` call in `_ready()`:

```gdscript
	_create_realm_entrance()
```

Add the method:

```gdscript
func _create_realm_entrance() -> void:
	var entrance := Area2D.new()
	entrance.position = Vector2(60, 60)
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
	bg.color = Color(0.2, 0.4, 0.6, 0.5)
	entrance.add_child(bg)

	var label := Label.new()
	label.text = "秘境入口"
	label.add_theme_font_size_override("font_size", UIConfig.font_small)
	label.add_theme_color_override("font_color", Color(0.6, 0.8, 1.0))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.position = Vector2(-20, -28)
	label.size = Vector2(40, 12)
	entrance.add_child(label)

	entrance.body_entered.connect(func(body: Node2D):
		if body.is_in_group("player"):
			EventBus.zone_entered.emit("秘境:灵泉山"))
	entrance.body_exited.connect(func(body: Node2D):
		if body.is_in_group("player"):
			EventBus.zone_exited.emit("秘境:灵泉山"))
```

- [ ] **Step 3: Handle realm entry in player.gd**

In `scripts/player/player.gd`, the player already handles zone interactions. Add realm entry handling. In the `_use_hotbar_item()` function, after the `if _current_zone.begins_with("灵兽:"):` block (around line 108), add:

```gdscript
		if _current_zone.begins_with("秘境:"):
			_enter_realm()
			return
```

And add the method at the bottom of player.gd:

```gdscript
func _enter_realm() -> void:
	if TimeManager.hour >= TimeManager.DAY_END_HOUR - 3:
		EventBus.show_floating_text.emit("时间不够了", position - Vector2(0, 16), Color(1.0, 0.4, 0.4))
		return
	GameManager.call_deferred("change_scene", "res://scenes/maps/secret_realm.tscn", "default_spawn")
```

- [ ] **Step 4: Commit**

```bash
git add scripts/maps/wilderness.gd scripts/player/player.gd
git commit -m "feat: add secret realm entrance to wilderness with time check"
```

---

### Task 9: Add HUD and UI overlays to secret realm scene

**Files:**
- Modify: `scenes/maps/secret_realm.tscn`

The secret realm scene needs the same HUD overlays as other scenes (HUD, ZoneLabel, PauseMenu, HotbarUI, BattleUI, InventoryUI, FloatingText). These are instanced in each scene .tscn. We need to add them following the same pattern as wilderness.tscn.

- [ ] **Step 1: Add UI overlay instances to secret_realm.tscn**

Read the wilderness.tscn to get exact instance paths for HUD/UI nodes, then replicate them in secret_realm.tscn. The key instances needed:

- HUD (scenes/ui/hud.tscn)
- ZoneLabel (scenes/ui/zone_label.tscn)
- PauseMenu (scenes/ui/pause_menu.tscn)
- HotbarUI (scenes/ui/hotbar.tscn)
- BattleUI (scenes/ui/battle.tscn)
- InventoryUI (scenes/ui/inventory.tscn)
- FloatingText (scenes/ui/floating_text.tscn)
- DaySummary (scenes/ui/day_summary.tscn)

Add all these as children of the SecretRealm root node in `scenes/maps/secret_realm.tscn`, using `[ext_resource]` and `instance=ExtResource()` syntax matching wilderness.tscn.

This task requires reading wilderness.tscn for the exact ext_resource declarations and node instances, then adding matching entries to secret_realm.tscn.

- [ ] **Step 2: Commit**

```bash
git add scenes/maps/secret_realm.tscn
git commit -m "feat: add HUD and UI overlays to secret realm scene"
```

---

### Task 10: Add EventBus signals for realm events

**Files:**
- Modify: `scripts/systems/event_bus.gd`

Add realm-specific signals that other systems may need.

- [ ] **Step 1: Add realm signals to event_bus.gd**

Add at the end of `scripts/systems/event_bus.gd`:

```gdscript
@warning_ignore("unused_signal")
signal realm_entered(realm_id: String)
@warning_ignore("unused_signal")
signal realm_exited_signal(reason: String)
```

- [ ] **Step 2: Emit signals from SecretRealmManager**

In `scripts/systems/secret_realm_manager.gd`, add at the end of `enter_realm()` (after `realm_active = true`):

```gdscript
	EventBus.realm_entered.emit(realm_id)
```

In `retreat()`, before calling `_reset()`:

```gdscript
	EventBus.realm_exited_signal.emit("retreat")
```

In `on_defeat()`, before calling `_reset()`:

```gdscript
	EventBus.realm_exited_signal.emit("defeat")
```

- [ ] **Step 3: Commit**

```bash
git add scripts/systems/event_bus.gd scripts/systems/secret_realm_manager.gd
git commit -m "feat: add realm entry/exit signals to EventBus"
```

---

### Task 11: Verify and test in Godot editor

**Files:** (no changes, verification only)

- [ ] **Step 1: Test the full flow**

1. Go to wilderness → walk to realm entrance (top-left area)
2. Zone label should show "秘境:灵泉山"
3. Press interact → scene transitions to secret realm
4. Floor 1 should show "灵泉山 第1层"
5. Events execute: battle/gather/spring in sequence
6. After events complete, RealmUI panel appears
7. Click "继续深入" → floor 2 loads with new events
8. Complete floor 2 → can go to floor 3
9. Floor 3 → only "带着战利品离开" option
10. Items appear in inventory after exiting
11. Test defeat: lose a battle in realm → lose 50% loot → exit to wilderness
12. Test time check: try entering realm near day end → "时间不够了" message
13. Test spring event: HP should restore 50%

- [ ] **Step 2: Fix any issues and commit**
