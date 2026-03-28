extends Node2D

const TILE_SIZE: int = 16
const PULSE_SPEED: float = 2.0
const PULSE_MIN: float = 0.6
const PULSE_MAX: float = 1.0

const STATE_COLORS := {
	1: Color(0.45, 0.3, 0.15),      # TILLED - brown
	2: Color(0.3, 0.5, 0.2),        # PLANTED - dark green
	3: Color(0.2, 0.8, 0.3),        # MATURE - bright green
}
const WATERED_TINT := Color(0.3, 0.25, 0.12)

var _sprites: Dictionary = {}
var _mature_tiles: Dictionary = {}

func _ready() -> void:
	FarmManager.tile_updated.connect(_on_tile_updated)
	for pos in FarmManager.tiles:
		_on_tile_updated(pos, FarmManager.tiles[pos])

func _process(_delta: float) -> void:
	if _mature_tiles.is_empty():
		return
	var pulse := lerpf(PULSE_MIN, PULSE_MAX, (sin(Time.get_ticks_msec() * 0.001 * PULSE_SPEED) + 1.0) / 2.0)
	for pos in _mature_tiles:
		var spr: Sprite2D = _mature_tiles[pos]
		spr.modulate = STATE_COLORS[3] * Color(pulse, pulse, pulse, 1.0)

func _on_tile_updated(pos: Vector2i, data: Dictionary) -> void:
	var state: int = data.get("state", 0)
	if state == 0:  # NONE
		_remove_sprite(pos)
		return
	_ensure_sprite(pos)
	var spr: Sprite2D = _sprites[pos]
	var base_color: Color = STATE_COLORS.get(state, Color.WHITE)
	if state == 2 and data.get("watered_today", false):  # PLANTED + watered
		base_color = WATERED_TINT
	spr.modulate = base_color

	if state == 3:
		_mature_tiles[pos] = spr
	else:
		_mature_tiles.erase(pos)

func _ensure_sprite(pos: Vector2i) -> void:
	if _sprites.has(pos):
		return
	var spr := Sprite2D.new()
	var tex := PlaceholderTexture2D.new()
	tex.size = Vector2(TILE_SIZE, TILE_SIZE)
	spr.texture = tex
	@warning_ignore("integer_division")
	spr.position = Vector2(pos.x * TILE_SIZE + TILE_SIZE / 2, pos.y * TILE_SIZE + TILE_SIZE / 2)
	add_child(spr)
	_sprites[pos] = spr

func _remove_sprite(pos: Vector2i) -> void:
	if _sprites.has(pos):
		_sprites[pos].queue_free()
		_sprites.erase(pos)
	_mature_tiles.erase(pos)
