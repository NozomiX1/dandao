# Phase 3: Exploration, NPCs & Advanced Alchemy — Design

> Project: 灵山药庄 / Spirit Mountain Apothecary
> Date: 2026-03-28

## Overview

Three sub-phases that expand the game world beyond the homestead, add NPC interactions and quests, and deepen the alchemy system with rare materials and proficiency.

- **Phase 3A**: Map system + 灵山野外 (Spirit Mountain Wilderness)
- **Phase 3B**: 坊市 (Market Town) + NPC framework + quest system
- **Phase 3C**: Advanced alchemy (rare recipes + proficiency)

## Decisions

- Two new maps: wilderness (left of homestead) and town (right of homestead)
- Map transition: walk off edge to seamlessly switch scenes (exit zones)
- Wilderness gathering: random spawn from candidate positions, exploration-based
- Four town NPCs: recipe merchant, quest board, mysterious elder, material merchant
- Quest rewards: daily quests give spirit stones, main quests give exclusive rewards
- Alchemy expansion: rare wild herbs enable advanced recipes, proficiency rewards repeated crafting
- No combat in this phase

---

# Phase 3A: Map System + Wilderness

## Scene Transition Architecture

Currently only homestead exists. Add scene switching:

- Each map has `exit_zone` areas at edges (reuse existing `exit_zone.gd` pattern)
- Walking into an exit zone triggers `GameManager.change_scene(scene_path, spawn_id)`
- `change_scene()` frees current scene, loads target, places player at named spawn point
- Each map has `Marker2D` nodes named `spawn_from_X` (e.g., `spawn_from_homestead`)
- Player position and current map saved in save data

### GameManager.change_scene()

```gdscript
func change_scene(scene_path: String, spawn_id: String) -> void:
    var tree := get_tree()
    tree.paused = true
    # Optional: fade transition
    var current_map := tree.current_scene
    var new_scene := load(scene_path).instantiate()
    tree.root.remove_child(current_map)
    current_map.queue_free()
    tree.root.add_child(new_scene)
    tree.current_scene = new_scene
    # Place player at spawn point
    var spawn := new_scene.get_node("Spawns/" + spawn_id) as Marker2D
    if spawn:
        var player := new_scene.get_node("Player")
        player.global_position = spawn.global_position
    current_map_path = scene_path
    tree.paused = false
```

### Map Layout

```
灵山野外 ←→ 家园 (homestead) ←→ 坊市
  (3A)          (existing)         (3B)
```

- Homestead left edge → wilderness right spawn
- Homestead right edge → town left spawn (added in 3B)
- Wilderness right edge → homestead left spawn

## Wilderness Map

Outdoor mountain scene, ~25x20 tiles (400x320 px). Terrain: grass, rocks, trees, stream. No farming, no alchemy stations. Pure exploration and gathering.

TileMap layers:
- Ground: grass, dirt paths, water
- Objects: trees, rocks, bushes (collision)
- Above: tree canopy overlay

## Random Gathering System

### Daily Refresh

Each morning (on `day_changed` signal), WildernessManager refreshes gathering points:

- Scene has ~15-20 `Marker2D` nodes as candidate positions (placed manually in editor)
- Each day, randomly select 4-6 positions from candidates
- At each selected position, spawn a gatherable herb node
- Loot table: 70% common herbs (random from existing 7), 30% rare herbs (random from 3 new)
- Common herbs get random quality; rare herbs are always "good" quality

### Gatherable Node

Small scene: `Sprite2D` + `Area2D` (interaction zone). Reuses zone interaction pattern:
- Player walks near → hint label shows herb name
- Interact with empty hand → collect herb, add to inventory, node disappears
- Visual: small animated sprite (gentle bob or sparkle)

### WildernessManager (Autoload)

```gdscript
var candidate_positions: Array[Vector2i] = []  # loaded from scene Markers
var active_items: Dictionary = {}               # {pos_key: {herb_id, quality}}
var collected_today: Array[String] = []         # positions collected this day

func refresh() -> void:
    # Called on day_changed, clears and re-rolls
    active_items.clear()
    collected_today.clear()
    var positions := candidate_positions.duplicate()
    positions.shuffle()
    var count := randi_range(4, 6)
    for i in range(min(count, positions.size())):
        var pos := positions[i]
        var roll := randf()
        var herb_id: String
        var quality: String
        if roll < 0.3:
            herb_id = _random_rare_herb()
            quality = "good"
        else:
            herb_id = _random_common_herb()
            quality = _random_quality()
        active_items[_pos_key(pos)] = {"herb_id": herb_id, "quality": quality}

func collect(pos: Vector2i) -> Dictionary:
    var key := _pos_key(pos)
    if not active_items.has(key):
        return {}
    var item: Dictionary = active_items[key]
    active_items.erase(key)
    collected_today.append(key)
    Inventory.add_item(item.herb_id + ":" + item.quality, 1)
    EventBus.herb_collected.emit(item.herb_id, item.quality)
    return item

func get_save_data() -> Dictionary:
    return {"active_items": active_items, "collected_today": collected_today}

func load_save_data(data: Dictionary) -> void:
    active_items = data.get("active_items", {})
    collected_today = data.get("collected_today", [])
```

