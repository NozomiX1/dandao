extends CanvasLayer

const ZONE_HINTS := {
	"丹房": "空手按空格 — 炼丹",
	"药铺": "空手按空格 — 药铺",
	"卧房": "空手按空格 — 修炼",
}

@onready var label: Label = $CenterContainer/Label
@onready var hint_label: Label = $HintContainer/HintLabel

func _ready() -> void:
	EventBus.zone_entered.connect(_show_zone)
	EventBus.zone_exited.connect(_hide_hint)
	label.modulate.a = 0.0
	hint_label.modulate.a = 0.0

func _show_zone(zone_name: String) -> void:
	label.text = zone_name
	var tween := create_tween()
	tween.tween_property(label, "modulate:a", 1.0, 0.3)
	tween.tween_interval(1.0)
	tween.tween_property(label, "modulate:a", 0.0, 0.5)

	if ZONE_HINTS.has(zone_name):
		hint_label.text = ZONE_HINTS[zone_name]
		var hint_tween := create_tween()
		hint_tween.tween_property(hint_label, "modulate:a", 0.8, 0.3).set_delay(0.5)

func _hide_hint(zone_name: String) -> void:
	if ZONE_HINTS.has(zone_name):
		var tween := create_tween()
		tween.tween_property(hint_label, "modulate:a", 0.0, 0.3)
