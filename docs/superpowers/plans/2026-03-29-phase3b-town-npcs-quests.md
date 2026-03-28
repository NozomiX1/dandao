# Phase 3B: Market Town + NPCs + Quest System — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add a market town map with 4 NPCs (recipe merchant, quest board, mysterious elder, material merchant) and a quest system with daily quests and main quests.

**Architecture:** New `QuestManager` autoload manages daily and main quest state. Town map reuses the zone interaction pattern from homestead — each NPC is a zone that triggers a UI panel. Four new UI scripts handle NPC interactions. Quest progress is tracked via EventBus signals.

**Tech Stack:** Godot 4.6, GDScript, 320x180 viewport, 16x16 tiles

---

### Task 1: Add new EventBus signals for NPCs and quests

**Files:**
- Modify: `scripts/systems/event_bus.gd`

- [ ] **Step 1: Add signals**

Add after `herb_collected`:

```gdscript
signal recipe_shop_requested
signal quest_board_requested
signal elder_requested
signal material_shop_requested
signal quest_accepted(quest_id: String)
signal quest_completed(quest_id: String)
```

Full file:

```gdscript
extends Node

signal zone_entered(zone_name: String)
signal zone_exited(zone_name: String)
signal action_performed(action: String, tile: Vector2i)
signal market_requested
signal alchemy_requested
signal herb_shop_requested
signal meditate_requested
signal show_floating_text(text: String, world_pos: Vector2, color: Color)
signal game_saved
signal herb_collected(herb_id: String, quality: String)
signal recipe_shop_requested
signal quest_board_requested
signal elder_requested
signal material_shop_requested
signal quest_accepted(quest_id: String)
signal quest_completed(quest_id: String)
```

- [ ] **Step 2: Commit**

```bash
git add scripts/systems/event_bus.gd
git commit -m "feat: add NPC and quest signals to EventBus"
```

---

### Task 2: Add NPC zone interactions to player.gd

**Files:**
- Modify: `scripts/player/player.gd`

- [ ] **Step 1: Add zone matches for town NPCs**

In `_use_hotbar_item()`, add new zone matches after the existing ones. Find the match block:

```gdscript
	if item_id == "":
		if _current_zone.begins_with("采集:"):
			_collect_nearby_gatherable()
			return
		match _current_zone:
			"丹房":
				EventBus.alchemy_requested.emit()
				return
			"药铺":
				EventBus.herb_shop_requested.emit()
				return
			"卧房":
				EventBus.meditate_requested.emit()
				return
```

Replace with:

```gdscript
	if item_id == "":
		if _current_zone.begins_with("采集:"):
			_collect_nearby_gatherable()
			return
		match _current_zone:
			"丹房":
				EventBus.alchemy_requested.emit()
				return
			"药铺":
				EventBus.herb_shop_requested.emit()
				return
			"卧房":
				EventBus.meditate_requested.emit()
				return
			"方老":
				EventBus.recipe_shop_requested.emit()
				return
			"悬赏榜":
				EventBus.quest_board_requested.emit()
				return
			"无名道人":
				EventBus.elder_requested.emit()
				return
			"药婆":
				EventBus.material_shop_requested.emit()
				return
```

- [ ] **Step 2: Commit**

```bash
git add scripts/player/player.gd
git commit -m "feat: add town NPC zone interactions to player"
```

---

### Task 3: Create quest data files

**Files:**
- Create: `data/daily_quest_pool.json`
- Create: `data/main_quests.json`
- Create: `data/recipe_shop.json`

- [ ] **Step 1: Create daily quest pool**

Create `data/daily_quest_pool.json`:

```json
[
  {
    "type": "deliver_herb",
    "herb_pool": ["qingzhi", "chiyan", "yuehua", "houtu", "jinfeng"],
    "count_range": [2, 5],
    "min_quality": 0,
    "reward_range": [30, 80],
    "description_template": "交付{count}株{herb_name}（{quality}以上）"
  },
  {
    "type": "deliver_elixir",
    "recipe_pool": ["peiyuan", "cuihuo", "shengxi", "runze", "gutu"],
    "count_range": [1, 3],
    "min_quality": 0,
    "reward_range": [50, 100],
    "description_template": "交付{count}颗{elixir_name}（{quality}以上）"
  },
  {
    "type": "gather_rare",
    "herb_pool": ["zi_lingzhi", "hanbinglian", "jiuyang"],
    "count_range": [1, 2],
    "reward_range": [60, 100],
    "description_template": "采集{count}株{herb_name}"
  }
]
```

- [ ] **Step 2: Create main quests**

Create `data/main_quests.json`:

```json
[
  {
    "id": "main_01",
    "description": "炼出一颗良品以上的培元丹",
    "type": "deliver_elixir",
    "target": "peiyuan",
    "min_quality": 1,
    "count": 1,
    "reward": {"type": "farm_expand", "value": 2},
    "dialog_before": "年轻人，先证明你的炼丹之术吧。",
    "dialog_after": "不错，你有几分天赋。"
  },
  {
    "id": "main_02",
    "description": "达到筑基境界",
    "type": "reach_realm",
    "target_realm": 1,
    "count": 1,
    "reward": {"type": "recipe_unlock", "value": "ningshen"},
    "dialog_before": "修为尚浅，需勤加修炼。",
    "dialog_after": "筑基有成，可学更高深的丹方。"
  },
  {
    "id": "main_03",
    "description": "采集3株紫灵芝",
    "type": "gather_herb",
    "target": "zi_lingzhi",
    "count": 3,
    "reward": {"type": "spirit_stones", "value": 500},
    "dialog_before": "灵山之中有奇草，可愿为老夫寻来？",
    "dialog_after": "好，这是你的报酬。"
  },
  {
    "id": "main_04",
    "description": "炼出一颗上品淬火丹",
    "type": "deliver_elixir",
    "target": "cuihuo",
    "min_quality": 2,
    "count": 1,
    "reward": {"type": "farm_expand", "value": 2},
    "dialog_before": "丹道之路，贵在精纯。",
    "dialog_after": "精纯之丹，难得一见。"
  },
  {
    "id": "main_05",
    "description": "达到金丹境界",
    "type": "reach_realm",
    "target_realm": 2,
    "count": 1,
    "reward": {"type": "recipe_unlock", "value": "tiandi"},
    "dialog_before": "金丹大道，方为正途。",
    "dialog_after": "金丹已成，天地丹方传你。"
  }
]
```

