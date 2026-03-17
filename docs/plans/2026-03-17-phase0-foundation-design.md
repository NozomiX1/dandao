# Phase 0: Technical Foundation Design

> Project: 灵山药庄 / Spirit Mountain Apothecary
> Engine: Godot 4.6 + GDScript
> Date: 2026-03-17

## Decisions

- Resolution: 320×180 internal, 1280×720 window (4x integer scale)
- Tile size: 16×16
- Movement: Free pixel movement + face-direction grid interaction (Stardew Valley style)
- Time: Real-time flowing clock (not action-based)
- Art tool: Nano Banana (placeholder sprites until assets ready)

## Project Structure

```
res://
├── scenes/
│   ├── player/        # Player character scene
│   ├── maps/          # Map scenes (homestead, etc.)
│   └── ui/            # UI scenes
├── scripts/
│   ├── player/        # Player movement, interaction
│   ├── systems/       # Global systems (time, save, etc.)
│   └── ui/            # UI scripts
├── assets/
│   ├── sprites/
│   │   ├── player/
│   │   ├── herbs/
│   │   └── ui/
│   └── tilesets/
│       └── homestead/
├── data/              # JSON config files
└── addons/            # Plugins (MCP addon)
```

## Rendering Config

- Viewport stretch mode, integer scaling
- Texture filter: Nearest (sharp pixels)
- Snap 2D transforms/vertices to pixel
- Window: 1280×720, resizable with aspect ratio lock

## Player Character

- CharacterBody2D with CollisionShape2D
- Free pixel movement, 4 directions, ~80 px/s
- Face direction tracked (last input direction)
- Interaction: press key → raycast/area check on faced tile
- Highlight indicator on the tile being faced
- AnimationPlayer: idle_down/up/left/right, walk_down/up/left/right
- Placeholder: colored rectangle until art assets ready

## Map System

- TileMapLayer (Godot 4.6 style, not legacy TileMap)
- Layers: ground, walls/collision, decoration
- Placeholder tileset: colored blocks for different zones
- Functional zones marked with Area2D:
  - 药田区 (Herb Garden)
  - 丹房 (Alchemy Room)
  - 药铺 (Medicine Shop)
  - 卧房 (Bedroom)
  - 出口 (Exit to mountain)

## Autoload Singletons

| Singleton     | Responsibility                          |
|---------------|----------------------------------------|
| GameManager   | Game state, scene transitions          |
| TimeManager   | Game clock, day/night cycle, day end   |
| SaveManager   | JSON save/load to user://save.json     |
| Inventory     | Item storage (skeleton only in Phase 0)|

## Time System

- Real-time flowing game clock
- 1 real second ≈ configurable game minutes (tunable ratio)
- Clock displayed in top status bar (e.g., "第3天 午时")
- Day phases derived from clock: morning / afternoon / evening / night
- CanvasModulate shifts color continuously based on time
- Night threshold triggers day-end summary screen
- Player can sleep in bedroom to end day early

## Save System

- Format: JSON at user://save.json
- Phase 0 fields: player position, current scene, current date/time
- Save on sleep / manual save
- Load on game start if save exists

## UI (Phase 0 scope)

- Top status bar: day count + current time display
- Dialog box: bottom of screen, character-by-character text reveal
- Zone label: centered fade-in text when entering a functional area
- Pause menu: continue / save / quit

## Completion Criteria

- [ ] Player walks freely in homestead, collisions work
- [ ] Functional zones detected and labeled on entry
- [ ] Game clock flows, sky color changes with time
- [ ] Can save, quit, reload and resume at same position/time