### Quality Distribution (Common Herbs)

| Quality | Weight |
|---------|--------|
| common | 50% |
| good | 30% |
| superior | 15% |
| supreme | 5% |

## New Rare Herbs

Added to `data/herbs.json` with `"wild_only": true` flag:

| Herb | ID | Element | Seasons | Base Sale |
|------|-----|---------|---------|-----------|
| 紫灵芝 | zi_lingzhi | wood | spring, summer | 80 |
| 寒冰莲 | hanbinglian | water | autumn, winter | 90 |
| 九阳草 | jiuyang | fire | summer | 100 |

- `wild_only: true` means no seeds, not plantable, only found in wilderness
- Season affects spawn rate: in-season rare herbs have normal 30% chance, off-season rare herbs are excluded from the spawn pool
- These herbs appear in inventory with the same `herb_id:quality` format

## Phase 3A File Changes

### New Files

| File | Description |
|------|-------------|
| `scenes/maps/wilderness.tscn` | Wilderness map scene |
| `scripts/maps/wilderness.gd` | Map script, manages gatherable nodes |
| `scripts/systems/wilderness_manager.gd` | Gathering refresh and state |
| `scenes/maps/gatherable.tscn` | Gatherable herb node (sprite + area) |
| `scripts/maps/gatherable.gd` | Gatherable interaction script |

### Modified Files

| File | Change |
|------|--------|
| `data/herbs.json` | Add 3 rare herbs with `wild_only: true` |
| `scripts/systems/game_manager.gd` | Add `change_scene()`, track `current_map_path` |
| `scripts/systems/save_manager.gd` | Save current map, wilderness state |
| `scripts/systems/event_bus.gd` | Add `herb_collected(herb_id, quality)` signal |
| `scripts/systems/item_db.gd` | Handle `wild_only` herbs in lookups |
| `scenes/maps/homestead.tscn` | Add left-side exit zone + left spawn marker |
| `project.godot` | Register WildernessManager autoload |

---

# Phase 3B: Market Town + NPCs + Quests

## Town Map

Indoor/outdoor market town, ~30x20 tiles. Buildings, stalls, lanterns, a central plaza. Four NPCs placed at distinct locations.

### Map Connections

- Homestead right edge → town left spawn
- Town left edge → homestead right spawn

## NPC Framework

### NPC Node Structure

Each NPC is a scene: `Area2D` root with `Sprite2D`, `CollisionShape2D`, and optional `AnimationPlayer`.

Script: `scripts/maps/npc.gd`

```gdscript
@export var npc_id: String = ""
@export var npc_name: String = ""

func _on_body_entered(body: Node2D) -> void:
    if body.is_in_group("player"):
        EventBus.zone_entered.emit(npc_id, npc_name)

func _on_body_exited(body: Node2D) -> void:
    if body.is_in_group("player"):
        EventBus.zone_exited.emit(npc_id)
```

NPCs reuse the existing zone interaction pattern: player tracks `_current_zone`, empty hand + interact opens NPC's UI.

### Four NPCs

**1. 方老 (Recipe Merchant)** — `npc_id: "recipe_shop"`
- Sells recipe scrolls that permanently unlock new alchemy recipes
- UI: list of recipes with name, materials preview, price, and lock/owned status
- Data: `data/recipe_shop.json`

```json
[
  {"recipe_id": "ningshen", "price": 500, "required_realm": 0},
  {"recipe_id": "lieyan", "price": 600, "required_realm": 1},
  {"recipe_id": "xuanbing", "price": 550, "required_realm": 0},
  {"recipe_id": "tiandi", "price": 1000, "required_realm": 2},
  {"recipe_id": "guiyuan", "price": 450, "required_realm": 0}
]
```

Some recipes require a minimum cultivation realm to purchase.

**2. 悬赏榜 (Quest Board)** — `npc_id: "quest_board"`
- Displays 3 daily quests, refreshed each morning
- Player can accept up to 3 active quests simultaneously
- Quest types and generation detailed below