- [ ] **Step 3: Create recipe shop data**

Create `data/recipe_shop.json`:

```json
[
  {"recipe_id": "ningshen", "price": 500, "required_realm": 0},
  {"recipe_id": "lieyan", "price": 600, "required_realm": 1},
  {"recipe_id": "xuanbing", "price": 550, "required_realm": 0},
  {"recipe_id": "tiandi", "price": 1000, "required_realm": 2},
  {"recipe_id": "guiyuan", "price": 450, "required_realm": 0}
]
```

- [ ] **Step 4: Commit**

```bash
git add data/daily_quest_pool.json data/main_quests.json data/recipe_shop.json
git commit -m "data: add quest pools, main quests, and recipe shop data"
```

---

### Task 4: Create QuestManager autoload

**Files:**
- Create: `scripts/systems/quest_manager.gd`
- Modify: `project.godot`

- [ ] **Step 1: Create QuestManager**

Create `scripts/systems/quest_manager.gd`:

```gdscript
extends Node

var daily_quests: Array = []      # [{id, type, description, target, count, min_quality, reward, progress}]
var active_quests: Array = []     # same structure, max 3
var main_quest_index: int = 0
var main_quests: Array = []
var daily_pool: Array = []
var _gather_progress: Dictionary = {}  # quest_id -> count

const MAX_ACTIVE: int = 3

func _ready() -> void:
	_load_data()
	TimeManager.day_changed.connect(_on_day_changed)
	EventBus.herb_collected.connect(_on_herb_collected)
	CultivationManager.level_up.connect(_on_level_up)

func _load_data() -> void:
	var f1 := FileAccess.open("res://data/daily_quest_pool.json", FileAccess.READ)
	daily_pool = JSON.parse_string(f1.get_as_text())
	var f2 := FileAccess.open("res://data/main_quests.json", FileAccess.READ)
	main_quests = JSON.parse_string(f2.get_as_text())

func refresh_daily_quests() -> void:
	daily_quests.clear()
	var templates := daily_pool.duplicate()
	templates.shuffle()
	for i in range(mini(3, templates.size())):
		var t: Dictionary = templates[i]
		var quest := _generate_from_template(t, i)
		daily_quests.append(quest)

func _generate_from_template(t: Dictionary, index: int) -> Dictionary:
	var quest := {}
	quest["id"] = "daily_%d_%d" % [TimeManager.day, index]
	quest["type"] = t["type"]
	var count_range: Array = t.get("count_range", [1, 1])
	quest["count"] = randi_range(int(count_range[0]), int(count_range[1]))
	var reward_range: Array = t.get("reward_range", [30, 50])
	quest["reward"] = {"type": "spirit_stones", "value": randi_range(int(reward_range[0]), int(reward_range[1]))}
	quest["progress"] = 0
	quest["min_quality"] = t.get("min_quality", 0)

	match t["type"]:
		"deliver_herb":
			var pool: Array = t["herb_pool"]
			var herb_id: String = pool[randi() % pool.size()]
			quest["target"] = herb_id
			var herb := ItemDB.get_herb(herb_id)
			var herb_name: String = herb.get("name", herb_id)
			var quality_name := ItemDB.get_quality_name(quest["min_quality"])
			quest["description"] = "交付%d株%s（%s以上）" % [quest["count"], herb_name, quality_name]
		"deliver_elixir":
			var pool: Array = t["recipe_pool"]
			var recipe_id: String = pool[randi() % pool.size()]
			quest["target"] = recipe_id
			var recipe := AlchemyManager.get_recipe(recipe_id)
			var elixir_name: String = recipe.get("name", recipe_id)
			var quality_name := ItemDB.get_quality_name(quest["min_quality"])
			quest["description"] = "交付%d颗%s（%s以上）" % [quest["count"], elixir_name, quality_name]
		"gather_rare":
			var pool: Array = t["herb_pool"]
			var herb_id: String = pool[randi() % pool.size()]
			quest["target"] = herb_id
			var herb := ItemDB.get_herb(herb_id)
			var herb_name: String = herb.get("name", herb_id)
			quest["description"] = "采集%d株%s" % [quest["count"], herb_name]
	return quest

func accept_quest(quest_id: String) -> bool:
	if active_quests.size() >= MAX_ACTIVE:
		return false
	for i in range(daily_quests.size()):
		if daily_quests[i]["id"] == quest_id:
			var quest: Dictionary = daily_quests[i].duplicate(true)
			active_quests.append(quest)
			daily_quests.remove_at(i)
			if quest["type"] == "gather_rare":
				_gather_progress[quest_id] = 0
			EventBus.quest_accepted.emit(quest_id)
			return true
	return false

func submit_quest(quest_id: String) -> Dictionary:
	for i in range(active_quests.size()):
		if active_quests[i]["id"] == quest_id:
			var quest: Dictionary = active_quests[i]
			if not _check_completion(quest):
				return {}
			_deduct_items(quest)
			var reward: Dictionary = quest["reward"]
			_grant_reward(reward)
			active_quests.remove_at(i)
			_gather_progress.erase(quest_id)
			EventBus.quest_completed.emit(quest_id)
			return reward
	return {}

func _check_completion(quest: Dictionary) -> bool:
	match quest["type"]:
		"deliver_herb":
			var target: String = quest["target"]
			var min_q: int = quest.get("min_quality", 0)
			var needed: int = quest["count"]
			var found := 0
			for item_id in Inventory.get_all_items():
				if item_id.begins_with(target + ":"):
					var parts: PackedStringArray = item_id.split(":")
					var q := int(parts[1])
					if q >= min_q:
						found += Inventory.get_count(item_id)
			return found >= needed
		"deliver_elixir":
			var target: String = quest["target"]
			var min_q: int = quest.get("min_quality", 0)
			var needed: int = quest["count"]
			var found := 0
			for item_id in Inventory.get_all_items():
				if item_id.begins_with("elixir:" + target + ":"):
					var parts: PackedStringArray = item_id.split(":")
					var q := int(parts[2])
					if q >= min_q:
						found += Inventory.get_count(item_id)
			return found >= needed
		"gather_rare":
			return _gather_progress.get(quest["id"], 0) >= quest["count"]
		"reach_realm":
			return CultivationManager.level >= quest.get("target_realm", 0)
	return false

func _deduct_items(quest: Dictionary) -> void:
	match quest["type"]:
		"deliver_herb":
			var target: String = quest["target"]
			var min_q: int = quest.get("min_quality", 0)
			var remaining: int = quest["count"]
			for item_id in Inventory.get_all_items():
				if remaining <= 0:
					break
				if item_id.begins_with(target + ":"):
					var parts: PackedStringArray = item_id.split(":")
					var q := int(parts[1])
					if q >= min_q:
						var available: int = Inventory.get_count(item_id)
						var to_take := mini(available, remaining)
						Inventory.remove_item(item_id, to_take)
						remaining -= to_take
		"deliver_elixir":
			var target: String = quest["target"]
			var min_q: int = quest.get("min_quality", 0)
			var remaining: int = quest["count"]
			for item_id in Inventory.get_all_items():
				if remaining <= 0:
					break
				if item_id.begins_with("elixir:" + target + ":"):
					var parts: PackedStringArray = item_id.split(":")
					var q := int(parts[2])
					if q >= min_q:
						var available: int = Inventory.get_count(item_id)
						var to_take := mini(available, remaining)
						Inventory.remove_item(item_id, to_take)
						remaining -= to_take

func _grant_reward(reward: Dictionary) -> void:
	var rtype: String = reward.get("type", "")
	var rvalue = reward.get("value", 0)
	match rtype:
		"spirit_stones":
			Inventory.add_gold(int(rvalue))
		"recipe_unlock":
			AlchemyManager.discover(str(rvalue))
		"farm_expand":
			_expand_farm(int(rvalue))

func _expand_farm(extra_tiles: int) -> void:
	var herb_garden := get_tree().get_first_node_in_group("herb_garden")
	if herb_garden == null:
		return
	for child in herb_garden.get_children():
		if child is CollisionShape2D and child.shape is RectangleShape2D:
			var shape := child.shape as RectangleShape2D
			shape.size.x += extra_tiles * 16

func get_quest_progress(quest: Dictionary) -> int:
	match quest["type"]:
		"gather_rare":
			return _gather_progress.get(quest["id"], 0)
		"deliver_herb", "deliver_elixir":
			return _count_matching_items(quest)
		"reach_realm":
			return CultivationManager.level
	return 0

func _count_matching_items(quest: Dictionary) -> int:
	var found := 0
	match quest["type"]:
		"deliver_herb":
			var target: String = quest["target"]
			var min_q: int = quest.get("min_quality", 0)
			for item_id in Inventory.get_all_items():
				if item_id.begins_with(target + ":"):
					var parts: PackedStringArray = item_id.split(":")
					var q := int(parts[1])
					if q >= min_q:
						found += Inventory.get_count(item_id)
		"deliver_elixir":
			var target: String = quest["target"]
			var min_q: int = quest.get("min_quality", 0)
			for item_id in Inventory.get_all_items():
				if item_id.begins_with("elixir:" + target + ":"):
					var parts: PackedStringArray = item_id.split(":")
					var q := int(parts[2])
					if q >= min_q:
						found += Inventory.get_count(item_id)
	return found

# --- Main quest ---

func get_current_main_quest() -> Dictionary:
	if main_quest_index >= main_quests.size():
		return {}
	return main_quests[main_quest_index]

func is_main_quest_complete() -> bool:
	var quest := get_current_main_quest()
	if quest.is_empty():
		return false
	return _check_completion(quest)

func submit_main_quest() -> Dictionary:
	var quest := get_current_main_quest()
	if quest.is_empty():
		return {}
	if not _check_completion(quest):
		return {}
	_deduct_items(quest)
	var reward: Dictionary = quest["reward"]
	_grant_reward(reward)
	main_quest_index += 1
	EventBus.quest_completed.emit(quest.get("id", ""))
	return reward

# --- Signal handlers ---

func _on_day_changed(_day: int) -> void:
	refresh_daily_quests()

func _on_herb_collected(herb_id: String, _quality: String) -> void:
	for quest in active_quests:
		if quest["type"] == "gather_rare" and quest["target"] == herb_id:
			_gather_progress[quest["id"]] = _gather_progress.get(quest["id"], 0) + 1

func _on_level_up(_level_name: String) -> void:
	pass  # realm quests check on submit, no real-time tracking needed

# --- Save/load ---

func get_save_data() -> Dictionary:
	return {
		"daily_quests": daily_quests.duplicate(true),
		"active_quests": active_quests.duplicate(true),
		"main_quest_index": main_quest_index,
		"gather_progress": _gather_progress.duplicate(),
	}

func load_save_data(data: Dictionary) -> void:
	daily_quests = data.get("daily_quests", [])
	active_quests = data.get("active_quests", [])
	main_quest_index = data.get("main_quest_index", 0)
	_gather_progress = data.get("gather_progress", {})
```

