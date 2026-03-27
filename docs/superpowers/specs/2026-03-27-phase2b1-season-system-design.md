# Phase 2B-1: Season System — Design

> Project: 灵山药庄 / Spirit Mountain Apothecary
> Date: 2026-03-27

## Overview

Four-season cycle that affects herb farming, growth speed, and market prices. Adds strategic depth to the daily loop by making players plan planting around seasonal availability and stockpile off-season herbs for higher sale prices.

## Decisions

- Season length: 7 days per season, 28 days per year
- Season impact: farming-focused (planting restrictions + growth speed + price)
- Cross-season crops: survive but grow at half speed, never die
- Winter: only water-element herbs plantable, serves as planning/meditation period
- No season impact on alchemy or meditation (kept simple)

## Season Cycle

| Season | Days | Chinese |
|--------|------|---------|
| Spring | 1-7 | 春 |
| Summer | 8-14 | 夏 |
| Autumn | 15-21 | 秋 |
| Winter | 22-28 | 冬 |

Day 29 → wraps to Day 1 of Year 2. Seasons cycle indefinitely.

## Herb-Season Mapping

Based on five-element (五行) associations:

| Herb | ID | Element | Seasons | Rationale |
|------|----|---------|---------|-----------|
| 青芝草 | qingzhi | wood | spring, summer | Wood grows in spring/summer |
| 赤焰花 | chiyan | fire | summer | Fire peaks in summer |
| 月华草 | yuehua | water | autumn, winter | Water in cool seasons |
| 厚土根 | houtu | earth | spring, autumn | Earth is stable, two seasons |
| 金锋叶 | jinfeng | metal | autumn | Metal in harvest season |
| 灵芝 | lingzhi | wood | spring, summer | Same as wood-element |
| 阳炎菇 | yangyan | fire | summer | Same as fire-element |

### Season Availability Summary

| Herb | Spring | Summer | Autumn | Winter |
|------|--------|--------|--------|--------|
| 青芝草 | Y | Y | - | - |
| 赤焰花 | - | Y | - | - |
| 月华草 | - | - | Y | Y |
| 厚土根 | Y | - | Y | - |
| 金锋叶 | - | - | Y | - |
| 灵芝 | Y | Y | - | - |
| 阳炎菇 | - | Y | - | - |

## Growth Speed

- **In-season planting**: normal `grow_days` from herbs.json
- **Cross-season survival**: if a planted (not yet mature) crop enters a season where it's NOT in its `seasons` list, growth progress per day = 0.5 instead of 1.0 (effectively doubling remaining grow time)
- **Already mature crops**: unaffected by season change, can be harvested anytime
- Implementation: `farm_manager.gd` `_on_day_changed()` checks season when incrementing `growth_day`

### Growth Day Tracking

Change `growth_day` from int to float to support half-day increments:
- In-season day: `growth_day += 1.0`
- Off-season day: `growth_day += 0.5`
- Mature check: `growth_day >= herb.grow_days` (comparing float to int is fine)

## Market Price Modifiers

Herb sale price at market is modified by seasonal availability:

| Condition | Price Modifier |
|-----------|---------------|
| Herb is in-season (can be planted now) | ×1.0 (base price) |
| Herb is off-season (cannot be planted now) | ×1.5 (scarcity premium) |

This applies to herb sales in `market_ui.gd`. Elixir prices are NOT affected by season (elixirs are crafted goods, not raw materials).

### Seed Shop Changes

In `market_ui.gd` buy tab:
- Seeds for in-season herbs: shown normally
- Seeds for off-season herbs: shown with "(非当季)" label, still purchasable but cannot be planted until the right season
- Seed prices are NOT affected by season (cost stays constant)

## Data Structure Changes

### herbs.json

Add `seasons` array to each herb entry:

```json
{
  "qingzhi": {
    "name": "青芝草",
    "element": "wood",
    "grow_days": 2,
    "seed_cost": 10,
    "base_sale": 25,
    "seasons": ["spring", "summer"]
  }
}
```

## TimeManager Changes

### New Methods