**3. 无名道人 (Mysterious Elder)** — `npc_id: "elder"`
- Presents one main quest at a time, sequential progression
- Completing current quest unlocks the next
- Main quests detailed below

**4. 药婆 (Material Merchant)** — `npc_id: "material_shop"`
- Sells rare herbs at high prices (alternative to wilderness gathering)
- In Phase 3B: sells the 3 rare herbs at 3x their base_sale price
- UI: reuses herb_shop pattern

## Quest System

### QuestManager (Autoload)

```gdscript
var active_quests: Array[Dictionary] = []    # max 3 accepted quests
var daily_quests: Array[Dictionary] = []     # 3 offered today
var main_quest_index: int = 0                # progress through main_quests.json
var quest_progress: Dictionary = {}          # {quest_id: current_count}

func refresh_daily_quests() -> void:
    # Called on day_changed, generates 3 random quests from pool
    daily_quests.clear()
    var pool: Array = _load_quest_pool()
    pool.shuffle()
    for i in range(min(3, pool.size())):
        var template: Dictionary = pool[i]
        var quest := _generate_quest(template)
        daily_quests.append(quest)

func accept_quest(quest_id: String) -> bool:
    if active_quests.size() >= 3:
        return false
    # move from daily_quests to active_quests
    ...

func submit_quest(quest_id: String) -> bool:
    # check progress >= required, deduct items if delivery type, grant reward
    ...

func check_progress(quest_id: String) -> int:
    return quest_progress.get(quest_id, 0)

func get_save_data() -> Dictionary
func load_save_data(data: Dictionary) -> void
```

### Daily Quest Types

Defined in `data/daily_quest_pool.json`:

```json
[
  {
    "type": "deliver_herb",
    "herb_pool": ["qingzhi", "chiyan", "yuehua", "houtu", "jinfeng"],
    "count_range": [2, 5],
    "min_quality": "common",
    "reward_range": [30, 80],
    "description_template": "交付{count}株{herb_name}（{quality}以上）"
  },
  {
    "type": "deliver_elixir",
    "recipe_pool": ["peiyuan", "cuihuo", "shengxi", "runze", "gutu"],
    "count_range": [1, 3],
    "min_quality": "common",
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

Quest generation randomizes specific herb/elixir, count, quality requirement, and reward from ranges.

### Progress Tracking

- **deliver_herb / deliver_elixir**: No real-time tracking. On submit, checks inventory for required items and deducts them.
- **gather_rare**: Listens to `EventBus.herb_collected` signal, increments counter for matching herb_id.

### Main Quests

Defined in `data/main_quests.json`, ordered sequence:

```json
[
  {
    "id": "main_01",
    "description": "炼出一颗良品以上的培元丹",
    "type": "deliver_elixir",
    "target": "peiyuan",
    "min_quality": "good",
    "count": 1,
    "reward": {"type": "farm_expand", "value": 2},
    "dialog": "年轻人，先证明你的炼丹之术吧。"
  },
  {
    "id": "main_02",
    "description": "达到筑基境界",
    "type": "reach_realm",
    "target_realm": 1,
    "reward": {"type": "recipe_unlock", "value": "ningshen"},
    "dialog": "修为尚浅，需勤加修炼。"
  },
  {
    "id": "main_03",
    "description": "采集3株紫灵芝",
    "type": "gather_herb",
    "target": "zi_lingzhi",
    "count": 3,
    "reward": {"type": "spirit_stones", "value": 500},
    "dialog": "灵山之中有奇草，可愿为老夫寻来？"
  },
  {
    "id": "main_04",
    "description": "炼出一颗上品淬火丹",
    "type": "deliver_elixir",
    "target": "cuihuo",
    "min_quality": "superior",
    "count": 1,
    "reward": {"type": "farm_expand", "value": 2},
    "dialog": "丹道之路，贵在精纯。"
  },
  {
    "id": "main_05",
    "description": "达到金丹境界",
    "type": "reach_realm",
    "target_realm": 2,
    "reward": {"type": "recipe_unlock", "value": "tiandi"},
    "dialog": "金丹大道，方为正途。"
  }
]
```

### Reward Types

| Type | Effect |
|------|--------|
| `spirit_stones` | Add N spirit stones to inventory |
| `farm_expand` | Increase max farm tiles by N |
| `recipe_unlock` | Unlock recipe in AlchemyManager |
| `rare_seed` | Add rare seed to inventory (future use) |

### Quest Board UI

```
        — 悬 赏 榜 —

  1. 交付3株青芝草（良品以上）
     奖励: 50灵石
     [接取]

  2. 交付1颗培元丹
     奖励: 80灵石
     [接取]

  3. 采集2株寒冰莲
     奖励: 90灵石
     [接取]

  ── 进行中 ──
  · 交付2颗淬火丹  [1/2]  [提交]

            [关闭]
