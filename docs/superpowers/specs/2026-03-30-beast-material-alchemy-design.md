# Beast Material Alchemy Design

## Overview

Add 5 new alchemy recipes that use beast materials (dropped from wilderness combat) as ingredients, closing the combat-to-alchemy gameplay loop. Currently the 3 beast materials (lingtu_fur, huoque_feather, hangui_shell) have zero use after being collected.

## Design Decisions

- **Recipe structure**: 1 beast material + 1 herb (reuse existing 2-ingredient system)
- **Effect types**: Mix of combat elixirs (3) and high-value cultivation elixirs (2)
- **Combat effects**: Instant — heal, ATK buff, DEF buff. No pre-battle buff system needed.
- **Unlock**: Locked by default. Auto-unlock when player first obtains the corresponding beast material.

## New Recipes

### Combat Elixirs

| ID | Name | Materials | Element Relation | Effect | base_sale | fire_targets |
|----|------|-----------|-----------------|--------|-----------|--------------|
| huichun | 回春丹 | beast_lingtu_fur + yuehua | synergy (水生木) | heal 30 HP | 180 | [0.45, 0.65] |
| cuiti | 淬体丹 | beast_hangui_shell + jinfeng | synergy (金生水) | +5 DEF, 3 turns | 200 | [0.50, 0.70] |
| liegong | 烈攻丹 | beast_huoque_feather + chiyan | neutral (同火) | +5 ATK, 3 turns | 200 | [0.48, 0.68] |

### High-Value Cultivation Elixirs

| ID | Name | Materials | Element Relation | Effect | base_sale | fire_targets |
|----|------|-----------|-----------------|--------|-----------|--------------|
| shouling | 兽灵丹 | beast_lingtu_fur + houtu | clash (木克土) | cultivation exp 80 | 250 | [0.46, 0.66] |
| fengsui | 凤髓丹 | beast_huoque_feather + zi_lingzhi | synergy (木生火) | cultivation exp 130 | 400 | [0.50, 0.65] |

### Material Coverage

- beast_lingtu_fur (灵兔毛): 回春丹, 兽灵丹 (2 recipes)
- beast_huoque_feather (火雀羽): 烈攻丹, 凤髓丹 (2 recipes)
- beast_hangui_shell (龟甲片): 淬体丹 (1 recipe, room for future beasts)

## Effect Types (new)

Current system only has `{"type": "cultivation", "base_exp": N}`. New effect types:

```json
{"type": "heal", "amount": 30}
{"type": "atk_buff", "amount": 5, "turns": 3}
{"type": "def_buff", "amount": 5, "turns": 3}
{"type": "cultivation", "base_exp": 80}
```

## Modules to Modify

### 1. data/recipes.json
Add 5 new recipe entries with beast material IDs in materials array and new effect types.

### 2. AlchemyManager (scripts/systems/alchemy_manager.gd)
- `find_recipe()` already matches any two material IDs — beast_* IDs work as-is since matching is string-based.
- No changes needed to core matching logic.

### 3. BattleManager (scripts/systems/battle_manager.gd)
- Add `player_buffs` dictionary to track active ATK/DEF buffs with remaining turns.
- Add `apply_elixir_effect(effect: Dictionary)` method to handle heal/atk_buff/def_buff.
- Modify `_player_attack()` to add ATK buff to damage.
- Modify `_enemy_attack()` to subtract DEF buff from damage.
- Add `_tick_buffs()` to decrement turn counters at end of each round.

### 4. Battle UI (scripts/ui/battle_ui.gd)
- Update hotbar elixir usage to read effect type and call BattleManager.apply_elixir_effect().
- Display buff status (optional: show icon/text for active buffs).
- Show heal amount in combat log.

### 5. Alchemy UI (scripts/ui/alchemy_ui.gd)
- Material selection list must include beast materials from inventory (currently only shows herb items).
- Add Chinese name mapping for beast materials in selection display.

### 6. Recipe Auto-Unlock
- When beast material is added to inventory (in BattleManager victory handling), check if any locked recipes use that material.
- If found, unlock the recipe and show a notification: "获得了新的丹方灵感！".
