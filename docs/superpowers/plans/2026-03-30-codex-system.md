# Codex System Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add a collection codex tracking herbs (10), elixirs (20), and beasts (6) with discovery tracking, cumulative counts, and a Tab-key UI.

**Architecture:** CodexManager autoload tracks discovery state and counts. It listens to EventBus signals for herbs/beasts and gets called directly from alchemy_ui for brews. CodexUI is a CanvasLayer with tab buttons to switch between three categories. All data is read from existing JSON files; CodexManager only stores discovery state.

**Tech Stack:** Godot 4.6, GDScript

---

## File Structure

| File | Purpose |
|------|---------|
| `scripts/systems/codex_manager.gd` | Autoload: discovery tracking, count increment, completion stats, data loading |
| `scripts/ui/codex_ui.gd` | CanvasLayer UI: tab switching, entry list rendering per category |
| `scenes/ui/codex.tscn` | UI scene |
| `project.godot` | Register autoload + add `codex` input action (Tab key) (modify) |
| `scripts/systems/save_manager.gd` | Save codex data (modify) |
| `scripts/systems/game_manager.gd` | Load codex data (modify) |
| `scripts/ui/alchemy_ui.gd` | Call CodexManager.record_brew() on successful brew (modify) |
| `scenes/maps/homestead.tscn` | Add codex UI instance (modify) |

---

### Task 1: CodexManager Autoload

**Files:**
- Create: `scripts/systems/codex_manager.gd`
- Modify: `project.godot:36-37` (add autoload between WeatherManager and ShopManager)

- [ ] **Step 1: Create CodexManager**

Create `scripts/systems/codex_manager.gd`:

```gdscript
extends Node

var discovered_herbs: Dictionary = {}
var discovered_recipes: Dictionary = {}
var discovered_beasts: Dictionary = {}

var _herbs_data: Dictionary = {}
var _recipes_data: Dictionary = {}
var _beasts_data: Dictionary = {}

const ELEMENT_NAMES := {"wood": "木", "fire": "火", "water": "水", "earth": "土", "metal": "金"}

func _ready() -> void:
	_load_data()
	EventBus.herb_collected.connect(_on_herb_collected)
	EventBus.battle_ended.connect(_on_battle_ended)

func _load_data() -> void:
	var herbs_file := FileAccess.open("res://data/herbs.json", FileAccess.READ)
	_herbs_data = JSON.parse_string(herbs_file.get_as_text())
	var recipes_file := FileAccess.open("res://data/recipes.json", FileAccess.READ)
	_recipes_data = JSON.parse_string(recipes_file.get_as_text())
	var beasts_file := FileAccess.open("res://data/beasts.json", FileAccess.READ)
	_beasts_data = JSON.parse_string(beasts_file.get_as_text())

func _on_herb_collected(herb_id: String, _quality: String) -> void:
	if not discovered_herbs.has(herb_id):
		discovered_herbs[herb_id] = {"count": 0}
	discovered_herbs[herb_id]["count"] += 1

func record_brew(recipe_id: String) -> void:
	if not discovered_recipes.has(recipe_id):
		discovered_recipes[recipe_id] = {"count": 0}
	discovered_recipes[recipe_id]["count"] += 1

func _on_battle_ended(victory: bool) -> void:
	if not victory:
		return
	var beast_id: String = BattleManager.enemy_id
	if beast_id == "":
		return
	if not discovered_beasts.has(beast_id):
		discovered_beasts[beast_id] = {"count": 0}
	discovered_beasts[beast_id]["count"] += 1

func get_completion() -> Dictionary:
	var total: int = _herbs_data.size() + _recipes_data.size() + _beasts_data.size()
	var discovered: int = discovered_herbs.size() + discovered_recipes.size() + discovered_beasts.size()
	return {"discovered": discovered, "total": total}

func get_all_herb_ids() -> Array:
	return _herbs_data.keys()

func get_all_recipe_ids() -> Array:
	return _recipes_data.keys()

func get_all_beast_ids() -> Array:
	return _beasts_data.keys()

func get_herb_data(herb_id: String) -> Dictionary:
	return _herbs_data.get(herb_id, {})

func get_recipe_data(recipe_id: String) -> Dictionary:
	return _recipes_data.get(recipe_id, {})

func get_beast_data(beast_id: String) -> Dictionary:
	return _beasts_data.get(beast_id, {})

func get_effect_text(effect: Dictionary) -> String:
	var etype: String = effect.get("type", "")
	match etype:
		"cultivation":
			return "修为 +%d" % effect.get("base_exp", 0)
		"heal":
			return "恢复 %d 生命" % effect.get("amount", 0)
		"def_buff":
			return "防御 +%d（%d回合）" % [effect.get("amount", 0), effect.get("turns", 0)]
		"atk_buff":
			var elem: String = ELEMENT_NAMES.get(effect.get("element", ""), "")
			return "攻击 +%d%s（%d回合）" % [effect.get("amount", 0), elem, effect.get("turns", 0)]
		"atk_element_buff":
			var elem: String = ELEMENT_NAMES.get(effect.get("element", ""), "")
			return "%s属性附魔（%d回合）" % [elem, effect.get("turns", 0)]
		_:
			return ""

func get_season_text(seasons: Array) -> String:
	var names := {"spring": "春", "summer": "夏", "autumn": "秋", "winter": "冬"}
	var result: Array = []
	for s in seasons:
		var name: String = names.get(s, "")
		if name != "":
			result.append(name)
	return "、".join(PackedStringArray(result))

func get_save_data() -> Dictionary:
	return {
		"herbs": discovered_herbs.duplicate(true),
		"recipes": discovered_recipes.duplicate(true),
		"beasts": discovered_beasts.duplicate(true),
	}

func load_save_data(data: Dictionary) -> void:
	discovered_herbs = data.get("herbs", {})
	discovered_recipes = data.get("recipes", {})
	discovered_beasts = data.get("beasts", {})
```