```

### HUD Quest Indicator

Small icon/number in HUD showing active quest count (e.g., "任务: 2/3").

## Phase 3B File Changes

### New Files

| File | Description |
|------|-------------|
| `scenes/maps/town.tscn` | Town map scene |
| `scripts/maps/town.gd` | Town map script |
| `scripts/maps/npc.gd` | Generic NPC node script |
| `scenes/maps/npc.tscn` | NPC base scene |
| `scripts/systems/quest_manager.gd` | Quest management autoload |
| `scripts/ui/quest_board_ui.gd` + `scenes/ui/quest_board.tscn` | Quest board UI |
| `scripts/ui/recipe_shop_ui.gd` + `scenes/ui/recipe_shop.tscn` | Recipe merchant UI |
| `scripts/ui/npc_shop_ui.gd` + `scenes/ui/npc_shop.tscn` | Material merchant UI |
| `scripts/ui/elder_ui.gd` + `scenes/ui/elder.tscn` | Mysterious elder UI |
| `data/recipe_shop.json` | Purchasable recipes |
| `data/daily_quest_pool.json` | Daily quest generation pool |
| `data/main_quests.json` | Main quest sequence |

### Modified Files

| File | Change |
|------|--------|
| `project.godot` | Register QuestManager autoload |
| `scripts/systems/save_manager.gd` | Save quest state |
| `scripts/systems/event_bus.gd` | Quest signals (quest_accepted, quest_completed) |
| `scripts/ui/hud.gd` + `scenes/ui/hud.tscn` | Quest count indicator |
| `scenes/maps/homestead.tscn` | Right-side exit zone + right spawn marker |
| `scripts/player/player.gd` | Handle NPC zone interactions |

---

# Phase 3C: Advanced Alchemy

## New Recipes (Advanced Elixirs)

Added to `data/recipes.json`, locked by default:

| Elixir | ID | Materials | Element | Base EXP | Sale | Fire Targets |
|--------|-----|-----------|---------|----------|------|-------------|
| 凝神丹 | ningshen | zi_lingzhi + yuehua | synergy | 100 | 300 | [0.42, 0.62] |
| 烈焰丹 | lieyan | jiuyang + chiyan | synergy | 120 | 350 | [0.48, 0.68] |
| 玄冰丹 | xuanbing | hanbinglian + jinfeng | clash | 100 | 320 | [0.50, 0.72] |
| 天地丹 | tiandi | zi_lingzhi + jiuyang | clash | 150 | 500 | [0.52, 0.70] |
| 归元丹 | guiyuan | hanbinglian + houtu | synergy | 95 | 280 | [0.40, 0.60] |

- Fire target ranges are narrower than basic recipes → harder to get high quality
- All have `"locked": true` in recipes.json; unlocked via recipe merchant or quest reward
- Effect type remains `"cultivation"` with higher `base_exp`

## Recipe Unlock System

### AlchemyManager Changes

```gdscript
var unlocked_recipes: Array[String] = [
    "peiyuan", "cuihuo", "shengxi", "runze", "gutu"  # default unlocked
]

func unlock_recipe(recipe_id: String) -> void:
    if recipe_id not in unlocked_recipes:
        unlocked_recipes.append(recipe_id)
        EventBus.recipe_unlocked.emit(recipe_id)

func is_recipe_unlocked(recipe_id: String) -> bool:
    return recipe_id in unlocked_recipes
```

### Alchemy UI Filter

`alchemy_ui.gd` recipe list only shows recipes where `AlchemyManager.is_recipe_unlocked(id)` is true.

## Proficiency System

### Per-Recipe Proficiency

Each recipe tracks how many times it has been successfully crafted:

| Level | Name | Required Crafts | Quality Bonus |
|-------|------|----------------|---------------|
| 0 | 初学 | 0 | +0 |
| 1 | 小成 | 5 | +1 |
| 2 | 大成 | 15 | +2 |
| 3 | 登峰 | 30 | +3 |

### AlchemyManager Proficiency

```gdscript
var proficiency: Dictionary = {}  # {recipe_id: craft_count}

func add_proficiency(recipe_id: String) -> void:
    proficiency[recipe_id] = proficiency.get(recipe_id, 0) + 1

func get_proficiency_level(recipe_id: String) -> int:
    var count: int = proficiency.get(recipe_id, 0)
    if count >= 30: return 3
    if count >= 15: return 2
    if count >= 5: return 1
    return 0

