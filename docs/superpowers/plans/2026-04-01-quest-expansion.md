# 子项目 B：委托任务扩展 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add timed quests, NPC-exclusive commissions with a new slay_beast type, fix main_03 bug, and clean up dead code.

**Architecture:** Extend QuestManager with deadline tracking and NPC quest generation from a new data file. Add beast_defeated signal to EventBus, emitted by BattleManager on victory. Quest board UI gains deadline display and NPC quest styling.

**Tech Stack:** Godot 4.6, GDScript, JSON data files

---

### Task 1: Fix main_03 bug (gather_herb → deliver_herb)

**Files:**
- Modify: `data/main_quests.json:23-32`

- [ ] **Step 1: Fix the quest type**

In `data/main_quests.json`, change main_03's type from `"gather_herb"` to `"deliver_herb"` and add `min_quality` field:

```json
  {
    "id": "main_03",
    "description": "采集3株紫灵芝",
    "type": "deliver_herb",
    "target": "zi_lingzhi",
    "min_quality": 0,
    "count": 3,
    "reward": {"type": "spirit_stones", "value": 500},
    "dialog_before": "灵山之中有奇草，可愿为老夫寻来？",
    "dialog_after": "好，这是你的报酬。"
  }
```

- [ ] **Step 2: Verify in editor**

Open Godot, start a game, advance to main_03. Confirm the quest shows up in elder UI and can be submitted when player has 3 紫灵芝 in inventory.

- [ ] **Step 3: Commit**

```bash
git add data/main_quests.json
git commit -m "fix: change main_03 type from gather_herb to deliver_herb

gather_herb had no handler in QuestManager, making the quest
impossible to complete."
```

---

### Task 2: Delete herb_shop_ui.gd dead code

**Files:**
- Delete: `scripts/ui/herb_shop_ui.gd`
- Delete: `scripts/ui/herb_shop_ui.gd.uid` (if exists)
- Modify: `scripts/systems/event_bus.gd:13-14` (remove herb_shop_requested signal)

- [ ] **Step 1: Delete the files**

```bash
rm scripts/ui/herb_shop_ui.gd
rm -f scripts/ui/herb_shop_ui.gd.uid
```

- [ ] **Step 2: Remove the signal from EventBus**

In `scripts/systems/event_bus.gd`, delete lines 13-14:

```gdscript
@warning_ignore("unused_signal")
signal herb_shop_requested
```

- [ ] **Step 3: Verify no remaining references in GDScript files**

```bash
grep -r "herb_shop_requested" scripts/ scenes/
```

Expected: no results (docs/ references are fine to leave).

- [ ] **Step 4: Commit**

```bash
git add -u scripts/ui/herb_shop_ui.gd scripts/systems/event_bus.gd
git rm --cached scripts/ui/herb_shop_ui.gd.uid 2>/dev/null; true
git commit -m "chore: remove dead herb_shop_ui.gd and herb_shop_requested signal

Signal was never emitted; UI was unreachable. Material shop (yao_po)
handles herb purchasing instead."
```

---

### Task 3: Add beast_defeated signal and emit on victory

**Files:**
- Modify: `scripts/systems/event_bus.gd` (add signal)
- Modify: `scripts/systems/battle_manager.gd:199-206` (emit on victory)

- [ ] **Step 1: Add beast_defeated signal to EventBus**

In `scripts/systems/event_bus.gd`, add after the `battle_ended` signal (line 42):

```gdscript
@warning_ignore("unused_signal")
signal beast_defeated(beast_id: String)
```

- [ ] **Step 2: Emit beast_defeated in BattleManager on victory**

In `scripts/systems/battle_manager.gd`, in `_check_enemy_dead()` at line 205, add the emit before `battle_over.emit`:

```gdscript
func _check_enemy_dead() -> void:
	if enemy_hp <= 0:
		enemy_hp = 0
		state = State.VICTORY
		var rewards := _calc_rewards()
		_grant_rewards(rewards)
		EventBus.beast_defeated.emit(enemy_id)
		battle_over.emit(true, rewards)
		EventBus.battle_ended.emit(true)
	else:
		_start_enemy_turn()
```

