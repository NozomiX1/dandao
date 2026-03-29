# Phase 3 Polish: QoL Improvements — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add four quality-of-life improvements: HUD quest tracker, inventory screen, day summary season info, and enhanced pause menu with status overview.

**Architecture:** All changes are UI additions to existing systems. No new autoloads or data files. HUD gets a second row for quest tracking. Pause menu gains a status panel built from existing game state. Inventory UI is a new CanvasLayer + script following the existing UI pattern. Day summary adds season context from TimeManager.

**Tech Stack:** Godot 4.6, GDScript, UIConfig for scaled font sizes

---

### Task 1: Add HUD quest tracker row

**Files:**
- Modify: `scenes/ui/hud.tscn`
- Modify: `scripts/ui/hud.gd`

- [ ] **Step 1: Add QuestTracker label to hud.tscn**

Add after the SaveIndicator node in `scenes/ui/hud.tscn`:

```
[node name="QuestTracker" type="Label" parent="."]
anchors_preset = 10
anchor_right = 1.0
offset_top = 40.0
offset_bottom = 60.0
theme_override_font_sizes/font_size = 16
theme_override_colors/font_color = Color(0.9, 0.85, 0.6, 1)
text = ""
horizontal_alignment = 1
```

- [ ] **Step 2: Add quest tracker logic to hud.gd**

Add `@onready` at top of `scripts/ui/hud.gd` after `save_indicator`:

```gdscript
@onready var quest_tracker: Label = $QuestTracker
```

Add new method:

```gdscript
func _update_quest_tracker() -> void:
	if QuestManager.active_quests.is_empty():
		quest_tracker.text = ""
		return
	var quest: Dictionary = QuestManager.active_quests[0]
	var progress := QuestManager.get_quest_progress(quest)
	var count: int = int(quest.get("count", 1))
	quest_tracker.text = "%s [%d/%d]" % [quest["description"], progress, count]
	quest_tracker.add_theme_font_size_override("font_size", UIConfig.font_small)
```

Call `_update_quest_tracker()` in `_update()`:

```gdscript
func _update() -> void:
	_update_time()
	_update_quests()
	_update_realm()
	_update_quest_tracker()
```

Connect signals in `_ready()` — add after the existing quest signal connections:

```gdscript
	Inventory.inventory_changed.connect(_update_quest_tracker)
```

Also update the existing quest signal lambdas to call `_update_quest_tracker()`:

```gdscript
	EventBus.quest_accepted.connect(func(_id: String): _update_quests(); _update_quest_tracker())
	EventBus.quest_completed.connect(func(_id: String): _update_quests(); _update_quest_tracker())
```

- [ ] **Step 3: Commit**

```bash
git add scenes/ui/hud.tscn scripts/ui/hud.gd
git commit -m "feat: add quest tracker to HUD showing first active quest progress"
```

---

### Task 2: Add season info to day summary

**Files:**
- Modify: `scripts/ui/day_summary.gd`

- [ ] **Step 1: Add season context to _show_summary**

In `scripts/ui/day_summary.gd`, replace the first line of the text building in `_show_summary()`:

```gdscript
	var season_name := TimeManager.get_season_name()
	var season_day := TimeManager.get_season_day()
	var days_left := 7 - season_day
	var text := "[center]第%d天结束[/center]\n" % TimeManager.day
	text += "[center]%s·第%d天（还剩%d天）[/center]\n\n" % [season_name, season_day, days_left]
```

This replaces the existing:
```gdscript
	var text := "[center]第%d天结束[/center]\n\n" % TimeManager.day
```

- [ ] **Step 2: Commit**

```bash
git add scripts/ui/day_summary.gd
git commit -m "feat: show season name and remaining days in day summary"
```

---

### Task 3: Create inventory UI

**Files:**
- Create: `scripts/ui/inventory_ui.gd`
- Create: `scenes/ui/inventory.tscn`
- Modify: `scripts/systems/event_bus.gd`
- Modify: `scripts/ui/pause_menu.gd`
- Modify: `scenes/ui/pause_menu.tscn`

- [ ] **Step 1: Add inventory signal to EventBus**

In `scripts/systems/event_bus.gd`, add after the last signal:

```gdscript
@warning_ignore("unused_signal")
signal inventory_requested
```

- [ ] **Step 2: Create inventory_ui.gd**

Create `scripts/ui/inventory_ui.gd`:

```gdscript
extends CanvasLayer

@onready var panel: PanelContainer = $Panel
@onready var item_list: VBoxContainer = $Panel/MarginContainer/VBoxContainer/ScrollContainer/ItemList
@onready var close_btn: Button = $Panel/MarginContainer/VBoxContainer/CloseBtn

func _ready() -> void:
	panel.visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	EventBus.inventory_requested.connect(_open)
	close_btn.pressed.connect(_close)

func _open() -> void:
	panel.visible = true
	_refresh()

func _close() -> void:
	panel.visible = false

func _refresh() -> void:
	for child in item_list.get_children():
		child.queue_free()

	var herbs: Array = []
	var elixirs: Array = []
	var tools: Array = []

	for item_id in Inventory.get_all_items():
		var count: int = Inventory.get_count(item_id)
		if count <= 0:
			continue
		if item_id.begins_with("elixir:"):
			elixirs.append(item_id)
		elif ":" in item_id:
			herbs.append(item_id)
		else:
			tools.append(item_id)

	if not herbs.is_empty():
		_add_header("— 草药 —")
		for item_id in herbs:
			var parts: PackedStringArray = item_id.split(":")
			var herb := ItemDB.get_herb(parts[0])
			var quality_name := ItemDB.get_quality_name(int(parts[1]))
			var count: int = Inventory.get_count(item_id)
			_add_row("%s (%s)" % [herb.get("name", parts[0]), quality_name], "x%d" % count)

	if not elixirs.is_empty():
		_add_header("— 丹药 —")
		for item_id in elixirs:
			var parts: PackedStringArray = item_id.split(":")
			var recipe := AlchemyManager.get_recipe(parts[1])
			var quality_name := ItemDB.get_quality_name(int(parts[2]))
			var count: int = Inventory.get_count(item_id)
			_add_row("%s (%s)" % [recipe.get("name", parts[1]), quality_name], "x%d" % count)

	if not tools.is_empty():
		_add_header("— 工具/种子 —")
		for item_id in tools:
			var count: int = Inventory.get_count(item_id)
			var display_name := item_id
			if ItemDB.is_seed(item_id):
				var herb_id := ItemDB.get_herb_id_from_seed(item_id)
				var herb := ItemDB.get_herb(herb_id)
				display_name = herb.get("name", herb_id) + "种子"
			_add_row(display_name, "x%d" % count)

	if herbs.is_empty() and elixirs.is_empty() and tools.is_empty():
		_add_header("背包为空")

func _add_header(text: String) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", UIConfig.font_large)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	item_list.add_child(label)

func _add_row(name_text: String, count_text: String) -> void:
	var row := HBoxContainer.new()
	var name_label := Label.new()
	name_label.text = name_text
	name_label.add_theme_font_size_override("font_size", UIConfig.font_normal)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_label)
	var count_label := Label.new()
	count_label.text = count_text
	count_label.add_theme_font_size_override("font_size", UIConfig.font_normal)
	count_label.add_theme_color_override("font_color", Color(0.8, 0.8, 0.6))
	row.add_child(count_label)
	item_list.add_child(row)

func _unhandled_input(event: InputEvent) -> void:
	if not panel.visible:
		return
	if event.is_action_pressed("pause"):
		_close()
		get_viewport().set_input_as_handled()
```

- [ ] **Step 3: Create inventory.tscn**

Create `scenes/ui/inventory.tscn`:

```
[gd_scene load_steps=2 format=3]

[ext_resource type="Script" path="res://scripts/ui/inventory_ui.gd" id="1"]

[node name="Inventory" type="CanvasLayer"]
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
offset_left = -180.0
offset_top = -140.0
offset_right = 180.0
offset_bottom = 140.0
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
theme_override_constants/separation = 8

[node name="TitleLabel" type="Label" parent="Panel/MarginContainer/VBoxContainer"]
layout_mode = 2
theme_override_font_sizes/font_size = 22
text = "— 背 包 —"
horizontal_alignment = 1

[node name="ScrollContainer" type="ScrollContainer" parent="Panel/MarginContainer/VBoxContainer"]
layout_mode = 2
size_flags_vertical = 3
horizontal_scroll_mode = 0

[node name="ItemList" type="VBoxContainer" parent="Panel/MarginContainer/VBoxContainer/ScrollContainer"]
layout_mode = 2
size_flags_horizontal = 3
theme_override_constants/separation = 4

[node name="CloseBtn" type="Button" parent="Panel/MarginContainer/VBoxContainer"]
layout_mode = 2
theme_override_font_sizes/font_size = 18
text = "关闭"
```

- [ ] **Step 4: Add inventory button to pause menu**

In `scenes/ui/pause_menu.tscn`, add a new button node between SaveBtn and QuitBtn:

```
[node name="InventoryBtn" type="Button" parent="Panel/VBoxContainer"]
layout_mode = 2
theme_override_font_sizes/font_size = 20
text = "背包"
```

Add connection at the end of the file:

```
[connection signal="pressed" from="Panel/VBoxContainer/InventoryBtn" to="." method="_on_inventory_pressed"]
```

- [ ] **Step 5: Add inventory handler to pause_menu.gd**

In `scripts/ui/pause_menu.gd`, add after `_on_save_pressed()`:

```gdscript
func _on_inventory_pressed() -> void:
	_toggle_pause()
	EventBus.inventory_requested.emit()
```

- [ ] **Step 6: Instance inventory UI in all map scenes**

