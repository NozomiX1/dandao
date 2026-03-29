# Phase 4A: Wilderness Combat — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add turn-based combat with spirit beasts in the wilderness map, using hotbar elixirs as the primary battle resource.

**Architecture:** New `BattleManager` autoload manages combat state machine and player stats. `BeastEntity` overworld node (parallels `Gatherable`) spawns in wilderness via `WildernessManager`. `BattleUI` CanvasLayer handles the combat screen. Player interacts with `"灵兽:"` zone prefix to trigger combat, matching the existing `"采集:"` pattern.

**Tech Stack:** Godot 4.6, GDScript, UIConfig for scaled UI sizes

---

### Task 1: Create beast data file

**Files:**
- Create: `data/beasts.json`

- [ ] **Step 1: Create beast data**

Create `data/beasts.json`:

```json
{
  "lingtu": {
    "name": "碧眼灵兔",
    "element": "wood",
    "hp": 40,
    "atk": 8,
    "def": 3,
    "drops": [
      {"item": "beast_lingtu_fur", "chance": 1.0, "count_min": 1, "count_max": 2},
      {"item": "seed_qingzhi", "chance": 0.2, "count_min": 1, "count_max": 1}
    ],
    "exp": 15,
    "stones_min": 10,
    "stones_max": 25
  },
  "huoque": {
    "name": "赤翎火雀",
    "element": "fire",
    "hp": 55,
    "atk": 12,
    "def": 4,
    "drops": [
      {"item": "beast_huoque_feather", "chance": 1.0, "count_min": 1, "count_max": 2},
      {"item": "seed_chiyan", "chance": 0.15, "count_min": 1, "count_max": 1}
    ],
    "exp": 25,
    "stones_min": 20,
    "stones_max": 40
  },
  "hangui": {
    "name": "寒铁甲龟",
    "element": "water",
    "hp": 70,
    "atk": 7,
    "def": 8,
    "drops": [
      {"item": "beast_hangui_shell", "chance": 1.0, "count_min": 1, "count_max": 1},
      {"item": "seed_yuehua", "chance": 0.15, "count_min": 1, "count_max": 1}
    ],
    "exp": 30,
    "stones_min": 25,
    "stones_max": 50
  }
}
```

- [ ] **Step 2: Commit**

```bash
git add data/beasts.json
git commit -m "data: add spirit beast definitions for wilderness combat"
```

---

### Task 2: Add battle signals to EventBus

**Files:**
- Modify: `scripts/systems/event_bus.gd`

- [ ] **Step 1: Add signals**

Add after the last signal in `scripts/systems/event_bus.gd`:

```gdscript
@warning_ignore("unused_signal")
signal battle_requested(beast_id: String)
@warning_ignore("unused_signal")
signal battle_ended(victory: bool)
```

- [ ] **Step 2: Commit**

```bash
git add scripts/systems/event_bus.gd
git commit -m "feat: add battle signals to EventBus"
```

---

### Task 3: Create BattleManager autoload

**Files:**
- Create: `scripts/systems/battle_manager.gd`
- Modify: `project.godot`

- [ ] **Step 1: Create BattleManager**

Create `scripts/systems/battle_manager.gd`:

```gdscript
extends Node

signal turn_started(is_player: bool)
signal action_resolved(text: String, color: Color)
signal battle_over(victory: bool, rewards: Dictionary)

enum State { IDLE, PLAYER_TURN, PLAYER_ACTION, ENEMY_TURN, ENEMY_ACTION, VICTORY, DEFEAT }

var state: State = State.IDLE
var beasts: Dictionary = {}

# Player combat stats (calculated at battle start)
var player_hp: int = 0
var player_max_hp: int = 0
var player_sp: int = 0
var player_max_sp: int = 0
var player_atk: int = 0
var player_def: int = 0
var player_defending: bool = false

# Enemy stats
var enemy_id: String = ""
var enemy_data: Dictionary = {}
var enemy_hp: int = 0

const ELEMENT_OVERCOME := {
	"wood": "earth", "earth": "water", "water": "fire", "fire": "metal", "metal": "wood"
}
const FLEE_CHANCE := 0.6

func _ready() -> void:
	_load_data()

func _load_data() -> void:
	var file := FileAccess.open("res://data/beasts.json", FileAccess.READ)
	beasts = JSON.parse_string(file.get_as_text())

func get_beast(beast_id: String) -> Dictionary:
	return beasts.get(beast_id, {})

func start_battle(beast_id: String) -> void:
	enemy_id = beast_id
	enemy_data = beasts[beast_id]
	enemy_hp = int(enemy_data["hp"])
	_calc_player_stats()
	state = State.PLAYER_TURN
	turn_started.emit(true)

func _calc_player_stats() -> void:
	var realm: int = CultivationManager.level
	player_max_hp = 100 + realm * 20
	player_hp = player_max_hp
	player_max_sp = 50 + realm * 10
	player_sp = player_max_sp
	player_atk = 10 + realm * 3
	player_def = 5 + realm * 2
	player_defending = false

func player_attack() -> void:
	if state != State.PLAYER_TURN:
		return
	state = State.PLAYER_ACTION
	var atk := player_atk
	if player_sp >= 10:
		player_sp -= 10
	else:
		atk = int(player_atk * 0.5)
	var damage := maxi(atk - int(enemy_data["def"]), 1)
	enemy_hp -= damage
	var text := "攻击！造成 %d 伤害" % damage
	if player_sp < 10:
		text += "（灵力不足，威力减半）"
	action_resolved.emit(text, Color(1, 0.9, 0.5))
	_check_enemy_dead()

func player_defend() -> void:
	if state != State.PLAYER_TURN:
		return
	state = State.PLAYER_ACTION
	player_defending = true
	player_sp = mini(player_sp + 5, player_max_sp)
	action_resolved.emit("防御姿态！恢复5灵力", Color(0.5, 0.8, 1.0))
	_start_enemy_turn()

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
	var base_exp: int = int(effect.get("base_exp", 0))
	var multipliers := [0.5, 0.75, 1.0, 1.5]
	var heal := int(base_exp * multipliers[clampi(quality, 0, 3)])
	player_hp = mini(player_hp + heal, player_max_hp)
	var recipe_name: String = recipe.get("name", recipe_id)
	action_resolved.emit("服用%s！恢复 %d 生命" % [recipe_name, heal], Color(0.5, 1.0, 0.5))
	_start_enemy_turn()

func player_flee() -> void:
	if state != State.PLAYER_TURN:
		return
	state = State.PLAYER_ACTION
	if randf() < FLEE_CHANCE:
		action_resolved.emit("逃跑成功！", Color(0.8, 0.8, 0.8))
		state = State.IDLE
		battle_over.emit(false, {})
		EventBus.battle_ended.emit(false)
	else:
		action_resolved.emit("逃跑失败！", Color(1.0, 0.5, 0.5))
		_start_enemy_turn()

func _check_enemy_dead() -> void:
	if enemy_hp <= 0:
		enemy_hp = 0
		state = State.VICTORY
		var rewards := _calc_rewards()
		_grant_rewards(rewards)
		battle_over.emit(true, rewards)
		EventBus.battle_ended.emit(true)
	else:
		_start_enemy_turn()

func _start_enemy_turn() -> void:
	state = State.ENEMY_TURN
	turn_started.emit(false)

func enemy_act() -> void:
	if state != State.ENEMY_TURN:
		return
	state = State.ENEMY_ACTION
	var enemy_atk: int = int(enemy_data["atk"])
	var damage := maxi(enemy_atk - player_def, 1)
	if player_defending:
		damage = int(damage * 0.5)
		player_defending = false
	player_hp -= damage
	var beast_name: String = enemy_data.get("name", enemy_id)
	action_resolved.emit("%s 攻击！受到 %d 伤害" % [beast_name, damage], Color(1.0, 0.4, 0.4))
	if player_hp <= 0:
		player_hp = 0
		state = State.DEFEAT
		battle_over.emit(false, {})
		EventBus.battle_ended.emit(false)
	else:
		state = State.PLAYER_TURN
		turn_started.emit(true)

func _calc_rewards() -> Dictionary:
	var rewards := {"items": [], "stones": 0, "exp": 0}
	rewards["exp"] = int(enemy_data.get("exp", 0))
	rewards["stones"] = randi_range(int(enemy_data.get("stones_min", 0)), int(enemy_data.get("stones_max", 0)))
	var drops: Array = enemy_data.get("drops", [])
	for drop in drops:
		if randf() <= float(drop.get("chance", 0)):
			var count := randi_range(int(drop.get("count_min", 1)), int(drop.get("count_max", 1)))
			rewards["items"].append({"item": drop["item"], "count": count})
	return rewards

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

func apply_defeat_penalty() -> void:
	var herbs_lost := 0
	var total := WildernessManager.collected_today.size()
	var to_remove := int(ceil(total * 0.5))
	var shuffled := WildernessManager.collected_today.duplicate()
	shuffled.shuffle()
	for i in range(mini(to_remove, shuffled.size())):
		herbs_lost += 1
	WildernessManager.collected_today.resize(total - herbs_lost)
```