- [ ] **Step 2: Register autoload in project.godot**

In `project.godot`, add this line AFTER `WeatherManager` (line 36) and BEFORE `ShopManager` (line 37):

```
CodexManager="*res://scripts/systems/codex_manager.gd"
```

- [ ] **Step 3: Commit**

```bash
git add scripts/systems/codex_manager.gd project.godot
git commit -m "feat: add CodexManager autoload with discovery tracking and data queries"
```

---

### Task 2: Codex UI

**Files:**
- Create: `scripts/ui/codex_ui.gd`
- Create: `scenes/ui/codex.tscn`

- [ ] **Step 1: Create codex_ui.gd**

Create `scripts/ui/codex_ui.gd`:

```gdscript
extends CanvasLayer

@onready var panel: PanelContainer = $Panel
@onready var herb_tab: Button = $Panel/MarginContainer/VBoxContainer/TopBar/HerbTab
@onready var recipe_tab: Button = $Panel/MarginContainer/VBoxContainer/TopBar/RecipeTab
@onready var beast_tab: Button = $Panel/MarginContainer/VBoxContainer/TopBar/BeastTab
@onready var completion_label: Label = $Panel/MarginContainer/VBoxContainer/TopBar/CompletionLabel
@onready var entry_list: VBoxContainer = $Panel/MarginContainer/VBoxContainer/ScrollContainer/EntryList
@onready var close_btn: Button = $Panel/MarginContainer/VBoxContainer/CloseBtn

var _current_tab: String = "herbs"

func _ready() -> void:
	panel.visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	herb_tab.pressed.connect(func(): _switch_tab("herbs"))
	recipe_tab.pressed.connect(func(): _switch_tab("recipes"))
	beast_tab.pressed.connect(func(): _switch_tab("beasts"))
	close_btn.pressed.connect(_close)

func _open() -> void:
	get_tree().paused = true
	panel.visible = true
	_switch_tab(_current_tab)

func _close() -> void:
	panel.visible = false
	get_tree().paused = false

func _switch_tab(tab: String) -> void:
	_current_tab = tab
	herb_tab.disabled = (tab == "herbs")
	recipe_tab.disabled = (tab == "recipes")
	beast_tab.disabled = (tab == "beasts")
	_update_completion()
	_refresh_list()

func _update_completion() -> void:
	var comp := CodexManager.get_completion()
	completion_label.text = "%d/%d" % [comp["discovered"], comp["total"]]

func _refresh_list() -> void:
	for child in entry_list.get_children():
		child.queue_free()
	match _current_tab:
		"herbs":
			_show_herbs()
		"recipes":
			_show_recipes()
		"beasts":
			_show_beasts()

func _show_herbs() -> void:
	for herb_id in CodexManager.get_all_herb_ids():
		var label := RichTextLabel.new()
		label.bbcode_enabled = true
		label.fit_content = true
		label.add_theme_font_size_override("normal_font_size", UIConfig.font_normal)
		if CodexManager.discovered_herbs.has(herb_id):
			var herb := CodexManager.get_herb_data(herb_id)
			var elem: String = CodexManager.ELEMENT_NAMES.get(herb.get("element", ""), "")
			var seasons := CodexManager.get_season_text(herb.get("seasons", []))
			var source: String = "山野" if herb.get("wild_only", false) else "药田"
			var count: int = CodexManager.discovered_herbs[herb_id]["count"]
			label.text = "[b]%s[/b] [color=#aaaaaa][%s][/color]\n季节：%s | 产地：%s\n已采集 [color=#66ff77]%d[/color] 次" % [
				herb.get("name", ""), elem, seasons, source, count
			]
		else:
			label.text = "[color=#666666]??? — 未发现[/color]"
		entry_list.add_child(label)
		var sep := HSeparator.new()
		entry_list.add_child(sep)

func _show_recipes() -> void:
	for recipe_id in CodexManager.get_all_recipe_ids():
		var label := RichTextLabel.new()
		label.bbcode_enabled = true
		label.fit_content = true
		label.add_theme_font_size_override("normal_font_size", UIConfig.font_normal)
		if CodexManager.discovered_recipes.has(recipe_id):
			var recipe := CodexManager.get_recipe_data(recipe_id)
			var mats: Array = recipe.get("materials", [])
			var mat_names: Array = []
			for mat_id in mats:
				mat_names.append(ItemDB.get_item_display_name(mat_id))
			var effect_text := CodexManager.get_effect_text(recipe.get("effect", {}))
			var count: int = CodexManager.discovered_recipes[recipe_id]["count"]
			label.text = "[b]%s[/b]\n材料：%s\n效果：%s\n已炼制 [color=#66ff77]%d[/color] 次" % [
				recipe.get("name", ""),
				" + ".join(PackedStringArray(mat_names)),
				effect_text,
				count
			]
		else:
			label.text = "[color=#666666]??? — 未发现[/color]"
		entry_list.add_child(label)
		var sep := HSeparator.new()
		entry_list.add_child(sep)

func _show_beasts() -> void:
	for beast_id in CodexManager.get_all_beast_ids():
		var label := RichTextLabel.new()
		label.bbcode_enabled = true
		label.fit_content = true
		label.add_theme_font_size_override("normal_font_size", UIConfig.font_normal)
		if CodexManager.discovered_beasts.has(beast_id):
			var beast := CodexManager.get_beast_data(beast_id)
			var elem: String = CodexManager.ELEMENT_NAMES.get(beast.get("element", ""), "")
			var drops: Array = beast.get("drops", [])
			var drop_names: Array = []
			for drop in drops:
				var drop_item: String = drop.get("item", "")
				drop_names.append(ItemDB.get_item_display_name(drop_item))
			var count: int = CodexManager.discovered_beasts[beast_id]["count"]
			label.text = "[b]%s[/b] [color=#aaaaaa][%s][/color]\n生命: %d | 攻: %d | 防: %d\n掉落：%s\n已击败 [color=#66ff77]%d[/color] 次" % [
				beast.get("name", ""), elem,
				beast.get("hp", 0), beast.get("atk", 0), beast.get("def", 0),
				"、".join(PackedStringArray(drop_names)),
				count
			]
		else:
			label.text = "[color=#666666]??? — 未发现[/color]"
		entry_list.add_child(label)
		var sep := HSeparator.new()
		entry_list.add_child(sep)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("codex"):
		if panel.visible:
			_close()
		else:
			_open()
		get_viewport().set_input_as_handled()
	elif panel.visible and event.is_action_pressed("pause"):
		_close()
		get_viewport().set_input_as_handled()
```

