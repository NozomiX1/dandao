# Shop Management System Design Spec

Date: 2026-03-30

## Overview

Add apothecary shop management (yapu jingying) to the homestead. The player manually opens the shop, customers arrive one by one with symptoms, and the player recommends elixirs. Matching accuracy, elixir quality, daily demand trends, and reputation all affect revenue and growth.

## Trigger & Time Cost

- Player walks to the existing yapu zone in homestead and interacts
- Emits `EventBus.shop_manage_requested` (replaces current `herb_shop_requested` for this zone)
- Opening the shop advances time by 3 hours via TimeManager
- If fewer than 3 hours remain in the day (after 19:00), refuse with message "tian se yi wan, ming ri zai kai pu"
- Town yapu zone is removed; selling elixirs is now exclusively through homestead shop management

## Daily Demand System

### Demand Events (`data/shop_events.json`)

Each day at `day_changed`, ShopManager randomly selects 1-2 demand events for the day. Each event boosts a symptom category.

```json
[
  {
    "id": "plague",
    "description": "zhen shang nao yi bing",
    "boosted_categories": ["poison"],
    "weight": 1
  },
  {
    "id": "martial_meet",
    "description": "san xiu bi wu zai ji",
    "boosted_categories": ["combat", "defense"],
    "weight": 1
  },
  {
    "id": "season_change",
    "description": "huan ji ti xu",
    "boosted_categories": ["healing", "qi"],
    "weight": 1
  },
  {
    "id": "realm_opening",
    "description": "mi jing kai fang zai ji",
    "boosted_categories": ["defense", "beast"],
    "weight": 1
  }
]
```

Demand events are previewed in day_summary UI (reuse existing event preview slot).

### Symptom Table (`data/shop_demands.json`)

Each symptom has a description, perfect/related elixir matches, and a category.

```json
[
  {
    "id": "injury",
    "description": "wo shou le nei shang, teng de li hai",
    "perfect_match": ["huichun", "peiyuan"],
    "related_match": ["juqi"],
    "category": "healing"
  },
  {
    "id": "poisoned",
    "description": "hai zi zhong du le, qiu qiu nin",
    "perfect_match": ["jiedu"],
    "related_match": ["huichun"],
    "category": "poison"
  },
  {
    "id": "cultivation_block",
    "description": "xiu lian yu dao ping jing",
    "perfect_match": ["juqi", "peiyuan"],
    "related_match": ["linggan"],
    "category": "qi"
  },
  {
    "id": "preparing_fight",
    "description": "ming tian yao da yi chang, xu yao zeng qiang",
    "perfect_match": ["cuiti", "liegong"],
    "related_match": ["huichun"],
    "category": "combat"
  },
  {
    "id": "beast_expedition",
    "description": "yao jin mi jing, pa yu dao ling shou",
    "perfect_match": ["qushou", "cuiti"],
    "related_match": ["huichun"],
    "category": "beast"
  },
  {
    "id": "weak_body",
    "description": "shen ti xu ruo, chi fan dou mei li qi",
    "perfect_match": ["peiyuan", "bigu"],
    "related_match": ["huichun", "juqi"],
    "category": "healing"
  },
  {
    "id": "defense_need",
    "description": "xu yao yi ge hu ti de dan yao",
    "perfect_match": ["cuiti"],
    "related_match": ["liegong"],
    "category": "defense"
  },
  {
    "id": "alchemy_boost",
    "description": "wo ye shi lian dan shi, xiang ti sheng cheng gong lv",
    "perfect_match": ["linggan", "guling"],
    "related_match": [],
    "category": "alchemy"
  }
]
```

Note: descriptions will use Chinese characters in actual data files. Pinyin used here for spec readability.

## Customer Generation

### On shop open, ShopManager generates a customer queue:

| Reputation Range | Customer Count | Rich Customer Probability |
|-----------------|----------------|--------------------------|
| 0-30            | 2-3            | 0%                       |
| 31-60           | 3-4            | 20%                      |
| 61-100          | 4-5            | 40%                      |