- [ ] **Step 2: Register autoload**

Add to `[autoload]` in `project.godot` after WildernessManager:

```
QuestManager="*res://scripts/systems/quest_manager.gd"
```

- [ ] **Step 3: Commit**

```bash
git add scripts/systems/quest_manager.gd project.godot
git commit -m "feat: add QuestManager autoload with daily and main quest support"
```

---

### Task 5: Integrate QuestManager into save/load

**Files:**
- Modify: `scripts/systems/save_manager.gd`
- Modify: `scripts/systems/game_manager.gd`

- [ ] **Step 1: Add quests to save**

In `save_manager.gd`, add `"quests"` to the data dict in `save_game()` after `"wilderness"`:

```gdscript
		"wilderness": WildernessManager.get_save_data(),
		"quests": QuestManager.get_save_data(),
```

- [ ] **Step 2: Add quests to load**

In `game_manager.gd` `_ready()`, add after WildernessManager load:

```gdscript
		QuestManager.load_save_data(data.get("quests", {}))
```

- [ ] **Step 3: Commit**

```bash
git add scripts/systems/save_manager.gd scripts/systems/game_manager.gd
git commit -m "feat: integrate QuestManager into save/load system"
```

---

### Task 6: Create Quest Board UI

**Files:**
- Create: `scripts/ui/quest_board_ui.gd`
- Create: `scenes/ui/quest_board.tscn`

