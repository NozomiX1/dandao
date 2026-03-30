# Random Events System Design — 天道随机事件

## Overview

Add a daily random event system that breaks gameplay routine. Events are previewed as "明日预兆" in the day summary panel and take effect the next day. Three initial event types: herb yield boost, elixir demand spike, and crop blight.

## Design Decisions

- **Trigger timing**: Events are decided at day_ending, previewed in day summary, and activate on day_changed
- **Probability**: 40% daily chance, guaranteed after 3 consecutive eventless days
- **Initial events**: 3 types (lingqi_tide, sanxiu_visit, yaoen)
- **Duration**: All events last 1 day
- **Display**: Preview in day summary panel, floating text reminder on new day start

## Event Types

### 1. lingqi_tide (灵气潮汐)

- **Data**: Random element (wood/fire/water/earth/metal)
- **Effect**: Gathering herbs of that element yields double quantity (2 instead of 1) in wilderness and secret realm
- **Preview text**: "灵气潮汐（火）— 火系灵草产量翻倍" (green)
- **Implementation**: WildernessManager.collect() adds 2x herbs when element matches. gatherable._interact_realm() adds 2x to realm loot when element matches.

### 2. sanxiu_visit (散修来访)

- **Data**: Random unlocked recipe_id
- **Effect**: That elixir's sale price is multiplied by 3 for the day
- **Preview text**: "散修来访 — 回春丹需求大增，售价三倍" (gold)
- **Implementation**: ItemDB.get_elixir_sale_price() checks RandomEventManager.active_event and applies 3x multiplier if recipe matches.

### 3. yaoen (药瘟)

- **Data**: Number of affected tiles (1-2)
- **Effect**: On day_changed, randomly selects 1-2 PLANTED tiles and resets them to TILLED state (crop destroyed)
- **Preview text**: "药瘟将至 — 部分田地作物将枯萎" (red)
- **Implementation**: RandomEventManager calls FarmManager to wilt tiles on day_changed.

## RandomEventManager (Autoload)

```
scripts/systems/random_event_manager.gd
```

State:
- `active_event: Dictionary` — currently active event {type: String, data: Dictionary}, empty if none
- `pending_event: Dictionary` — event to activate tomorrow (shown in day summary)
- `days_since_event: int` — consecutive days without event, for guarantee mechanic

Key methods:
- `roll_next_event()` — called at day_ending. 40% chance or guaranteed if days_since_event >= 3. Picks random event type, generates data, sets pending_event.
- `activate_pending()` — called at day_changed. Moves pending_event to active_event, executes immediate effects (yaoen), resets pending.
- `get_preview_text() -> String` — returns formatted preview text for day summary.
- `get_preview_color() -> Color` — returns color for preview text.
- `clear_active()` — called at next day_ending before rolling. Clears current active_event.

Event generation:
- lingqi_tide: pick random element from ["wood", "fire", "water", "earth", "metal"]
- sanxiu_visit: pick random recipe_id from AlchemyManager.unlocked_recipes
- yaoen: data = {"count": randi_range(1, 2)}

Equal weight for all 3 event types (33% each when event triggers).

## Event Data File (data/random_events.json)

```json
{
  "lingqi_tide": {
    "name": "灵气潮汐",
    "description_template": "灵气潮汐（%s）— %s系灵草产量翻倍",
    "color": "good"
  },
  "sanxiu_visit": {
    "name": "散修来访",
    "description_template": "散修来访 — %s需求大增，售价三倍",
    "color": "opportunity"
  },
  "yaoen": {
    "name": "药瘟",
    "description_template": "药瘟将至 — 部分田地作物将枯萎",
    "color": "bad"
  }
}
```

Color mapping: good = Color(0.4, 1.0, 0.4), opportunity = Color(1.0, 0.9, 0.3), bad = Color(1.0, 0.4, 0.4)

## Module Changes

### day_summary.gd
In `_show_summary()`, after building the existing text:
1. Call `RandomEventManager.clear_active()` to end today's event
2. Call `RandomEventManager.roll_next_event()` to decide tomorrow
3. If pending_event exists, append preview text with color to summary

### wilderness_manager.gd
In `collect()`, after adding herb to inventory, check if active_event is lingqi_tide and herb element matches. If so, add another copy of the herb.

### gatherable.gd
In `_interact_realm()`, check lingqi_tide. If element matches, call `SecretRealmManager.add_loot()` twice instead of once.

### item_db.gd
In `get_elixir_sale_price()`, check if active_event is sanxiu_visit and recipe_id matches. If so, multiply price by 3.

### farm_manager.gd
No direct changes needed. RandomEventManager calls into FarmManager.tiles directly to wilt tiles on day_changed.

### project.godot
Register RandomEventManager autoload (after SecretRealmManager, before UIConfig).

## Save/Load

RandomEventManager needs save/load:
```gdscript
func get_save_data() -> Dictionary:
    return {
        "active_event": active_event,
        "pending_event": pending_event,
        "days_since_event": days_since_event,
    }
```

SaveManager and GameManager need to include this in save/load calls.

## Out of Scope
- Event stacking (only 1 event active at a time)
- Player-triggered events
- Multi-day events
- Additional event types (仙商过路, 妖兽异动, 天劫预兆) — add later as data
