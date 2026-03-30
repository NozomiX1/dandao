# Weather System Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add a daily weather system (sunny/rainy/foggy/drought) with season-weighted probabilities that affects wilderness herb gathering and farmland crop quality.

**Architecture:** WeatherManager autoload manages weather state with preview/activate pattern (matching RandomEventManager and ShopManager). FarmManager and WildernessManager query WeatherManager for active weather and apply effects. Day summary displays weather forecast.

**Tech Stack:** Godot 4.6, GDScript

---

## File Structure

| File | Purpose |
|------|---------|
| `scripts/systems/weather_manager.gd` | Autoload: weather state, season weights, roll/preview/activate, display helpers |
| `project.godot` | Register autoload (modify) |
| `scripts/systems/farm_manager.gd` | Rainy auto-water, drought double penalty (modify) |
| `scripts/systems/wilderness_manager.gd` | Foggy extra spawns, drought fewer spawns, rainy water quality +1 (modify) |
| `scripts/ui/day_summary.gd` | Weather preview at day end, activate on new day, floating text (modify) |
| `scripts/systems/save_manager.gd` | Save weather state (modify) |
| `scripts/systems/game_manager.gd` | Load weather state (modify) |

---

### Task 1: WeatherManager Autoload

**Files:**
- Create: `scripts/systems/weather_manager.gd`
- Modify: `project.godot:35-36` (add autoload between RandomEventManager and ShopManager)

- [ ] **Step 1: Create WeatherManager**

Create `scripts/systems/weather_manager.gd`:

```gdscript
extends Node

var active_weather: String = ""
var preview_weather: String = ""

const WEATHER_TYPES := ["sunny", "rainy", "foggy", "drought"]

const SEASON_WEIGHTS := {
	"spring": {"sunny": 30, "rainy": 40, "foggy": 20, "drought": 10},
	"summer": {"sunny": 50, "rainy": 20, "foggy": 10, "drought": 20},
	"autumn": {"sunny": 40, "rainy": 20, "foggy": 30, "drought": 10},
	"winter": {"sunny": 30, "rainy": 10, "foggy": 20, "drought": 40},
}

const WEATHER_NAMES := {
	"sunny": "晴",
	"rainy": "雨",
	"foggy": "雾",
	"drought": "旱",
}

const WEATHER_DESCRIPTIONS := {
	"sunny": "万里无云",
	"rainy": "细雨绵绵 — 水系采药品质提升，药田免浇水",
	"foggy": "浓雾弥漫 — 山野出现隐藏药材",
	"drought": "天干物燥 — 山野药材减少，未浇水作物品质大降",
}

const WEATHER_COLORS := {
	"sunny": Color(1.0, 0.9, 0.3),
	"rainy": Color(0.4, 0.7, 1.0),
	"foggy": Color(0.7, 0.7, 0.8),
	"drought": Color(0.9, 0.5, 0.2),
}

func _ready() -> void:
	if active_weather == "":
		active_weather = _roll_weather()

func _roll_weather() -> String:
	var season := TimeManager.get_season()
	var weights: Dictionary = SEASON_WEIGHTS.get(season, SEASON_WEIGHTS["spring"])
	var total := 0
	for w in weights:
		total += weights[w]
	var roll := randi() % total
	var cumulative := 0
	for weather_id in WEATHER_TYPES:
		cumulative += weights[weather_id]
		if roll < cumulative:
			return weather_id
	return "sunny"

func roll_preview() -> void:
	preview_weather = _roll_weather()

func activate_preview() -> void:
	if preview_weather != "":
		active_weather = preview_weather
		preview_weather = ""

func is_rainy() -> bool:
	return active_weather == "rainy"

func is_foggy() -> bool:
	return active_weather == "foggy"

func is_drought() -> bool:
	return active_weather == "drought"

func get_weather_name() -> String:
	return WEATHER_NAMES.get(active_weather, "")

func get_preview_description() -> String:
	return WEATHER_DESCRIPTIONS.get(preview_weather, "")

func get_preview_color() -> Color:
	return WEATHER_COLORS.get(preview_weather, Color.WHITE)

func get_active_color() -> Color:
	return WEATHER_COLORS.get(active_weather, Color.WHITE)

func get_save_data() -> Dictionary:
	return {
		"active_weather": active_weather,
		"preview_weather": preview_weather,
	}

func load_save_data(data: Dictionary) -> void:
	active_weather = data.get("active_weather", "")
	preview_weather = data.get("preview_weather", "")
```