- [ ] **Step 3: Commit**

```bash
git add scripts/systems/event_bus.gd scripts/systems/battle_manager.gd
git commit -m "feat: add beast_defeated signal emitted on battle victory

Carries beast_id for quest tracking of slay_beast type quests."
```

---

### Task 4: Add deadline_days to daily quest pool

**Files:**
- Modify: `data/daily_quest_pool.json`

- [ ] **Step 1: Add deadline_days to each template**

Replace the full content of `data/daily_quest_pool.json`:

```json
[
  {
    "type": "deliver_herb",
    "herb_pool": ["qingzhi", "chiyan", "yuehua", "houtu", "jinfeng"],
    "count_range": [2, 5],
    "min_quality": 0,
    "reward_range": [30, 80],
    "deadline_days": 2,
    "description_template": "交付{count}株{herb_name}（{quality}以上）"
  },
  {
    "type": "deliver_elixir",
    "recipe_pool": ["peiyuan", "cuihuo", "shengxi", "runze", "gutu"],
    "count_range": [1, 3],
    "min_quality": 0,
    "reward_range": [50, 100],
    "deadline_days": 3,
    "description_template": "交付{count}颗{elixir_name}（{quality}以上）"
  },
  {
    "type": "gather_rare",
    "herb_pool": ["zi_lingzhi", "hanbinglian", "jiuyang"],
    "count_range": [1, 2],
    "reward_range": [60, 100],
    "deadline_days": 4,
    "description_template": "采集{count}株{herb_name}"
  }
]
```

- [ ] **Step 2: Commit**

```bash
git add data/daily_quest_pool.json
git commit -m "feat: add deadline_days to daily quest pool templates"
```

---

### Task 5: Create NPC quest pool data file

**Files:**
- Create: `data/npc_quest_pool.json`

- [ ] **Step 1: Create the data file**

Create `data/npc_quest_pool.json`:

```json
{
  "fang_lao": {
    "required_affinity": 30,
    "spawn_chance": 0.5,
    "templates": [
      {
        "type": "deliver_elixir",
        "recipe_pool": ["peiyuan", "cuihuo", "shengxi", "ningshen"],
        "count_range": [1, 2],
        "min_quality": 1,
        "deadline_days": 3,
        "reward_range": [80, 150],
        "bonus_reward": {"type": "recipe_fragment", "count": 1}
      }
    ]
  },
  "yao_po": {
    "required_affinity": 30,
    "spawn_chance": 0.5,
    "templates": [
      {
        "type": "deliver_herb",
        "herb_pool": ["qingzhi", "chiyan", "yuehua", "houtu", "jinfeng"],
        "count_range": [2, 4],
        "min_quality": 0,
        "deadline_days": 2,
        "reward_range": [50, 100],
        "bonus_reward": {"type": "rare_seed", "pool": ["seed_zi_lingzhi", "seed_hanbinglian", "seed_jiuyang"], "count": 1}
      }
    ]
  },
  "elder": {
    "required_affinity": 30,
    "spawn_chance": 0.5,
    "templates": [
      {
        "type": "slay_beast",
        "beast_pool": ["hanbinglang", "chiyanhu", "cuiyu_qilin"],
        "count_range": [1, 2],
        "deadline_days": 4,
        "reward_range": [100, 200],
        "bonus_reward": {"type": "cultivation_exp", "amount_range": [500, 1000]}
      }
    ]
  }
}
```

- [ ] **Step 2: Commit**

```bash
git add data/npc_quest_pool.json
git commit -m "feat: add NPC-exclusive quest pool data file

Three NPCs (fang_lao, yao_po, elder) with affinity-gated templates."
```

---

### Task 6: Extend QuestManager with deadline + NPC quest logic

**Files:**
- Modify: `scripts/systems/quest_manager.gd`

This is the core logic task. Changes:
1. Load NPC quest pool data
2. Generate NPC quests during daily refresh
3. Track deadline countdowns
4. Handle slay_beast type in completion/progress
5. Handle bonus_reward in grant_reward
6. Connect beast_defeated signal

