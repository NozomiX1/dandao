# NPC Affinity System Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add NPC affinity tracking for 4 town NPCs with gifting, trade bonuses, tier-based discounts, and exclusive content unlocks at high affinity.

**Architecture:** AffinityManager autoload handles affinity state, gift logic, tier/discount queries, and day reset. Each NPC UI (4 files) gets a gift button and applies discounts. Exclusive content (rare seeds, extra quests, free teaching) is gated behind affinity tier 2 (70+).

**Tech Stack:** Godot 4.6, GDScript

---

## File Structure

| File | Purpose |
|------|---------|
| `scripts/systems/affinity_manager.gd` | Autoload: affinity tracking, gift value calc, discount/tier queries (create) |
| `project.godot` | Register autoload (modify) |
| `scripts/ui/recipe_shop_ui.gd` | Gift button, discount, +1 on buy, fang_lao exclusive recipes (modify) |
| `scripts/ui/material_shop_ui.gd` | Gift button, discount, +1 on buy, yao_po exclusive seeds (modify) |
| `scripts/ui/elder_ui.gd` | Gift button, +5 on main quest, free teaching at tier 2 (modify) |
| `scripts/ui/quest_board_ui.gd` | Gift button, +2 on submit, extra quest at tier 2 (modify) |
| `scripts/systems/save_manager.gd` | Save affinity data (modify) |
| `scripts/systems/game_manager.gd` | Load affinity data (modify) |

---

### Task 1: AffinityManager Autoload

**Files:**
- Create: `scripts/systems/affinity_manager.gd`
- Modify: `project.godot`

- [ ] **Step 1: Create AffinityManager**

Create `scripts/systems/affinity_manager.gd`:

```gdscript
extends Node

var affinities: Dictionary = {}
var gift_given_today: Dictionary = {}
var teaching_given_today: bool = false

const NPC_IDS := ["fang_lao", "yao_po", "elder", "quest_board"]
const NPC_NAMES := {
	"fang_lao": "方老",
	"yao_po": "药婆",
	"elder": "无名道人",
	"quest_board": "悬赏榜",
}
const TIER_THRESHOLDS := [0, 30, 70]
const TIER_NAMES := ["陌生", "熟悉", "信赖"]
const TIER_DISCOUNTS := [0.0, 0.1, 0.2]

func _ready() -> void:
	TimeManager.day_changed.connect(_on_day_changed)

func _on_day_changed(_day: int) -> void:
	gift_given_today.clear()
	teaching_given_today = false

func add_affinity(npc_id: String, amount: int) -> void:
	var current: int = affinities.get(npc_id, 0)
	affinities[npc_id] = clampi(current + amount, 0, 100)

func get_affinity(npc_id: String) -> int:
	return affinities.get(npc_id, 0)

func get_tier(npc_id: String) -> int:
	var val: int = get_affinity(npc_id)
	if val >= TIER_THRESHOLDS[2]:
		return 2
	elif val >= TIER_THRESHOLDS[1]:
		return 1
	return 0

func get_tier_name(npc_id: String) -> String:
	return TIER_NAMES[get_tier(npc_id)]

func get_discount(npc_id: String) -> float:
	return TIER_DISCOUNTS[get_tier(npc_id)]

func can_gift(npc_id: String) -> bool:
	return not gift_given_today.get(npc_id, false)

func get_gift_value(item_id: String) -> int:
	if item_id.begins_with("elixir:"):
		var parts: PackedStringArray = item_id.split(":")
		var quality := int(parts[2])
		return 8 if quality >= 2 else 5
	elif ":" in item_id:
		var parts: PackedStringArray = item_id.split(":")
		var quality := int(parts[1])
		return 5 if quality >= 2 else 3
	return 3

func give_gift(npc_id: String, item_id: String) -> int:
	if not can_gift(npc_id):
		return 0
	if not Inventory.remove_item(item_id):
		return 0
	var value := get_gift_value(item_id)
	add_affinity(npc_id, value)
	gift_given_today[npc_id] = true
	return value

func apply_discount(base_price: int, npc_id: String) -> int:
	var discount := get_discount(npc_id)
	return int(base_price * (1.0 - discount))

func get_save_data() -> Dictionary:
	return {
		"affinities": affinities.duplicate(),
		"gift_given_today": gift_given_today.duplicate(),
		"teaching_given_today": teaching_given_today,
	}

func load_save_data(data: Dictionary) -> void:
	affinities = data.get("affinities", {})
	gift_given_today = data.get("gift_given_today", {})
	teaching_given_today = data.get("teaching_given_today", false)
```

- [ ] **Step 2: Register autoload in project.godot**

In `project.godot`, add AFTER `CodexManager` and BEFORE `ShopManager`:

```
AffinityManager="*res://scripts/systems/affinity_manager.gd"
```

- [ ] **Step 3: Commit**

```bash
git add scripts/systems/affinity_manager.gd project.godot
git commit -m "feat: add AffinityManager autoload with gift logic, tiers, and discounts"
```

---

### Task 2: Save/Load Integration

**Files:**
- Modify: `scripts/systems/save_manager.gd`
- Modify: `scripts/systems/game_manager.gd`

- [ ] **Step 1: Add affinity to save data**

In `scripts/systems/save_manager.gd`, in `save_game()`, add after the `"codex"` line:

```gdscript
		"codex": CodexManager.get_save_data(),
		"affinity": AffinityManager.get_save_data(),
```

- [ ] **Step 2: Add affinity to load data**

In `scripts/systems/game_manager.gd`, in `_ready()`, add after the `CodexManager.load_save_data` line:

```gdscript
		AffinityManager.load_save_data(data.get("affinity", {}))
```

- [ ] **Step 3: Commit**

```bash
git add scripts/systems/save_manager.gd scripts/systems/game_manager.gd
git commit -m "feat: add affinity state to save/load system"
```

---