- [ ] **Step 2: Register autoload**

Add to `[autoload]` in `project.godot` after QuestManager:

```
BattleManager="*res://scripts/systems/battle_manager.gd"
```

(Must be before UIConfig line)

- [ ] **Step 3: Commit**

```bash
git add scripts/systems/battle_manager.gd project.godot
git commit -m "feat: add BattleManager autoload with turn-based combat logic"
```

---

### Task 4: Create BeastEntity overworld node

**Files:**
- Create: `scripts/maps/beast_entity.gd`
- Create: `scenes/maps/beast_entity.tscn`

- [ ] **Step 1: Create beast_entity.gd**

Create `scripts/maps/beast_entity.gd`:

```gdscript
extends Area2D

var beast_id: String = ""
var world_pos: Vector2 = Vector2.ZERO

func _ready() -> void:
	add_to_group("beast")
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_animate()

func setup(p_beast_id: String, pos: Vector2) -> void:
	beast_id = p_beast_id
	world_pos = pos
	position = pos
	var beast := BattleManager.get_beast(beast_id)
	var element: String = beast.get("element", "")
	match element:
		"wood": $Sprite2D.modulate = Color(0.4, 0.9, 0.4)
		"fire": $Sprite2D.modulate = Color(1.0, 0.4, 0.3)
		"water": $Sprite2D.modulate = Color(0.3, 0.6, 1.0)
		"earth": $Sprite2D.modulate = Color(0.8, 0.7, 0.3)
		"metal": $Sprite2D.modulate = Color(0.9, 0.9, 0.7)
		_: $Sprite2D.modulate = Color(1.0, 0.3, 0.3)

func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		var beast := BattleManager.get_beast(beast_id)
		var beast_name: String = beast.get("name", beast_id)
		EventBus.zone_entered.emit("灵兽:" + beast_name)

func _on_body_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		var beast := BattleManager.get_beast(beast_id)
		var beast_name: String = beast.get("name", beast_id)
		EventBus.zone_exited.emit("灵兽:" + beast_name)

func interact() -> void:
	EventBus.battle_requested.emit(beast_id)

func _animate() -> void:
	var tween := create_tween().set_loops()
	tween.tween_property($Sprite2D, "position:y", -3.0, 0.5).set_trans(Tween.TRANS_SINE)
	tween.tween_property($Sprite2D, "position:y", 0.0, 0.5).set_trans(Tween.TRANS_SINE)
```

- [ ] **Step 2: Create beast_entity.tscn**

Create `scenes/maps/beast_entity.tscn`:

```
[gd_scene load_steps=3 format=3]

[ext_resource type="Script" path="res://scripts/maps/beast_entity.gd" id="1"]

[sub_resource type="CircleShape2D" id="1"]
radius = 8.0

[sub_resource type="PlaceholderTexture2D" id="2"]
size = Vector2(10, 10)

[node name="BeastEntity" type="Area2D"]
collision_layer = 0
collision_mask = 1
script = ExtResource("1")

[node name="Sprite2D" type="Sprite2D" parent="."]
texture = SubResource("2")

[node name="CollisionShape2D" type="CollisionShape2D" parent="."]
shape = SubResource("1")
```

- [ ] **Step 3: Commit**

```bash
git add scripts/maps/beast_entity.gd scenes/maps/beast_entity.tscn
git commit -m "feat: create BeastEntity overworld node with element coloring"
```

---

### Task 5: Add beast spawning to wilderness

**Files:**
- Modify: `scripts/systems/wilderness_manager.gd`
- Modify: `scripts/maps/wilderness.gd`

- [ ] **Step 1: Add beast tracking to WildernessManager**

In `scripts/systems/wilderness_manager.gd`, add after `collected_today`:

```gdscript
var active_beasts: Dictionary = {}  # "x,y" -> beast_id
var defeated_today: Array = []
```

Add new signal after `items_refreshed`:

```gdscript
signal beasts_refreshed
```

Add constants after RARE_CHANCE:

```gdscript
const BEAST_MIN: int = 1
const BEAST_MAX: int = 3
const BEAST_WEIGHTS := {"lingtu": 0.5, "huoque": 0.3, "hangui": 0.2}
```

Add beast refresh method after `refresh()`:

```gdscript
func refresh_beasts(candidate_positions: Array) -> void:
	active_beasts.clear()
	defeated_today.clear()
	var positions := candidate_positions.duplicate()
	positions.shuffle()
	var count := randi_range(BEAST_MIN, BEAST_MAX)
	for i in range(mini(count, positions.size())):
		var pos: Vector2 = positions[i]
		var key := _pos_key(pos)
		if active_items.has(key):
			continue
		active_beasts[key] = _random_beast()
	beasts_refreshed.emit()

func _random_beast() -> String:
	var roll := randf()
	var cumulative := 0.0
	for beast_id in BEAST_WEIGHTS:
		cumulative += BEAST_WEIGHTS[beast_id]
		if roll <= cumulative:
			return beast_id
	return "lingtu"

func defeat_beast(pos: Vector2) -> void:
	var key := _pos_key(pos)
	active_beasts.erase(key)
	defeated_today.append(key)
```

Update `get_save_data()` to include beasts:

```gdscript
func get_save_data() -> Dictionary:
	return {
		"active_items": active_items.duplicate(true),
		"collected_today": collected_today.duplicate(),
		"active_beasts": active_beasts.duplicate(true),
		"defeated_today": defeated_today.duplicate(),
	}
```

Update `load_save_data()`:

```gdscript
func load_save_data(data: Dictionary) -> void:
	active_items = data.get("active_items", {})
	collected_today = data.get("collected_today", [])
	active_beasts = data.get("active_beasts", {})
	defeated_today = data.get("defeated_today", [])
```

- [ ] **Step 2: Add beast spawning to wilderness.gd**

In `scripts/maps/wilderness.gd`, add after the GATHERABLE_SCENE line:

```gdscript
const BEAST_SCENE := preload("res://scenes/maps/beast_entity.tscn")
```

Add to `_ready()` after the existing connections:

```gdscript
	WildernessManager.beasts_refreshed.connect(_spawn_beasts)
	EventBus.battle_ended.connect(_on_battle_ended)
	_spawn_beasts()
```

Add beast spawning method:

```gdscript
func _spawn_beasts() -> void:
	for child in get_tree().get_nodes_in_group("beast"):
		if child.is_inside_tree():
			child.queue_free()
	if WildernessManager.active_beasts.is_empty() and WildernessManager.defeated_today.is_empty():
		WildernessManager.refresh_beasts(_candidate_positions)
		return
	for key in WildernessManager.active_beasts:
		var parts: PackedStringArray = key.split(",")
		var pos := Vector2(float(parts[0]), float(parts[1]))
		var beast_id: String = WildernessManager.active_beasts[key]
		var beast := BEAST_SCENE.instantiate()
		add_child(beast)
		beast.setup(beast_id, pos)
```