- [ ] **Step 1: Add NPC pool loading and new state vars**

In `scripts/systems/quest_manager.gd`, add `npc_quest_pool` var and `npc_quests` list after line 8:

```gdscript
var npc_quest_pool: Dictionary = {}
var npc_quests: Array = []
```

In `_load_data()`, add after line 27:

```gdscript
	var f3 := FileAccess.open("res://data/npc_quest_pool.json", FileAccess.READ)
	npc_quest_pool = JSON.parse_string(f3.get_as_text())
```

- [ ] **Step 2: Connect beast_defeated signal**

In `_ready()`, add after line 16:

```gdscript
	EventBus.beast_defeated.connect(_on_beast_defeated)
```

- [ ] **Step 3: Add _on_beast_defeated handler**

Add after `_on_level_up` (after line 273):

```gdscript
func _on_beast_defeated(beast_id: String) -> void:
	for quest in active_quests:
		if quest["type"] == "slay_beast" and quest["target"] == beast_id:
			_gather_progress[quest["id"]] = _gather_progress.get(quest["id"], 0) + 1
```

- [ ] **Step 4: Add deadline_days to _generate_from_template**

In `_generate_from_template`, add after `quest["min_quality"]` assignment (after line 53):

```gdscript
	if t.has("deadline_days"):
		quest["deadline_days"] = int(t["deadline_days"])
		quest["days_remaining"] = int(t["deadline_days"])
```

- [ ] **Step 5: Add slay_beast description generation**

In `_generate_from_template`, add a new match branch after the `"gather_rare"` branch (after line 78):

```gdscript
		"slay_beast":
			var pool: Array = t["beast_pool"]
			var beast_id: String = pool[randi() % pool.size()]
			quest["target"] = beast_id
			var beast := BattleManager.get_beast(beast_id)
			var beast_name: String = beast.get("name", beast_id)
			quest["description"] = "击败%d只%s" % [quest["count"], beast_name]
```

- [ ] **Step 6: Add NPC quest generation in refresh_daily_quests**

In `refresh_daily_quests()`, add after the existing `for` loop (after line 42), before the closing of the function:

```gdscript
	npc_quests.clear()
	var npc_index := 0
	for npc_id in npc_quest_pool:
		var pool_data: Dictionary = npc_quest_pool[npc_id]
		var required_aff: int = int(pool_data.get("required_affinity", 30))
		if AffinityManager.get_affinity(npc_id) < required_aff:
			continue
		var chance: float = float(pool_data.get("spawn_chance", 0.5))
		if randf() > chance:
			continue
		var templates: Array = pool_data.get("templates", [])
		if templates.is_empty():
			continue
		var t: Dictionary = templates[randi() % templates.size()]
		var quest := _generate_from_template(t, 100 + npc_index)
		quest["npc_id"] = npc_id
		var npc_name: String = AffinityManager.NPC_NAMES.get(npc_id, npc_id)
		quest["description"] = "[%s] %s" % [npc_name, quest["description"]]
		if t.has("bonus_reward"):
			quest["bonus_reward"] = t["bonus_reward"]
		npc_quests.append(quest)
		npc_index += 1
```

- [ ] **Step 7: Add deadline countdown in _on_day_changed**

Replace `_on_day_changed` (line 264):

```gdscript
func _on_day_changed(_day: int) -> void:
	var expired: Array = []
	for quest in active_quests:
		if quest.has("days_remaining"):
			quest["days_remaining"] = int(quest["days_remaining"]) - 1
			if int(quest["days_remaining"]) <= 0:
				expired.append(quest["id"])
	for quest_id in expired:
		abandon_quest(quest_id)
	refresh_daily_quests()
```

- [ ] **Step 8: Add slay_beast to _check_completion**

In `_check_completion`, add a new match branch after `"gather_rare"` (after line 146):

```gdscript
		"slay_beast":
			return _gather_progress.get(quest.get("id", ""), 0) >= int(quest["count"])
```

- [ ] **Step 9: Add slay_beast to get_quest_progress**

