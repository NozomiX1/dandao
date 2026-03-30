extends Area2D

var herb_id: String = ""
var quality: String = ""
var world_pos: Vector2 = Vector2.ZERO
var realm_mode: bool = false

func _ready() -> void:
	add_to_group("gatherable")
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_animate()

func setup(p_herb_id: String, p_quality: String, pos: Vector2) -> void:
	herb_id = p_herb_id
	quality = p_quality
	world_pos = pos
	position = pos
	var herb := ItemDB.get_herb(herb_id)
	var is_rare: bool = herb.get("wild_only", false)
	if is_rare:
		$Sprite2D.modulate = Color(0.8, 0.6, 1.0)
	else:
		$Sprite2D.modulate = Color(0.6, 0.9, 0.5)

func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		var herb := ItemDB.get_herb(herb_id)
		var herb_name: String = herb.get("name", herb_id)
		var is_rare: bool = herb.get("wild_only", false)
		var suffix := " (稀有)" if is_rare else ""
		EventBus.zone_entered.emit("采集:" + herb_name + suffix)

func _on_body_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		var herb := ItemDB.get_herb(herb_id)
		var herb_name: String = herb.get("name", herb_id)
		var is_rare: bool = herb.get("wild_only", false)
		var suffix := " (稀有)" if is_rare else ""
		EventBus.zone_exited.emit("采集:" + herb_name + suffix)

func interact() -> void:
	if realm_mode:
		_interact_realm()
	else:
		_interact_wilderness()

func _interact_wilderness() -> void:
	var item := WildernessManager.collect(world_pos)
	if item.is_empty():
		return
	var herb := ItemDB.get_herb(item["herb_id"])
	var herb_name: String = herb.get("name", herb_id)
	var quality_idx := WildernessManager._quality_name_to_index(item["quality"])
	var quality_name := ItemDB.get_quality_name(quality_idx)
	var is_rare: bool = herb.get("wild_only", false)
	var color := Color(0.7, 0.5, 1.0) if is_rare else Color(0.5, 0.9, 0.4)
	EventBus.show_floating_text.emit("采集 %s(%s)" % [herb_name, quality_name], position - Vector2(0, 8), color)
	EventBus.zone_exited.emit("采集:" + herb_name)
	queue_free()

func _interact_realm() -> void:
	var quality_names := ["common", "good", "superior", "supreme"]
	var quality_idx: int = quality_names.find(quality)
	if quality_idx < 0:
		quality_idx = 0
	var item_key := herb_id + ":" + str(quality_idx)
	SecretRealmManager.add_loot(item_key, 1)
	var herb_data := ItemDB.get_herb(herb_id)
	var herb_element: String = herb_data.get("element", "")
	if RandomEventManager.is_lingqi_tide_active(herb_element):
		SecretRealmManager.add_loot(item_key, 1)
	var herb := ItemDB.get_herb(herb_id)
	var herb_name: String = herb.get("name", herb_id)
	var quality_name := ItemDB.get_quality_name(quality_idx)
	var is_rare: bool = herb.get("wild_only", false)
	var color := Color(0.7, 0.5, 1.0) if is_rare else Color(0.5, 0.9, 0.4)
	EventBus.show_floating_text.emit("采集 %s(%s)" % [herb_name, quality_name], position - Vector2(0, 8), color)
	EventBus.zone_exited.emit("采集:" + herb_name)
	queue_free()

func _animate() -> void:
	var tween := create_tween().set_loops()
	tween.tween_property($Sprite2D, "position:y", -2.0, 0.8).set_trans(Tween.TRANS_SINE)
	tween.tween_property($Sprite2D, "position:y", 0.0, 0.8).set_trans(Tween.TRANS_SINE)