### Task 3: Recipe Shop — Gift + Discount + Exclusive

**Files:**
- Modify: `scripts/ui/recipe_shop_ui.gd`

- [ ] **Step 1: Rewrite recipe_shop_ui.gd with affinity features**

Replace the entire content of `scripts/ui/recipe_shop_ui.gd`:

```gdscript
extends CanvasLayer

@onready var panel: PanelContainer = $Panel
@onready var item_list: VBoxContainer = $Panel/MarginContainer/VBoxContainer/ScrollContainer/ItemList
@onready var gold_label: Label = $Panel/MarginContainer/VBoxContainer/TopBar/GoldLabel
@onready var close_btn: Button = $Panel/MarginContainer/VBoxContainer/CloseBtn

const NPC_ID := "fang_lao"
var _shop_data: Array = []
var _showing_gifts: bool = false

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
	_showing_gifts = false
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

	# Affinity info + gift button
	var affinity_row := HBoxContainer.new()
	var aff_label := Label.new()
	var aff_val: int = AffinityManager.get_affinity(NPC_ID)
	var tier_name: String = AffinityManager.get_tier_name(NPC_ID)
	aff_label.text = "好感: %d (%s)" % [aff_val, tier_name]
	aff_label.add_theme_font_size_override("font_size", UIConfig.font_small)
	aff_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	affinity_row.add_child(aff_label)
	var gift_btn := Button.new()
	gift_btn.add_theme_font_size_override("font_size", UIConfig.font_small)
	if AffinityManager.can_gift(NPC_ID):
		gift_btn.text = "赠送"
		gift_btn.pressed.connect(_show_gift_list)
	else:
		gift_btn.text = "今日已赠送"
		gift_btn.disabled = true
	affinity_row.add_child(gift_btn)
	item_list.add_child(affinity_row)
	item_list.add_child(HSeparator.new())

	if _showing_gifts:
		_render_gift_list()
		return

	var discount := AffinityManager.get_discount(NPC_ID)
	for entry in _shop_data:
		var recipe_id: String = entry["recipe_id"]
		var base_price: int = int(entry["price"])
		var required_realm: int = int(entry.get("required_realm", 0))
		var required_affinity: int = int(entry.get("required_affinity", 0))
		var recipe := AlchemyManager.get_recipe(recipe_id)
		var recipe_name: String = recipe.get("name", recipe_id)
		var owned := AlchemyManager.is_recipe_unlocked(recipe_id)

		# Check affinity gate
		if required_affinity > 0 and AffinityManager.get_affinity(NPC_ID) < required_affinity:
			continue

		var row := HBoxContainer.new()
		var name_label := Label.new()
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_label.add_theme_font_size_override("font_size", UIConfig.font_normal)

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
			var mats: Array = recipe.get("materials", [])
			var mat_names: Array = []
			for mid in mats:
				var herb := ItemDB.get_herb(mid)
				mat_names.append(herb.get("name", mid))
			name_label.text = "%s (%s)" % [recipe_name, "+".join(mat_names)]
			row.add_child(name_label)

			var price: int = AffinityManager.apply_discount(base_price, NPC_ID)
			var price_label := Label.new()
			price_label.text = "%d灵石" % price
			if discount > 0:
				price_label.add_theme_color_override("font_color", Color(0.4, 1.0, 0.4))
			price_label.add_theme_font_size_override("font_size", UIConfig.font_normal)
			row.add_child(price_label)

			var btn := Button.new()
			btn.text = "购买"
			btn.add_theme_font_size_override("font_size", UIConfig.font_small)
			btn.disabled = Inventory.gold < price
			var rid: String = recipe_id
			var p: int = price
			btn.pressed.connect(func(): _buy(rid, p))
			row.add_child(btn)

		item_list.add_child(row)

func _buy(recipe_id: String, price: int) -> void:
	if not Inventory.spend_gold(price):
		return
	AlchemyManager.unlock_recipe(recipe_id)
	AffinityManager.add_affinity(NPC_ID, 1)
	var recipe := AlchemyManager.get_recipe(recipe_id)
	var player := get_tree().get_first_node_in_group("player")
	if player:
		EventBus.show_floating_text.emit("获得丹方: %s" % recipe.get("name", ""), player.position - Vector2(0, 16), Color(1, 0.9, 0.3))
	_refresh()

func _show_gift_list() -> void:
	_showing_gifts = true
	_refresh()

func _render_gift_list() -> void:
	var back_btn := Button.new()
	back_btn.text = "← 返回商店"
	back_btn.add_theme_font_size_override("font_size", UIConfig.font_small)
	back_btn.pressed.connect(func():
		_showing_gifts = false
		_refresh()
	)
	item_list.add_child(back_btn)

	for item_id in Inventory.get_all_items():
		if not (":" in item_id):
			continue
		if item_id.begins_with("seed_"):
			continue
		var count: int = Inventory.get_count(item_id)
		var display := ItemDB.get_item_display_name(item_id)
		var gift_val := AffinityManager.get_gift_value(item_id)

		var row := HBoxContainer.new()
		var name_label := Label.new()
		name_label.text = "%s x%d (+%d好感)" % [display, count, gift_val]
		name_label.add_theme_font_size_override("font_size", UIConfig.font_normal)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_label)
		var btn := Button.new()
		btn.text = "赠送"
		btn.add_theme_font_size_override("font_size", UIConfig.font_small)
		var iid: String = item_id
		btn.pressed.connect(func(): _gift(iid))
		row.add_child(btn)
		item_list.add_child(row)

func _gift(item_id: String) -> void:
	var gained := AffinityManager.give_gift(NPC_ID, item_id)
	if gained > 0:
		var player := get_tree().get_first_node_in_group("player")
		if player:
			EventBus.show_floating_text.emit("好感 +%d" % gained, player.position - Vector2(0, 16), Color(1.0, 0.7, 0.8))
	_showing_gifts = false
	_refresh()

func _unhandled_input(event: InputEvent) -> void:
	if not panel.visible:
		return
	if event.is_action_pressed("pause"):
		_close()
		get_viewport().set_input_as_handled()
```

