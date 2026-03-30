extends Node

signal tile_updated(pos: Vector2i, data: Dictionary)

enum TileState { NONE, TILLED, PLANTED, MATURE }

enum PlantResult { OK, WRONG_STATE, NO_SEED, OFF_SEASON }

var tiles: Dictionary = {}  # Vector2i -> Dictionary
var max_plots: int = 6

func _ready() -> void:
	TimeManager.day_changed.connect(_on_day_changed)

func is_farmable(pos: Vector2i) -> bool:
	var world_pos := Vector2(pos.x * 16 + 8, pos.y * 16 + 8)
	var herb_garden := get_tree().get_first_node_in_group("herb_garden")
	if herb_garden == null:
		return false
	for child in herb_garden.get_children():
		if child is CollisionShape2D:
			var shape := child.shape as RectangleShape2D
			var rect := Rect2(
				herb_garden.global_position + child.position - shape.size / 2,
				shape.size
			)
			return rect.has_point(world_pos)
	return false

func get_tile(pos: Vector2i) -> Dictionary:
	return tiles.get(pos, {})

func get_tile_state(pos: Vector2i) -> int:
	return tiles.get(pos, {}).get("state", TileState.NONE)

func till(pos: Vector2i) -> bool:
	if not is_farmable(pos):
		return false
	if get_tile_state(pos) != TileState.NONE:
		return false
	var active_count := 0
	for p in tiles:
		if tiles[p]["state"] != TileState.NONE:
			active_count += 1
	if active_count >= max_plots:
		return false
	tiles[pos] = {"state": TileState.TILLED, "herb_id": "", "growth_day": 0.0, "missed_days": 0, "watered_today": false}
	tile_updated.emit(pos, tiles[pos])
	return true

func plant(pos: Vector2i, herb_id: String) -> int:
	if get_tile_state(pos) != TileState.TILLED:
		return PlantResult.WRONG_STATE
	var herb := ItemDB.get_herb(herb_id)
	var seasons: Array = herb.get("seasons", [])
	if not seasons.has(TimeManager.get_season()):
		return PlantResult.OFF_SEASON
	var seed_id := ItemDB.get_seed_id(herb_id)
	if not Inventory.has_item(seed_id):
		return PlantResult.NO_SEED
	Inventory.remove_item(seed_id)
	tiles[pos]["state"] = TileState.PLANTED
	tiles[pos]["herb_id"] = herb_id
	tiles[pos]["growth_day"] = 0.0
	tiles[pos]["missed_days"] = 0
	tiles[pos]["watered_today"] = false
	tile_updated.emit(pos, tiles[pos])
	return PlantResult.OK

func water(pos: Vector2i) -> bool:
	var state := get_tile_state(pos)
	if state != TileState.PLANTED and state != TileState.MATURE:
		return false
	if tiles[pos]["watered_today"]:
		return false
	tiles[pos]["watered_today"] = true
	tile_updated.emit(pos, tiles[pos])
	return true

func harvest(pos: Vector2i) -> Dictionary:
	if get_tile_state(pos) != TileState.MATURE:
		return {}
	var tile_data: Dictionary = tiles[pos]
	var herb_id: String = tile_data["herb_id"]
	var quality := ItemDB.get_quality_index(tile_data["missed_days"])
	Inventory.add_herb(herb_id, quality)
	tiles[pos] = {"state": TileState.TILLED, "herb_id": "", "growth_day": 0.0, "missed_days": 0, "watered_today": false}
	tile_updated.emit(pos, tiles[pos])
	return {"herb_id": herb_id, "quality": quality}

func expand_plots(amount: int) -> void:
	max_plots += amount

func _on_day_changed(_day: int) -> void:
	var current_season := TimeManager.get_season()
	var is_rainy: bool = WeatherManager.is_rainy()
	var is_drought: bool = WeatherManager.is_drought()
	for pos in tiles:
		var tile: Dictionary = tiles[pos]
		if tile["state"] == TileState.PLANTED:
			if not tile["watered_today"] and not is_rainy:
				if is_drought:
					tile["missed_days"] += 2
				else:
					tile["missed_days"] += 1
			var herb := ItemDB.get_herb(tile["herb_id"])
			var seasons: Array = herb.get("seasons", [])
			var growth_increment := 1.0 if seasons.has(current_season) else 0.5
			tile["growth_day"] = tile.get("growth_day", 0) + growth_increment
			tile["watered_today"] = false
			if tile["growth_day"] >= herb.get("grow_days", 999):
				tile["state"] = TileState.MATURE
			tile_updated.emit(pos, tile)

func get_save_data() -> Dictionary:
	var save := {}
	for pos in tiles:
		var key := "%d,%d" % [pos.x, pos.y]
		save[key] = tiles[pos].duplicate()
	return {"tiles": save, "max_plots": max_plots}

func load_save_data(data: Dictionary) -> void:
	tiles.clear()
	var tiles_data: Dictionary = data.get("tiles", data)
	for key in tiles_data:
		if key == "max_plots":
			continue
		var parts := (key as String).split(",")
		if parts.size() < 2:
			continue
		var pos := Vector2i(int(parts[0]), int(parts[1]))
		tiles[pos] = tiles_data[key]
		tile_updated.emit(pos, tiles[pos])
	max_plots = data.get("max_plots", 6)