Add Inventory UI instance to each map scene that has UI panels. In `scenes/maps/homestead.tscn`, `scenes/maps/wilderness.tscn`, and `scenes/maps/town.tscn`, add the inventory scene instance (similar to how other UI scenes are instanced).

This step requires the Godot editor — add as child node, scene: `res://scenes/ui/inventory.tscn`.

Alternatively, append to each .tscn file:

For each scene, add these lines (with appropriate unique IDs):

```
[ext_resource type="PackedScene" ... path="res://scenes/ui/inventory.tscn" id="inventory_id"]

[node name="InventoryUI" parent="." instance=ExtResource("inventory_id")]
```

- [ ] **Step 7: Commit**

```bash
git add scripts/ui/inventory_ui.gd scenes/ui/inventory.tscn scripts/systems/event_bus.gd scripts/ui/pause_menu.gd scenes/ui/pause_menu.tscn scenes/maps/homestead.tscn scenes/maps/wilderness.tscn scenes/maps/town.tscn
git commit -m "feat: add inventory screen accessible from pause menu"
```

---

### Task 4: Enhanced pause menu with status overview

**Files:**
- Modify: `scripts/ui/pause_menu.gd`
- Modify: `scenes/ui/pause_menu.tscn`

- [ ] **Step 1: Add status labels to pause_menu.tscn**

In `scenes/ui/pause_menu.tscn`, add a status section before the ContinueBtn. Add after the VBoxContainer node definition:

```
[node name="StatusLabel" type="RichTextLabel" parent="Panel/VBoxContainer"]
layout_mode = 2
custom_minimum_size = Vector2(0, 80)
bbcode_enabled = true
theme_override_font_sizes/normal_font_size = 16
fit_content = true
```

This should appear before ContinueBtn in the tree order (add the node definition before the ContinueBtn node).

- [ ] **Step 2: Update pause_menu.gd to populate status**

Replace `scripts/ui/pause_menu.gd` with:

```gdscript
extends CanvasLayer

@onready var panel: PanelContainer = $Panel
@onready var status_label: RichTextLabel = $Panel/VBoxContainer/StatusLabel

func _ready() -> void:
	panel.visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		_toggle_pause()

func _toggle_pause() -> void:
	var is_paused := not get_tree().paused
	get_tree().paused = is_paused
	panel.visible = is_paused
	TimeManager.paused = is_paused
	if is_paused:
		_refresh_status()

func _refresh_status() -> void:
	var season_name := TimeManager.get_season_name()
	var season_day := TimeManager.get_season_day()
	var days_left := 7 - season_day
	var text := ""
	text += "[color=#aaaaaa]%s·第%d天（还剩%d天）[/color]\n" % [season_name, season_day, days_left]
	text += "境界: %s   灵石: [color=#ffdd66]%d[/color]\n" % [CultivationManager.get_level_name(), Inventory.gold]
	var active := QuestManager.active_quests.size()
	if active > 0:
		text += "活跃任务: %d/%d\n" % [active, QuestManager.MAX_ACTIVE]
		var quest: Dictionary = QuestManager.active_quests[0]
		var progress := QuestManager.get_quest_progress(quest)
		text += "[color=#e6d599]> %s [%d/%d][/color]" % [quest["description"], progress, int(quest["count"])]
	status_label.text = text

func _on_continue_pressed() -> void:
	_toggle_pause()

func _on_save_pressed() -> void:
	SaveManager.save_game()

func _on_inventory_pressed() -> void:
	_toggle_pause()
	EventBus.inventory_requested.emit()

func _on_quit_pressed() -> void:
	SaveManager.save_game()
	get_tree().quit()
```

- [ ] **Step 3: Commit**

```bash
git add scripts/ui/pause_menu.gd scenes/ui/pause_menu.tscn
git commit -m "feat: show status overview in pause menu (season, realm, quests)"
```

---

### Task 5: Manual testing

- [ ] **Step 1: Reload Godot editor** (Project → Reload Current Project for new autoload awareness)

- [ ] **Step 2: Test HUD quest tracker**
1. Go to town, accept a quest from 悬赏榜
2. Verify: HUD shows quest description and progress below the top bar
3. Make progress on the quest → tracker updates
4. Complete quest → tracker clears or shows next quest

- [ ] **Step 3: Test inventory screen**
1. Press ESC to open pause menu → "背包" button visible
2. Click 背包 → inventory panel opens showing herbs, elixirs, tools/seeds
3. Verify categories and counts are correct
4. Close inventory → returns to game

- [ ] **Step 4: Test day summary season info**
1. Wait for day end → summary shows "春·第X天（还剩Y天）"
2. Verify days_left countdown is correct

- [ ] **Step 5: Test pause menu status**
1. Press ESC → see season, realm, gold, and active quest info
2. Accept quests → verify quest shows in pause menu
3. Verify gold amount matches

- [ ] **Step 6: Commit fixes**

```bash
git add -A
git commit -m "fix: Phase 3 QoL polish adjustments from testing"
```
