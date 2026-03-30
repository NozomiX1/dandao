extends Node2D

const GATHERABLE_SCENE := preload("res://scenes/maps/gatherable.tscn")
const BEAST_SCENE := preload("res://scenes/maps/beast_entity.tscn")

const GATHER_POSITIONS: Array = [
	Vector2(100, 140), Vector2(180, 100), Vector2(260, 180),
	Vector2(140, 220), Vector2(220, 260), Vector2(300, 140),
]

@onready var floor_label: Label = $FloorLabel
@onready var gather_points: Node2D = $GatherPoints

var _pending_gather_count: int = 0

func _ready() -> void:
	GameManager.place_player_at_spawn()
	SecretRealmManager.floor_started.connect(_on_floor_started)
	SecretRealmManager.event_started.connect(_on_event_started)
	SecretRealmManager.realm_exited.connect(_on_realm_exited)
	EventBus.battle_ended.connect(_on_battle_ended)
	get_tree().node_removed.connect(_on_node_removed)
	_create_exit_zone()
	if not SecretRealmManager.realm_active:
		SecretRealmManager.enter_realm("lingquan")
		TimeManager.hour = mini(TimeManager.hour + 3, TimeManager.DAY_END_HOUR - 1)
		TimeManager.time_changed.emit(TimeManager.hour, TimeManager.minute)
		TimeManager.phase_changed.emit(TimeManager.get_phase())

func _on_floor_started(_floor_num: int, floor_name: String) -> void:
	floor_label.text = floor_name
	_clear_dynamic_content()
	_reset_player_position()
	var timer := get_tree().create_timer(0.5)
	timer.timeout.connect(func(): SecretRealmManager.start_next_event())

func _on_event_started(event: Dictionary) -> void:
	var event_type: String = event["type"]
	var floor_cfg: Dictionary = event.get("floor_config", {})
	match event_type:
		"battle":
			_spawn_realm_beast(floor_cfg)
		"gather":
			_spawn_realm_gatherables(floor_cfg)
		"spring":
			_do_spring_heal()
		"treasure":
			_do_treasure(floor_cfg)
		"trap":
			_do_trap()
		"boss":
			_spawn_boss(event.get("boss_id", ""))

func _spawn_realm_beast(floor_cfg: Dictionary) -> void:
	var beast_pool: Array = floor_cfg["beast_pool"]
	var beast_id: String = beast_pool[randi() % beast_pool.size()]
	var beast := BEAST_SCENE.instantiate()
	gather_points.add_child(beast)
	beast.setup(beast_id, Vector2(200, 140))

func _on_battle_ended(victory: bool) -> void:
	if not SecretRealmManager.realm_active:
		return
	if victory:
		for child in get_tree().get_nodes_in_group("beast"):
			child.queue_free()
		SecretRealmManager.on_event_complete()

func _spawn_realm_gatherables(floor_cfg: Dictionary) -> void:
	var gather_pool: Array = floor_cfg["gather_pool"]
	var quality_min: int = int(floor_cfg["gather_quality_min"])
	var quality_max: int = int(floor_cfg["gather_quality_max"])
	var count := randi_range(2, 3)
	_pending_gather_count = count
	var positions := GATHER_POSITIONS.duplicate()
	positions.shuffle()
	for i in range(count):
		var herb_id: String = gather_pool[randi() % gather_pool.size()]
		var quality := randi_range(quality_min, quality_max)
		var quality_names := ["common", "good", "superior", "supreme"]
		var gatherable := GATHERABLE_SCENE.instantiate()
		gather_points.add_child(gatherable)
		gatherable.setup(herb_id, quality_names[quality], positions[i])
		gatherable.realm_mode = true

func _on_node_removed(node: Node) -> void:
	if not SecretRealmManager.realm_active:
		return
	if node.is_in_group("gatherable"):
		call_deferred("_check_gather_complete")

func _check_gather_complete() -> void:
	var remaining := get_tree().get_nodes_in_group("gatherable").size()
	if remaining <= 0:
		SecretRealmManager.on_event_complete()

func _do_spring_heal() -> void:
	var heal_amount := int(BattleManager.player_max_hp * 0.5)
	BattleManager.player_hp = mini(BattleManager.player_hp + heal_amount, BattleManager.player_max_hp)
	var player := get_tree().get_first_node_in_group("player")
	if player:
		EventBus.show_floating_text.emit("灵泉恢复！生命 +%d" % heal_amount, player.position - Vector2(0, 16), Color(0.4, 0.9, 1.0))
	var timer := get_tree().create_timer(1.0)
	timer.timeout.connect(func(): SecretRealmManager.on_event_complete())