- [ ] **Step 2: Create codex.tscn scene**

Create `scenes/ui/codex.tscn`:

```
[gd_scene load_steps=2 format=3]

[ext_resource type="Script" path="res://scripts/ui/codex_ui.gd" id="1"]

[node name="CodexUI" type="CanvasLayer"]
layer = 20
process_mode = 3
script = ExtResource("1")

[node name="Panel" type="PanelContainer" parent="."]
anchors_preset = 8
anchor_left = 0.5
anchor_top = 0.5
anchor_right = 0.5
anchor_bottom = 0.5
offset_left = -240.0
offset_top = -155.0
offset_right = 240.0
offset_bottom = 155.0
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

[node name="HerbTab" type="Button" parent="Panel/MarginContainer/VBoxContainer/TopBar"]
layout_mode = 2
text = "药材"

[node name="RecipeTab" type="Button" parent="Panel/MarginContainer/VBoxContainer/TopBar"]
layout_mode = 2
text = "丹药"

[node name="BeastTab" type="Button" parent="Panel/MarginContainer/VBoxContainer/TopBar"]
layout_mode = 2
text = "灵兽"

[node name="CompletionLabel" type="Label" parent="Panel/MarginContainer/VBoxContainer/TopBar"]
layout_mode = 2
size_flags_horizontal = 3
horizontal_alignment = 2
text = "0/36"

[node name="ScrollContainer" type="ScrollContainer" parent="Panel/MarginContainer/VBoxContainer"]
layout_mode = 2
size_flags_vertical = 3
custom_minimum_size = Vector2(0, 200)

[node name="EntryList" type="VBoxContainer" parent="Panel/MarginContainer/VBoxContainer/ScrollContainer"]
layout_mode = 2
size_flags_horizontal = 3

[node name="CloseBtn" type="Button" parent="Panel/MarginContainer/VBoxContainer"]
layout_mode = 2
text = "关闭"
```

