# Breakthrough Trial + Realm Unlock Design Spec

Date: 2026-03-30

## Overview

Replace automatic realm level-up with breakthrough trials. When EXP reaches the threshold, the player must complete a trial (alchemy challenge or combat trial, alternating) to advance. Failure costs 20% EXP regression. Each realm unlocks tangible rewards: farmland expansion and recipe access.

## Breakthrough Trigger

When `exp >= next realm required_exp`, instead of auto-leveling:
- Set `breakthrough_ready = true`
- EXP continues to accumulate but level does not change
- In meditate_ui, when `breakthrough_ready` is true, show a "breakthrough trial" button replacing normal meditation options

## Trial Types (Alternating)

| Breakthrough | Trial Type | Content |
|-------------|-----------|---------|
| Lianqi -> Zhuji (0->1) | Alchemy | Brew peiyuan with narrowed fire targets (x0.7) |
| Zhuji -> Jindan (1->2) | Combat | Defeat xinmo_huanying (heart demon) |
| Jindan -> Yuanying (2->3) | Alchemy | Brew ningshen with narrowed fire targets (x0.6) |

## Alchemy Trial

1. Player clicks "breakthrough trial" in meditate_ui
2. Display trial description: which elixir to brew
3. Check if player has required materials in inventory. If not, show "materials insufficient" and return
4. Consume materials
5. Launch FireMinigame with narrowed target interval:
   - Original targets from recipe: `[low, high]`
   - Trial targets: midpoint stays same, interval width multiplied by narrowing factor
   - Formula: `mid = (low + high) / 2`, `half = (high - low) / 2 * factor`, `trial_targets = [mid - half, mid + half]`
6. Result: fire_modifier >= 0 means success (fire landed in target zone); fire_modifier < 0 means failure

### Trial Recipes

| Breakthrough | Recipe | Materials | Narrowing Factor |
|-------------|--------|-----------|-----------------|
| Lianqi -> Zhuji | peiyuan (培元丹) | qingzhi + houtu | 0.7 |
| Jindan -> Yuanying | ningshen (凝神丹) | zi_lingzhi + yuehua | 0.6 |

No elixir is produced on success or failure — this is a ritual, not production.

## Combat Trial

1. Player clicks "breakthrough trial" in meditate_ui
2. Display trial description: face the heart demon
3. Trigger battle via BattleManager with the heart demon beast
4. Listen to `EventBus.battle_ended(victory)` for result

### Heart Demon Data

Hardcoded in CultivationManager (not in beasts.json, not in codex):

```
xinmo_huanying (心魔幻影):
  name: "心魔幻影"
  element: "none"
  hp: 100
  atk: 14
  def: 6
  exp: 0
  stones_min: 0
  stones_max: 0
  drops: []
```

- Element "none" means no elemental weakness/resistance
- No EXP, no stones, no drops — pure trial
- Player can use elixirs in combat (hotbar) — preparation is rewarded

## Failure Penalty

On trial failure:
- EXP regresses by 20% of the current realm's EXP band
- Formula: `penalty = int((next_threshold - current_threshold) * 0.2)`
- EXP cannot go below current realm's threshold (no de-ranking)
- `breakthrough_ready` becomes false (player needs to re-accumulate EXP)
- Materials/time are consumed regardless

## Success Rewards

On trial success:
- `level` increments by 1
- `breakthrough_ready` becomes false
- Emit `level_up(level_name)` signal (existing)
- Apply realm-specific rewards (see below)
- Show congratulatory floating text

## Realm Unlock Content

| Realm Reached | Rewards |
|--------------|---------|
| Zhuji (筑基, level 1) | max_plots +3 (6->9); recipe_shop required_realm=1 recipes purchasable |
| Jindan (金丹, level 2) | max_plots +3 (9->12); recipe_shop required_realm=2 recipes purchasable; alchemy_bonus +1 (existing) |
| Yuanying (元婴, level 3) | Speed multiplier (existing); meditate rate boost (existing) |

### Farmland Expansion

FarmManager gets a new `max_plots: int` variable (initial: 6, saved/loaded).

Current `is_farmable()` checks if a position is within the herb_garden CollisionShape2D. This stays unchanged — the homestead scene should have a 12-plot collision area pre-placed.

New check: FarmManager tracks how many tiles are actively tilled/planted. When `till()` is called, if active tile count >= max_plots, refuse and return false. Player gets floating text "需要更高境界才能开垦".

On breakthrough success, CultivationManager calls `FarmManager.expand_plots(3)` which increases `max_plots` by 3.

### Recipe Shop Access

recipe_shop already has `required_realm` field per recipe entry. recipe_shop_ui.gd already checks `CultivationManager.level >= required_realm`. Since level only increases through breakthrough now, this gate is meaningful. No code change needed for recipe shop.

## Architecture

### Modified Files

| File | Change |
|------|--------|
| `scripts/systems/cultivation_manager.gd` | Remove auto-level-up. Add breakthrough_ready, trial config, heart demon data, attempt_breakthrough(), on_trial_success/failure, EXP regression |
| `scripts/ui/meditate_ui.gd` | Show breakthrough button when ready, trigger alchemy or combat trial, handle results |
| `scenes/ui/meditate.tscn` | Add FireMinigame child node instance for alchemy trials |
| `scripts/systems/farm_manager.gd` | Add max_plots variable, enforce in till(), add expand_plots() |
| `data/cultivation.json` | Add trial_type and trial_config per realm |
| `scripts/systems/save_manager.gd` | Save farm max_plots in farm data |

### No New Files

All functionality fits into existing files. FireMinigame is instanced as a child of meditate.tscn (same pattern as alchemy_ui).

### cultivation.json Changes

Add `trial_type` and `trial_config` to each realm entry (the trial describes what's needed to REACH this realm):

```json
[
  {"name": "炼气", "required_exp": 0, "speed_mult": 1.0, "alchemy_bonus": 0, "meditate_rate": 10,
   "trial_type": "none", "trial_config": {}},
  {"name": "筑基", "required_exp": 200, "speed_mult": 1.1, "alchemy_bonus": 0, "meditate_rate": 15,
   "trial_type": "alchemy", "trial_config": {"recipe_id": "peiyuan", "narrowing": 0.7, "plots_reward": 3}},
  {"name": "金丹", "required_exp": 600, "speed_mult": 1.15, "alchemy_bonus": 1, "meditate_rate": 20,
   "trial_type": "combat", "trial_config": {"beast_id": "xinmo_huanying", "plots_reward": 3}},
  {"name": "元婴", "required_exp": 1500, "speed_mult": 1.2, "alchemy_bonus": 1, "meditate_rate": 30,
   "trial_type": "alchemy", "trial_config": {"recipe_id": "ningshen", "narrowing": 0.6, "plots_reward": 0}}
]
```

### Save/Load

- `breakthrough_ready: bool` saved in cultivation data (CultivationManager.get_save_data)
- `max_plots: int` saved in farm data (FarmManager.get_save_data)