func _do_treasure(floor_cfg: Dictionary) -> void:
	var player := get_tree().get_first_node_in_group("player")
	var pos := player.position - Vector2(0, 16) if player else Vector2(200, 180)
	var roll := randf()
	if roll < 0.33:
		var amount := randi_range(20, 50)
		Inventory.add_gold(amount)
		EventBus.show_floating_text.emit("发现宝箱！获得 %d灵石" % amount, pos, Color(1.0, 0.9, 0.3))
	elif roll < 0.66:
		var gather_pool: Array = floor_cfg.get("gather_pool", ["qingzhi"])
		var herb_id: String = gather_pool[randi() % gather_pool.size()]
		var seed_id := "seed_" + herb_id
		SecretRealmManager.add_loot(seed_id, 1)
		var herb := ItemDB.get_herb(herb_id)
		EventBus.show_floating_text.emit("发现宝箱！获得 %s种子" % herb.get("name", herb_id), pos, Color(1.0, 0.9, 0.3))
	else:
		var gather_pool: Array = floor_cfg.get("gather_pool", ["qingzhi"])
		var herb_id: String = gather_pool[randi() % gather_pool.size()]
		var item_key := herb_id + ":2"
		SecretRealmManager.add_loot(item_key, 1)
		var herb := ItemDB.get_herb(herb_id)
		EventBus.show_floating_text.emit("发现宝箱！获得 %s(上品)" % herb.get("name", herb_id), pos, Color(1.0, 0.9, 0.3))
	var timer2 := get_tree().create_timer(1.0)
	timer2.timeout.connect(func(): SecretRealmManager.on_event_complete())

func _do_trap() -> void:
	var damage := 25
	BattleManager.player_hp = maxi(BattleManager.player_hp - damage, 1)
	var player := get_tree().get_first_node_in_group("player")
	var pos := player.position - Vector2(0, 16) if player else Vector2(200, 180)
	EventBus.show_floating_text.emit("触发陷阱！受到 %d 伤害" % damage, pos, Color(1.0, 0.3, 0.3))
	var timer3 := get_tree().create_timer(1.0)
	timer3.timeout.connect(func(): SecretRealmManager.on_event_complete())

func _spawn_boss(boss_id: String) -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player:
		EventBus.show_floating_text.emit("Boss出现！", player.position - Vector2(0, 16), Color(1.0, 0.3, 0.3))
	var beast := BEAST_SCENE.instantiate()
	gather_points.add_child(beast)
	beast.setup(boss_id, Vector2(200, 140))

func _clear_dynamic_content() -> void:
	for child in gather_points.get_children():
		child.queue_free()
	for child in get_tree().get_nodes_in_group("gatherable"):
		child.queue_free()
	for child in get_tree().get_nodes_in_group("beast"):
		child.queue_free()

func _reset_player_position() -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player:
		player.position = Vector2(200, 200)

func _on_realm_exited(_loot: Array, _reason: String) -> void:
	GameManager.change_scene("res://scenes/maps/wilderness.tscn", "spawn_from_homestead")

func _create_exit_zone() -> void:
	var exit := Area2D.new()
	exit.position = Vector2(380, 160)
	exit.collision_layer = 0
	exit.collision_mask = 1
	add_child(exit)

	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(16, 320)
	shape.shape = rect
	exit.add_child(shape)

	var bg := ColorRect.new()
	bg.size = Vector2(16, 320)
	bg.position = Vector2(-8, -160)
	bg.color = Color(0.8, 0.6, 0.2, 0.4)
	exit.add_child(bg)

	var label := Label.new()
	label.text = "撤退 →"
	label.add_theme_font_size_override("font_size", UIConfig.font_small)
	label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.6))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.position = Vector2(-20, -8)
	label.size = Vector2(40, 16)
	exit.add_child(label)

	exit.body_entered.connect(func(body: Node2D):
		if body.is_in_group("player"):
			EventBus.zone_entered.emit("秘境:撤退"))
	exit.body_exited.connect(func(body: Node2D):
		if body.is_in_group("player"):
			EventBus.zone_exited.emit("秘境:撤退"))
