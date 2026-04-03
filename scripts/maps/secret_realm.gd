extends Node2D

const GATHERABLE_SCENE := preload("res://scenes/maps/gatherable.tscn")
const BEAST_SCENE := preload("res://scenes/maps/beast_entity.tscn")

const GATHER_POSITIONS: Array = [
	Vector2(100, 140), Vector2(180, 100), Vector2(260, 180),
	Vector2(140, 220), Vector2(220, 260), Vector2(300, 140),
]

@onready var floor_label: Label = $FloorLabel
@onready var gather_points: Node2D = $GatherPoints
@onready var realm_event_ui: CanvasLayer = $RealmEventUI

var _pending_gather_count: int = 0

func _ready() -> void:
	GameManager.place_player_at_spawn()
	SecretRealmManager.node_selected.connect(_on_node_selected)
	SecretRealmManager.realm_exited.connect(_on_realm_exited)
	EventBus.battle_ended.connect(_on_battle_ended)
	get_tree().node_removed.connect(_on_node_removed)
	if not SecretRealmManager.realm_active:
		var realm_id: String = SecretRealmManager.pending_realm
		if realm_id == "":
			realm_id = "lingquan"
		SecretRealmManager.pending_realm = ""
		SecretRealmManager.enter_realm(realm_id)
		TimeManager.hour = mini(TimeManager.hour + 3, TimeManager.DAY_END_HOUR - 1)
		TimeManager.time_changed.emit(TimeManager.hour, TimeManager.minute)
		TimeManager.phase_changed.emit(TimeManager.get_phase())

func _process(_delta: float) -> void:
	if realm_event_ui and realm_event_ui.pending_battle_beast != "":
		var beast_id: String = realm_event_ui.pending_battle_beast
		realm_event_ui.pending_battle_beast = ""
		_clear_dynamic_content()
		var beast := BEAST_SCENE.instantiate()
		gather_points.add_child(beast)
		beast.setup(beast_id, Vector2(200, 140))

func _on_node_selected(_layer: int, _index: int, node: Dictionary) -> void:
	var node_type: String = node["type"]
	var cfg: Dictionary = SecretRealmManager.get_layer_config_for(SecretRealmManager.current_layer)
	floor_label.text = "%s 第%d层" % [SecretRealmManager.realms[SecretRealmManager.current_realm]["name"], SecretRealmManager.current_layer + 1]
	_clear_dynamic_content()
	_reset_player_position()
	# Miasma: node type accumulation
	SecretRealmManager.add_miasma_for_node(node_type)

	match node_type:
		"battle":
			_spawn_realm_beast(cfg, false)
		"elite":
			_spawn_realm_beast(cfg, true)
		"gather":
			_spawn_realm_gatherables(cfg)
		"spring":
			_do_spring_heal()
		"treasure":
			_do_treasure(cfg)
		"trap":
			_do_trap()
		"event":
			var event_id: String = node.get("event_id", "")
			if event_id != "" and realm_event_ui:
				realm_event_ui.show_event(event_id)
		"boss":
			_spawn_boss(node.get("boss_id", ""))

func _spawn_realm_beast(cfg: Dictionary, is_elite: bool) -> void:
	var beast_pool: Array = cfg["beast_pool"]
	var beast_id: String = beast_pool[randi() % beast_pool.size()]
	var beast := BEAST_SCENE.instantiate()
	gather_points.add_child(beast)
	beast.setup(beast_id, Vector2(200, 140))
	BattleManager.pending_elite = is_elite

func _on_battle_ended(victory: bool) -> void:
	if not SecretRealmManager.realm_active:
		return
	if victory:
		for child in get_tree().get_nodes_in_group("beast"):
			child.queue_free()
		if realm_event_ui and realm_event_ui.pending_battle_beast != "":
			realm_event_ui.pending_battle_beast = ""
		SecretRealmManager.on_node_complete()
	elif BattleManager.state == BattleManager.State.IDLE:
		# Fled from battle — clear beast and show map so player can retreat
		for child in get_tree().get_nodes_in_group("beast"):
			child.queue_free()
		SecretRealmManager.show_map_requested.emit()

