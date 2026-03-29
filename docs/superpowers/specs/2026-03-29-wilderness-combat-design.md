# Phase 4A: Wilderness Combat System — Design

> Project: 灵山药庄 / Spirit Mountain Apothecary
> Date: 2026-03-29

## Overview

Add turn-based combat to the Spirit Mountain wilderness. Spirit beasts appear as visible entities on the map (like gatherable herbs). Players interact with empty hand to initiate combat. Combat uses a fullscreen CanvasLayer overlay with action buttons. Elixirs from the hotbar serve as the primary strategic resource in battle.

## Decisions

- Turn-based combat (not real-time or ATB)
- Visible overworld encounters (not random)
- Hotbar elixirs usable in combat (no separate loadout)
- Defeat = teleport to wilderness entrance + lose some gathered items (not death)
- 3 starter beasts (wood/fire/water) for validation
- No spell/mana system — basic attack + elixirs + defend + flee
- No battle animations — text feedback + sprite flash
- No dungeon/secret realm yet — wilderness only

## Combat Flow

```
Wilderness map: beast Area2D visible (red-tinted square)
→ Player enters zone, label shows "灵兽:碧眼灵兔"
→ Empty hand interact → BattleManager.start_battle(beast_data)
→ Battle UI opens (CanvasLayer, pauses game)
→ Turn loop:
    Player chooses: 攻击 / 丹药 / 防御 / 逃跑
    → Player action resolves
    → Beast action resolves (auto-attack)
    → Check win/lose
→ Victory: drop items, beast removed from map, floating text
→ Defeat: teleport to wilderness spawn, lose 50% of today's gathered herbs
```

## Player Combat Stats

Derived from CultivationManager at battle start:

| Stat | Base | Per Realm Level |
|------|------|-----------------|
| HP | 100 | +20 |
| SP (灵力) | 50 | +10 |
| ATK | 10 | +3 |
| DEF | 5 | +2 |

## Player Actions

| Action | Effect | Cost |
|--------|--------|------|
| 攻击 | Deal `ATK - enemy_DEF` damage (min 1) | 10 SP |
| 丹药 | Use hotbar elixir, immediate effect | Consumes item |
| 防御 | Half damage this turn, recover 5 SP | None |
| 逃跑 | 60% success, fail = take one hit | None |

When SP reaches 0, attack deals half damage (no SP cost, weaker punch).

## Elixir Battle Effects

Existing elixirs gain battle utility via their `effect.type` field:

| Effect Type | Battle Use |
|-------------|-----------|
| cultivation | Restores HP equal to base_exp value |
| (future types) | Can add attack boost, defense boost, etc. |

For now, all craftable elixirs restore HP in battle (repurposing their exp value as heal amount). This validates the "elixirs as weapons" concept without adding new elixir types yet.

## Five Elements

克制 (overcome): 木→土→水→火→金→木

| Situation | Damage Multiplier |
|-----------|-------------------|
| Attacker overcomes defender | x1.5 |
| Attacker is overcome by defender | x0.7 |
| Neutral | x1.0 |

Player's element = "none" by default (always x1.0). Future: realm or elixir could grant temporary element.

Beast attacks always use their element against player (currently always x1.0 since player has no element).

## Spirit Beasts (3 starter)

```json
{
  "lingtu": {
    "name": "碧眼灵兔",
    "element": "wood",
    "hp": 40,
    "atk": 8,
    "def": 3,
    "drops": [
      {"item": "beast_lingtu_fur", "chance": 1.0, "count": [1, 2]},
      {"item": "seed_qingzhi", "chance": 0.2, "count": [1, 1]}
    ],
    "exp": 15,
    "spirit_stones": [10, 25]
  },
  "huoque": {
    "name": "赤翎火雀",
    "element": "fire",
    "hp": 55,
    "atk": 12,
    "def": 4,
    "drops": [
      {"item": "beast_huoque_feather", "chance": 1.0, "count": [1, 2]},
      {"item": "seed_chiyan", "chance": 0.15, "count": [1, 1]}
    ],
    "exp": 25,
    "spirit_stones": [20, 40]
  },
  "hangui": {
    "name": "寒铁甲龟",
    "element": "water",
    "hp": 70,
    "atk": 7,
    "def": 8,
    "drops": [
      {"item": "beast_hangui_shell", "chance": 1.0, "count": [1, 1]},
      {"item": "seed_yuehua", "chance": 0.15, "count": [1, 1]}
    ],
    "exp": 30,
    "spirit_stones": [25, 50]
  }
}
```

## Beast Spawning

Reuse WildernessManager pattern:
- Each day, 1-3 beasts spawn at random GatherPoints (separate from herb spawns)
- Beast type weighted by difficulty: lingtu 50%, huoque 30%, hangui 20%
- Beasts are BeastEntity Area2D nodes (red-tinted square, similar to Gatherable)
- Collected/defeated beasts tracked in WildernessManager (or new BattleManager state)
- Beasts refresh daily with herbs

## Architecture

### New Files
- `data/beasts.json` — beast stats and drops
- `scripts/systems/battle_manager.gd` — autoload, combat state machine, player stats calculation
- `scripts/ui/battle_ui.gd` — combat UI (action buttons, HP bars, text log)
- `scenes/ui/battle.tscn` — combat scene (CanvasLayer)
- `scripts/maps/beast_entity.gd` — overworld beast node (like gatherable.gd)
- `scenes/maps/beast_entity.tscn` — beast scene

### Modified Files
- `scripts/systems/event_bus.gd` — add battle signals
- `scripts/player/player.gd` — add beast zone interaction
- `scripts/maps/wilderness.gd` — spawn beasts alongside herbs
- `scripts/systems/wilderness_manager.gd` — track beast spawns
- `project.godot` — register BattleManager autoload
- Map scenes — instance battle.tscn in wilderness

### BattleManager State Machine

```
IDLE → PLAYER_TURN → PLAYER_ACTION → ENEMY_TURN → ENEMY_ACTION → CHECK_RESULT
                                                                      ↓
                                                              VICTORY / DEFEAT
```

### Defeat Penalty

On defeat:
1. Remove 50% of herbs collected today (random selection from WildernessManager.collected_today)
2. Teleport player to wilderness entrance spawn
3. Show floating text "战败！失去部分采集物"

### Victory Rewards

On victory:
1. Roll drops from beast data, add to inventory
2. Grant spirit stones (random in range)
3. Grant cultivation exp
4. Remove beast from map
5. Show floating text with rewards

## Not In Scope

- Spell/skill system
- Beast AI variety (all beasts just auto-attack)
- Battle animations or sprite art
- Secret realm / dungeon maps
- Beast material crafting recipes
- Player element assignment
- Multiple enemies per battle