Add battle end handler:

```gdscript
func _on_battle_ended(victory: bool) -> void:
	if victory:
		for child in get_tree().get_nodes_in_group("beast"):
			if child.beast_id == BattleManager.enemy_id:
				WildernessManager.defeat_beast(child.world_pos)
				child.queue_free()
				break
```

Update `_on_day_changed` to also refresh beasts:

```gdscript
func _on_day_changed(_day: int) -> void:
	WildernessManager.refresh(_candidate_positions)
	WildernessManager.refresh_beasts(_candidate_positions)
```

- [ ] **Step 3: Commit**

```bash
git add scripts/systems/wilderness_manager.gd scripts/maps/wilderness.gd
git commit -m "feat: spawn spirit beasts in wilderness alongside herbs"
```

---

### Task 6: Add beast interaction to player

**Files:**
- Modify: `scripts/player/player.gd`

- [ ] **Step 1: Add beast zone handling**

In `scripts/player/player.gd`, in `_use_hotbar_item()`, add after the `"采集:"` check:

```gdscript
		if _current_zone.begins_with("灵兽:"):
			_engage_nearby_beast()
			return
```

Add the new method after `_collect_nearby_gatherable()`:

```gdscript
func _engage_nearby_beast() -> void:
	var beasts := get_tree().get_nodes_in_group("beast")
	for b in beasts:
		if b.has_method("interact") and position.distance_to(b.position) < 24.0:
			b.interact()
			return
```

- [ ] **Step 2: Commit**

```bash
git add scripts/player/player.gd
git commit -m "feat: add beast zone interaction to player"
```

---

### Task 7: Create Battle UI

**Files:**
- Create: `scripts/ui/battle_ui.gd`
- Create: `scenes/ui/battle.tscn`

- [ ] **Step 1: Create battle_ui.gd**

Create `scripts/ui/battle_ui.gd`:

```gdscript
extends CanvasLayer

@onready var panel: PanelContainer = $Panel
@onready var enemy_name_label: Label = $Panel/MarginContainer/VBoxContainer/EnemySection/EnemyName
@onready var enemy_hp_bar: ProgressBar = $Panel/MarginContainer/VBoxContainer/EnemySection/EnemyHPBar
@onready var player_hp_bar: ProgressBar = $Panel/MarginContainer/VBoxContainer/PlayerSection/PlayerHPBar
@onready var player_sp_bar: ProgressBar = $Panel/MarginContainer/VBoxContainer/PlayerSection/PlayerSPBar
@onready var log_label: RichTextLabel = $Panel/MarginContainer/VBoxContainer/LogLabel
@onready var action_box: HBoxContainer = $Panel/MarginContainer/VBoxContainer/ActionBox
@onready var attack_btn: Button = $Panel/MarginContainer/VBoxContainer/ActionBox/AttackBtn
@onready var elixir_btn: Button = $Panel/MarginContainer/VBoxContainer/ActionBox/ElixirBtn
@onready var defend_btn: Button = $Panel/MarginContainer/VBoxContainer/ActionBox/DefendBtn
@onready var flee_btn: Button = $Panel/MarginContainer/VBoxContainer/ActionBox/FleeBtn
@onready var elixir_list: VBoxContainer = $Panel/MarginContainer/VBoxContainer/ElixirList
@onready var result_box: VBoxContainer = $Panel/MarginContainer/VBoxContainer/ResultBox
@onready var result_label: RichTextLabel = $Panel/MarginContainer/VBoxContainer/ResultBox/ResultLabel
@onready var result_btn: Button = $Panel/MarginContainer/VBoxContainer/ResultBox/ResultBtn

var _current_beast_pos: Vector2 = Vector2.ZERO

func _ready() -> void:
	panel.visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	EventBus.battle_requested.connect(_on_battle_requested)
	BattleManager.turn_started.connect(_on_turn_started)
	BattleManager.action_resolved.connect(_on_action_resolved)
	BattleManager.battle_over.connect(_on_battle_over)
	attack_btn.pressed.connect(_on_attack)
	defend_btn.pressed.connect(_on_defend)
	elixir_btn.pressed.connect(_on_show_elixirs)
	flee_btn.pressed.connect(_on_flee)
	result_btn.pressed.connect(_on_result_close)

func _on_battle_requested(beast_id: String) -> void:
	TimeManager.paused = true
	get_tree().paused = true
	panel.visible = true
	elixir_list.visible = false
	result_box.visible = false
	action_box.visible = false
	log_label.text = ""
	var beast := BattleManager.get_beast(beast_id)
	enemy_name_label.text = "%s (%s)" % [beast.get("name", ""), _element_name(beast.get("element", ""))]
	BattleManager.start_battle(beast_id)
	_update_bars()

func _on_turn_started(is_player: bool) -> void:
	if is_player:
		action_box.visible = true
		elixir_list.visible = false
		_set_buttons_enabled(true)
	else:
		action_box.visible = false
		_enemy_act_delayed()

func _enemy_act_delayed() -> void:
	var timer := get_tree().create_timer(0.5)
	timer.timeout.connect(func():
		BattleManager.enemy_act()
		_update_bars()
	)

func _on_action_resolved(text: String, color: Color) -> void:
	log_label.text += "[color=#%s]%s[/color]\n" % [color.to_html(false), text]
	_update_bars()

func _on_battle_over(victory: bool, rewards: Dictionary) -> void:
	action_box.visible = false
	elixir_list.visible = false
	result_box.visible = true
	if victory:
		var text := "[color=#66ff77]战斗胜利！[/color]\n"
		text += "+%d灵石  +%d修为\n" % [int(rewards.get("stones", 0)), int(rewards.get("exp", 0))]
		for drop in rewards.get("items", []):
			text += "获得 %s x%d\n" % [str(drop["item"]), int(drop["count"])]
		result_label.text = text
		result_btn.text = "继续"
	else:
		if BattleManager.state == BattleManager.State.DEFEAT:
			result_label.text = "[color=#ff6666]战败！失去部分采集物…[/color]"
			result_btn.text = "返回"
		else:
			result_label.text = "成功逃离战斗"
			result_btn.text = "继续"

func _on_result_close() -> void:
	if BattleManager.state == BattleManager.State.DEFEAT:
		BattleManager.apply_defeat_penalty()
	BattleManager.state = BattleManager.State.IDLE
	panel.visible = false
	get_tree().paused = false
	TimeManager.paused = false

func _on_attack() -> void:
	_set_buttons_enabled(false)
	elixir_list.visible = false
	BattleManager.player_attack()

func _on_defend() -> void:
	_set_buttons_enabled(false)
	elixir_list.visible = false
	BattleManager.player_defend()

func _on_flee() -> void:
	_set_buttons_enabled(false)
	elixir_list.visible = false
	BattleManager.player_flee()

func _on_show_elixirs() -> void:
	elixir_list.visible = not elixir_list.visible
	if not elixir_list.visible:
		return
	for child in elixir_list.get_children():
		child.queue_free()
	for item_id in Inventory.get_all_items():
		if not item_id.begins_with("elixir:"):
			continue
		# Check if in hotbar
		var in_hotbar := false
		for i in range(8):
			if Hotbar.slots[i] == item_id:
				in_hotbar = true
				break
		if not in_hotbar:
			continue
		var count: int = Inventory.get_count(item_id)
		if count <= 0:
			continue
		var parts: PackedStringArray = item_id.split(":")
		var recipe := AlchemyManager.get_recipe(parts[1])
		var quality_name := ItemDB.get_quality_name(int(parts[2]))
		var btn := Button.new()
		btn.text = "%s(%s) x%d" % [recipe.get("name", ""), quality_name, count]
		btn.add_theme_font_size_override("font_size", UIConfig.font_normal)
		var eid: String = item_id
		btn.pressed.connect(func(): _use_elixir(eid))
		elixir_list.add_child(btn)
	if elixir_list.get_child_count() == 0:
		var empty := Label.new()
		empty.text = "快捷栏中没有丹药"
		empty.add_theme_font_size_override("font_size", UIConfig.font_small)
		empty.add_theme_color_override("font_color", Color(0.6, 0.6, 0.6))
		elixir_list.add_child(empty)

func _use_elixir(item_id: String) -> void:
	_set_buttons_enabled(false)
	elixir_list.visible = false
	BattleManager.player_use_elixir(item_id)

func _update_bars() -> void:
	enemy_hp_bar.max_value = int(BattleManager.enemy_data.get("hp", 1))
	enemy_hp_bar.value = BattleManager.enemy_hp
	player_hp_bar.max_value = BattleManager.player_max_hp
	player_hp_bar.value = BattleManager.player_hp
	player_sp_bar.max_value = BattleManager.player_max_sp
	player_sp_bar.value = BattleManager.player_sp

func _set_buttons_enabled(enabled: bool) -> void:
	attack_btn.disabled = not enabled
	elixir_btn.disabled = not enabled
	defend_btn.disabled = not enabled
	flee_btn.disabled = not enabled

func _element_name(element: String) -> String:
	match element:
		"wood": return "木"
		"fire": return "火"
		"water": return "水"
		"earth": return "土"
		"metal": return "金"
		_: return ""

func _unhandled_input(event: InputEvent) -> void:
	if not panel.visible:
		return
	if event.is_action_pressed("pause"):
		if result_box.visible:
			_on_result_close()
		get_viewport().set_input_as_handled()
```