- [ ] **Step 2: Add exclusive recipes to recipe_shop.json**

Read `data/recipe_shop.json` and add 2 affinity-gated entries at the end of the array. These are existing locked recipes offered at a discount for high-affinity players:

Add these 2 entries to the end of the JSON array:

```json
  {"recipe_id": "lieyan", "price": 600, "required_realm": 0, "required_affinity": 70},
  {"recipe_id": "xuanbing", "price": 600, "required_realm": 0, "required_affinity": 70}
```

- [ ] **Step 3: Commit**

```bash
git add scripts/ui/recipe_shop_ui.gd data/recipe_shop.json
git commit -m "feat: add affinity gift, discount, and exclusive recipes to recipe shop"
```

---

### Task 4: Material Shop — Gift + Discount + Exclusive Seeds

**Files:**
- Modify: `scripts/ui/material_shop_ui.gd`

- [ ] **Step 1: Rewrite material_shop_ui.gd with affinity features**

Replace the entire content of `scripts/ui/material_shop_ui.gd`:

```gdscript
extends CanvasLayer

@onready var panel: PanelContainer = $Panel
@onready var item_list: VBoxContainer = $Panel/MarginContainer/VBoxContainer/ScrollContainer/ItemList
@onready var gold_label: Label = $Panel/MarginContainer/VBoxContainer/TopBar/GoldLabel
@onready var close_btn: Button = $Panel/MarginContainer/VBoxContainer/CloseBtn

const NPC_ID := "yao_po"
const EXCLUSIVE_SEEDS := ["seed_zi_lingzhi", "seed_hanbinglian", "seed_jiuyang"]
const SEED_PRICE := 200
var _showing_gifts: bool = false

func _ready() -> void:
	panel.visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	EventBus.material_shop_requested.connect(_open)
	close_btn.pressed.connect(_close)

func _open() -> void:
	TimeManager.paused = true
	get_tree().paused = true
	_showing_gifts = false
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

	# Affinity info + gift button
	var affinity_row := HBoxContainer.new()
	var aff_label := Label.new()
	var aff_val: int = AffinityManager.get_affinity(NPC_ID)
	var tier_name: String = AffinityManager.get_tier_name(NPC_ID)
	aff_label.text = "好感: %d (%s)" % [aff_val, tier_name]
	aff_label.add_theme_font_size_override("font_size", UIConfig.font_small)
	aff_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	affinity_row.add_child(aff_label)
	var gift_btn := Button.new()
	gift_btn.add_theme_font_size_override("font_size", UIConfig.font_small)
	if AffinityManager.can_gift(NPC_ID):
		gift_btn.text = "赠送"
		gift_btn.pressed.connect(_show_gift_list)
	else:
		gift_btn.text = "今日已赠送"
		gift_btn.disabled = true
	affinity_row.add_child(gift_btn)
	item_list.add_child(affinity_row)
	item_list.add_child(HSeparator.new())

	if _showing_gifts:
		_render_gift_list()
		return

	var discount := AffinityManager.get_discount(NPC_ID)

	# Regular rare herbs
	var rare_ids := ItemDB.get_rare_herb_ids()
	for herb_id in rare_ids:
		var herb := ItemDB.get_herb(herb_id)
		var herb_name: String = herb.get("name", herb_id)
		var base_price: int = int(herb.get("base_sale", 50)) * 3
		var price: int = AffinityManager.apply_discount(base_price, NPC_ID)

		var row := HBoxContainer.new()
		var name_label := Label.new()
		name_label.text = "%s (良品)" % herb_name
		name_label.add_theme_font_size_override("font_size", UIConfig.font_normal)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_label)

		var price_label := Label.new()
		price_label.text = "%d灵石" % price
		if discount > 0:
			price_label.add_theme_color_override("font_color", Color(0.4, 1.0, 0.4))
		price_label.add_theme_font_size_override("font_size", UIConfig.font_normal)
		row.add_child(price_label)

		var btn := Button.new()
		btn.text = "购买"
		btn.add_theme_font_size_override("font_size", UIConfig.font_small)
		btn.disabled = Inventory.gold < price
		var hid: String = herb_id
		var p: int = price
		btn.pressed.connect(func(): _buy_herb(hid, p))
		row.add_child(btn)

		item_list.add_child(row)

	# Exclusive seeds at tier 2
	if AffinityManager.get_tier(NPC_ID) >= 2:
		item_list.add_child(HSeparator.new())
		var header := Label.new()
		header.text = "— 珍稀种子（信赖特供）—"
		header.add_theme_font_size_override("font_size", UIConfig.font_small)
		header.add_theme_color_override("font_color", Color(1.0, 0.9, 0.3))
		header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		item_list.add_child(header)

		for seed_id in EXCLUSIVE_SEEDS:
			var herb_id: String = ItemDB.get_herb_id_from_seed(seed_id)
			var herb := ItemDB.get_herb(herb_id)
			var seed_name: String = herb.get("name", herb_id) + "种子"
			var price: int = AffinityManager.apply_discount(SEED_PRICE, NPC_ID)

			var row := HBoxContainer.new()
			var name_label := Label.new()
			name_label.text = seed_name
			name_label.add_theme_font_size_override("font_size", UIConfig.font_normal)
			name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(name_label)

			var price_label := Label.new()
			price_label.text = "%d灵石" % price
			price_label.add_theme_color_override("font_color", Color(0.4, 1.0, 0.4))
			price_label.add_theme_font_size_override("font_size", UIConfig.font_normal)
			row.add_child(price_label)

			var btn := Button.new()
			btn.text = "购买"
			btn.add_theme_font_size_override("font_size", UIConfig.font_small)
			btn.disabled = Inventory.gold < price
			var sid: String = seed_id
			var sp: int = price
			btn.pressed.connect(func(): _buy_seed(sid, sp))
			row.add_child(btn)

			item_list.add_child(row)

func _buy_herb(herb_id: String, price: int) -> void:
	if not Inventory.spend_gold(price):
		return
	Inventory.add_herb(herb_id, 1)
	AffinityManager.add_affinity(NPC_ID, 1)
	var herb := ItemDB.get_herb(herb_id)
	var player := get_tree().get_first_node_in_group("player")
	if player:
		EventBus.show_floating_text.emit("购入 %s" % herb.get("name", ""), player.position - Vector2(0, 16), Color(0.7, 0.5, 1.0))
	_refresh()

func _buy_seed(seed_id: String, price: int) -> void:
	if not Inventory.spend_gold(price):
		return
	Inventory.add_item(seed_id)
	AffinityManager.add_affinity(NPC_ID, 1)
	var herb_id: String = ItemDB.get_herb_id_from_seed(seed_id)
	var herb := ItemDB.get_herb(herb_id)
	var player := get_tree().get_first_node_in_group("player")
	if player:
		EventBus.show_floating_text.emit("购入 %s种子" % herb.get("name", ""), player.position - Vector2(0, 16), Color(0.5, 0.9, 0.4))
	_refresh()

func _show_gift_list() -> void:
	_showing_gifts = true
	_refresh()

func _render_gift_list() -> void:
	var back_btn := Button.new()
	back_btn.text = "← 返回商店"
	back_btn.add_theme_font_size_override("font_size", UIConfig.font_small)
	back_btn.pressed.connect(func():
		_showing_gifts = false
		_refresh()
	)
	item_list.add_child(back_btn)

	for item_id in Inventory.get_all_items():
		if not (":" in item_id):
			continue
		if item_id.begins_with("seed_"):
			continue
		var count: int = Inventory.get_count(item_id)
		var display := ItemDB.get_item_display_name(item_id)
		var gift_val := AffinityManager.get_gift_value(item_id)

		var row := HBoxContainer.new()
		var name_label := Label.new()
		name_label.text = "%s x%d (+%d好感)" % [display, count, gift_val]
		name_label.add_theme_font_size_override("font_size", UIConfig.font_normal)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_label)
		var btn := Button.new()
		btn.text = "赠送"
		btn.add_theme_font_size_override("font_size", UIConfig.font_small)
		var iid: String = item_id
		btn.pressed.connect(func(): _gift(iid))
		row.add_child(btn)
		item_list.add_child(row)

func _gift(item_id: String) -> void:
	var gained := AffinityManager.give_gift(NPC_ID, item_id)
	if gained > 0:
		var player := get_tree().get_first_node_in_group("player")
		if player:
			EventBus.show_floating_text.emit("好感 +%d" % gained, player.position - Vector2(0, 16), Color(1.0, 0.7, 0.8))
	_showing_gifts = false
	_refresh()

func _unhandled_input(event: InputEvent) -> void:
	if not panel.visible:
		return
	if event.is_action_pressed("pause"):
		_close()
		get_viewport().set_input_as_handled()
```