- [ ] **Step 1: Create quest board script**

Create `scripts/ui/quest_board_ui.gd`:

```gdscript
extends CanvasLayer

@onready var panel: PanelContainer = $Panel
@onready var quest_list: VBoxContainer = $Panel/MarginContainer/VBoxContainer/ScrollContainer/QuestList
@onready var close_btn: Button = $Panel/MarginContainer/VBoxContainer/CloseBtn

func _ready() -> void:
	panel.visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	EventBus.quest_board_requested.connect(_open)
	close_btn.pressed.connect(_close)

func _open() -> void:
	TimeManager.paused = true
	get_tree().paused = true
	panel.visible = true
	_refresh()

func _close() -> void:
	panel.visible = false
	get_tree().paused = false
	TimeManager.paused = false

func _refresh() -> void:
	for child in quest_list.get_children():
		child.queue_free()

	# Daily quests available
	if QuestManager.daily_quests.size() > 0:
		var header := Label.new()
		header.text = "— 今日悬赏 —"
		header.add_theme_font_size_override("font_size", 10)
		header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		quest_list.add_child(header)

	for quest in QuestManager.daily_quests:
		var row := VBoxContainer.new()
		var desc := Label.new()
		desc.text = quest["description"]
		desc.add_theme_font_size_override("font_size", 9)
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD
		row.add_child(desc)

		var info_row := HBoxContainer.new()
		var reward_label := Label.new()
		var reward: Dictionary = quest["reward"]
		reward_label.text = "奖励: %d灵石" % reward.get("value", 0)
		reward_label.add_theme_font_size_override("font_size", 8)
		reward_label.add_theme_color_override("font_color", Color(1, 0.9, 0.4))
		reward_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_row.add_child(reward_label)

		if QuestManager.active_quests.size() < QuestManager.MAX_ACTIVE:
			var btn := Button.new()
			btn.text = "接取"
			btn.add_theme_font_size_override("font_size", 8)
			var qid: String = quest["id"]
			btn.pressed.connect(func(): _accept(qid))
			info_row.add_child(btn)
		else:
			var full := Label.new()
			full.text = "(已满)"
			full.add_theme_font_size_override("font_size", 8)
			full.add_theme_color_override("font_color", Color(0.6, 0.6, 0.6))
			info_row.add_child(full)

		row.add_child(info_row)
		var sep := HSeparator.new()
		row.add_child(sep)
		quest_list.add_child(row)

	# Active quests
	if QuestManager.active_quests.size() > 0:
		var active_header := Label.new()
		active_header.text = "— 进行中 (%d/%d) —" % [QuestManager.active_quests.size(), QuestManager.MAX_ACTIVE]
		active_header.add_theme_font_size_override("font_size", 10)
		active_header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		quest_list.add_child(active_header)

	for quest in QuestManager.active_quests:
		var row := HBoxContainer.new()
		var desc := Label.new()
		var progress := QuestManager.get_quest_progress(quest)
		desc.text = "%s [%d/%d]" % [quest["description"], progress, quest["count"]]
		desc.add_theme_font_size_override("font_size", 9)
		desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(desc)

		if QuestManager._check_completion(quest):
			var btn := Button.new()
			btn.text = "提交"
			btn.add_theme_font_size_override("font_size", 8)
			var qid: String = quest["id"]
			btn.pressed.connect(func(): _submit(qid))
			row.add_child(btn)

		quest_list.add_child(row)

func _accept(quest_id: String) -> void:
	QuestManager.accept_quest(quest_id)
	_refresh()

func _submit(quest_id: String) -> void:
	var reward := QuestManager.submit_quest(quest_id)
	if not reward.is_empty():
		var player := get_tree().get_first_node_in_group("player")
		if player:
			var rtype: String = reward.get("type", "")
			var rvalue = reward.get("value", 0)
			match rtype:
				"spirit_stones":
					EventBus.show_floating_text.emit("+%d灵石" % rvalue, player.position - Vector2(0, 16), Color(0.5, 1, 0.5))
				_:
					EventBus.show_floating_text.emit("任务完成！", player.position - Vector2(0, 16), Color(1, 0.9, 0.3))
	_refresh()

func _unhandled_input(event: InputEvent) -> void:
	if not panel.visible:
		return
	if event.is_action_pressed("pause"):
		_close()
		get_viewport().set_input_as_handled()
```

- [ ] **Step 2: Create quest board scene**

Create `scenes/ui/quest_board.tscn`:

```
[gd_scene load_steps=2 format=3]

[ext_resource type="Script" path="res://scripts/ui/quest_board_ui.gd" id="1"]

[node name="QuestBoard" type="CanvasLayer"]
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
offset_left = -100.0
offset_top = -70.0
offset_right = 100.0
offset_bottom = 70.0
grow_horizontal = 2
grow_vertical = 2

[node name="MarginContainer" type="MarginContainer" parent="Panel"]
layout_mode = 2
theme_override_constants/margin_left = 6
theme_override_constants/margin_top = 4
theme_override_constants/margin_right = 6
theme_override_constants/margin_bottom = 4

[node name="VBoxContainer" type="VBoxContainer" parent="Panel/MarginContainer"]
layout_mode = 2
theme_override_constants/separation = 4

[node name="TitleLabel" type="Label" parent="Panel/MarginContainer/VBoxContainer"]
layout_mode = 2
theme_override_font_sizes/font_size = 11
text = "— 悬 赏 榜 —"
horizontal_alignment = 1

[node name="ScrollContainer" type="ScrollContainer" parent="Panel/MarginContainer/VBoxContainer"]
layout_mode = 2
size_flags_vertical = 3
horizontal_scroll_mode = 0

[node name="QuestList" type="VBoxContainer" parent="Panel/MarginContainer/VBoxContainer/ScrollContainer"]
layout_mode = 2
size_flags_horizontal = 3
theme_override_constants/separation = 2

[node name="CloseBtn" type="Button" parent="Panel/MarginContainer/VBoxContainer"]
layout_mode = 2
theme_override_font_sizes/font_size = 9
text = "关闭"
```

