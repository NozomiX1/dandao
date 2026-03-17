# Phase 1A: Farming System + Market — Design

> Project: 灵山药庄 / Spirit Mountain Apothecary
> Date: 2026-03-17

## Decisions

- Tool system: Bottom hotbar (8 slots), number keys / scroll wheel to switch
- Farming style: Stardew Valley — free tilling with tools on faced tile
- Farmable area: Only within HerbGarden Area2D zone
- Watering penalty: Missing a day degrades quality by one tier (not halt growth)
- Season: Deferred to Phase 2, data fields reserved
- Market: Menu UI triggered from homestead exit, not walkable map

## Tool System

- Bottom hotbar, 8 slots, current selection highlighted
- Slot 1-2: fixed tools (Hoe, Watering Can)
- Slot 3-8: items (seeds, herbs, etc.)
- Number keys 1-8 or scroll wheel to switch
- Press interact key → use current tool/item on faced tile
- Empty hand + interact on mature crop = harvest

## Farming Flow

### Tile State Machine

```
Grass → [Hoe] → Tilled
Tilled → [Seed] → Planted(herb_id, day=0, missed=0)
Planted → [WateringCan] → Watered (flag for current day)
Day End: if watered → growth_day++, reset flag
          if not watered → growth_day++, missed++, reset flag
growth_day >= herb.grow_days → Mature
Mature → [Interact] → Harvest → Tilled (ready for replanting)
```

### Constraints

- Only tiles within HerbGarden Area2D can be tilled
- Cannot plant on already-planted tiles
- Cannot water non-planted tiles
- Harvesting yields herb item with quality based on missed days

## Quality System

| Missed Days | Quality | Sale Multiplier |
|-------------|---------|-----------------|
| 0 | 极品 (Supreme) | ×1.5 |
| 1 | 上品 (Superior) | ×1.0 |
| 2 | 良品 (Good) | ×0.75 |
| 3+ | 凡品 (Common) | ×0.5 |

## Herb Data (Phase 1 — 6 types)

| Herb | Element | Grow Days | Seed Cost | Base Sale |
|------|---------|-----------|-----------|-----------|
| 青芝草 | Wood | 2 | 10 | 25 |
| 赤焰花 | Fire | 3 | 20 | 45 |
| 灵芝 | Wood | 5 | 50 | 120 |
| 阳炎菇 | Fire | 2 | 15 | 30 |
| 月华草 | Water | 3 | 20 | 40 |
| 厚土根 | Earth | 4 | 25 | 60 |

Data stored in JSON, season field reserved but not enforced.

## Market (Mountain Town)

- Triggered by walking to homestead exit → confirmation dialog → full-screen menu UI
- Two shops in Phase 1:
  - Seed Shop: buy 6 seed types
  - General Store: sell herb materials for spirit stones
- Buy/sell via list + quantity selector
- Esc or "Return" button → back to homestead

## Day End Summary

- Triggers when TimeManager reaches DAY_END_HOUR
- Summary screen: today's harvests, spirit stone changes, farm status
- Processing: advance growth, reset watered flags
- Confirm → next morning

## Architecture

### New Autoload: FarmManager
- Tracks all farm tile states: Dictionary[Vector2i] → FarmTileData
- FarmTileData: {state, herb_id, growth_day, missed_days, watered_today}
- Handles day-end growth logic
- Save/load interface

### Inventory Extension
- Items have type: "tool" | "seed" | "herb" | "misc"
- Items have metadata: herb_id, quality, element, etc.

### Data Files
- data/herbs.json — herb definitions
- data/shop.json — shop inventory and prices

## Completion Criteria

- [ ] Hotbar visible at bottom, tool switching works
- [ ] Can till soil in herb garden area with hoe
- [ ] Can plant seeds on tilled soil
- [ ] Can water planted crops
- [ ] Crops grow over multiple days, visual stages change
- [ ] Harvest yields herbs with quality based on watering
- [ ] Can walk to exit, open market, buy seeds, sell herbs
- [ ] Day-end summary shows and advances farm state
- [ ] Save/load preserves all farm state