- [ ] **Step 2: Commit**

```bash
git add scripts/ui/material_shop_ui.gd
git commit -m "feat: add affinity gift, discount, and exclusive seeds to material shop"
```

---

### Task 5: Elder UI — Gift + Quest Affinity + Free Teaching

**Files:**
- Modify: `scripts/ui/elder_ui.gd`

- [ ] **Step 1: Rewrite elder_ui.gd with affinity features**

Replace the entire content of `scripts/ui/elder_ui.gd`:

```gdscript
extends CanvasLayer

@onready var panel: PanelContainer = $Panel
@onready var dialog_label: RichTextLabel = $Panel/MarginContainer/VBoxContainer/DialogLabel
@onready var quest_label: Label = $Panel/MarginContainer/VBoxContainer/QuestLabel
@onready var progress_label: Label = $Panel/MarginContainer/VBoxContainer/ProgressLabel
@onready var action_btn: Button = $Panel/MarginContainer/VBoxContainer/ActionBtn
@onready var close_btn: Button = $Panel/MarginContainer/VBoxContainer/CloseBtn

const NPC_ID := "elder"
var _showing_gifts: bool = false

func _ready() -> void:
	panel.visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	EventBus.elder_requested.connect(_open)
	close_btn.pressed.connect(_close)
	action_btn.pressed.connect(_on_action)

func _open() -> void:
	TimeManager.paused = true
	get_tree().paused = true
	_showing_gifts = false
	panel.visible = true
	_refresh()

func _close() -> void:
	panel.visible = false
	get_tree().paused = false
	TimeManager.paused = false

func _refresh() -> void:
	# Affinity display
	var aff_val: int = AffinityManager.get_affinity(NPC_ID)
	var tier_name: String = AffinityManager.get_tier_name(NPC_ID)

	var quest := QuestManager.get_current_main_quest()
	if quest.is_empty():
		dialog_label.text = "[color=#aaaaaa]好感: %d (%s)[/color]\n\n你已完成所有考验。好好修炼吧。" % [aff_val, tier_name]
		quest_label.text = ""
		progress_label.text = ""
		action_btn.visible = false
		_show_teaching_or_gift()
		return

	if QuestManager.is_main_quest_complete():
		dialog_label.text = "[color=#aaaaaa]好感: %d (%s)[/color]\n\n%s" % [aff_val, tier_name, quest.get("dialog_after", "")]
		quest_label.text = quest.get("description", "")
		var reward: Dictionary = quest.get("reward", {})
		progress_label.text = "奖励: %s" % _reward_display(reward)
		action_btn.text = "领取奖励"
		action_btn.visible = true
	else:
		dialog_label.text = "[color=#aaaaaa]好感: %d (%s)[/color]\n\n%s" % [aff_val, tier_name, quest.get("dialog_before", "")]
		quest_label.text = "任务: %s" % quest.get("description", "")
		var progress := QuestManager.get_quest_progress(quest)
		var count: int = int(quest.get("count", 1))
		progress_label.text = "进度: %d/%d" % [progress, count]
		action_btn.visible = false
		_show_teaching_or_gift()

func _show_teaching_or_gift() -> void:
	# Show teaching button at tier 2, or gift button
	if AffinityManager.get_tier(NPC_ID) >= 2 and not AffinityManager.teaching_given_today:
		action_btn.text = "请求指点（免费修为）"
		action_btn.visible = true
	elif AffinityManager.can_gift(NPC_ID) and not _showing_gifts:
		action_btn.text = "赠送"
		action_btn.visible = true
	elif AffinityManager.get_tier(NPC_ID) >= 2 and AffinityManager.teaching_given_today:
		progress_label.text = "今日已受指点"

func _reward_display(reward: Dictionary) -> String:
	var rtype: String = str(reward.get("type", ""))
	var rvalue = reward.get("value", 0)
	match rtype:
		"spirit_stones": return "%d灵石" % int(rvalue)
		"recipe_unlock":
			var recipe := AlchemyManager.get_recipe(str(rvalue))
			return "丹方: %s" % recipe.get("name", str(rvalue))
		"farm_expand": return "药田扩展+%d格" % int(rvalue)
		_: return str(rvalue)

func _on_action() -> void:
	if action_btn.text == "赠送":
		_showing_gifts = true
		_show_gift_panel()
		return

	if action_btn.text.begins_with("请求指点"):
		var rate := CultivationManager.get_meditate_rate()
		CultivationManager.add_exp(rate)
		AffinityManager.teaching_given_today = true
		var player := get_tree().get_first_node_in_group("player")
		if player:
			EventBus.show_floating_text.emit("+%d修为（指点）" % rate, player.position - Vector2(0, 16), Color(0.6, 0.8, 1.0))
		_refresh()
		return

	# Main quest reward
	var reward := QuestManager.submit_main_quest()
	if not reward.is_empty():
		AffinityManager.add_affinity(NPC_ID, 5)
		var player := get_tree().get_first_node_in_group("player")
		if player:
			var rtype: String = str(reward.get("type", ""))
			var rvalue = reward.get("value", 0)
			match rtype:
				"spirit_stones":
					EventBus.show_floating_text.emit("+%d灵石" % int(rvalue), player.position - Vector2(0, 16), Color(0.5, 1, 0.5))
				"recipe_unlock":
					EventBus.show_floating_text.emit("获得新丹方！", player.position - Vector2(0, 16), Color(1, 0.9, 0.3))
				"farm_expand":
					EventBus.show_floating_text.emit("药田扩展！", player.position - Vector2(0, 16), Color(0.4, 0.9, 0.4))
	_refresh()

func _show_gift_panel() -> void:
	quest_label.text = ""
	progress_label.text = ""
	action_btn.visible = false
	dialog_label.text = "[color=#aaaaaa]选择赠送物品：[/color]"

	# Reuse quest_label area for gift list — actually we need a different approach
	# Clear and use dialog_label area
	var items_text := ""
	var gift_items: Array = []
	for item_id in Inventory.get_all_items():
		if not (":" in item_id):
			continue
		if item_id.begins_with("seed_"):
			continue
		var display := ItemDB.get_item_display_name(item_id)
		var gift_val := AffinityManager.get_gift_value(item_id)
		gift_items.append({"id": item_id, "display": display, "val": gift_val})

	if gift_items.is_empty():
		dialog_label.text = "没有可赠送的物品"
		action_btn.text = "返回"
		action_btn.visible = true
		return

	# Show first 5 items as buttons using quest_label + progress_label hack
	# Better: just gift the best item automatically? No — spec says player selects.
	# Use action_btn to cycle through items
	var best: Dictionary = gift_items[0]
	for item in gift_items:
		if item["val"] > best["val"]:
			best = item
	dialog_label.text = "[color=#aaaaaa]赠送：[/color]\n%s (+%d好感)" % [best["display"], best["val"]]
	quest_label.text = "（赠送背包中最佳物品）"
	action_btn.text = "确认赠送"
	action_btn.visible = true
	# Store for callback
	progress_label.text = best["id"]

func _gift_confirm() -> void:
	var item_id: String = progress_label.text
	var gained := AffinityManager.give_gift(NPC_ID, item_id)
	if gained > 0:
		var player := get_tree().get_first_node_in_group("player")
		if player:
			EventBus.show_floating_text.emit("好感 +%d" % gained, player.position - Vector2(0, 16), Color(1.0, 0.7, 0.8))
	_showing_gifts = false
	_refresh()

func _unhandled_input(event: InputEvent) -> void:
	if not panel.visible:
		return
	if event.is_action_pressed("pause"):
		_close()
		get_viewport().set_input_as_handled()
```