- [ ] **Step 3: Commit**

```bash
git add scripts/ui/quest_board_ui.gd scenes/ui/quest_board.tscn
git commit -m "feat: create Quest Board UI with accept and submit"
```

---

### Task 7: Create Elder UI (main quests)

**Files:**
- Create: `scripts/ui/elder_ui.gd`
- Create: `scenes/ui/elder.tscn`

- [ ] **Step 1: Create elder script**

Create `scripts/ui/elder_ui.gd`:

```gdscript
extends CanvasLayer

@onready var panel: PanelContainer = $Panel
@onready var dialog_label: RichTextLabel = $Panel/MarginContainer/VBoxContainer/DialogLabel
@onready var quest_label: Label = $Panel/MarginContainer/VBoxContainer/QuestLabel
@onready var progress_label: Label = $Panel/MarginContainer/VBoxContainer/ProgressLabel
@onready var action_btn: Button = $Panel/MarginContainer/VBoxContainer/ActionBtn
@onready var close_btn: Button = $Panel/MarginContainer/VBoxContainer/CloseBtn

func _ready() -> void:
	panel.visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	EventBus.elder_requested.connect(_open)
	close_btn.pressed.connect(_close)
	action_btn.pressed.connect(_on_action)

func _open() -> void:
	TimeManager.paused = true
	get_tree().paused = true
	panel.visible = true
	_refresh()

func _close() -> void:
	panel.visible = false
	get_tree().paused = false
	TimeManager.paused = false

func _refresh() -> void:
	var quest := QuestManager.get_current_main_quest()
	if quest.is_empty():
		dialog_label.text = "你已完成所有考验。好好修炼吧。"
		quest_label.text = ""
		progress_label.text = ""
		action_btn.visible = false
		return

	if QuestManager.is_main_quest_complete():
		dialog_label.text = quest.get("dialog_after", "")
		quest_label.text = quest.get("description", "")
		var reward: Dictionary = quest.get("reward", {})
		var reward_text := _reward_display(reward)
		progress_label.text = "奖励: %s" % reward_text
		action_btn.text = "领取奖励"
		action_btn.visible = true
	else:
		dialog_label.text = quest.get("dialog_before", "")
		quest_label.text = "任务: %s" % quest.get("description", "")
		var progress := QuestManager.get_quest_progress(quest)
		var count: int = quest.get("count", 1)
		progress_label.text = "进度: %d/%d" % [progress, count]
		action_btn.visible = false

func _reward_display(reward: Dictionary) -> String:
	var rtype: String = reward.get("type", "")
	var rvalue = reward.get("value", 0)
	match rtype:
		"spirit_stones": return "%d灵石" % rvalue
		"recipe_unlock":
			var recipe := AlchemyManager.get_recipe(str(rvalue))
			return "丹方: %s" % recipe.get("name", str(rvalue))
		"farm_expand": return "药田扩展+%d格" % rvalue
		_: return str(rvalue)

func _on_action() -> void:
	var reward := QuestManager.submit_main_quest()
	if not reward.is_empty():
		var player := get_tree().get_first_node_in_group("player")
		if player:
			var rtype: String = reward.get("type", "")
			var rvalue = reward.get("value", 0)
			match rtype:
				"spirit_stones":
					EventBus.show_floating_text.emit("+%d灵石" % rvalue, player.position - Vector2(0, 16), Color(0.5, 1, 0.5))
				"recipe_unlock":
					EventBus.show_floating_text.emit("获得新丹方！", player.position - Vector2(0, 16), Color(1, 0.9, 0.3))
				"farm_expand":
					EventBus.show_floating_text.emit("药田扩展！", player.position - Vector2(0, 16), Color(0.4, 0.9, 0.4))
	_refresh()

func _unhandled_input(event: InputEvent) -> void:
	if not panel.visible:
		return
	if event.is_action_pressed("pause"):
		_close()
		get_viewport().set_input_as_handled()
```

- [ ] **Step 2: Create elder scene**

Create `scenes/ui/elder.tscn`:

```
[gd_scene load_steps=2 format=3]

[ext_resource type="Script" path="res://scripts/ui/elder_ui.gd" id="1"]

[node name="Elder" type="CanvasLayer"]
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
offset_left = -90.0
offset_top = -60.0
offset_right = 90.0
offset_bottom = 60.0
grow_horizontal = 2
grow_vertical = 2

[node name="MarginContainer" type="MarginContainer" parent="Panel"]
layout_mode = 2
theme_override_constants/margin_left = 6
theme_override_constants/margin_top = 4
theme_override_constants/margin_right = 6
theme_override_constants/margin_bottom = 4

[node name="VBoxContainer" type="VBoxContainer" parent="Panel/MarginContainer"]
layout_mode = 2
theme_override_constants/separation = 4

[node name="DialogLabel" type="RichTextLabel" parent="Panel/MarginContainer/VBoxContainer"]
layout_mode = 2
custom_minimum_size = Vector2(0, 30)
theme_override_font_sizes/normal_font_size = 9
bbcode_enabled = true
fit_content = true

[node name="QuestLabel" type="Label" parent="Panel/MarginContainer/VBoxContainer"]
layout_mode = 2
theme_override_font_sizes/font_size = 9
theme_override_colors/font_color = Color(1, 0.9, 0.5, 1)
autowrap_mode = 3

[node name="ProgressLabel" type="Label" parent="Panel/MarginContainer/VBoxContainer"]
layout_mode = 2
theme_override_font_sizes/font_size = 8

[node name="ActionBtn" type="Button" parent="Panel/MarginContainer/VBoxContainer"]
layout_mode = 2
theme_override_font_sizes/font_size = 9
text = "领取奖励"

[node name="CloseBtn" type="Button" parent="Panel/MarginContainer/VBoxContainer"]
layout_mode = 2
theme_override_font_sizes/font_size = 9
text = "告辞"
```

- [ ] **Step 3: Commit**

```bash
git add scripts/ui/elder_ui.gd scenes/ui/elder.tscn
git commit -m "feat: create Elder UI for main quest progression"
```

---