### Customer Types

- **Normal** (villager, rogue cultivator): buys low-mid elixirs, price = base price
- **Rich** (merchant, sect disciple): buys mid-high elixirs, price = base price x 1.5

### Customer Symptom Selection

1. Build weighted symptom pool: symptoms in today's boosted categories get 3x weight, others get 1x
2. Each customer draws one symptom from the pool (allow repeats across customers)

## Service Flow

Per customer, sequential:

1. Display customer type + symptom text
2. Player chooses: select an elixir from inventory, or "skip" (no suitable elixir)
3. Match judgment + settlement
4. Next customer (or end if queue empty)

## Match Judgment

Three tiers:

| Tier | Condition | Sale Price | Reputation |
|------|-----------|------------|------------|
| Perfect | elixir recipe_id in symptom's `perfect_match` | base_price x customer_multiplier x demand_bonus | +3 |
| Related | elixir recipe_id in symptom's `related_match` | base_price x 0.6 x customer_multiplier | +1 |
| Mismatch | not in either list | no sale (customer refuses) | -2 |

- **Skip**: customer leaves, reputation unchanged
- **Customer multiplier**: 1.0 (normal), 1.5 (rich)
- **Demand bonus**: 1.5 if symptom category is in today's boosted categories, 1.0 otherwise (only applied on perfect match)

### Quality Modifier (applied on successful sale)

| Quality | Price Multiplier | Reputation Bonus |
|---------|-----------------|------------------|
| fan pin (common) | x0.7 | -1 |
| liang pin (fine) | x1.0 | 0 |
| shang pin (superior) | x1.3 | +1 |
| ji pin (perfect) | x1.6 | +2 |

Final sale price = base_sale_price x match_tier_mult x customer_mult x demand_bonus x quality_mult

## Reputation System

- Range: 0-100, initial value: 20
- Daily decay: -1 per day (minimum 0), applied at day_changed
- Gained/lost through customer service (see match judgment table + quality bonus)
- Effects: customer count and rich customer probability (see customer generation table)

## Random Event Integration

- During `sanxiu_visit` event: customer count +2, one guaranteed rich rogue cultivator customer added to queue
- Other random events (lingqi_tide, yaoshow_yidong) do not affect shop

## Data Persistence (SaveManager)

New fields in save data:

- `shop_reputation: int` — current reputation value
- `shop_today_demands: Array[String]` — today's demand event IDs (preserved across save/load)

Loaded in GameManager during game load, written by SaveManager.

## Architecture

### New Files

| File | Purpose |
|------|---------|
| `scripts/systems/shop_manager.gd` | Autoload singleton. Reputation, customer generation, match logic, daily demand |
| `scripts/ui/shop_ui.gd` | CanvasLayer UI. Customer display, elixir selection, result feedback |
| `scenes/ui/shop.tscn` | UI scene file |
| `data/shop_demands.json` | Symptom table |
| `data/shop_events.json` | Daily demand event table |

### Modified Files

| File | Change |
|------|--------|
| `project.godot` | Register ShopManager autoload |
| `scripts/systems/event_bus.gd` | Add `shop_manage_requested` signal |
| `scripts/player/player.gd` | yapu zone emits `shop_manage_requested` instead of `herb_shop_requested` |
| `scripts/systems/save_manager.gd` | Save/load shop_reputation and shop_today_demands |
| `scripts/systems/game_manager.gd` | Restore shop state on load |
| `scripts/ui/day_summary.gd` | Show tomorrow's demand event preview |

### Removed/Replaced

- Town yapu zone removed (player no longer sells elixirs directly in town)
- `herb_shop_ui.gd` no longer triggered from yapu zone; may be repurposed or deprecated

### Autoload Order

ShopManager added after RandomEventManager:
`GameManager, TimeManager, SaveManager, Inventory, EventBus, ItemDB, Hotbar, FarmManager, AlchemyManager, CultivationManager, WildernessManager, QuestManager, BattleManager, SecretRealmManager, RandomEventManager, ShopManager, UIConfig`