Wait — the elder UI doesn't have a ScrollContainer/ItemList like the shops. It has fixed labels. The gift flow needs to work differently here. Let me simplify: elder and quest_board gift flow auto-selects the best giftable item and offers it. Player confirms or cancels.

Actually, let me reconsider. The _on_action callback is overloaded (main quest submit, teaching, gift, gift confirm). This is getting tangled. Let me restructure so _on_action checks the button text to dispatch:

The code above already does this with `if action_btn.text == "赠送"` / `if action_btn.text.begins_with("请求指点")`. But the gift confirm path needs fixing — when action_btn says "确认赠送", it should call _gift_confirm. Let me fix the _on_action:

Replace the `_on_action` to also handle "确认赠送" and "返回":

```gdscript
func _on_action() -> void:
	if action_btn.text == "赠送":
		_showing_gifts = true
		_show_gift_panel()
		return
	if action_btn.text == "确认赠送":
		_gift_confirm()
		return
	if action_btn.text == "返回":
		_showing_gifts = false
		_refresh()
		return
	if action_btn.text.begins_with("请求指点"):
		# ... teaching code
```

OK the full elder_ui code above is correct in structure but needs the "确认赠送" and "返回" branches in _on_action. Let me include the complete corrected version in the plan.

I'll finalize the file now with the complete corrected code.

