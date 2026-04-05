extends Node2D

const GATHERABLE_SCENE := preload("res://scenes/maps/gatherable.tscn")
const BEAST_SCENE := preload("res://scenes/maps/beast_entity.tscn")

var _candidate_positions: Array = []

func _ready() -> void:
	_load_candidate_positions()
	GameManager.place_player_at_spawn()
	_spawn_gatherables()
	TimeManager.day_changed.connect(_on_day_changed)
	WildernessManager.items_refreshed.connect(_spawn_gatherables)
	WildernessManager.beasts_refreshed.connect(_spawn_beasts)
	EventBus.battle_ended.connect(_on_battle_ended)
	_spawn_beasts()
	_create_realm_entrance()
	_create_duzhanglin_entrance()

func _create_realm_entrance() -> void:
	var entrance := Area2D.new()
	entrance.position = Vector2(60, 60)
	entrance.collision_layer = 0
	entrance.collision_mask = 1
	add_child(entrance)
	entrance.add_to_group("realm_entrance")

	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(40, 32)
	shape.shape = rect
	entrance.add_child(shape)

	var bg := ColorRect.new()
	bg.size = Vector2(40, 32)
	bg.position = Vector2(-20, -16)
	bg.color = Color(0.2, 0.4, 0.6, 0.5)
	entrance.add_child(bg)

	var label := Label.new()
	label.text = "秘境入口"
	label.add_theme_font_size_override("font_size", UIConfig.font_small)
	label.add_theme_color_override("font_color", Color(0.6, 0.8, 1.0))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.position = Vector2(-20, -28)
	label.size = Vector2(40, 12)
	entrance.add_child(label)

	entrance.body_entered.connect(func(body: Node2D):
		if body.is_in_group("player"):
			EventBus.zone_entered.emit("秘境:灵泉山"))
	entrance.body_exited.connect(func(body: Node2D):
		if body.is_in_group("player"):
			EventBus.zone_exited.emit("秘境:灵泉山"))

func _create_duzhanglin_entrance() -> void:
	var entrance := Area2D.new()
	entrance.position = Vector2(60, 130)
	entrance.collision_layer = 0
	entrance.collision_mask = 1
	add_child(entrance)
	entrance.add_to_group("realm_entrance")

	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(40, 32)
	shape.shape = rect
	entrance.add_child(shape)

	var bg := ColorRect.new()
	bg.size = Vector2(40, 32)
	bg.position = Vector2(-20, -16)
	bg.color = Color(0.4, 0.2, 0.5, 0.5)
	entrance.add_child(bg)

	var label := Label.new()
	label.text = "毒瘴林"
	label.add_theme_font_size_override("font_size", UIConfig.font_small)
	label.add_theme_color_override("font_color", Color(0.7, 0.4, 0.9))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.position = Vector2(-20, -28)
	label.size = Vector2(40, 12)
	entrance.add_child(label)

	entrance.body_entered.connect(func(body: Node2D):
		if body.is_in_group("player"):
			EventBus.zone_entered.emit("秘境:毒瘴林"))
	entrance.body_exited.connect(func(body: Node2D):
		if body.is_in_group("player"):
			EventBus.zone_exited.emit("秘境:毒瘴林"))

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

func _spawn_beasts() -> void:
	for child in get_tree().get_nodes_in_group("beast"):
		if child.is_inside_tree():
			child.queue_free()
	if WildernessManager.active_beasts.is_empty() and WildernessManager.defeated_today.is_empty():
		WildernessManager.refresh_beasts(_candidate_positions)
		return
	for key in WildernessManager.active_beasts:
		var parts: PackedStringArray = key.split(",")
		var pos := Vector2(float(parts[0]), float(parts[1]))
		var beast_id: String = WildernessManager.active_beasts[key]
		var beast := BEAST_SCENE.instantiate()
		add_child(beast)
		beast.setup(beast_id, pos)

func _on_battle_ended(victory: bool) -> void:
	if victory:
		for child in get_tree().get_nodes_in_group("beast"):
			if child.beast_id == BattleManager.enemy_id:
				WildernessManager.defeat_beast(child.world_pos)
				child.queue_free()
				break

func _on_day_changed(_day: int) -> void:
	WildernessManager.refresh(_candidate_positions)
	WildernessManager.refresh_beasts(_candidate_positions)
