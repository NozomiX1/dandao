# Phase B: Five-Element Combat + New Beasts Design

## Overview

Add five-element weakness system to combat and expand beast roster to cover all 5 elements. Players gain elemental attacks through spell selection (popup list on attack button) and elemental buff elixirs. This makes "what elixirs to bring" a meaningful strategic decision.

## Design Decisions

- **Damage multipliers**: Overcome = 1.5x, Overcome-by = 0.75x, Neutral/No-element = 1.0x
- **Player attack element sources**: Spells (popup list, costs SP) and elemental buff elixirs
- **New beasts**: 2 (earth + metal to complete all 5 elements)
- **New elixirs**: 4 elemental ATK buff elixirs + modify existing liegong (fire)
- **Beast attacks**: Carry their element but no player defense element system (future scope)

## Five-Element Overcome Relationships

Already defined in `BattleManager.ELEMENT_OVERCOME`:
```
wood → earth → water → fire → metal → wood
```

## Damage Calculation

When player attacks with element E against beast with element B:
- If ELEMENT_OVERCOME[E] == B: damage *= 1.5 (克制)
- If ELEMENT_OVERCOME[B] == E: damage *= 0.75 (被克)
- Otherwise: damage *= 1.0

No-element attacks (normal attack, no buff) always deal 1.0x.

## Spell System

Clicking "攻击" opens a popup list (same interaction as "丹药" button):

| Spell | Element | SP Cost | Notes |
|-------|---------|---------|-------|
| 普通攻击 | none | 0 (10 if SP>=10) | Current behavior unchanged |
| 木灵术 | wood | 15 | Shows "克制！" hint vs earth beasts |
| 火焰术 | fire | 15 | Shows "克制！" hint vs metal beasts |
| 水流术 | water | 15 | Shows "克制！" hint vs fire beasts |
| 土石术 | earth | 15 | Shows "克制！" hint vs water beasts |
| 金刃术 | metal | 15 | Shows "克制！" hint vs wood beasts |

Spell list shows effectiveness hints per enemy:
- Green text "克制！" if spell overcomes enemy element
- Red text "被克" if enemy overcomes spell element
- No hint otherwise

Spells always cost 15 SP (no half-damage fallback like normal attack). If SP < 15, spell buttons are disabled.

## New Beasts (2)

| ID | Name | Element | HP | ATK | DEF | Drops | EXP | Stones |
|----|------|---------|-----|-----|-----|-------|-----|--------|
| tulingsu | 土灵鼠 | earth | 45 | 10 | 5 | beast_tulingsu_whisker 100% (1-2), seed_houtu 15% (1) | 20 | 15-30 |
| jinfeng | 金翅蜂群 | metal | 50 | 14 | 3 | beast_jinfeng_honey 100% (1-2), seed_jinfeng 15% (1) | 28 | 20-40 |

New beast material display names:
- beast_tulingsu_whisker = 灵鼠须
- beast_jinfeng_honey = 金蜂蜜

## New Elemental ATK Elixirs (4 new + 1 modified)

New effect type: `atk_element_buff` — sets player attack element for N turns.

| ID | Name | Materials | Element Relation | Effect | base_sale | fire_targets | locked |
|----|------|-----------|-----------------|--------|-----------|--------------|--------|
| muling | 木灵丹 | beast_lingtu_fur + qingzhi | neutral | atk_element_buff, wood, 3 turns | 190 | [0.46, 0.66] | true |
| shuijing | 水晶丹 | beast_hangui_shell + yuehua | neutral | atk_element_buff, water, 3 turns | 190 | [0.46, 0.66] | true |
| houtu_dan | 厚土丹 | beast_tulingsu_whisker + houtu | neutral | atk_element_buff, earth, 3 turns | 190 | [0.46, 0.66] | true |
| jinfeng_dan | 金锋丹 | beast_jinfeng_honey + jinfeng | neutral | atk_element_buff, metal, 3 turns | 190 | [0.46, 0.66] | true |

Existing recipe modification:
- **liegong** (烈攻丹): Change effect from `{"type": "atk_buff", "amount": 5, "turns": 3}` to `{"type": "atk_buff", "amount": 5, "turns": 3, "element": "fire"}`. Grants ATK+5 AND sets fire element. Two-in-one.

Effect JSON format:
```json
{"type": "atk_element_buff", "element": "wood", "turns": 3}
```

## BattleManager Changes

### New state variables:
```gdscript
var player_atk_element: String = ""
var atk_element_turns: int = 0
```

### New/modified methods:
- `player_spell_attack(element: String)` — new method: costs 15 SP, applies element multiplier to damage
- `player_attack()` — modified: if player_atk_element is set, apply element multiplier
- `_calc_element_multiplier(atk_element: String) -> float` — new: returns 1.5/0.75/1.0 based on enemy element
- `player_use_elixir()` — add handling for "atk_element_buff" effect type
- `_tick_buffs()` — add element buff countdown
- `start_battle()` — reset element buff state

### Element buff interaction with atk_buff:
- `atk_element_buff` only sets element, no ATK bonus
- `atk_buff` (from liegong) sets both ATK bonus AND element
- They are independent timers. Using a new element buff overwrites the previous element.

## BattleUI Changes

### Attack button popup:
- Clicking "攻击" toggles a spell list (same as "丹药" toggles elixir list)
- List contains: 普通攻击 + 5 elemental spells
- Each spell shows: name, SP cost, element effectiveness hint vs current enemy
- Spells with SP < 15 are disabled
- Clicking a spell calls `BattleManager.player_spell_attack(element)` or `player_attack()` for normal

### Reuse existing `elixir_list` pattern:
- Add `spell_list: VBoxContainer` node to battle scene
- Toggle visibility on attack button press
- Hide when other action buttons pressed

## Data File Changes

### data/beasts.json — add 2 entries
### data/recipes.json — add 4 entries, modify liegong
### data/realms.json — update floor_config beast_pools:
```json
[
  {"beast_pool": ["lingtu", "tulingsu"], ...},
  {"beast_pool": ["lingtu", "huoque", "tulingsu"], ...},
  {"beast_pool": ["huoque", "hangui", "jinfeng"], ...}
]
```

## Other Module Changes

### ItemDB (item_db.gd)
- Add beast_tulingsu_whisker and beast_jinfeng_honey to BEAST_MATERIAL_NAMES

### WildernessManager (wilderness_manager.gd)
- Add tulingsu and jinfeng to BEAST_WEIGHTS:
```gdscript
const BEAST_WEIGHTS := {"lingtu": 50, "huoque": 25, "hangui": 15, "tulingsu": 30, "jinfeng": 20}
```

### Battle scene (scenes/ui/battle.tscn)
- Add SpellList VBoxContainer node (sibling to ElixirList)

## Out of Scope
- Player defense element (future: equipment system)
- Element-based damage from beasts to player (all beast damage is neutral for now)
- Visual spell effects/animations
- Element-specific sound effects