```gdscript
func get_season() -> String:
    # Returns "spring", "summer", "autumn", "winter"
    var day_in_year := ((day - 1) % 28)
    if day_in_year < 7: return "spring"
    if day_in_year < 14: return "summer"
    if day_in_year < 21: return "autumn"
    return "winter"

func get_season_name() -> String:
    # Returns "春", "夏", "秋", "冬"
    match get_season():
        "spring": return "春"
        "summer": return "夏"
        "autumn": return "秋"
        "winter": return "冬"
        _: return ""

func get_season_day() -> int:
    # Returns 1-7: which day within the current season
    return ((day - 1) % 7) + 1

func get_year() -> int:
    return ((day - 1) / 28) + 1
```

### New Signal

```gdscript
signal season_changed(season: String)
```

Emitted in `advance_to_next_day()` when the season actually changes (compare before/after).

### Time Display

`get_time_string()` changes from `"第X天 HH:MM"` to `"第X年 春·第Y天 HH:MM"`.

## FarmManager Changes

### plant() — Season Check

Before allowing planting, check if the herb is in-season:

```gdscript
func plant(pos: Vector2i, herb_id: String) -> bool:
    # ... existing checks ...
    var herb := ItemDB.get_herb(herb_id)
    var seasons: Array = herb.get("seasons", [])
    if not seasons.has(TimeManager.get_season()):
        return false  # Cannot plant off-season
    # ... rest of planting logic ...
```

### _on_day_changed() — Growth Speed

Modify growth increment based on season:

```gdscript
func _on_day_changed(_day: int) -> void:
    var current_season := TimeManager.get_season()
    for pos in tiles:
        var tile: Dictionary = tiles[pos]
        if tile["state"] == TileState.PLANTED:
            if not tile["watered_today"]:
                tile["missed_days"] += 1
            # Season-aware growth
            var herb := ItemDB.get_herb(tile["herb_id"])
            var seasons: Array = herb.get("seasons", [])
            var growth_increment := 1.0 if seasons.has(current_season) else 0.5
            tile["growth_day"] += growth_increment
            tile["watered_today"] = false
            if tile["growth_day"] >= herb.get("grow_days", 999):
                tile["state"] = TileState.MATURE
            tile_updated.emit(pos, tile)
```

## HUD Changes

Time display label updated to show season:
- Format: `"第1年 春·第3天 08:30"`
- Season text uses color coding:
  - 春 = green (#8BC34A)
  - 夏 = red (#FF5722)
  - 秋 = orange (#FF9800)
  - 冬 = blue (#42A5F5)

## Market UI Changes

In sell mode, apply season price modifier:

```gdscript
var base_price := ItemDB.get_sale_price(herb_id, quality)
var herb := ItemDB.get_herb(herb_id)
var seasons: Array = herb.get("seasons", [])
var modifier := 1.0 if seasons.has(TimeManager.get_season()) else 1.5
var final_price := int(base_price * modifier)
```

Display shows modifier: `"45灵石(×1.5)"` for off-season herbs.

## Player Feedback

### Planting Rejection

When player tries to plant an off-season herb, show floating text:
- `"非当季无法播种"` (red color)

### Season Change Notification

On season change, show floating text at player position:
- `"— 夏 —"` (season color, larger text or centered)

## Files Modified

| File | Change |
|------|--------|
| `data/herbs.json` | Add `seasons` field to all 7 herbs |
| `scripts/systems/time_manager.gd` | Add season methods, signal, update time string |
| `scripts/systems/farm_manager.gd` | Season check in `plant()`, growth speed in `_on_day_changed()` |
| `scripts/systems/event_bus.gd` | Add any needed signals |
| `scripts/ui/market_ui.gd` | Season price modifier in sell mode, off-season labels in buy mode |
| `scripts/ui/hud.gd` + `scenes/ui/hud.tscn` | Season display in time label |
| `scripts/player/player.gd` | Floating text for off-season planting rejection |

## Completion Criteria

- [ ] herbs.json has `seasons` field for all 7 herbs
- [ ] TimeManager computes season from day, emits `season_changed`
- [ ] HUD shows year/season/day format with season color
- [ ] Cannot plant off-season herbs (with feedback message)
- [ ] Cross-season crops grow at half speed
- [ ] Market herb prices ×1.5 for off-season herbs
- [ ] Seed shop labels off-season seeds
- [ ] Season change notification shown to player
- [ ] Save/load preserves day count (season derived from day, no extra save data needed)
