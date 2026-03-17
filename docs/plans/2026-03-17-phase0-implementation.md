# Phase 0: Technical Foundation — Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Build the technical foundation for 灵山药庄 — player walks around the homestead, time flows, sky color changes, save/load works.

**Architecture:** Godot 4.6 project with 4 Autoload singletons (GameManager, TimeManager, SaveManager, Inventory). Player is a CharacterBody2D with free pixel movement. Map built with TileMapLayer. Placeholder art throughout — colored rectangles and simple shapes.

**Tech Stack:** Godot 4.6, GDScript, TileMapLayer, CanvasModulate, JSON save files

---

### Task 1: Git Init + Project Config

**Files:**
- Modify: `project.godot`
- Modify: `.gitignore`

**Step 1: Initialize git repo**

```bash
cd /Users/nozomi/GameLab/xiuxian
git init
```

**Step 2: Update .gitignore**

Add common ignores:
```
# Godot 4+ specific ignores
.godot/
/android/
*.import

# OS
.DS_Store
Thumbs.db
```

**Step 3: Configure project.godot for pixel art**

Use Godot MCP `project` tool or edit project.godot to set:
- `application/config/name` = "Spirit Mountain Apothecary"
- `display/window/size/viewport_width` = 320
- `display/window/size/viewport_height` = 180
- `display/window/size/window_width_override` = 1280
- `display/window/size/window_height_override` = 720
- `display/window/stretch/mode` = "viewport"
- `display/window/stretch/aspect` = "keep"
- `rendering/textures/canvas_textures/default_texture_filter` = 0 (Nearest)
- `rendering/2d/snap/snap_2d_transforms_to_pixel` = true
- `rendering/2d/snap/snap_2d_vertices_to_pixel` = true

**Step 4: Create directory structure**

```bash
mkdir -p scenes/{player,maps,ui}
mkdir -p scripts/{player,systems,ui}
mkdir -p assets/{sprites/{player,herbs,ui},tilesets/homestead}
mkdir -p data
```

Add `.gdkeep` placeholder in each empty dir so git tracks them.

**Step 5: Commit**

```bash
git add -A
git commit -m "init: project setup with pixel art config (320×180)"
```

---

### Task 2: GameManager Autoload

**Files:**
- Create: `scripts/systems/game_manager.gd`

**Step 1: Create GameManager singleton**

```gdscript
# scripts/systems/game_manager.gd
extends Node

signal scene_changed(scene_name: String)

var current_scene_path: String = ""

func change_scene(path: String) -> void:
    current_scene_path = path
    get_tree().change_scene_to_file(path)
    scene_changed.emit(path)
```

**Step 2: Register as Autoload**

In project.godot, add to [autoload]:
```
GameManager="*res://scripts/systems/game_manager.gd"
```

**Step 3: Verify in Godot**

Run project briefly — should launch without errors (blank screen is fine).

**Step 4: Commit**

```bash
git add scripts/systems/game_manager.gd project.godot
git commit -m "feat: add GameManager autoload singleton"
```

---

### Task 3: TimeManager Autoload

**Files:**
- Create: `scripts/systems/time_manager.gd`

**Step 1: Create TimeManager**

```gdscript
# scripts/systems/time_manager.gd
extends Node

signal time_changed(hour: int, minute: int)
signal day_changed(day: int)
signal phase_changed(phase: String)

# Config
const MINUTES_PER_REAL_SECOND: float = 7.0  # 1 real sec = 7 game min → ~2 min real per game hour
const DAY_START_HOUR: int = 6
const DAY_END_HOUR: int = 22

# State
var day: int = 1
var hour: int = 6
var minute: int = 0
var paused: bool = false

var _accumulated: float = 0.0

func _process(delta: float) -> void:
    if paused:
        return
    _accumulated += delta * MINUTES_PER_REAL_SECOND
    while _accumulated >= 1.0:
        _accumulated -= 1.0
        _advance_minute()

func _advance_minute() -> void:
    minute += 1
    if minute >= 60:
        minute = 0
        hour += 1
        if hour >= DAY_END_HOUR:
            _end_day()
    time_changed.emit(hour, minute)
    var new_phase := get_phase()
    phase_changed.emit(new_phase)

func get_phase() -> String:
    if hour < 12:
        return "morning"
    elif hour < 17:
        return "afternoon"
    elif hour < 20:
        return "evening"
    else:
        return "night"

func get_time_string() -> String:
    return "第%d天 %02d:%02d" % [day, hour, minute]

func _end_day() -> void:
    day += 1
    hour = DAY_START_HOUR
    minute = 0
    _accumulated = 0.0
    day_changed.emit(day)

func get_save_data() -> Dictionary:
    return {"day": day, "hour": hour, "minute": minute}

func load_save_data(data: Dictionary) -> void:
    day = data.get("day", 1)
    hour = data.get("hour", DAY_START_HOUR)
    minute = data.get("minute", 0)
```