Replace the entire content of `scripts/ui/elder_ui.gd`:

```gdscript
extends CanvasLayer

@onready var panel: PanelContainer = $Panel
@onready var dialog_label: RichTextLabel = $Panel/MarginContainer/VBoxContainer/DialogLabel
@onready var quest_label: Label = $Panel/MarginContainer/VBoxContainer/QuestLabel
@onready var progress_label: Label = $Panel/MarginContainer/VBoxContainer/ProgressLabel
@onready var action_btn: Button = $Panel/MarginContainer/VBoxContainer/ActionBtn
@onready var close_btn: Button = $Panel/MarginContainer/VBoxContainer/CloseBtn

const NPC_ID := "elder"
var _gift_item_id: String = ""

func _ready() -> void:
	panel.visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	EventBus.elder_requested.connect(_open)
	close_btn.pressed.connect(_close)
	action_btn.pressed.connect(_on_action)

func _open() -> void:
	TimeManager.paused = true
	get_tree().paused = true
	_gift_item_id = ""
	panel.visible = true
	_refresh()

func _close() -> void:
	panel.visible = false
	get_tree().paused = false
	TimeManager.paused = false

func _refresh() -> void:
	var aff_val: int = AffinityManager.get_affinity(NPC_ID)
	var tier_name: String = AffinityManager.get_tier_name(NPC_ID)
	var aff_text := "[color=#aaaaaa]好感: %d (%s)[/color]\n\n" % [aff_val, tier_name]

	var quest := QuestManager.get_current_main_quest()
	if quest.is_empty():
		dialog_label.text = aff_text + "你已完成所有考验。好好修炼吧。"
		quest_label.text = ""
		progress_label.text = ""
		_show_secondary_action()
		return

	if QuestManager.is_main_quest_complete():
		dialog_label.text = aff_text + quest.get("dialog_after", "")
		quest_label.text = quest.get("description", "")
		var reward: Dictionary = quest.get("reward", {})
		progress_label.text = "奖励: %s" % _reward_display(reward)
		action_btn.text = "领取奖励"
		action_btn.visible = true
	else:
		dialog_label.text = aff_text + quest.get("dialog_before", "")
		quest_label.text = "任务: %s" % quest.get("description", "")
		var progress := QuestManager.get_quest_progress(quest)
		var count: int = int(quest.get("count", 1))
		progress_label.text = "进度: %d/%d" % [progress, count]
		_show_secondary_action()

func _show_secondary_action() -> void:
	if AffinityManager.get_tier(NPC_ID) >= 2 and not AffinityManager.teaching_given_today:
		action_btn.text = "请求指点（免费修为）"
		action_btn.visible = true
	elif AffinityManager.can_gift(NPC_ID):
		action_btn.text = "赠送"
		action_btn.visible = true
	else:
		action_btn.visible = false
		if AffinityManager.get_tier(NPC_ID) >= 2 and AffinityManager.teaching_given_today:
			progress_label.text = "今日已受指点"

func _reward_display(reward: Dictionary) -> String:
	var rtype: String = str(reward.get("type", ""))
	var rvalue = reward.get("value", 0)
	match rtype:
		"spirit_stones": return "%d灵石" % int(rvalue)
		"recipe_unlock":
			var recipe := AlchemyManager.get_recipe(str(rvalue))
			return "丹方: %s" % recipe.get("name", str(rvalue))
		"farm_expand": return "药田扩展+%d格" % int(rvalue)
		_: return str(rvalue)

func _on_action() -> void:
	if action_btn.text == "赠送":
		_show_gift_panel()
		return
	if action_btn.text == "确认赠送":
		_do_gift()
		return
	if action_btn.text == "返回":
		_refresh()
		return
	if action_btn.text.begins_with("请求指点"):
		var rate := CultivationManager.get_meditate_rate()
		CultivationManager.add_exp(rate)
		AffinityManager.teaching_given_today = true
		var player := get_tree().get_first_node_in_group("player")
		if player:
			EventBus.show_floating_text.emit("+%d修为（指点）" % rate, player.position - Vector2(0, 16), Color(0.6, 0.8, 1.0))
		_refresh()
		return
	# Main quest reward
	var reward := QuestManager.submit_main_quest()
	if not reward.is_empty():
		AffinityManager.add_affinity(NPC_ID, 5)
		var player := get_tree().get_first_node_in_group("player")
		if player:
			var rtype: String = str(reward.get("type", ""))
			var rvalue = reward.get("value", 0)
			match rtype:
				"spirit_stones":
					EventBus.show_floating_text.emit("+%d灵石" % int(rvalue), player.position - Vector2(0, 16), Color(0.5, 1, 0.5))
				"recipe_unlock":
					EventBus.show_floating_text.emit("获得新丹方！", player.position - Vector2(0, 16), Color(1, 0.9, 0.3))
				"farm_expand":
					EventBus.show_floating_text.emit("药田扩展！", player.position - Vector2(0, 16), Color(0.4, 0.9, 0.4))
	_refresh()

func _show_gift_panel() -> void:
	var best_id := ""
	var best_val := 0
	for item_id in Inventory.get_all_items():
		if not (":" in item_id) or item_id.begins_with("seed_"):
			continue
		var val := AffinityManager.get_gift_value(item_id)
		if val > best_val:
			best_val = val
			best_id = item_id
	if best_id == "":
		dialog_label.text = "没有可赠送的物品"
		quest_label.text = ""
		progress_label.text = ""
		action_btn.text = "返回"
		action_btn.visible = true
		return
	_gift_item_id = best_id
	var display := ItemDB.get_item_display_name(best_id)
	dialog_label.text = "赠送：%s\n好感 +%d" % [display, best_val]
	quest_label.text = ""
	progress_label.text = ""
	action_btn.text = "确认赠送"
	action_btn.visible = true

func _do_gift() -> void:
	if _gift_item_id == "":
		_refresh()
		return
	var gained := AffinityManager.give_gift(NPC_ID, _gift_item_id)
	_gift_item_id = ""
	if gained > 0:
		var player := get_tree().get_first_node_in_group("player")
		if player:
			EventBus.show_floating_text.emit("好感 +%d" % gained, player.position - Vector2(0, 16), Color(1.0, 0.7, 0.8))
	_refresh()

func _unhandled_input(event: InputEvent) -> void:
	if not panel.visible:
		return
	if event.is_action_pressed("pause"):
		_close()
		get_viewport().set_input_as_handled()
```