- [ ] **Step 2: Create battle.tscn**

Create `scenes/ui/battle.tscn`:

```
[gd_scene load_steps=2 format=3]

[ext_resource type="Script" path="res://scripts/ui/battle_ui.gd" id="1"]

[node name="Battle" type="CanvasLayer"]
layer = 20
process_mode = 3
script = ExtResource("1")

[node name="Panel" type="PanelContainer" parent="."]
visible = false
anchors_preset = 8
anchor_left = 0.5
anchor_top = 0.5
anchor_right = 0.5
anchor_bottom = 0.5
offset_left = -260.0
offset_top = -160.0
offset_right = 260.0
offset_bottom = 160.0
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

[node name="EnemySection" type="VBoxContainer" parent="Panel/MarginContainer/VBoxContainer"]
layout_mode = 2
theme_override_constants/separation = 4

[node name="EnemyName" type="Label" parent="Panel/MarginContainer/VBoxContainer/EnemySection"]
layout_mode = 2
theme_override_font_sizes/font_size = 22
horizontal_alignment = 1

[node name="EnemyHPBar" type="ProgressBar" parent="Panel/MarginContainer/VBoxContainer/EnemySection"]
layout_mode = 2
custom_minimum_size = Vector2(0, 16)
max_value = 100.0
show_percentage = false

[node name="PlayerSection" type="VBoxContainer" parent="Panel/MarginContainer/VBoxContainer"]
layout_mode = 2
theme_override_constants/separation = 4

[node name="PlayerHPBar" type="ProgressBar" parent="Panel/MarginContainer/VBoxContainer/PlayerSection"]
layout_mode = 2
custom_minimum_size = Vector2(0, 16)
max_value = 100.0
show_percentage = false

[node name="PlayerSPBar" type="ProgressBar" parent="Panel/MarginContainer/VBoxContainer/PlayerSection"]
layout_mode = 2
custom_minimum_size = Vector2(0, 12)
max_value = 50.0
show_percentage = false

[node name="LogLabel" type="RichTextLabel" parent="Panel/MarginContainer/VBoxContainer"]
layout_mode = 2
custom_minimum_size = Vector2(0, 60)
bbcode_enabled = true
theme_override_font_sizes/normal_font_size = 16
fit_content = true
scroll_following = true

[node name="ActionBox" type="HBoxContainer" parent="Panel/MarginContainer/VBoxContainer"]
layout_mode = 2
theme_override_constants/separation = 8

[node name="AttackBtn" type="Button" parent="Panel/MarginContainer/VBoxContainer/ActionBox"]
layout_mode = 2
size_flags_horizontal = 3
theme_override_font_sizes/font_size = 18
text = "攻击"

[node name="ElixirBtn" type="Button" parent="Panel/MarginContainer/VBoxContainer/ActionBox"]
layout_mode = 2
size_flags_horizontal = 3
theme_override_font_sizes/font_size = 18
text = "丹药"

[node name="DefendBtn" type="Button" parent="Panel/MarginContainer/VBoxContainer/ActionBox"]
layout_mode = 2
size_flags_horizontal = 3
theme_override_font_sizes/font_size = 18
text = "防御"

[node name="FleeBtn" type="Button" parent="Panel/MarginContainer/VBoxContainer/ActionBox"]
layout_mode = 2
size_flags_horizontal = 3
theme_override_font_sizes/font_size = 18
text = "逃跑"

[node name="ElixirList" type="VBoxContainer" parent="Panel/MarginContainer/VBoxContainer"]
visible = false
layout_mode = 2
theme_override_constants/separation = 4

[node name="ResultBox" type="VBoxContainer" parent="Panel/MarginContainer/VBoxContainer"]
visible = false
layout_mode = 2
theme_override_constants/separation = 8

[node name="ResultLabel" type="RichTextLabel" parent="Panel/MarginContainer/VBoxContainer/ResultBox"]
layout_mode = 2
custom_minimum_size = Vector2(0, 40)
bbcode_enabled = true
theme_override_font_sizes/normal_font_size = 18
fit_content = true

[node name="ResultBtn" type="Button" parent="Panel/MarginContainer/VBoxContainer/ResultBox"]
layout_mode = 2
theme_override_font_sizes/font_size = 18
text = "继续"
```