func _spawn_realm_gatherables(cfg: Dictionary) -> void:
	var gather_pool: Array = cfg["gather_pool"]
	var quality_min: int = int(cfg["gather_quality_min"])
	var quality_max: int = int(cfg["gather_quality_max"])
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
		SecretRealmManager.on_node_complete()

func _do_spring_heal() -> void:
	var heal_amount := int(BattleManager.player_max_hp * 0.5)
	BattleManager.player_hp = mini(BattleManager.player_hp + heal_amount, BattleManager.player_max_hp)
	if SecretRealmManager.miasma_enabled:
		SecretRealmManager.reduce_miasma(30)
	var player := get_tree().get_first_node_in_group("player")
	if player:
		var text := "灵泉恢复！生命 +%d" % heal_amount
		if SecretRealmManager.miasma_enabled and SecretRealmManager.miasma > 0:
			text += " 瘴气 -30"
		EventBus.show_floating_text.emit(text, player.position - Vector2(0, 16), Color(0.4, 0.9, 1.0))
	var timer := get_tree().create_timer(1.0)
	timer.timeout.connect(func(): SecretRealmManager.on_node_complete())

func _do_treasure(cfg: Dictionary) -> void:
	var player := get_tree().get_first_node_in_group("player")
	var pos: Vector2 = player.position - Vector2(0, 16) if player else Vector2(200, 180)
	var roll := randf()
	if roll < 0.33:
		var amount := randi_range(20, 50)
		Inventory.add_gold(amount)
		EventBus.show_floating_text.emit("发现宝箱！获得 %d灵石" % amount, pos, Color(1.0, 0.9, 0.3))
	elif roll < 0.66:
		var gather_pool: Array = cfg.get("gather_pool", ["qingzhi"])
		var herb_id: String = gather_pool[randi() % gather_pool.size()]
		var seed_id := "seed_" + herb_id
		SecretRealmManager.add_loot(seed_id, 1)
		var herb := ItemDB.get_herb(herb_id)
		EventBus.show_floating_text.emit("发现宝箱！获得 %s种子" % herb.get("name", herb_id), pos, Color(1.0, 0.9, 0.3))
	else:
		var gather_pool: Array = cfg.get("gather_pool", ["qingzhi"])
		var herb_id: String = gather_pool[randi() % gather_pool.size()]
		var item_key := herb_id + ":2"
		SecretRealmManager.add_loot(item_key, 1)
		var herb := ItemDB.get_herb(herb_id)
		EventBus.show_floating_text.emit("发现宝箱！获得 %s(上品)" % herb.get("name", herb_id), pos, Color(1.0, 0.9, 0.3))
	var timer := get_tree().create_timer(1.0)
	timer.timeout.connect(func(): SecretRealmManager.on_node_complete())

func _do_trap() -> void:
	var roll := randf()
	var player := get_tree().get_first_node_in_group("player")
	var pos: Vector2 = player.position - Vector2(0, 16) if player else Vector2(200, 180)
	if roll < 0.15:
		var amount := randi_range(10, 30)
		Inventory.add_gold(amount)
		EventBus.show_floating_text.emit("虚惊一场！捡到 %d灵石" % amount, pos, Color(1.0, 0.9, 0.3))
	else:
		var damage := randi_range(15, 30)
		BattleManager.player_hp = maxi(BattleManager.player_hp - damage, 1)
		EventBus.show_floating_text.emit("触发陷阱！受到 %d 伤害" % damage, pos, Color(1.0, 0.3, 0.3))
	var timer := get_tree().create_timer(1.0)
	timer.timeout.connect(func(): SecretRealmManager.on_node_complete())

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
