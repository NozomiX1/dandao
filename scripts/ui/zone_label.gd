extends CanvasLayer

@onready var label: Label = $CenterContainer/Label

func _ready() -> void:
	EventBus.zone_entered.connect(_show_zone)
	label.modulate.a = 0.0

func _show_zone(zone_name: String) -> void:
	label.text = zone_name
	var tween := create_tween()
	tween.tween_property(label, "modulate:a", 1.0, 0.3)
	tween.tween_interval(1.0)
	tween.tween_property(label, "modulate:a", 0.0, 0.5)