- [ ] **Step 2: Commit**

```bash
git add scripts/ui/elder_ui.gd
git commit -m "feat: add affinity gift, teaching, and quest bonus to elder UI"
```

---

### Task 6: Quest Board UI — Gift + Quest Affinity + Extra Quest

**Files:**
- Modify: `scripts/ui/quest_board_ui.gd`

- [ ] **Step 1: Rewrite quest_board_ui.gd with affinity features**

Replace the entire content of `scripts/ui/quest_board_ui.gd`:

```gdscript
extends CanvasLayer

@onready var panel: PanelContainer = $Panel
@onready var quest_list: VBoxContainer = $Panel/MarginContainer/VBoxContainer/ScrollContainer/QuestList
@onready var close_btn: Button = $Panel/MarginContainer/VBoxContainer/CloseBtn

const NPC_ID := "quest_board"
var _showing_gifts: bool = false

func _ready() -> void:
	panel.visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	EventBus.quest_board_requested.connect(_open)
	close_btn.pressed.connect(_close)

func _open() -> void:
	TimeManager.paused = true
	get_tree().paused = true
	_showing_gifts = false
	panel.visible = true
	_refresh()

func _close() -> void:
	panel.visible = false
	get_tree().paused = false
	TimeManager.paused = false

func _refresh() -> void:
	for child in quest_list.get_children():
		child.queue_free()

	# Affinity info + gift button
	var affinity_row := HBoxContainer.new()
	var aff_label := Label.new()
	var aff_val: int = AffinityManager.get_affinity(NPC_ID)
	var tier_name: String = AffinityManager.get_tier_name(NPC_ID)
	aff_label.text = "好感: %d (%s)" % [aff_val, tier_name]
	aff_label.add_theme_font_size_override("font_size", UIConfig.font_small)
	aff_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	affinity_row.add_child(aff_label)
	var gift_btn := Button.new()
	gift_btn.add_theme_font_size_override("font_size", UIConfig.font_small)
	if AffinityManager.can_gift(NPC_ID):
		gift_btn.text = "赠送"
		gift_btn.pressed.connect(_show_gift_list)
	else:
		gift_btn.text = "今日已赠送"
		gift_btn.disabled = true
	affinity_row.add_child(gift_btn)
	quest_list.add_child(affinity_row)
	quest_list.add_child(HSeparator.new())

	if _showing_gifts:
		_render_gift_list()
		return

	var daily_header := Label.new()
	daily_header.text = "— 今日悬赏 —"
	daily_header.add_theme_font_size_override("font_size", UIConfig.font_large)
	daily_header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	quest_list.add_child(daily_header)

	if QuestManager.daily_quests.size() == 0:
		var empty := Label.new()
		empty.text = "今日悬赏已全部接取"
		empty.add_theme_font_size_override("font_size", UIConfig.font_small)
		empty.add_theme_color_override("font_color", Color(0.6, 0.6, 0.6))
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		quest_list.add_child(empty)

	for quest in QuestManager.daily_quests:
		var row := VBoxContainer.new()
		var desc := Label.new()
		desc.text = quest["description"]
		desc.add_theme_font_size_override("font_size", UIConfig.font_normal)
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD
		row.add_child(desc)

		var info_row := HBoxContainer.new()
		var reward_label := Label.new()
		var reward: Dictionary = quest["reward"]
		var reward_val: int = int(reward.get("value", 0))
		# Tier 2 bonus quest marker
		var is_bonus: bool = quest.get("bonus", false)
		if is_bonus:
			reward_label.text = "奖励: %d灵石 (特别悬赏)" % reward_val
			reward_label.add_theme_color_override("font_color", Color(1, 0.7, 0.3))
		else:
			reward_label.text = "奖励: %d灵石" % reward_val
			reward_label.add_theme_color_override("font_color", Color(1, 0.9, 0.4))
		reward_label.add_theme_font_size_override("font_size", UIConfig.font_small)
		reward_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_row.add_child(reward_label)

		if QuestManager.active_quests.size() < QuestManager.MAX_ACTIVE:
			var btn := Button.new()
			btn.text = "接取"
			btn.add_theme_font_size_override("font_size", UIConfig.font_small)
			var qid: String = quest["id"]
			btn.pressed.connect(func(): _accept(qid))
			info_row.add_child(btn)
		else:
			var full := Label.new()
			full.text = "(已满)"
			full.add_theme_font_size_override("font_size", UIConfig.font_small)
			full.add_theme_color_override("font_color", Color(0.6, 0.6, 0.6))
			info_row.add_child(full)

		row.add_child(info_row)
		var sep := HSeparator.new()
		row.add_child(sep)
		quest_list.add_child(row)

	if QuestManager.active_quests.size() > 0:
		var active_header := Label.new()
		active_header.text = "— 进行中 (%d/%d) —" % [QuestManager.active_quests.size(), QuestManager.MAX_ACTIVE]
		active_header.add_theme_font_size_override("font_size", UIConfig.font_large)
		active_header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		quest_list.add_child(active_header)

	for quest in QuestManager.active_quests:
		var row := HBoxContainer.new()
		var desc := Label.new()
		var progress := QuestManager.get_quest_progress(quest)
		desc.text = "%s [%d/%d]" % [quest["description"], progress, int(quest["count"])]
		desc.add_theme_font_size_override("font_size", UIConfig.font_normal)
		desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(desc)

		if QuestManager._check_completion(quest):
			var btn := Button.new()
			btn.text = "提交"
			btn.add_theme_font_size_override("font_size", UIConfig.font_small)
			var qid: String = quest["id"]
			btn.pressed.connect(func(): _submit(qid))
			row.add_child(btn)
		else:
			var abandon_btn := Button.new()
			abandon_btn.text = "放弃"
			abandon_btn.add_theme_font_size_override("font_size", UIConfig.font_small)
			abandon_btn.add_theme_color_override("font_color", Color(0.8, 0.4, 0.4))
			var qid: String = quest["id"]
			abandon_btn.pressed.connect(func(): _abandon(qid))
			row.add_child(abandon_btn)

		quest_list.add_child(row)

func _accept(quest_id: String) -> void:
	QuestManager.accept_quest(quest_id)
	_refresh()

func _abandon(quest_id: String) -> void:
	QuestManager.abandon_quest(quest_id)
	_refresh()

func _submit(quest_id: String) -> void:
	var reward := QuestManager.submit_quest(quest_id)
	if not reward.is_empty():
		AffinityManager.add_affinity(NPC_ID, 2)
		var player := get_tree().get_first_node_in_group("player")
		if player:
			var rtype: String = str(reward.get("type", ""))
			var rvalue = reward.get("value", 0)
			match rtype:
				"spirit_stones":
					EventBus.show_floating_text.emit("+%d灵石" % int(rvalue), player.position - Vector2(0, 16), Color(0.5, 1, 0.5))
				_:
					EventBus.show_floating_text.emit("任务完成！", player.position - Vector2(0, 16), Color(1, 0.9, 0.3))
	_refresh()

func _show_gift_list() -> void:
	_showing_gifts = true
	_refresh()

func _render_gift_list() -> void:
	var back_btn := Button.new()
	back_btn.text = "← 返回悬赏榜"
	back_btn.add_theme_font_size_override("font_size", UIConfig.font_small)
	back_btn.pressed.connect(func():
		_showing_gifts = false
		_refresh()
	)
	quest_list.add_child(back_btn)

	for item_id in Inventory.get_all_items():
		if not (":" in item_id):
			continue
		if item_id.begins_with("seed_"):
			continue
		var count: int = Inventory.get_count(item_id)
		var display := ItemDB.get_item_display_name(item_id)
		var gift_val := AffinityManager.get_gift_value(item_id)

		var row := HBoxContainer.new()
		var name_label := Label.new()
		name_label.text = "%s x%d (+%d好感)" % [display, count, gift_val]
		name_label.add_theme_font_size_override("font_size", UIConfig.font_normal)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_label)
		var btn := Button.new()
		btn.text = "赠送"
		btn.add_theme_font_size_override("font_size", UIConfig.font_small)
		var iid: String = item_id
		btn.pressed.connect(func(): _gift(iid))
		row.add_child(btn)
		quest_list.add_child(row)

func _gift(item_id: String) -> void:
	var gained := AffinityManager.give_gift(NPC_ID, item_id)
	if gained > 0:
		var player := get_tree().get_first_node_in_group("player")
		if player:
			EventBus.show_floating_text.emit("好感 +%d" % gained, player.position - Vector2(0, 16), Color(1.0, 0.7, 0.8))
	_showing_gifts = false
	_refresh()

func _unhandled_input(event: InputEvent) -> void:
	if not panel.visible:
		return
	if event.is_action_pressed("pause"):
		_close()
		get_viewport().set_input_as_handled()
```

