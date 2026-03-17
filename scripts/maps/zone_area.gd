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
