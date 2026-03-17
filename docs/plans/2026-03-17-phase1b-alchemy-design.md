# Phase 1B: Alchemy System — Design

> Project: 灵山药庄 / Spirit Mountain Apothecary
> Date: 2026-03-17

## Decisions

- Alchemy style: Experimental discovery (not fixed recipe selection)
- Fire control: Two-stage charge-and-lock minigame
- Five elements: Simple bonus/penalty on quality
- Elixir use: Sell for profit only (effect field reserved for Phase 2)
- Location: Alchemy Room (丹房) for crafting, Herb Shop (药铺) for selling
- Scope: 5 elixirs, 2-ingredient recipes, 1 new herb (metal element)

## New Herb

| Herb | Element | Grow Days | Seed Cost | Base Sale |
|------|---------|-----------|-----------|-----------|
| 金锋叶 (jinfeng) | Metal | 3 | 25 | 50 |

## Elixir Recipes (5 types, 2 ingredients each)

| Elixir | Materials | Element Relation | Base Sale |
|--------|-----------|------------------|-----------|
| 培元丹 (peiyuan) | 青芝草 + 厚土根 | Wood克Earth (clash) | 120 |
| 淬火丹 (cuihuo) | 赤焰花 + 金锋叶 | Fire克Metal (clash) | 130 |
| 生息丹 (shengxi) | 青芝草 + 赤焰花 | Wood生Fire (synergy) | 150 |
| 润泽丹 (runze) | 月华草 + 青芝草 | Water生Wood (synergy) | 140 |
| 固土丹 (gutu) | 厚土根 + 金锋叶 | Earth生Metal (synergy) | 160 |

## Five Elements System

Cycle — 相生: Wood→Fire→Earth→Metal→Water→Wood
Cycle — 相克: Wood→Earth→Water→Fire→Metal→Wood

- Synergy (相生): quality +1
- Clash (相克): quality -1
- Neutral: no modifier

## Alchemy Flow

1. Player enters Alchemy Room zone, presses interact
2. Alchemy UI opens: two material slots + cauldron
3. Player selects herbs from inventory into slots
4. Press "开炉" → Fire Control Minigame starts
5. Minigame completes → calculate result → produce elixir or fail
6. Materials always consumed regardless of outcome

## Fire Control Minigame — Charge & Lock

- Vertical temperature bar, flame rises from bottom
- Green target zone marked on the bar (position varies per recipe)
- Two stages: 文火 (gentle fire, slow rise) → 武火 (fierce fire, fast rise)
- Each stage: player presses interact to "lock" the flame position
  - Green zone: quality +1
  - Yellow zone (adjacent): quality +0
  - Red zone (outside): quality -1
- If flame reaches top without input: auto-fail (red)
- Fire quality modifier = sum of both stages (-2 to +2)

## Quality Calculation

```
final_quality = clamp(avg_material_quality + element_modifier + fire_modifier, 0, 3)
```

- avg_material_quality: average quality index of the two herbs (0-3)
- element_modifier: +1 synergy, -1 clash, 0 neutral
- fire_modifier: sum of two stages (-2 to +2)
- Result quality 0-3: 凡品/良品/上品/极品
- Elixir always produced (no total failure), worst case is 凡品

## Recipe Discovery — 丹方册

- First successful craft of a recipe → auto-recorded in Recipe Book
- Recipe Book viewable from Alchemy UI
- Undiscovered recipes show as "???"
- Selecting a known recipe auto-fills material slots
- Recipe Book data included in save file

## Herb Shop (药铺)

- Player enters Herb Shop zone, presses interact
- Lists all elixirs in inventory with name, quality, price
- Sale price = base_sale × quality_multiplier (same as herbs: 0.5/0.75/1.0/1.5)
- Simple list + sell button UI

## UI Entry Points

- **Alchemy Room zone + interact** → Alchemy UI (material select → minigame → result)
- **Herb Shop zone + interact** → Herb Shop sell UI
- **Market (unchanged)** → Buy seeds (add 金锋叶 seed) + sell raw herbs

## Architecture

### New Data File
- `data/recipes.json` — recipe definitions

### New Autoload
- **AlchemyManager** — recipe matching, quality calc, recipe book state, save/load

### Modified Autoloads
- **ItemDB** — load recipes.json, elixir query methods
- **Inventory** — elixir storage (key format `elixir:recipe_id:quality`)
- **SaveManager** — add alchemy save data (recipe book)

### New Scenes/Scripts
- `scenes/ui/alchemy.tscn` + `scripts/ui/alchemy_ui.gd`
- `scenes/ui/fire_minigame.tscn` + `scripts/ui/fire_minigame.gd`
- `scenes/ui/herb_shop.tscn` + `scripts/ui/herb_shop_ui.gd`

### Interaction Trigger
- New EventBus signals: `alchemy_requested`, `herb_shop_requested`
- Zone interaction: player in zone + interact key → emit signal
- Alchemy Room and Herb Shop zones detect interact via player script

### Unchanged
- FarmManager, farm_tiles, market_ui — no changes
- Hotbar — elixirs not added to hotbar

## Completion Criteria

- [ ] 金锋叶 herb added to herbs.json, seeds buyable in market
- [ ] recipes.json with 5 recipes
- [ ] AlchemyManager matches ingredient combos to recipes
- [ ] Alchemy UI: select materials, view recipe book
- [ ] Fire minigame: two-stage charge & lock
- [ ] Quality calculated with material + element + fire modifiers
- [ ] Elixirs added to inventory after crafting
- [ ] Recipe book records discoveries, persists in save
- [ ] Herb Shop UI: sell elixirs from inventory
- [ ] Save/load preserves alchemy state