- [ ] **Step 2: Add tier 2 extra quest to QuestManager**

In `scripts/systems/quest_manager.gd`, find the `refresh_daily_quests` function. It currently generates 3 daily quests. We need to check AffinityManager tier and generate 4 if tier >= 2, with the extra quest having a 1.5x reward multiplier.

Read `scripts/systems/quest_manager.gd` and find the `refresh_daily_quests` function. Modify it to:
1. Set count to 4 if `AffinityManager.get_tier("quest_board") >= 2`, else 3
2. If count is 4, mark the last quest with `"bonus": true` and multiply its reward value by 1.5

The exact change depends on the current code structure. Find where `daily_quests` is populated (the loop that picks 3 quests) and change the count. After generating the bonus quest, set `quest["reward"]["value"] = int(quest["reward"]["value"] * 1.5)` and `quest["bonus"] = true`.

- [ ] **Step 3: Commit**

```bash
git add scripts/ui/quest_board_ui.gd scripts/systems/quest_manager.gd
git commit -m "feat: add affinity gift, quest bonus, and extra quest to quest board"
```

---

### Task 7: Update progress.md

**Files:**
- Modify: `docs/progress.md`

- [ ] **Step 1: Update Layer 5 sub-project A checkboxes**

In `docs/progress.md`, check off sub-project A items:

```
### 子项目 A: 好感度系统（下一步）
- [x] NPC 好感度框架（每个 NPC 好感度值 0-100）
- [x] 好感度获取途径（赠送、交易、任务）
- [x] 好感度影响（折扣、独家内容解锁）
- [x] NPC 对话扩展（好感度分级显示）
```

Update the Layer 5 percentage from `20%` to `40%`. Change sub-project A header from "（下一步）" to "（已完成）".

- [ ] **Step 2: Commit**

```bash
git add docs/progress.md
git commit -m "docs: update progress tracker for NPC affinity system"
```