In `get_quest_progress`, add a new match branch after `"gather_rare"` (after line 209):

```gdscript
		"slay_beast":
			return _gather_progress.get(quest.get("id", ""), 0)
```

- [ ] **Step 10: Add slay_beast tracking in accept_quest**

In `accept_quest`, after line 90 where `gather_rare` sets up progress, add:

```gdscript
			if quest["type"] == "slay_beast":
				_gather_progress[quest_id] = 0
```

The full block becomes:

```gdscript
			if quest["type"] == "gather_rare":
				_gather_progress[quest_id] = 0
			if quest["type"] == "slay_beast":
				_gather_progress[quest_id] = 0
```

- [ ] **Step 11: Support accepting NPC quests**

In `accept_quest`, after the `daily_quests` loop (after line 93), add a second loop for NPC quests:

```gdscript
	for i in range(npc_quests.size()):
		if npc_quests[i]["id"] == quest_id:
			var quest: Dictionary = npc_quests[i].duplicate(true)
			active_quests.append(quest)
			npc_quests.remove_at(i)
			if quest["type"] in ["gather_rare", "slay_beast"]:
				_gather_progress[quest_id] = 0
			EventBus.quest_accepted.emit(quest_id)
			return true
```

- [ ] **Step 12: Add bonus_reward granting in submit_quest**

In `submit_quest`, after `_grant_reward(reward)` (line 111), add:

```gdscript
			if quest.has("bonus_reward"):
				_grant_bonus_reward(quest["bonus_reward"])
```

- [ ] **Step 13: Implement _grant_bonus_reward**

Add after `_grant_reward` (after line 194):

```gdscript
func _grant_bonus_reward(bonus: Dictionary) -> void:
	var btype: String = str(bonus.get("type", ""))
	match btype:
		"recipe_fragment":
			Inventory.add_item("recipe_fragment", int(bonus.get("count", 1)))
		"rare_seed":
			var pool: Array = bonus.get("pool", [])
			if pool.size() > 0:
				var seed_id: String = pool[randi() % pool.size()]
				Inventory.add_item(seed_id, int(bonus.get("count", 1)))
		"cultivation_exp":
			var amount_range: Array = bonus.get("amount_range", [500, 500])
			var amount := randi_range(int(amount_range[0]), int(amount_range[1]))
			CultivationManager.add_exp(amount)
```

- [ ] **Step 14: Update save/load to include new state**

Replace `get_save_data`:

```gdscript
func get_save_data() -> Dictionary:
	return {
		"daily_quests": daily_quests.duplicate(true),
		"active_quests": active_quests.duplicate(true),
		"main_quest_index": main_quest_index,
		"gather_progress": _gather_progress.duplicate(),
		"npc_quests": npc_quests.duplicate(true),
	}
```

Replace `load_save_data`:

```gdscript
func load_save_data(data: Dictionary) -> void:
	daily_quests = data.get("daily_quests", [])
	active_quests = data.get("active_quests", [])
	main_quest_index = data.get("main_quest_index", 0)
	_gather_progress = data.get("gather_progress", {})
	npc_quests = data.get("npc_quests", [])
	if daily_quests.is_empty():
		refresh_daily_quests()
```

- [ ] **Step 15: Commit**

```bash
git add scripts/systems/quest_manager.gd
git commit -m "feat: extend QuestManager with deadline tracking, NPC quests, slay_beast type

- Daily quests now have optional deadline countdowns
- NPC-exclusive quests generated based on affinity thresholds
- slay_beast quest type tracks kills via beast_defeated signal
- Bonus rewards (fragments, seeds, exp) granted for NPC quests"
```

---

### Task 7: Update quest_board_ui.gd for deadlines and NPC quests

**Files:**
- Modify: `scripts/ui/quest_board_ui.gd`

- [ ] **Step 1: Add deadline display to daily quest rows**

In `_refresh()`, inside the `for quest in QuestManager.daily_quests` loop, after the reward_label block (after line 91), add deadline display:

```gdscript
		if quest.has("days_remaining"):
			var days: int = int(quest["days_remaining"])
			var deadline_label := Label.new()
			deadline_label.text = "剩余%d天" % days
			deadline_label.add_theme_font_size_override("font_size", UIConfig.font_small)
			if days <= 1:
				deadline_label.add_theme_color_override("font_color", Color(1, 0.3, 0.3))
			else:
				deadline_label.add_theme_color_override("font_color", Color(0.7, 0.7, 0.7))
			info_row.add_child(deadline_label)
```

- [ ] **Step 2: Add NPC quest section after daily quests**

In `_refresh()`, after the daily quests loop ends (after line 110), add the NPC quest rendering:

```gdscript
	if QuestManager.npc_quests.size() > 0:
		var npc_header := Label.new()
		npc_header.text = "— NPC 专属委托 —"
		npc_header.add_theme_font_size_override("font_size", UIConfig.font_large)
		npc_header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		quest_list.add_child(npc_header)

	for quest in QuestManager.npc_quests:
		var row := VBoxContainer.new()
		var desc := Label.new()
		desc.text = quest["description"]
		desc.add_theme_font_size_override("font_size", UIConfig.font_normal)
		desc.add_theme_color_override("font_color", Color(0.4, 0.7, 1.0))
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD
		row.add_child(desc)

		var info_row := HBoxContainer.new()
		var reward_label := Label.new()
		var reward: Dictionary = quest["reward"]
		var reward_val: int = int(reward.get("value", 0))
		var bonus_text := ""
		if quest.has("bonus_reward"):
			var btype: String = str(quest["bonus_reward"].get("type", ""))
			match btype:
				"recipe_fragment":
					bonus_text = " + 丹方碎片"
				"rare_seed":
					bonus_text = " + 稀有种子"
				"cultivation_exp":
					bonus_text = " + 修为经验"
		reward_label.text = "奖励: %d灵石%s" % [reward_val, bonus_text]
		reward_label.add_theme_color_override("font_color", Color(0.4, 0.7, 1.0))
		reward_label.add_theme_font_size_override("font_size", UIConfig.font_small)
		reward_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_row.add_child(reward_label)

		if quest.has("days_remaining"):
			var days: int = int(quest["days_remaining"])
			var deadline_label := Label.new()
			deadline_label.text = "剩余%d天" % days
			deadline_label.add_theme_font_size_override("font_size", UIConfig.font_small)
			if days <= 1:
				deadline_label.add_theme_color_override("font_color", Color(1, 0.3, 0.3))
			else:
				deadline_label.add_theme_color_override("font_color", Color(0.7, 0.7, 0.7))
			info_row.add_child(deadline_label)

		if QuestManager.active_quests.size() < QuestManager.MAX_ACTIVE:
			var btn := Button.new()
			btn.text = "接取"
			btn.add_theme_font_size_override("font_size", UIConfig.font_small)
			var qid: String = quest["id"]
			btn.pressed.connect(func(): _accept_npc(qid))
			info_row.add_child(btn)
		else:
			var full := Label.new()
			full.text = "(已满)"
			full.add_theme_font_size_override("font_size", UIConfig.font_small)
			full.add_theme_color_override("font_color", Color(0.6, 0.6, 0.6))
			info_row.add_child(full)

		row.add_child(info_row)
		row.add_child(HSeparator.new())
		quest_list.add_child(row)
```

- [ ] **Step 3: Add _accept_npc function**

Add after `_accept` function (after line 148):

```gdscript
func _accept_npc(quest_id: String) -> void:
	QuestManager.accept_quest(quest_id)
	_refresh()
```

- [ ] **Step 4: Add deadline display to active quests**

In the active quests loop (around line 123), modify the description to include deadline:

Replace the active quest description line:

```gdscript
		desc.text = "%s [%d/%d]" % [quest["description"], progress, int(quest["count"])]
```

With:

```gdscript
		var deadline_text := ""
		if quest.has("days_remaining"):
			var days: int = int(quest["days_remaining"])
			if days <= 1:
				deadline_text = " (剩余%d天!)" % days
			else:
				deadline_text = " (剩余%d天)" % days
		desc.text = "%s [%d/%d]%s" % [quest["description"], progress, int(quest["count"]), deadline_text]
```

