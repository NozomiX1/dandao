# Secret Realm Phase A Design — 秘境核心

## Overview

Add the first secret realm "灵泉山" (Spirit Spring Mountain) with 3 floors. Each floor is a single room with randomly generated events. Players enter from wilderness, progress floor by floor, and choose "go deeper" or "retreat with loot" after each floor. This implements the core risk/reward exploration loop from the master design doc (Layer 3).

## Design Decisions

- **Map generation**: Room-template per floor (single room per layer, no multi-room navigation)
- **Structure**: 1 realm, 3 floors, each floor = 1 room with 2 random events
- **Entry**: From wilderness map, costs 1 time period
- **Retreat**: Keep all loot. Defeat: lose 50% of realm loot, forced exit.
- **No floor-by-floor scene transitions**: Single scene manages all floors by clearing and regenerating content.

## Realm Data (data/realms.json)

```json
{
  "lingquan": {
    "name": "灵泉山",
    "floors": 3,
    "floor_config": [
      {
        "beast_pool": ["lingtu"],
        "gather_pool": ["qingzhi", "chiyan"],
        "gather_quality_min": 1,
        "gather_quality_max": 2
      },
      {
        "beast_pool": ["lingtu", "huoque"],
        "gather_pool": ["chiyan", "houtu", "zi_lingzhi"],
        "gather_quality_min": 2,
        "gather_quality_max": 3
      },
      {
        "beast_pool": ["huoque", "hangui"],
        "gather_pool": ["zi_lingzhi", "jiuyang", "hanbinglian"],
        "gather_quality_min": 2,
        "gather_quality_max": 3
      }
    ]
  }
}
```

Floor difficulty progression:
- Floor 1: Weak beast (lingtu), common herbs, quality 良品-上品
- Floor 2: Medium beasts, mix of common + rare herbs, quality 上品-极品
- Floor 3: Strong beasts, rare herbs only, quality 上品-极品

## Event System

Each floor generates 2 events from a weighted pool:

| Event | Weight | Content | Constraint |
|-------|--------|---------|------------|
| battle | 40 | Fight a random beast from floor's beast_pool | At least 1 battle across all 3 floors |
| gather | 35 | 2-3 gatherable herb nodes from floor's gather_pool | None |
| spring | 25 | Restore 50% max HP automatically | Max 1 per realm run |

### Event generation algorithm:
1. For each floor, draw 2 events from weighted pool
2. Apply constraints: if no battle drawn after floor 2, force one on floor 3. If spring already drawn, replace with next weighted pick.
3. Events execute sequentially within a floor.

### Event execution:
- **battle**: Trigger BattleManager.start_battle() with a random beast from the floor's pool. Victory adds drops to realm_loot. Defeat triggers SecretRealmManager.on_defeat().
- **gather**: Spawn 2-3 gatherable nodes in the room. Player walks to them and interacts. Collected items added to realm_loot.
- **spring**: Automatic HP restore, show floating text "灵泉恢复！生命 +50%", brief pause.

## New Autoload: SecretRealmManager

```
scripts/systems/secret_realm_manager.gd
```

State:
- `current_realm: String` — active realm ID (e.g. "lingquan")
- `current_floor: int` — 1-indexed current floor
- `realm_loot: Array` — accumulated items this run [{item_id, count}]
- `realm_active: bool` — whether player is in a realm
- `floor_events: Array` — events for current floor [{type, data}]
- `current_event_index: int` — which event is being processed
- `spring_used: bool` — whether spring event already occurred this run
- `battle_occurred: bool` — whether at least one battle happened this run

Key methods:
- `enter_realm(realm_id)` — initialize run state, load floor 1
- `generate_events(floor_index) -> Array` — weighted random with constraints
- `start_next_event()` — process next event in floor_events
- `on_event_complete()` — advance to next event or show floor-complete UI
- `add_loot(item_id, count)` — add to realm_loot
- `advance_floor()` — increment floor, regenerate events, reset room
- `retreat()` — grant all realm_loot to Inventory, exit to wilderness
- `on_defeat()` — remove 50% of realm_loot randomly, grant rest, exit to wilderness

## Scene: secret_realm.tscn

```
SecretRealm (Node2D) [scripts/maps/secret_realm.gd]
├── Background (ColorRect: 400x320, color 0.08, 0.15, 0.2)
├── FloorLabel (Label, centered top, "灵泉山 第X层")
├── GatherPoints (Node2D, dynamic gather node container)
├── Spawns (Node2D)
│   └── default_spawn (Marker2D at 200, 200)
├── Player (CharacterBody2D instance)
│   └── Camera2D (limits: 0-400, 0-320)
├── DayNight (CanvasModulate)
├── HUD, ZoneLabel, PauseMenu, HotbarUI, DaySummary
├── BattleUI, InventoryUI, FloatingText
└── RealmUI (CanvasLayer) [scripts/ui/realm_ui.gd]
```

### secret_realm.gd responsibilities:
- On _ready: call SecretRealmManager.enter_realm() if not already active
- Listen to SecretRealmManager signals to spawn gather nodes, trigger battles, show spring effect
- On floor change: clear GatherPoints children, reset player position, update FloorLabel

### Floor transition (no scene change):
1. Clear all dynamic children under GatherPoints
2. Reset player position to default_spawn
3. Update FloorLabel text
4. Generate and execute new events

## RealmUI (Layer-Complete Panel)

```
scripts/ui/realm_ui.gd
scenes/ui/realm_ui.tscn
```

CanvasLayer panel shown after all events on a floor complete:

- Title: "灵泉山 第X层 完成"
- Floor loot list (items gained this floor)
- Cumulative loot summary
- Buttons:
  - "继续深入（第X+1层）" — calls SecretRealmManager.advance_floor()
  - "带着战利品离开" — calls SecretRealmManager.retreat()
- On final floor (3): only "带着战利品离开" button

Follows existing UI pattern: CanvasLayer, layer=20, process_mode=ALWAYS, pauses tree on open.

## Integration with Existing Systems

### Wilderness scene
- Add "秘境入口" Area2D zone near left side of map
- Player interacts → check TimeManager has remaining time → GameManager.change_scene("secret_realm.tscn")
- Consume 1 time period via TimeManager

### BattleManager
- Modify battle_over handler: if SecretRealmManager.realm_active, add drops to realm_loot instead of Inventory directly
- On defeat in realm: call SecretRealmManager.on_defeat() instead of existing defeat penalty

### TimeManager
- No structural changes. Realm entry consumes 1 time period via existing advance_phase() or similar.

### project.godot
- Register SecretRealmManager autoload (after BattleManager, before UIConfig)

## Exit flows

| Scenario | Loot | Destination |
|----------|------|-------------|
| Retreat (player choice) | 100% realm_loot → Inventory | wilderness (spawn_from_homestead) |
| Clear floor 3 | 100% realm_loot → Inventory | wilderness |
| Defeat in battle | 50% realm_loot → Inventory | wilderness |

## Out of Scope (Phase B/C)

- Five-element weakness system (Phase B)
- New beast types beyond existing 3 (Phase B)
- Boss rooms, trap events, treasure chests (Phase C)
- Recipe fragment drops (Phase C)
- Minimap (not needed for single-room floors)
- Multiple realms (later expansion)