**Step 2: Register as Autoload in project.godot**

**Step 3: Commit**

```bash
git add scripts/systems/time_manager.gd project.godot
git commit -m "feat: add TimeManager with real-time flowing clock"
```

---

### Task 4: SaveManager Autoload

**Files:**
- Create: `scripts/systems/save_manager.gd`

**Step 1: Create SaveManager**

```gdscript
# scripts/systems/save_manager.gd
extends Node

const SAVE_PATH: String = "user://save.json"

func save_game() -> void:
    var data := {
        "time": TimeManager.get_save_data(),
        "scene": GameManager.current_scene_path,
        "player": _get_player_data(),
    }
    var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
    file.store_string(JSON.stringify(data, "\t"))

func load_game() -> Dictionary:
    if not FileAccess.file_exists(SAVE_PATH):
        return {}
    var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
    var json := JSON.new()
    json.parse(file.get_as_text())
    return json.data

func has_save() -> bool:
    return FileAccess.file_exists(SAVE_PATH)

func _get_player_data() -> Dictionary:
    var player := get_tree().get_first_node_in_group("player")
    if player:
        return {"x": player.position.x, "y": player.position.y}
    return {}
```

**Step 2: Register as Autoload**

**Step 3: Commit**

```bash
git add scripts/systems/save_manager.gd project.godot
git commit -m "feat: add SaveManager with JSON save/load"
```

---

### Task 5: Inventory Autoload (Skeleton)

**Files:**
- Create: `scripts/systems/inventory.gd`

**Step 1: Create Inventory skeleton**

```gdscript
# scripts/systems/inventory.gd
extends Node

signal inventory_changed

var items: Dictionary = {}  # item_id: String -> count: int

func add_item(item_id: String, count: int = 1) -> void:
    items[item_id] = items.get(item_id, 0) + count
    inventory_changed.emit()

func remove_item(item_id: String, count: int = 1) -> bool:
    if items.get(item_id, 0) < count:
        return false
    items[item_id] -= count
    if items[item_id] <= 0:
        items.erase(item_id)
    inventory_changed.emit()
    return true

func get_count(item_id: String) -> int:
    return items.get(item_id, 0)

func get_save_data() -> Dictionary:
    return items.duplicate()

func load_save_data(data: Dictionary) -> void:
    items = data
```

**Step 2: Register as Autoload**

**Step 3: Commit**

```bash
git add scripts/systems/inventory.gd project.godot
git commit -m "feat: add Inventory autoload skeleton"
```

---

### Task 6: Player Character

**Files:**
- Create: `scenes/player/player.tscn`
- Create: `scripts/player/player.gd`

**Step 1: Create player scene**

Scene tree:
```
Player (CharacterBody2D)
├── Sprite2D (placeholder: 16×16 colored rect)
├── CollisionShape2D (RectangleShape2D 14×14, slightly smaller than tile)
├── InteractionRaycast (RayCast2D, 16px range in faced direction)
└── TileHighlight (Sprite2D, semi-transparent square showing faced tile)
```

**Step 2: Create player script**

