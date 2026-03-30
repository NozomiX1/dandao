# NPC Affinity System Design Spec (Sub-project A)

Date: 2026-03-30

## Overview

Add affinity (hao gan du) tracking for 4 existing town NPCs. Players build affinity through gifts, trades, and quests. Higher affinity unlocks discounts and exclusive content per NPC.

## NPC IDs

| NPC ID | Name | Location | Function |
|--------|------|----------|----------|
| fang_lao | 方老 | Town | Recipe shop |
| yao_po | 药婆 | Town | Material shop |
| elder | 无名道人 | Town | Main quests |
| quest_board | 悬赏榜 | Town | Daily quests |

## Data Model

AffinityManager autoload:

```
affinities: Dictionary       # npc_id -> int (0-100)
gift_given_today: Dictionary  # npc_id -> bool
```

Initial affinity: 0 for all NPCs. gift_given_today resets on day_changed.

## Affinity Sources

### Trading (+1)

Each purchase at a shop NPC adds +1 affinity:
- recipe_shop_ui: buy recipe -> +1 fang_lao
- material_shop_ui: buy material -> +1 yao_po

### Gifting (+3 to +8, once per NPC per day)

Player can gift one herb or elixir per NPC per day via a gift button in each NPC's UI panel.

| Item Type | Affinity |
|-----------|----------|
| Normal herb (quality 0-1, common/good) | +3 |
| Quality herb (quality 2-3, superior/supreme) | +5 |
| Normal elixir (quality 0-1) | +5 |
| Quality elixir (quality 2-3) | +8 |

Gift is consumed from inventory. If already gifted today, button shows "today already gifted" and is disabled.

### Quest Completion

- Complete daily quest (quest_board_ui submit): +2 quest_board
- Complete main quest (elder_ui submit): +5 elder

## Affinity Tiers

| Tier | Range | Name | Effect |
|------|-------|------|--------|
| 0 | 0-29 | Stranger (陌生) | No bonus |
| 1 | 30-69 | Familiar (熟悉) | 10% discount on trades |
| 2 | 70-100 | Trusted (信赖) | 20% discount + exclusive content |

## Exclusive Content (Tier 2, affinity >= 70)

| NPC | Exclusive |
|-----|-----------|
| fang_lao | Recipe shop shows 2 additional high-tier recipes at discounted price. Add entries to data/recipe_shop.json with required_affinity field |
| yao_po | Can purchase rare herb seeds (zi_lingzhi, hanbinglian, jiuyang seeds) — normally only from secret realm drops |
| elder | Once per day, "receive teaching" button grants free meditation EXP equal to 1 hour of meditation |
| quest_board | Daily quest count increases from 3 to 4, and one quest has reward multiplied by 1.5 |

## Discount Implementation

AffinityManager provides `get_discount(npc_id) -> float`:
- Tier 0: returns 0.0
- Tier 1: returns 0.1
- Tier 2: returns 0.2

Shop UIs multiply price by `(1.0 - discount)` before displaying and charging.

## Gift UI

Each NPC's existing UI panel gets a "gift" button added to the top bar area. When pressed:
1. Show a list of giftable items from inventory (herbs + elixirs)
2. Player selects one item
3. Item consumed, affinity added, floating text feedback
4. Button becomes disabled for that NPC today

The gift flow is implemented directly within each NPC's UI script (4 files), using shared logic from AffinityManager:
- `AffinityManager.can_gift(npc_id) -> bool`
- `AffinityManager.give_gift(npc_id, item_id) -> int` (returns affinity gained)
- `AffinityManager.get_gift_value(item_id) -> int` (calculates affinity from item type/quality)

## Architecture

### New Files

| File | Purpose |
|------|---------|
| `scripts/systems/affinity_manager.gd` | Autoload. Affinity tracking, gift logic, discount/tier queries |

### Modified Files

| File | Change |
|------|--------|
| `project.godot` | Register AffinityManager autoload |
| `scripts/ui/recipe_shop_ui.gd` | Add gift button, apply discount to prices, +1 affinity on buy |
| `scripts/ui/material_shop_ui.gd` | Add gift button, apply discount to prices, +1 affinity on buy |
| `scripts/ui/elder_ui.gd` | Add gift button, +5 affinity on main quest submit, free teaching button at tier 2 |
| `scripts/ui/quest_board_ui.gd` | Add gift button, +2 affinity on quest submit, extra quest at tier 2 |
| `scripts/systems/save_manager.gd` | Save affinity data |
| `scripts/systems/game_manager.gd` | Load affinity data |
| `docs/progress.md` | Update Layer 5 checkboxes |

### Autoload Order

AffinityManager added after CodexManager, before ShopManager:
`... CodexManager, AffinityManager, ShopManager, UIConfig`

## Persistence (SaveManager)

New field in save data under `"affinity"` key:
- `affinities: Dictionary` — npc_id -> int
- `gift_given_today: Dictionary` — npc_id -> bool

## Day Reset

AffinityManager connects to `TimeManager.day_changed` and clears `gift_given_today`.