- [ ] **Step 2: Register autoload in project.godot**

In `project.godot`, add this line AFTER `RandomEventManager` (line 35) and BEFORE `ShopManager` (line 36):

```
WeatherManager="*res://scripts/systems/weather_manager.gd"
```

- [ ] **Step 3: Commit**

```bash
git add scripts/systems/weather_manager.gd project.godot
git commit -m "feat: add WeatherManager autoload with season-weighted weather rolling"
```

---

### Task 2: Farm Weather Effects

**Files:**
- Modify: `scripts/systems/farm_manager.gd:84-98`

- [ ] **Step 1: Add weather effects to _on_day_changed**

In `scripts/systems/farm_manager.gd`, replace the `_on_day_changed` function (lines 84-98) with:

```gdscript
func _on_day_changed(_day: int) -> void:
	var current_season := TimeManager.get_season()
	var is_rainy: bool = WeatherManager.is_rainy()
	var is_drought: bool = WeatherManager.is_drought()
	for pos in tiles:
		var tile: Dictionary = tiles[pos]
		if tile["state"] == TileState.PLANTED:
			if not tile["watered_today"] and not is_rainy:
				if is_drought:
					tile["missed_days"] += 2
				else:
					tile["missed_days"] += 1
			var herb := ItemDB.get_herb(tile["herb_id"])
			var seasons: Array = herb.get("seasons", [])
			var growth_increment := 1.0 if seasons.has(current_season) else 0.5
			tile["growth_day"] = tile.get("growth_day", 0) + growth_increment
			tile["watered_today"] = false
			if tile["growth_day"] >= herb.get("grow_days", 999):
				tile["state"] = TileState.MATURE
			tile_updated.emit(pos, tile)
```

Key changes from the original:
- Line 86-87: Check `WeatherManager.is_rainy()` and `WeatherManager.is_drought()`
- Line 89: Only increment missed_days if NOT rainy (rainy = auto-watered)
- Lines 90-91: If drought and unwatered, missed_days += 2 instead of 1
- Line 92: Else (normal weather, unwatered), missed_days += 1 as before

- [ ] **Step 2: Commit**

```bash
git add scripts/systems/farm_manager.gd
git commit -m "feat: add rainy auto-water and drought double penalty to farming"
```

---

### Task 3: Wilderness Weather Effects

**Files:**
- Modify: `scripts/systems/wilderness_manager.gd:28-52,54-69`

- [ ] **Step 1: Add weather effects to refresh()**

In `scripts/systems/wilderness_manager.gd`, replace the `refresh` function (lines 28-52) with:

```gdscript
func refresh(candidate_positions: Array) -> void:
	active_items.clear()
	collected_today.clear()
	var positions := candidate_positions.duplicate()
	positions.shuffle()
	var spawn_min := SPAWN_MIN
	var spawn_max := SPAWN_MAX
	var rare_chance := RARE_CHANCE
	if WeatherManager.is_foggy():
		spawn_min += 1
		spawn_max += 2
		rare_chance = 0.5
	elif WeatherManager.is_drought():
		spawn_max = maxi(spawn_max - 1, spawn_min)
	var count := randi_range(spawn_min, spawn_max)
	var current_season := TimeManager.get_season()
	for i in range(mini(count, positions.size())):
		var pos: Vector2 = positions[i]
		var key := _pos_key(pos)
		var roll := randf()
		var herb_id: String
		var quality: String
		if roll < rare_chance:
			herb_id = _random_rare_herb(current_season)
			if herb_id == "":
				herb_id = _random_common_herb()
				quality = _random_quality()
			else:
				quality = "good"
		else:
			herb_id = _random_common_herb()
			quality = _random_quality()
		active_items[key] = {"herb_id": herb_id, "quality": quality}
	items_refreshed.emit()
```

Key changes:
- Lines 36-42: Foggy adds +1 to spawn_min, +2 to spawn_max, rare_chance becomes 0.5
- Lines 43-44: Drought reduces spawn_max by 1 (capped at spawn_min)
- Line 45: Uses local variables instead of constants

- [ ] **Step 2: Add rainy water quality boost to collect()**

In `scripts/systems/wilderness_manager.gd`, replace the `collect` function (lines 54-69) with:

```gdscript
func collect(pos: Vector2) -> Dictionary:
	var key := _pos_key(pos)
	if not active_items.has(key):
		return {}
	var item: Dictionary = active_items[key]
	active_items.erase(key)
	collected_today.append(key)
	var quality_index := _quality_name_to_index(item.quality)
	if WeatherManager.is_rainy():
		var herb := ItemDB.get_herb(item.herb_id)
		if herb.get("element", "") == "water":
			quality_index = mini(quality_index + 1, 3)
	Inventory.add_herb(item.herb_id, quality_index)
	var herb := ItemDB.get_herb(item.herb_id)
	var herb_element: String = herb.get("element", "")
	if RandomEventManager.is_lingqi_tide_active(herb_element):
		Inventory.add_herb(item.herb_id, quality_index)
	Hotbar.add_to_hotbar(item.herb_id + ":" + str(quality_index))
	EventBus.herb_collected.emit(item.herb_id, item.quality)
	return item
```

Key changes:
- Lines 62-65: After getting quality_index, check if rainy + water element herb → quality +1 (capped at 3)

- [ ] **Step 3: Commit**

```bash
git add scripts/systems/wilderness_manager.gd
git commit -m "feat: add foggy extra spawns, drought fewer spawns, rainy water quality boost"
```

---

### Task 4: Day Summary Integration

**Files:**
- Modify: `scripts/ui/day_summary.gd:24-44,96-108`

- [ ] **Step 1: Add weather activation and floating text to _on_new_day**

In `scripts/ui/day_summary.gd`, replace the `_on_new_day` function (lines 24-44) with:

```gdscript
func _on_new_day(_day: int) -> void:
	_gold_start = Inventory.gold
	_exp_start = CultivationManager.exp
	_harvests = 0
	_brews = 0
	_quests_completed = 0
	RandomEventManager.activate_pending()
	ShopManager.activate_preview_demands()
	WeatherManager.activate_preview()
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
				var color := RandomEventManager.get_active_color()
				EventBus.show_floating_text.emit("天道：%s" % event_name, player.position - Vector2(0, 24), color)
	var player := get_tree().get_first_node_in_group("player")
	if player and WeatherManager.active_weather != "":
		var weather_name := WeatherManager.get_weather_name()
		var weather_color := WeatherManager.get_active_color()
		EventBus.show_floating_text.emit("天气：%s" % weather_name, player.position - Vector2(0, 36), weather_color)
```

Key changes:
- Line 32: Added `WeatherManager.activate_preview()`
- Lines 46-50: Show weather floating text on new day (offset -36 to avoid overlapping with event text at -24)

- [ ] **Step 2: Add weather preview to _show_summary**

In `scripts/ui/day_summary.gd`, in the `_show_summary` function, find the block ending with the shop demand preview (lines 103-107). AFTER the shop demand preview block and BEFORE `summary_label.text = text` (line 108), add:

```gdscript
	# Weather preview for tomorrow
	WeatherManager.roll_preview()
	var weather_desc := WeatherManager.get_preview_description()
	if weather_desc != "":
		var weather_color := WeatherManager.get_preview_color()
		text += "[color=#%s]明日天气：%s[/color]\n" % [weather_color.to_html(false), weather_desc]
```

- [ ] **Step 3: Commit**

```bash
git add scripts/ui/day_summary.gd
git commit -m "feat: add weather forecast to day summary and floating text on new day"
```

---

### Task 5: Save/Load Integration

**Files:**
- Modify: `scripts/systems/save_manager.gd:6-18`
- Modify: `scripts/systems/game_manager.gd:13-24`

- [ ] **Step 1: Add weather to save data**

In `scripts/systems/save_manager.gd`, in the `save_game()` function, add `"weather": WeatherManager.get_save_data(),` after the `"shop"` line (line 18):

```gdscript
		"shop": ShopManager.get_save_data(),
		"weather": WeatherManager.get_save_data(),
```

- [ ] **Step 2: Add weather to load data**

In `scripts/systems/game_manager.gd`, in the `_ready()` function, add after the `ShopManager.load_save_data` line (line 24):

```gdscript
		WeatherManager.load_save_data(data.get("weather", {}))
```

- [ ] **Step 3: Commit**

```bash
git add scripts/systems/save_manager.gd scripts/systems/game_manager.gd
git commit -m "feat: add weather state to save/load system"
```