- [ ] **Step 3: Commit**

```bash
git add scripts/ui/codex_ui.gd scenes/ui/codex.tscn
git commit -m "feat: add codex UI with herb/recipe/beast tabs and entry display"
```

---

### Task 3: Input Action + Alchemy Integration + Scene Registration

**Files:**
- Modify: `project.godot:135` (add codex input action before [rendering] section)
- Modify: `scripts/ui/alchemy_ui.gd:136` (add CodexManager.record_brew call)
- Modify: `scenes/maps/homestead.tscn` (add codex UI instance)

- [ ] **Step 1: Add codex input action to project.godot**

In `project.godot`, add BEFORE the `[rendering]` section (before line 137):

```
codex={
"deadzone": 0.5,
"events": [Object(InputEventKey,"resource_local_to_scene":false,"resource_name":"","device":-1,"window_id":0,"alt_pressed":false,"shift_pressed":false,"ctrl_pressed":false,"meta_pressed":false,"pressed":false,"keycode":0,"physical_keycode":4194306,"key_label":0,"unicode":0,"location":0,"echo":false,"script":null)
]
}
```

Note: physical_keycode 4194306 = Tab key.

- [ ] **Step 2: Add CodexManager.record_brew() to alchemy_ui.gd**

In `scripts/ui/alchemy_ui.gd`, in the `_on_fire_finished` function, AFTER line 136 (`Inventory.add_elixir(recipe_id, quality)`) and BEFORE line 137 (`var elixir_key := ...`), add:

```gdscript
	CodexManager.record_brew(recipe_id)
```

- [ ] **Step 3: Add codex UI to homestead scene**

Read `scenes/maps/homestead.tscn`. Add an ext_resource for the codex UI scene and a node instance, following the same pattern as ShopUI. Find the next available ext_resource ID and add:

```
[ext_resource type="PackedScene" path="res://scenes/ui/codex.tscn" id="XX_codex"]
```

And a node:
```
[node name="CodexUI" parent="." instance=ExtResource("XX_codex")]
```

(Replace XX with the appropriate next ID number.)

- [ ] **Step 4: Commit**

```bash
git add project.godot scripts/ui/alchemy_ui.gd scenes/maps/homestead.tscn
git commit -m "feat: add Tab key codex input, brew tracking, and scene registration"
```

---

### Task 4: Save/Load Integration

**Files:**
- Modify: `scripts/systems/save_manager.gd:18-19`
- Modify: `scripts/systems/game_manager.gd:25`

- [ ] **Step 1: Add codex to save data**

In `scripts/systems/save_manager.gd`, in `save_game()`, add after the `"weather"` line:

```gdscript
		"weather": WeatherManager.get_save_data(),
		"codex": CodexManager.get_save_data(),
```

- [ ] **Step 2: Add codex to load data**

In `scripts/systems/game_manager.gd`, in `_ready()`, add after the `WeatherManager.load_save_data` line:

```gdscript
		CodexManager.load_save_data(data.get("codex", {}))
```

- [ ] **Step 3: Commit**

```bash
git add scripts/systems/save_manager.gd scripts/systems/game_manager.gd
git commit -m "feat: add codex state to save/load system"
```