### Task 8: Create Recipe Shop UI

**Files:**
- Create: `scripts/ui/recipe_shop_ui.gd`
- Create: `scenes/ui/recipe_shop.tscn`

- [ ] **Step 1: Create recipe shop script**

Create `scripts/ui/recipe_shop_ui.gd`:

```gdscript
extends CanvasLayer

@onready var panel: PanelContainer = $Panel
@onready var item_list: VBoxContainer = $Panel/MarginContainer/VBoxContainer/ScrollContainer/ItemList
@onready var gold_label: Label = $Panel/MarginContainer/VBoxContainer/TopBar/GoldLabel
@onready var close_btn: Button = $Panel/MarginContainer/VBoxContainer/CloseBtn

var _shop_data: Array = []

func _ready() -> void:
	panel.visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	EventBus.recipe_shop_requested.connect(_open)
	close_btn.pressed.connect(_close)
	_load_shop_data()

func _load_shop_data() -> void:
	var file := FileAccess.open("res://data/recipe_shop.json", FileAccess.READ)
	_shop_data = JSON.parse_string(file.get_as_text())

func _open() -> void:
	TimeManager.paused = true
	get_tree().paused = true
	panel.visible = true
	_refresh()

func _close() -> void:
	panel.visible = false
	get_tree().paused = false
	TimeManager.paused = false

func _refresh() -> void:
	for child in item_list.get_children():
		child.queue_free()
	gold_label.text = "灵石: %d" % Inventory.gold

	for entry in _shop_data:
		var recipe_id: String = entry["recipe_id"]
		var price: int = entry["price"]
		var required_realm: int = entry.get("required_realm", 0)
		var recipe := AlchemyManager.get_recipe(recipe_id)
		var recipe_name: String = recipe.get("name", recipe_id)
		var owned := AlchemyManager.is_discovered(recipe_id)

		var row := HBoxContainer.new()
		var name_label := Label.new()
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_label.add_theme_font_size_override("font_size", 9)

		if owned:
			name_label.text = "%s (已拥有)" % recipe_name
			name_label.add_theme_color_override("font_color", Color(0.5, 0.5, 0.5))
			row.add_child(name_label)
		elif CultivationManager.level < required_realm:
			var realm_name: String = CultivationManager.realms[required_realm].get("name", "")
			name_label.text = "%s (需%s境)" % [recipe_name, realm_name]
			name_label.add_theme_color_override("font_color", Color(0.7, 0.4, 0.4))
			row.add_child(name_label)
		else:
			# Show materials preview
			var mats: Array = recipe.get("materials", [])
			var mat_names: Array = []
			for mid in mats:
				var herb := ItemDB.get_herb(mid)
				mat_names.append(herb.get("name", mid))
			name_label.text = "%s (%s)" % [recipe_name, "+".join(mat_names)]
			row.add_child(name_label)

			var price_label := Label.new()
			price_label.text = "%d灵石" % price
			price_label.add_theme_font_size_override("font_size", 9)
			row.add_child(price_label)

			var btn := Button.new()
			btn.text = "购买"
			btn.add_theme_font_size_override("font_size", 8)
			btn.disabled = Inventory.gold < price
			var rid: String = recipe_id
			var p: int = price
			btn.pressed.connect(func(): _buy(rid, p))
			row.add_child(btn)

		item_list.add_child(row)

func _buy(recipe_id: String, price: int) -> void:
	if not Inventory.spend_gold(price):
		return
	AlchemyManager.discover(recipe_id)
	var recipe := AlchemyManager.get_recipe(recipe_id)
	var player := get_tree().get_first_node_in_group("player")
	if player:
		EventBus.show_floating_text.emit("获得丹方: %s" % recipe.get("name", ""), player.position - Vector2(0, 16), Color(1, 0.9, 0.3))
	_refresh()

func _unhandled_input(event: InputEvent) -> void:
	if not panel.visible:
		return
	if event.is_action_pressed("pause"):
		_close()
		get_viewport().set_input_as_handled()
```

- [ ] **Step 2: Create recipe shop scene**

Create `scenes/ui/recipe_shop.tscn`:

```
[gd_scene load_steps=2 format=3]

[ext_resource type="Script" path="res://scripts/ui/recipe_shop_ui.gd" id="1"]

[node name="RecipeShop" type="CanvasLayer"]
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
offset_left = -90.0
offset_top = -60.0
offset_right = 90.0
offset_bottom = 60.0
grow_horizontal = 2
grow_vertical = 2

[node name="MarginContainer" type="MarginContainer" parent="Panel"]
layout_mode = 2
theme_override_constants/margin_left = 6
theme_override_constants/margin_top = 4
theme_override_constants/margin_right = 6
theme_override_constants/margin_bottom = 4

[node name="VBoxContainer" type="VBoxContainer" parent="Panel/MarginContainer"]
layout_mode = 2
theme_override_constants/separation = 4

[node name="TopBar" type="HBoxContainer" parent="Panel/MarginContainer/VBoxContainer"]
layout_mode = 2

[node name="TitleLabel" type="Label" parent="Panel/MarginContainer/VBoxContainer/TopBar"]
layout_mode = 2
size_flags_horizontal = 3
theme_override_font_sizes/font_size = 10
text = "方老·丹方"

[node name="GoldLabel" type="Label" parent="Panel/MarginContainer/VBoxContainer/TopBar"]
layout_mode = 2
size_flags_horizontal = 10
theme_override_font_sizes/font_size = 10

[node name="ScrollContainer" type="ScrollContainer" parent="Panel/MarginContainer/VBoxContainer"]
layout_mode = 2
size_flags_vertical = 3
horizontal_scroll_mode = 0

[node name="ItemList" type="VBoxContainer" parent="Panel/MarginContainer/VBoxContainer/ScrollContainer"]
layout_mode = 2
size_flags_horizontal = 3
theme_override_constants/separation = 2

[node name="CloseBtn" type="Button" parent="Panel/MarginContainer/VBoxContainer"]
layout_mode = 2
theme_override_font_sizes/font_size = 9
text = "关闭"
```

- [ ] **Step 3: Commit**

```bash
git add scripts/ui/recipe_shop_ui.gd scenes/ui/recipe_shop.tscn
git commit -m "feat: create Recipe Shop UI for purchasing new recipes"
```