```gdscript
# scripts/player/player.gd
extends CharacterBody2D

const SPEED: float = 80.0
const TILE_SIZE: int = 16

@onready var sprite: Sprite2D = $Sprite2D
@onready var raycast: RayCast2D = $InteractionRaycast
@onready var tile_highlight: Sprite2D = $TileHighlight

var facing: Vector2 = Vector2.DOWN

func _physics_process(_delta: float) -> void:
    var input := Vector2.ZERO
    input.x = Input.get_axis("move_left", "move_right")
    input.y = Input.get_axis("move_up", "move_down")

    if input != Vector2.ZERO:
        input = input.normalized()
        _update_facing(input)
        velocity = input * SPEED
    else:
        velocity = Vector2.ZERO

    move_and_slide()
    _update_tile_highlight()

func _update_facing(input: Vector2) -> void:
    # Prioritize the axis with larger input
    if abs(input.x) > abs(input.y):
        facing = Vector2.RIGHT if input.x > 0 else Vector2.LEFT
    else:
        facing = Vector2.DOWN if input.y > 0 else Vector2.UP
    raycast.target_position = facing * TILE_SIZE

func _update_tile_highlight() -> void:
    # Snap highlight to the tile center the player is facing
    var target_pos := position + facing * TILE_SIZE
    var tile_pos := Vector2(
        snapped(target_pos.x, TILE_SIZE) + TILE_SIZE / 2.0 - (TILE_SIZE / 2.0 if facing.x == 0 else 0),
        snapped(target_pos.y, TILE_SIZE) + TILE_SIZE / 2.0 - (TILE_SIZE / 2.0 if facing.y == 0 else 0)
    )
    # Simpler: snap to nearest tile grid
    tile_highlight.global_position = Vector2(
        snappedi(int(target_pos.x), TILE_SIZE),
        snappedi(int(target_pos.y), TILE_SIZE)
    )

func _unhandled_input(event: InputEvent) -> void:
    if event.is_action_pressed("interact"):
        _try_interact()

func _try_interact() -> void:
    raycast.force_raycast_update()
    if raycast.is_colliding():
        var collider := raycast.get_collider()
        if collider.has_method("interact"):
            collider.interact()
```

**Step 3: Set up input map**

Add input actions in project.godot:
- `move_up`: W / Up arrow
- `move_down`: S / Down arrow
- `move_left`: A / Left arrow
- `move_right`: D / Right arrow
- `interact`: Space / Z

**Step 4: Add player to "player" group**

In scene, add Player node to group "player" so SaveManager can find it.

**Step 5: Commit**

```bash
git add scenes/player/ scripts/player/ project.godot
git commit -m "feat: add player character with free movement and tile interaction"
```

---

### Task 7: Homestead Map (Placeholder)

**Files:**
- Create: `assets/tilesets/homestead/placeholder_tileset.tres`
- Create: `scenes/maps/homestead.tscn`
- Create: `scripts/maps/zone_area.gd`

**Step 1: Create placeholder TileSet resource**

A TileSet with colored square tiles (16×16):
- Brown = dirt/ground
- Dark gray = walls (collision enabled)
- Green = herb garden area
- Red-brown = alchemy room floor
- Light brown = shop floor
- Blue-gray = bedroom floor

**Step 2: Create homestead scene**

Scene tree:
```
Homestead (Node2D)
├── TileMapLayer (ground + collision via the tileset)
├── Zones (Node2D)
│   ├── HerbGarden (Area2D + CollisionShape2D) → zone_name = "药田"
│   ├── AlchemyRoom (Area2D + CollisionShape2D) → zone_name = "丹房"
│   ├── Shop (Area2D + CollisionShape2D) → zone_name = "药铺"
│   └── Bedroom (Area2D + CollisionShape2D) → zone_name = "卧房"
├── Player (instance of player.tscn)
├── Camera2D (follows player, pixel-snapped)
└── CanvasModulate (for day/night tinting)
```

Map size: roughly 20×15 tiles (320×240 px area, slightly larger than viewport for camera movement).

**Step 3: Create zone_area.gd**