- [ ] **Step 3: Commit**

```bash
git add scripts/ui/battle_ui.gd scenes/ui/battle.tscn
git commit -m "feat: create battle UI with action buttons, HP bars, and combat log"
```

---

### Task 8: Instance battle UI in wilderness scene

**Files:**
- Modify: `scenes/maps/wilderness.tscn`

- [ ] **Step 1: Add battle scene instance**

In `scenes/maps/wilderness.tscn`, add ext_resource for battle scene and instance it. Read the file first, then add:

1. An ext_resource line referencing `res://scenes/ui/battle.tscn` (use unique id)
2. A node instance: `[node name="BattleUI" parent="." instance=ExtResource("battle_id")]`

- [ ] **Step 2: Commit**

```bash
git add scenes/maps/wilderness.tscn
git commit -m "feat: instance battle UI in wilderness scene"
```

---

### Task 9: Manual testing

- [ ] **Step 1: Reload Godot editor** (Project → Reload for BattleManager autoload)

- [ ] **Step 2: Test beast spawning**
1. Enter wilderness → see 1-3 colored beast squares alongside herb squares
2. Walk near a beast → zone label shows "灵兽:碧眼灵兔"
3. New day → beasts refresh

- [ ] **Step 3: Test combat flow**
1. Walk to beast, interact with empty hand → battle UI opens
2. Click 攻击 → damage dealt, enemy attacks back
3. Click 防御 → damage halved, SP recovery
4. Click 丹药 → show hotbar elixirs, use one → heals HP
5. Click 逃跑 → 60% success

- [ ] **Step 4: Test victory**
1. Kill a beast → victory screen shows rewards
2. Click 继续 → back to wilderness, beast gone
3. Check inventory: spirit stones added, drops present

- [ ] **Step 5: Test defeat**
1. Fight tough beast, lose → defeat screen
2. Click 返回 → player at wilderness entrance
3. Check: some gathered herbs lost

- [ ] **Step 6: Test save/load**
1. Defeat a beast, save
2. Reload → beast still gone, rewards preserved

- [ ] **Step 7: Commit fixes**

```bash
git add -A
git commit -m "feat: Phase 4A complete — wilderness turn-based combat system"
```