---

### Task 9: Create Material Shop UI

**Files:**
- Create: `scripts/ui/material_shop_ui.gd`
- Create: `scenes/ui/material_shop.tscn`

- [ ] **Step 1: Create material shop script**

Create `scripts/ui/material_shop_ui.gd`:

```gdscript
extends CanvasLayer

@onready var panel: PanelContainer = $Panel
@onready var item_list: VBoxContainer = $Panel/MarginContainer/VBoxContainer/ScrollContainer/ItemList
@onready var gold_label: Label = $Panel/MarginContainer/VBoxContainer/TopBar/GoldLabel
@onready var close_btn: Button = $Panel/MarginContainer/VBoxContainer/CloseBtn

func _ready() -> void:
	panel.visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	EventBus.material_shop_requested.connect(_open)
	close_btn.pressed.connect(_close)

func _open() -> void:
	TimeManager.paused = true
	get_tree().paused = true
	panel.visible = true
	_refresh()

func _close() -> void:
	panel.visible = false
	get_tree().paused = false
	TimeManager.paused = false

func _refresh() -> void:
	for child in item_list.get_children():
		child.queue_free()
	gold_label.text = "灵石: %d" % Inventory.gold

	var rare_ids := ItemDB.get_rare_herb_ids()
	for herb_id in rare_ids:
		var herb := ItemDB.get_herb(herb_id)
		var herb_name: String = herb.get("name", herb_id)
		var base_sale: int = herb.get("base_sale", 50)
		var price: int = base_sale * 3  # 3x markup

		var row := HBoxContainer.new()
		var name_label := Label.new()
		name_label.text = "%s (良品)" % herb_name
		name_label.add_theme_font_size_override("font_size", 9)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_label)

		var price_label := Label.new()
		price_label.text = "%d灵石" % price
		price_label.add_theme_font_size_override("font_size", 9)
		row.add_child(price_label)

		var btn := Button.new()
		btn.text = "购买"
		btn.add_theme_font_size_override("font_size", 8)
		btn.disabled = Inventory.gold < price
		var hid: String = herb_id
		var p: int = price
		btn.pressed.connect(func(): _buy(hid, p))
		row.add_child(btn)

		item_list.add_child(row)

func _buy(herb_id: String, price: int) -> void:
	if not Inventory.spend_gold(price):
		return
	Inventory.add_herb(herb_id, 1)  # quality 1 = good
	var herb := ItemDB.get_herb(herb_id)
	var player := get_tree().get_first_node_in_group("player")
	if player:
		EventBus.show_floating_text.emit("购入 %s" % herb.get("name", ""), player.position - Vector2(0, 16), Color(0.7, 0.5, 1.0))
	_refresh()

func _unhandled_input(event: InputEvent) -> void:
	if not panel.visible:
		return
	if event.is_action_pressed("pause"):
		_close()
		get_viewport().set_input_as_handled()
```

- [ ] **Step 2: Create material shop scene**

Create `scenes/ui/material_shop.tscn` — same structure as recipe_shop.tscn but with title "药婆·稀材":

```
[gd_scene load_steps=2 format=3]

[ext_resource type="Script" path="res://scripts/ui/material_shop_ui.gd" id="1"]

[node name="MaterialShop" type="CanvasLayer"]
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
offset_left = -90.0
offset_top = -50.0
offset_right = 90.0
offset_bottom = 50.0
grow_horizontal = 2
grow_vertical = 2

[node name="MarginContainer" type="MarginContainer" parent="Panel"]
layout_mode = 2
theme_override_constants/margin_left = 6
theme_override_constants/margin_top = 4
theme_override_constants/margin_right = 6
theme_override_constants/margin_bottom = 4

[node name="VBoxContainer" type="VBoxContainer" parent="Panel/MarginContainer"]
layout_mode = 2
theme_override_constants/separation = 4

[node name="TopBar" type="HBoxContainer" parent="Panel/MarginContainer/VBoxContainer"]
layout_mode = 2

[node name="TitleLabel" type="Label" parent="Panel/MarginContainer/VBoxContainer/TopBar"]
layout_mode = 2
size_flags_horizontal = 3
theme_override_font_sizes/font_size = 10
text = "药婆·稀材"

[node name="GoldLabel" type="Label" parent="Panel/MarginContainer/VBoxContainer/TopBar"]
layout_mode = 2
size_flags_horizontal = 10
theme_override_font_sizes/font_size = 10

[node name="ScrollContainer" type="ScrollContainer" parent="Panel/MarginContainer/VBoxContainer"]
layout_mode = 2
size_flags_vertical = 3
horizontal_scroll_mode = 0

[node name="ItemList" type="VBoxContainer" parent="Panel/MarginContainer/VBoxContainer/ScrollContainer"]
layout_mode = 2
size_flags_horizontal = 3
theme_override_constants/separation = 2

[node name="CloseBtn" type="Button" parent="Panel/MarginContainer/VBoxContainer"]
layout_mode = 2
theme_override_font_sizes/font_size = 9
text = "关闭"
```

- [ ] **Step 3: Commit**

```bash
git add scripts/ui/material_shop_ui.gd scenes/ui/material_shop.tscn
git commit -m "feat: create Material Shop UI for buying rare herbs"
```

---

### Task 10: Add homestead right exit zone for town

**Files:**
- Modify: `scenes/maps/homestead.tscn`

- [ ] **Step 1: Add ExitToTown in Godot editor**

Open `scenes/maps/homestead.tscn` in the editor and add:

1. **ExitToTown** (Area2D) under root:
   - Script: `res://scripts/maps/map_exit_zone.gd`
   - Export `target_scene`: `"res://scenes/maps/town.tscn"`
   - Export `target_spawn`: `"spawn_from_homestead"`
   - Export `label_text`: `"坊市"`
   - Export `label_direction`: `"→"`
   - Position: right edge of map (~(552, 160))
   - Child: `CollisionShape2D` with `RectangleShape2D` size (16, 320)

The `spawn_from_town` Marker2D already exists in Spawns node (added in Phase 3A).

- [ ] **Step 2: Commit**