```gdscript
# scripts/maps/zone_area.gd
extends Area2D

@export var zone_name: String = ""

func _ready() -> void:
    body_entered.connect(_on_body_entered)
    body_exited.connect(_on_body_exited)

func _on_body_entered(body: Node2D) -> void:
    if body.is_in_group("player"):
        EventBus.zone_entered.emit(zone_name)

func _on_body_exited(body: Node2D) -> void:
    if body.is_in_group("player"):
        EventBus.zone_exited.emit(zone_name)
```

Note: This references an EventBus — we'll add a simple signal bus.

**Step 4: Create EventBus autoload**

```gdscript
# scripts/systems/event_bus.gd
extends Node

signal zone_entered(zone_name: String)
signal zone_exited(zone_name: String)
```

Register as Autoload.

**Step 5: Set homestead as main scene**

In project.godot: `run/main_scene="res://scenes/maps/homestead.tscn"`

**Step 6: Verify — run the project**

Player should move around, collide with walls, zones should trigger signals.

**Step 7: Commit**

```bash
git add scenes/maps/ scripts/maps/ scripts/systems/event_bus.gd assets/tilesets/ project.godot
git commit -m "feat: add homestead map with placeholder tiles and zone detection"
```

---

### Task 8: Camera + Day/Night System

**Files:**
- Create: `scripts/maps/day_night.gd`

**Step 1: Configure Camera2D on homestead**

- Attach to Player or as sibling that follows player
- Enable `position_smoothing`
- Set limits to map bounds
- Enable `Editor > Draw Limits` for visual debugging

**Step 2: Create day/night color controller**

```gdscript
# scripts/maps/day_night.gd
extends CanvasModulate

# Color tints for each phase
const TINTS := {
    "morning": Color(1.0, 1.0, 1.0),         # Normal
    "afternoon": Color(1.0, 0.95, 0.85),      # Warm
    "evening": Color(0.85, 0.75, 0.65),        # Orange
    "night": Color(0.45, 0.45, 0.7),           # Blue-dark
}

func _ready() -> void:
    TimeManager.time_changed.connect(_on_time_changed)
    _update_tint()

func _on_time_changed(_hour: int, _minute: int) -> void:
    _update_tint()

func _update_tint() -> void:
    var phase := TimeManager.get_phase()
    var target_color: Color = TINTS.get(phase, Color.WHITE)
    # Smooth transition
    var tween := create_tween()
    tween.tween_property(self, "color", target_color, 2.0)
```

**Step 3: Attach to CanvasModulate in homestead scene**

**Step 4: Verify — time should flow, sky color gradually changes**

**Step 5: Commit**

```bash
git add scripts/maps/day_night.gd scenes/maps/homestead.tscn
git commit -m "feat: add camera follow and day/night tint system"
```

---

### Task 9: Basic UI

**Files:**
- Create: `scenes/ui/hud.tscn`
- Create: `scripts/ui/hud.gd`
- Create: `scenes/ui/dialog_box.tscn`
- Create: `scripts/ui/dialog_box.gd`
- Create: `scenes/ui/zone_label.tscn`
- Create: `scripts/ui/zone_label.gd`

**Step 1: Create HUD (top status bar)**

```gdscript
# scripts/ui/hud.gd
extends CanvasLayer

@onready var time_label: Label = $TimeLabel

func _ready() -> void:
    TimeManager.time_changed.connect(_on_time_changed)
    _update()

func _on_time_changed(_h: int, _m: int) -> void:
    _update()

func _update() -> void:
    time_label.text = TimeManager.get_time_string()
```

Scene: CanvasLayer with a Label top-left, pixel font (use Godot default for now).

**Step 2: Create zone label (center screen fade)**

```gdscript
# scripts/ui/zone_label.gd
extends CanvasLayer

@onready var label: Label = $Label

func _ready() -> void:
    EventBus.zone_entered.connect(_show_zone)
    label.modulate.a = 0.0

func _show_zone(zone_name: String) -> void:
    label.text = zone_name
    var tween := create_tween()
    tween.tween_property(label, "modulate:a", 1.0, 0.3)
    tween.tween_interval(1.0)
    tween.tween_property(label, "modulate:a", 0.0, 0.5)
```