And add red color for urgent active quests after `desc.text` assignment:

```gdscript
		if quest.has("days_remaining") and int(quest["days_remaining"]) <= 1:
			desc.add_theme_color_override("font_color", Color(1, 0.3, 0.3))
```

- [ ] **Step 5: Add bonus reward display in submit floating text**

In `_submit`, after the affinity add (line 157), add bonus reward floating text:

Replace the `_submit` function:

```gdscript
func _submit(quest_id: String) -> void:
	var quest_data := {}
	for q in QuestManager.active_quests:
		if q["id"] == quest_id:
			quest_data = q
			break
	var reward := QuestManager.submit_quest(quest_id)
	if not reward.is_empty():
		AffinityManager.add_affinity(NPC_ID, 2)
		if quest_data.has("npc_id"):
			AffinityManager.add_affinity(quest_data["npc_id"], 3)
		var player := get_tree().get_first_node_in_group("player")
		if player:
			var rtype: String = str(reward.get("type", ""))
			var rvalue = reward.get("value", 0)
			match rtype:
				"spirit_stones":
					EventBus.show_floating_text.emit("+%d灵石" % int(rvalue), player.position - Vector2(0, 16), Color(0.5, 1, 0.5))
				_:
					EventBus.show_floating_text.emit("任务完成！", player.position - Vector2(0, 16), Color(1, 0.9, 0.3))
			if quest_data.has("bonus_reward"):
				var btype: String = str(quest_data["bonus_reward"].get("type", ""))
				var bonus_text := ""
				match btype:
					"recipe_fragment":
						bonus_text = "获得丹方碎片！"
					"rare_seed":
						bonus_text = "获得稀有种子！"
					"cultivation_exp":
						bonus_text = "获得修为经验！"
				if bonus_text != "":
					EventBus.show_floating_text.emit(bonus_text, player.position - Vector2(0, 32), Color(0.4, 0.7, 1.0))
	_refresh()
```

- [ ] **Step 6: Commit**

```bash
git add scripts/ui/quest_board_ui.gd
git commit -m "feat: update quest board UI with deadline display and NPC quest section

- Daily/NPC quests show remaining days, red when 1 day left
- NPC quests in blue with bonus reward descriptions
- Submitting NPC quests grants +3 affinity to the source NPC"
```

---

### Task 8: Verify in Godot editor and final commit

**Files:** None (manual testing)

- [ ] **Step 1: Reload project in Godot**

Open Godot editor, reload the project (Project → Reload Current Project).

- [ ] **Step 2: Test daily quests with deadlines**

Start a new game or use existing save. Advance a day. Open quest board. Verify:
- Daily quests show "剩余X天" label
- Accept a quest, advance days, verify countdown works
- When deadline reaches 0, quest is auto-removed from active list

- [ ] **Step 3: Test NPC quests**

Set an NPC affinity ≥ 30 (via debug or repeated gifts). Advance a day. Open quest board. Verify:
- NPC-exclusive quests appear in blue below daily quests
- Quest description has "[NPC名]" prefix
- Can accept and submit NPC quests
- Bonus rewards are granted

- [ ] **Step 4: Test slay_beast quest**

Accept a slay_beast quest from the elder. Go to wilderness, fight the target beast. Verify:
- Progress counter increments after each kill
- Quest can be submitted when count is met

- [ ] **Step 5: Test main_03 fix**

Progress to main_03. Collect 3 紫灵芝. Verify quest can be submitted at the elder.

- [ ] **Step 6: Verify save/load**

Save with active quests (including NPC quests with deadlines). Reload. Verify all state restored correctly.

- [ ] **Step 7: Update progress tracker**

In `docs/progress.md`, update:
- Mark the 4 items in 子项目 B as complete
- Remove the 2 bugs from 已知 Bug section
- Update Layer 5 progress to 60%

```bash
git add docs/progress.md
git commit -m "docs: update progress tracker for quest expansion completion"
```
