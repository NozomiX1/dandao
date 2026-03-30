# Phase C: Boss Rooms + Special Events Design

## Overview

Add a fixed Boss encounter on floor 3 of the secret realm, a recipe fragment collection system, and two new event types (treasure chest, trap). This gives the secret realm a clear endgame goal and more event variety.

## Design Decisions

- **Boss trigger**: Fixed after floor 3's normal events (not random)
- **Boss**: 石魔傀 (Stone Golem), earth element, from master design doc
- **Recipe fragments**: Universal item, collect 3 to exchange for 1 random locked recipe
- **Treasure**: Instant random reward (stones/seed/herb), no interaction needed
- **Trap**: Flat 25 HP damage

## Boss: 石魔傀 (shimoguai)

| Field | Value |
|-------|-------|
| ID | shimoguai |
| Name | 石魔傀 |
| Element | earth |
| HP | 120 |
| ATK | 16 |
| DEF | 10 |
| Drops | recipe_fragment 100% (1), beast_shimoguai_core 100% (1-2) |
| EXP | 60 |
| Stones | 50-80 |

### Trigger mechanism

Floor 3 event flow changes from:
1. Generate 2 random events → execute → floor_completed

To:
1. Generate 2 random events → execute → Boss event → execute → floor_completed

SecretRealmManager tracks `boss_pending: bool`. After the last normal event on floor 3, instead of emitting floor_completed, it emits a boss event. After boss victory, floor_completed fires.

Boss defeat = same as normal defeat (SecretRealmManager.on_defeat, lose 50% loot, exit).

## Recipe Fragment System

### Item
- ID: `recipe_fragment`
- Display name: 丹方碎片
- Stored in Inventory like any item (in realm: stored in realm_loot first)

### Beast material
- ID: `beast_shimoguai_core`
- Display name: 灵石矿

### Exchange mechanic
- Location: Alchemy UI (丹房)
- New button: "兑换丹方（需3碎片）"
- On click: if Inventory has >= 3 recipe_fragment:
  - Remove 3 fragments
  - Find all locked recipes not yet unlocked
  - If none available: show "已全部解锁！"
  - Otherwise: randomly pick one, call AlchemyManager.unlock_recipe(), show "解锁新丹方：XXX！"
- Button disabled if < 3 fragments or no locked recipes remain

## New Event Types

### Updated event pool weights

| Event | Weight | Constraint |
|-------|--------|------------|
| battle | 35 | At least 1 across all floors |
| gather | 30 | None |
| spring | 15 | Max 1 per realm run |
| treasure | 10 | None |
| trap | 10 | None |

### Treasure event
- Instant reward, no player interaction needed
- Random reward from pool:
  - 33%: Stones 20-50
  - 33%: Random seed x1 (from floor's gather_pool herbs, as seed_herbid)
  - 34%: Random herb x1 (from floor's gather_pool, quality 上品=2)
- Show floating text: "发现宝箱！获得 XXX"
- Auto-complete after 1 second delay (same as spring)

### Trap event
- Instant damage: -25 HP (clamped to min 1, won't kill player)
- Show floating text: "触发陷阱！受到 25 伤害"
- Auto-complete after 1 second delay

## Realm Data Update (data/realms.json)

Add boss_id to realm config:
```json
{
  "lingquan": {
    "name": "灵泉山",
    "floors": 3,
    "boss_id": "shimoguai",
    "floor_config": [...]
  }
}
```

## Module Changes

### data/beasts.json
- Add shimoguai entry

### data/realms.json
- Add boss_id field

### scripts/systems/secret_realm_manager.gd
- Add `boss_pending: bool` state variable
- Modify `on_event_complete()`: on final floor, after last normal event, if boss_id exists, set boss_pending and emit boss event instead of floor_completed
- After boss victory, emit floor_completed
- Add treasure/trap to event pool with weights 10/10
- Update generate_events() pool weights: battle=35, gather=30, spring=15, treasure=10, trap=10
- Reset boss_pending in _reset()

### scripts/maps/secret_realm.gd
- Handle "treasure" event: generate reward, add to loot, show floating text, auto-complete
- Handle "trap" event: deal 25 HP damage, show floating text, auto-complete
- Handle "boss" event: spawn boss beast (same as battle but uses boss_id)

### scripts/systems/item_db.gd
- Add recipe_fragment and beast_shimoguai_core to display names

### scripts/ui/alchemy_ui.gd
- Add "兑换丹方" button in recipe book section
- Exchange logic: consume 3 fragments, unlock random locked recipe

## Out of Scope
- Boss special attacks or phases (uses same battle system as normal beasts)
- Multiple bosses (one per realm, expandable later)
- Fragment crafting UI (just a button in alchemy)
- Boss health bar differences (uses same HP bar)
