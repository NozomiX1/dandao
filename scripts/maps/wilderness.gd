extends Node2D

const GATHERABLE_SCENE := preload("res://scenes/maps/gatherable.tscn")

var _candidate_positions: Array = []

func _ready() -> void:
	_load_candidate_positions()
	GameManager.place_player_at_spawn()
	_spawn_gatherables()
	TimeManager.day_changed.connect(_on_day_changed)
	WildernessManager.items_refreshed.connect(_spawn_gatherables)

func _load_candidate_positions() -> void:
	_candidate_positions.clear()
	var markers := $GatherPoints
	if markers == null:
		return
	for child in markers.get_children():
		if child is Marker2D:
			_candidate_positions.append(child.global_position)

func _spawn_gatherables() -> void:
	for child in get_tree().get_nodes_in_group("gatherable"):
		if child.is_inside_tree():
			child.queue_free()
	if WildernessManager.active_items.is_empty() and WildernessManager.collected_today.is_empty():
		WildernessManager.refresh(_candidate_positions)
		return
	for key in WildernessManager.active_items:
		var parts: PackedStringArray = key.split(",")
		var pos := Vector2(float(parts[0]), float(parts[1]))
		var item: Dictionary = WildernessManager.active_items[key]
		var gatherable := GATHERABLE_SCENE.instantiate()
		add_child(gatherable)
		gatherable.setup(item["herb_id"], item["quality"], pos)

func _on_day_changed(_day: int) -> void:
	WildernessManager.refresh(_candidate_positions)