```bash
git add scenes/maps/homestead.tscn
git commit -m "feat: add town exit zone to homestead right side"
```

---

### Task 11: Create town map scene

**Files:**
- Create: `scripts/maps/town.gd`
- Create: `scenes/maps/town.tscn`

- [ ] **Step 1: Create town script**

Create `scripts/maps/town.gd`:

```gdscript
extends Node2D

func _ready() -> void:
	GameManager.place_player_at_spawn()
```

- [ ] **Step 2: Create town scene in Godot editor**

Create `scenes/maps/town.tscn` with structure:

```
Town (Node2D) — script: res://scripts/maps/town.gd
  ├── Background (ColorRect) — size 480x320, color #2a1f1a (warm brown)
  ├── Zones (Node2D)
  │   ├── RecipeMerchant (Area2D) — zone_area.gd, zone_name="方老", position(80, 120)
  │   │   └── CollisionShape2D — RectangleShape2D size(48, 48)
  │   ├── QuestBoard (Area2D) — zone_area.gd, zone_name="悬赏榜", position(200, 80)
  │   │   └── CollisionShape2D — RectangleShape2D size(48, 32)
  │   ├── Elder (Area2D) — zone_area.gd, zone_name="无名道人", position(360, 120)
  │   │   └── CollisionShape2D — RectangleShape2D size(48, 48)
  │   └── MaterialMerchant (Area2D) — zone_area.gd, zone_name="药婆", position(200, 220)
  │       └── CollisionShape2D — RectangleShape2D size(48, 48)
  ├── Spawns (Node2D) — group: "spawns"
  │   └── spawn_from_homestead (Marker2D) — position(24, 160)
  ├── ExitToHomestead (Area2D) — map_exit_zone.gd
  │   │  target_scene="res://scenes/maps/homestead.tscn"
  │   │  target_spawn="spawn_from_town"
  │   │  label_text="回家"
  │   │  label_direction="←"
  │   └── CollisionShape2D — RectangleShape2D size(16, 320), position(0, 0)
  │   position: (-8, 160)
  ├── Player (instance of player.tscn) — position(100, 160)
  ├── Camera2D (on Player) — limits: left=0 top=0 right=480 bottom=320
  ├── DayNight (CanvasModulate) — day_night.gd
  ├── HUD (instance of hud.tscn)
  ├── ZoneLabel (instance of zone_label.tscn)
  ├── DialogBox (instance of dialog_box.tscn)
  ├── PauseMenu (instance of pause_menu.tscn)
  ├── HotbarUI (instance of hotbar.tscn)
  ├── DaySummary (instance of day_summary.tscn)
  ├── QuestBoard (instance of quest_board.tscn)
  ├── Elder (instance of elder.tscn)
  ├── RecipeShop (instance of recipe_shop.tscn)
  ├── MaterialShop (instance of material_shop.tscn)
  └── FloatingText (Node2D) — floating_text.gd
```

Key points:
- Town is 480x320 (30x20 tiles), slightly wider than wilderness
- 4 NPC zones using `zone_area.gd` with Chinese zone names
- Exit on left edge leads back to homestead
- All 4 NPC UI scenes instanced
- NO Market, Alchemy, HerbShop, Meditate (those are homestead-only)
- Spawns node must be in "spawns" group

- [ ] **Step 3: Commit**

```bash
git add scripts/maps/town.gd scenes/maps/town.tscn
git commit -m "feat: create town map with 4 NPC zones and UI panels"
```

---

### Task 12: Add HUD quest indicator

**Files:**
- Modify: `scripts/ui/hud.gd`

- [ ] **Step 1: Add quest count display**

In `hud.gd`, add quest tracking. After the existing `_update_realm()` call in `_update()`, add `_update_quests()`.

Add a new variable for the quest display (reuse gold_label area or add to HBoxContainer). The simplest approach: append quest count to the gold label line or add after it.

Add to `_ready()`:

```gdscript
	EventBus.quest_accepted.connect(func(_id: String): _update_quests())
	EventBus.quest_completed.connect(func(_id: String): _update_quests())
```

Add new method:

```gdscript
func _update_quests() -> void:
	var count := QuestManager.active_quests.size()
	if count > 0:
		gold_label.text = "灵石:%d 任务:%d" % [Inventory.gold, count]
	else:
		gold_label.text = "灵石:%d" % Inventory.gold
```

Update `_update_gold()` to also call `_update_quests()`:

```gdscript
func _update_gold() -> void:
	_update_quests()
```

And in `_update()`:

```gdscript
func _update() -> void:
	_update_time()
	_update_quests()
	_update_realm()
```

- [ ] **Step 2: Commit**

```bash
git add scripts/ui/hud.gd
git commit -m "feat: show active quest count in HUD"
```

---

### Task 13: Manual testing

**Files:** None (manual testing)

- [ ] **Step 1: Reload Godot editor** (Project -> Reload Current Project for new autoload)

- [ ] **Step 2: Test town transition**
1. Walk to right edge of homestead → should enter town
2. Walk to left edge of town → should return to homestead

- [ ] **Step 3: Test NPC zones**
1. Walk to each of the 4 NPC zones in town
2. Verify zone labels appear (方老, 悬赏榜, 无名道人, 药婆)
3. Press interact with empty hand → correct UI opens

- [ ] **Step 4: Test Quest Board**
1. Open quest board → see 3 daily quests
2. Accept a quest → moves to "进行中"
3. HUD shows quest count

- [ ] **Step 5: Test Elder**
1. Open elder UI → see first main quest
2. Complete the quest condition
3. Return to elder → submit and receive reward

- [ ] **Step 6: Test Recipe Shop**
1. Open recipe shop → see 5 recipes with prices
2. Purchase one → gold deducted, recipe discovered
3. Already-owned recipes show "(已拥有)"

- [ ] **Step 7: Test Material Shop**
1. Open material shop → see 3 rare herbs
2. Purchase one → gold deducted, herb added to inventory

- [ ] **Step 8: Test save/load**
1. Accept quests, buy recipe
2. Save, quit, reload
3. Verify quest state and purchases preserved

- [ ] **Step 9: Commit fixes**

```bash
git add -A
git commit -m "feat: Phase 3B complete — town map with NPCs and quest system"
```