**Step 3: Create dialog box (bottom screen)**

```gdscript
# scripts/ui/dialog_box.gd
extends CanvasLayer

signal dialog_finished

@onready var panel: PanelContainer = $Panel
@onready var label: RichTextLabel = $Panel/RichTextLabel

var _full_text: String = ""
var _char_index: int = 0
var _active: bool = false
const CHAR_DELAY: float = 0.03

func show_dialog(text: String) -> void:
    _full_text = text
    _char_index = 0
    label.text = ""
    panel.visible = true
    _active = true
    _type_next()

func _type_next() -> void:
    if _char_index < _full_text.length():
        label.text += _full_text[_char_index]
        _char_index += 1
        get_tree().create_timer(CHAR_DELAY).timeout.connect(_type_next)

func _unhandled_input(event: InputEvent) -> void:
    if not _active:
        return
    if event.is_action_pressed("interact"):
        if _char_index < _full_text.length():
            # Skip to end
            label.text = _full_text
            _char_index = _full_text.length()
        else:
            # Close dialog
            panel.visible = false
            _active = false
            dialog_finished.emit()

func _ready() -> void:
    panel.visible = false
```

**Step 4: Add HUD + ZoneLabel to homestead scene (as CanvasLayer children)**

**Step 5: Verify — time shows on screen, zone names fade in/out**

**Step 6: Commit**

```bash
git add scenes/ui/ scripts/ui/
git commit -m "feat: add HUD, zone label, and dialog box UI"
```

---

### Task 10: Save/Load Integration + Pause Menu

**Files:**
- Create: `scenes/ui/pause_menu.tscn`
- Create: `scripts/ui/pause_menu.gd`

**Step 1: Create pause menu**

```gdscript
# scripts/ui/pause_menu.gd
extends CanvasLayer

@onready var panel: PanelContainer = $Panel

func _ready() -> void:
    panel.visible = false
    process_mode = Node.PROCESS_MODE_ALWAYS

func _unhandled_input(event: InputEvent) -> void:
    if event.is_action_pressed("pause"):
        _toggle_pause()

func _toggle_pause() -> void:
    var is_paused := not get_tree().paused
    get_tree().paused = is_paused
    panel.visible = is_paused
    TimeManager.paused = is_paused

func _on_continue_pressed() -> void:
    _toggle_pause()

func _on_save_pressed() -> void:
    SaveManager.save_game()

func _on_quit_pressed() -> void:
    SaveManager.save_game()
    get_tree().quit()
```

Add `pause` input action: Escape key.

**Step 2: Wire up save loading on game start**

In GameManager, add startup logic:
```gdscript
func _ready() -> void:
    if SaveManager.has_save():
        var data := SaveManager.load_game()
        TimeManager.load_save_data(data.get("time", {}))
        # Player position restored after scene loads
```

**Step 3: Restore player position after scene loads**

In player.gd, add:
```gdscript
func _ready() -> void:
    add_to_group("player")
    var save_data := SaveManager.load_game()
    var player_data: Dictionary = save_data.get("player", {})
    if player_data.has("x"):
        position = Vector2(player_data["x"], player_data["y"])
```

**Step 4: Full test cycle**

1. Run game → walk around → press Escape → Save → Quit
2. Run game again → verify player at same position, time restored

**Step 5: Commit**

```bash
git add scenes/ui/pause_menu.tscn scripts/ui/pause_menu.gd scripts/systems/ scripts/player/player.gd project.godot
git commit -m "feat: add pause menu with save/load, restore position on startup"
```

---

### Task 11: Final Polish + Verification

**Step 1: Run through all completion criteria**

- [ ] Player walks freely in homestead, collisions work
- [ ] Walk into different zones → label appears
- [ ] Time flows on HUD, sky color changes over time
- [ ] Pause → Save → Quit → Relaunch → position and time restored
- [ ] No errors in Godot console

**Step 2: Fix any issues found**

**Step 3: Final commit**

```bash
git add -A
git commit -m "chore: phase 0 technical foundation complete"
```
