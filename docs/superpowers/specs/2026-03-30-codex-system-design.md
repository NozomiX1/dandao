# Codex System Design Spec

Date: 2026-03-30

## Overview

Add a collection codex (tu jian) tracking herbs, elixirs, and beasts. Players discover entries through gameplay (gathering, brewing, combat). Each entry shows basic info when discovered, plus a cumulative interaction count. Opened via Tab key anywhere.

## Scope

Three categories, 36 total entries:
- Herbs: 10 (from herbs.json)
- Elixirs: 20 (from recipes.json)
- Beasts: 6 (from beasts.json)

## Data Model

CodexManager autoload tracks three dictionaries:

```
discovered_herbs: Dictionary    # herb_id -> {count: int}
discovered_recipes: Dictionary  # recipe_id -> {count: int}
discovered_beasts: Dictionary   # beast_id -> {count: int}
```

An entry existing in the dictionary means it has been discovered. The `count` field tracks cumulative interactions (times gathered, brewed, defeated).

## Discovery Triggers

### Herbs

Listen to `EventBus.herb_collected(herb_id, quality)`. On signal:
- Add herb_id to discovered_herbs if not present (count: 0)
- Increment count by 1

### Elixirs

Called directly from alchemy_ui.gd when a brew succeeds: `CodexManager.record_brew(recipe_id)`.
- Add recipe_id to discovered_recipes if not present (count: 0)
- Increment count by 1

No new signal needed. Inject the call at the point where alchemy_ui.gd confirms a successful brew.

### Beasts

Listen to `EventBus.battle_ended(victory)`. On signal, if victory is true:
- Read `BattleManager.enemy_id` to get the beast_id
- Add beast_id to discovered_beasts if not present (count: 0)
- Increment count by 1

## Completion Stats

`get_completion() -> Dictionary` returns `{discovered: int, total: int}`.

Total = number of herbs in herbs.json + number of recipes in recipes.json + number of beasts in beasts.json.

Discovered = discovered_herbs.size() + discovered_recipes.size() + discovered_beasts.size().

## UI

### Opening

New input action `codex` bound to Tab key. codex_ui.gd toggles open/close on Tab press via `_unhandled_input`.

### Layout

CanvasLayer (layer 20, process_mode ALWAYS) with PanelContainer, same pattern as all other UIs.

```
[药材] [丹药] [灵兽]        完成度: 12/36
──────────────────────────────
ScrollContainer with entry list
──────────────────────────────
                         [关闭]
```

Three tab buttons at top to switch category. Completion counter shows total discovered/total entries.

### Entry Display

**Undiscovered entry:** `??? — 未发现`

**Discovered herb entry:**
```
青芝草 [木]
季节：春、夏 | 产地：药田
已采集 15 次
```

Info source: herbs.json fields (name, element, seasons, wild_only). wild_only herbs show "产地：山野", others show "产地：药田".

**Discovered elixir entry:**
```
培元丹
材料：青芝草 + 厚土根
效果：修为 +40
已炼制 8 次
```

Info source: recipes.json fields (name, materials → look up herb/material names via ItemDB, effect). Effect display is a simple text summary based on effect.type.

**Discovered beast entry:**
```
碧眼灵兔 [木]
生命: 40 | 攻: 8 | 防: 3
掉落：灵兔毛
已击败 12 次
```

Info source: beasts.json fields (name, element, hp, atk, def, drops).

## Architecture

### New Files

| File | Purpose |
|------|---------|
| `scripts/systems/codex_manager.gd` | Autoload. Discovery tracking, stats queries, data loading |
| `scripts/ui/codex_ui.gd` | CanvasLayer UI. Tab switching, entry list rendering |
| `scenes/ui/codex.tscn` | UI scene |

### Modified Files

| File | Change |
|------|--------|
| `project.godot` | Register CodexManager autoload; add `codex` input action (Tab key) |
| `scripts/systems/save_manager.gd` | Save codex data |
| `scripts/systems/game_manager.gd` | Load codex data |
| `scripts/ui/alchemy_ui.gd` | Call CodexManager.record_brew() on successful brew |
| `scenes/maps/homestead.tscn` | Add codex UI instance |

### Autoload Order

CodexManager added after WeatherManager, before ShopManager:
`... WeatherManager, CodexManager, ShopManager, UIConfig`

## Persistence (SaveManager)

New field in save data under `"codex"` key:
- `herbs: Dictionary` — herb_id -> {count: int}
- `recipes: Dictionary` — recipe_id -> {count: int}
- `beasts: Dictionary` — beast_id -> {count: int}

## Element Display Names

For UI display, element IDs map to Chinese:
- wood -> 木, fire -> 火, water -> 水, earth -> 土, metal -> 金

## Effect Display

Elixir effect text is derived from effect.type in recipes.json:
- `cultivation`: "修为 +{base_exp}"
- `heal`: "恢复 {amount} 生命"
- `def_buff`: "防御 +{amount}（{turns}回合）"
- `atk_buff`: "攻击 +{amount}（{turns}回合）"
- `atk_element_buff`: "{element}属性附魔（{turns}回合）"