func get_proficiency_bonus(recipe_id: String) -> int:
    return proficiency_levels[get_proficiency_level(recipe_id)].bonus

func get_proficiency_name(recipe_id: String) -> String:
    var names := ["初学", "小成", "大成", "登峰"]
    return names[get_proficiency_level(recipe_id)]
```

Proficiency level definitions stored in `data/alchemy.json`:

```json
{
  "proficiency_levels": [
    {"name": "初学", "required": 0, "bonus": 0},
    {"name": "小成", "required": 5, "bonus": 1},
    {"name": "大成", "required": 15, "bonus": 2},
    {"name": "登峰", "required": 30, "bonus": 3}
  ]
}
```

### Quality Calculation Integration

In `alchemy_manager.gd` `calculate_quality()`:

```gdscript
# Existing: base from fire minigame + realm bonus
var quality_score: int = fire_score + CultivationManager.get_alchemy_bonus()
# New: add proficiency bonus
quality_score += get_proficiency_bonus(recipe_id)
```

### Alchemy UI Changes

- Recipe list: show proficiency level name next to each recipe (e.g., "培元丹 [小成]")
- Selected recipe detail: show proficiency progress bar (e.g., "5/15 → 大成")
- After crafting: if proficiency level increased, show floating text "丹术精进：小成！"

## Phase 3C File Changes

### New Files

| File | Description |
|------|-------------|
| `data/alchemy.json` | Proficiency level definitions |

### Modified Files

| File | Change |
|------|--------|
| `data/recipes.json` | Add 5 advanced recipes with `locked: true` |
| `scripts/systems/alchemy_manager.gd` | unlock system, proficiency tracking, quality bonus |
| `scripts/ui/alchemy_ui.gd` | filter by unlocked, show proficiency, progress bar |
| `scripts/systems/save_manager.gd` | Save unlocked_recipes + proficiency |
| `scripts/systems/event_bus.gd` | Add `recipe_unlocked` signal |

---

# Cross-Phase Dependencies

```
Phase 3A (wilderness + gathering)
  ├── rare herbs data ──────────────→ Phase 3C (advanced recipes use them)
  └── herb_collected signal ────────→ Phase 3B (quest progress tracking)

Phase 3B (town + NPCs + quests)
  ├── recipe merchant ──────────────→ Phase 3C (sells advanced recipes)
  └── main quest rewards ───────────→ Phase 3C (recipe_unlock reward type)

Phase 3C (advanced alchemy)
  └── depends on 3A (rare herbs) and 3B (recipe shop)
```

Build order: 3A → 3B → 3C (sequential, each builds on the last).

# Completion Criteria

## Phase 3A
- [ ] Scene transition works between homestead and wilderness
- [ ] Player spawns at correct position after transition
- [ ] Wilderness map with terrain and candidate gather positions
- [ ] 4-6 random herbs spawn daily at candidate positions
- [ ] Gathering works: walk near, interact, herb added to inventory
- [ ] 70/30 common/rare spawn distribution
- [ ] 3 rare herbs added to herbs.json with wild_only flag
- [ ] Rare herbs excluded from spawn pool when off-season
- [ ] Current map and wilderness state saved/loaded
- [ ] WildernessManager registered as autoload

## Phase 3B
- [ ] Town map connected to homestead right side
- [ ] NPC framework: Area2D with zone interaction pattern
- [ ] Recipe merchant sells locked recipes, purchased = unlocked
- [ ] Quest board shows 3 daily quests, refreshed each morning
- [ ] Player can accept up to 3 quests, track progress, submit
- [ ] Delivery quests check and deduct inventory on submit
- [ ] Gather quests track via herb_collected signal
- [ ] Mysterious elder presents sequential main quests
- [ ] Main quest rewards: farm expand, recipe unlock, spirit stones
- [ ] Material merchant sells rare herbs at high price
- [ ] HUD shows active quest count
- [ ] QuestManager registered as autoload, state saved/loaded

## Phase 3C
- [ ] 5 advanced recipes in recipes.json with locked: true
- [ ] AlchemyManager tracks unlocked_recipes, defaults include original 5
- [ ] Alchemy UI only shows unlocked recipes
- [ ] Proficiency increments on successful craft
- [ ] Proficiency bonus adds to quality calculation
- [ ] Alchemy UI shows proficiency level and progress per recipe
- [ ] Proficiency level-up notification
- [ ] Proficiency and unlock data saved/loaded
- [ ] alchemy.json defines proficiency level thresholds
