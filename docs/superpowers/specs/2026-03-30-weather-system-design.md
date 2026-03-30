# Weather System Design Spec

Date: 2026-03-30

## Overview

Add a daily weather system that affects herb gathering and farming. Four weather types (sunny, rainy, foggy, drought) with season-weighted probabilities. Weather is previewed at day end and activated on new day, following the same preview/activate pattern as RandomEventManager and ShopManager.

## Weather Types

| Weather | ID | Effect Summary |
|---------|-----|---------------|
| Sunny | `sunny` | Baseline, no special effects |
| Rainy | `rainy` | Water-element herb quality +1 in wilderness; all crops count as watered |
| Foggy | `foggy` | Extra 1-2 wilderness spawn points; rare herb probability 50% (normally 30%) |
| Drought | `drought` | Wilderness spawn count -1; unwatered crops get +2 missed_days instead of +1 |

## Season Weights

Each season has a probability distribution for weather types:

| Weather | Spring | Summer | Autumn | Winter |
|---------|--------|--------|--------|--------|
| sunny   | 30     | 50     | 40     | 30     |
| rainy   | 40     | 20     | 20     | 10     |
| foggy   | 20     | 10     | 30     | 20     |
| drought | 10     | 20     | 10     | 40     |

Weights are relative (sum to 100 per season). Weather is rolled once per day.

## Duration

Each weather lasts 1 day. No multi-day persistence or guaranteed switching — pure weighted random each day.

## Gathering Effects (Wilderness/Secret Realm)

### Rainy: Water-element herb quality +1

When collecting a herb in wilderness, if weather is rainy and the herb's element is "water", quality_index is incremented by 1 (capped at 3 = ji pin). Applied in `WildernessManager.collect()`.

### Foggy: Extra spawns + higher rare chance

In `WildernessManager.refresh()`:
- Spawn count: add 1-2 extra spawn points (normally 4-6, foggy makes it 5-8)
- Rare herb probability: 50% instead of 30%

### Drought: Reduced spawns

In `WildernessManager.refresh()`:
- Spawn count upper bound reduced by 1 (normally 4-6, drought makes it 4-5)
- Minimum 3 spawns

### Sunny: No effect

Baseline behavior.

## Farming Effects

### Rainy: Auto-watered

In `FarmManager._on_day_changed()`, when processing growth for planted crops: if weather is rainy, treat all crops as watered regardless of actual `watered_today` state. Specifically, skip the missed_days increment for unwatered crops.

### Drought: Double penalty for unwatered

In `FarmManager._on_day_changed()`, when processing growth for planted crops: if weather is drought and a crop was NOT watered, increment missed_days by 2 instead of 1.

### Foggy / Sunny: No farming effect

Baseline behavior.

## Preview/Activate Pattern

Follows the same pattern as RandomEventManager and ShopManager:

1. At day end (in `day_summary._show_summary()`): call `WeatherManager.roll_preview()` to generate tomorrow's weather, display it in the summary
2. On new day (in `day_summary._on_new_day()`): call `WeatherManager.activate_preview()` to make the preview weather become today's active weather
3. On first day: if no weather is set, roll immediately in `_ready()`

## Display

### Day Summary Preview

In the day summary text, after shop demand preview:
```
明日天气：雨 — 水系采药品质提升，药田免浇水
```

Each weather type has a description and color:
- Sunny: "万里无云" — Color(1.0, 0.9, 0.3) yellow
- Rainy: "细雨绵绵 — 水系采药品质提升，药田免浇水" — Color(0.4, 0.7, 1.0) blue
- Foggy: "浓雾弥漫 — 山野出现隐藏药材" — Color(0.7, 0.7, 0.8) gray
- Drought: "天干物燥 — 山野药材减少，未浇水作物品质大降" — Color(0.9, 0.5, 0.2) orange

### New Day Floating Text

On `_on_new_day()`, show floating text with weather name and color, similar to random event announcement.

## Architecture

### New Files

| File | Purpose |
|------|---------|
| `scripts/systems/weather_manager.gd` | Autoload singleton. Weather state, season weights, roll/preview/activate, effect queries |

### Modified Files

| File | Change |
|------|--------|
| `project.godot` | Register WeatherManager autoload after RandomEventManager |
| `scripts/systems/farm_manager.gd` | Check weather in `_on_day_changed`: rainy = auto-water, drought = double penalty |
| `scripts/systems/wilderness_manager.gd` | Check weather in `refresh()`: foggy = extra spawns; drought = fewer spawns. Check weather in `collect()`: rainy = water quality +1 |
| `scripts/ui/day_summary.gd` | Roll preview weather at day end, activate on new day, show floating text |
| `scripts/systems/save_manager.gd` | Save weather state |
| `scripts/systems/game_manager.gd` | Load weather state |

### Autoload Order

WeatherManager added after RandomEventManager, before ShopManager:
`... RandomEventManager, WeatherManager, ShopManager, UIConfig`

### Data

No JSON data files needed. Weather types and season weights are hardcoded constants in WeatherManager (only 4 types, simple logic).

## Persistence (SaveManager)

New fields in save data under `"weather"` key:
- `active_weather: String` — current day's weather ID
- `preview_weather: String` — tomorrow's previewed weather ID
