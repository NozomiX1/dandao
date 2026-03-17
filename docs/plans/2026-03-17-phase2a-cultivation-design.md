# Phase 2A: Cultivation System — Design

> Project: 灵山药庄 / Spirit Mountain Apothecary
> Date: 2026-03-17

## Decisions

- Cultivation style: Meditation (time investment) in bedroom zone
- Realm system: 4 linear realms, auto-breakthrough on threshold
- Realm benefits: Numeric bonuses only (speed, alchemy quality, meditate rate)
- Elixir effects: Direct cultivation EXP gain (no buff/timer system)
- Meditation interaction: Select duration menu, time skips forward
- Season system: Deferred to Phase 2B

## Realm System (4 Levels)

| Realm | Required EXP | Speed Bonus | Alchemy Bonus | Meditate Rate (EXP/hr) |
|-------|-------------|-------------|---------------|----------------------|
| 炼气 (Qi Refining) | 0 | +0% | +0 | 10 |
| 筑基 (Foundation) | 200 | +10% | +0 | 15 |
| 金丹 (Golden Core) | 600 | +15% | +1 | 20 |
| 元婴 (Nascent Soul) | 1500 | +20% | +1 | 30 |

- EXP only increases, never decreases
- Auto-breakthrough when EXP reaches threshold
- Breakthrough shows floating text + notification
- Realm data stored in `data/cultivation.json`

## Elixir Cultivation EXP

| Elixir | Common | Good | Superior | Supreme |
|--------|--------|------|----------|---------|
| 培元丹 | 15 | 25 | 40 | 60 |
| 淬火丹 | 18 | 30 | 45 | 70 |
| 生息丹 | 20 | 35 | 50 | 80 |
| 润泽丹 | 18 | 30 | 48 | 72 |
| 固土丹 | 22 | 38 | 55 | 85 |

Stored in recipes.json `effect` field as `{"type": "cultivation", "base_exp": N}`.
Actual EXP = base_exp × quality_multiplier (0.5 / 0.75 / 1.0 / 1.5).

## Meditation System

### Flow

1. Player enters Bedroom zone, interact with empty hand
2. Meditation panel opens: shows realm, EXP progress, duration options
3. Player selects duration (1/2/4 hours), confirms
4. Game time fast-forwards, EXP gained = meditate_rate × hours
5. If remaining time before DAY_END insufficient, meditate until day end only
6. Panel shows result: "获得 40 修为", player closes

### Meditation Panel Layout

```
        — 修 炼 —
  境界: 炼气
  修为: 85 / 200
  [████████░░░░░░░] 42%

  打坐效率: 10修为/时辰

  [打坐1时辰]  [打坐2时辰]  [打坐4时辰]
              [关闭]
```

### Time Skip Handling

- Calls TimeManager to advance game hours
- If selected hours would exceed day end, clamp to remaining hours
- Partial hours give proportional EXP
- No animation needed, instant time skip

## Elixir Consumption

- Player selects elixir in hotbar, presses interact to consume
- Consumes 1 elixir, gains corresponding cultivation EXP
- Floating text shows "+60修为" (purple color)
- Works anywhere, not zone-restricted
- Item key format: `elixir:recipe_id:quality` (already exists)

## Realm Bonus Integration Points

| Bonus | File | Implementation |
|-------|------|---------------|
| Move speed | player.gd | `SPEED * CultivationManager.get_speed_multiplier()` |
| Alchemy quality | alchemy_manager.gd | `+ CultivationManager.get_alchemy_bonus()` in calculate_quality |
| Meditate rate | meditate_ui.gd | `CultivationManager.get_meditate_rate()` |

## Architecture

### New Data File
- `data/cultivation.json` — realm definitions (thresholds, bonuses)

### New Autoload: CultivationManager
- `exp: int` — current cultivation EXP
- `level: int` — current realm index (0-3)
- `add_exp(amount: int)` — add EXP, check for breakthrough
- `get_level_name() -> String` — "炼气"/"筑基"/"金丹"/"元婴"
- `get_speed_multiplier() -> float` — 1.0 / 1.1 / 1.15 / 1.2
- `get_alchemy_bonus() -> int` — 0 / 0 / 1 / 1
- `get_meditate_rate() -> int` — 10 / 15 / 20 / 30
- `get_progress() -> float` — 0.0-1.0 progress to next realm
- `get_save_data() -> Dictionary` / `load_save_data(data: Dictionary)`

### New Scene/Script
- `scenes/ui/meditate.tscn` + `scripts/ui/meditate_ui.gd` — meditation panel

### Modified Files

| File | Change |
|------|--------|
| `project.godot` | Register CultivationManager autoload |
| `data/recipes.json` | Add `effect` field to all 5 recipes |
| `scripts/player/player.gd` | Speed multiplier; elixir consumption; bedroom interaction |
| `scripts/systems/alchemy_manager.gd` | Add realm bonus to calculate_quality |
| `scripts/systems/save_manager.gd` | Add cultivation to save data |
| `scripts/systems/game_manager.gd` | Add cultivation to load data |
| `scripts/systems/event_bus.gd` | Add `meditate_requested`, `level_up` signals |
| `scripts/ui/hud.gd` + `scenes/ui/hud.tscn` | Show realm + EXP in HUD |
| `scripts/ui/day_summary.gd` | Show daily EXP gained |
| `scenes/maps/homestead.tscn` | Mount meditation panel |

### EventBus New Signals
- `meditate_requested` — triggered by bedroom zone interaction
- `level_up(level_name: String)` — triggered on realm breakthrough

### HUD Realm Display
- New label in top status bar: "炼气 85/200"
- Flashes gold on breakthrough

## Completion Criteria

- [ ] cultivation.json with 4 realm definitions
- [ ] CultivationManager autoload with EXP tracking and realm checking
- [ ] Meditation panel opens in bedroom, time skip works
- [ ] Meditation gives EXP based on rate × hours, clamped to day end
- [ ] Elixirs consumable from hotbar, grant cultivation EXP
- [ ] Realm breakthrough triggers notification
- [ ] Speed bonus applied to player movement
- [ ] Alchemy quality bonus applied in calculate_quality
- [ ] HUD shows current realm and EXP progress
- [ ] Day summary shows EXP gained today
- [ ] Save/load preserves cultivation state
