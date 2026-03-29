extends Area2D

var beast_id: String = ""
var world_pos: Vector2 = Vector2.ZERO

func _ready() -> void:
	add_to_group("beast")
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_animate()

func setup(p_beast_id: String, pos: Vector2) -> void:
	beast_id = p_beast_id
	world_pos = pos
	position = pos
	var beast := BattleManager.get_beast(beast_id)
	var element: String = beast.get("element", "")
	match element:
		"wood": $Sprite2D.modulate = Color(0.4, 0.9, 0.4)
		"fire": $Sprite2D.modulate = Color(1.0, 0.4, 0.3)
		"water": $Sprite2D.modulate = Color(0.3, 0.6, 1.0)
		"earth": $Sprite2D.modulate = Color(0.8, 0.7, 0.3)
		"metal": $Sprite2D.modulate = Color(0.9, 0.9, 0.7)
		_: $Sprite2D.modulate = Color(1.0, 0.3, 0.3)

func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		var beast := BattleManager.get_beast(beast_id)
		var beast_name: String = beast.get("name", beast_id)
		EventBus.zone_entered.emit("灵兽:" + beast_name)

func _on_body_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		var beast := BattleManager.get_beast(beast_id)
		var beast_name: String = beast.get("name", beast_id)
		EventBus.zone_exited.emit("灵兽:" + beast_name)

func interact() -> void:
	EventBus.battle_requested.emit(beast_id)

func _animate() -> void:
	var tween := create_tween().set_loops()
	tween.tween_property($Sprite2D, "position:y", -3.0, 0.5).set_trans(Tween.TRANS_SINE)
	tween.tween_property($Sprite2D, "position:y", 0.0, 0.5).set_trans(Tween.TRANS_SINE)
