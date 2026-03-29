extends Node2D

const FLOAT_SPEED: float = 20.0
const FLOAT_DURATION: float = 1.0
const DEFAULT_COLOR: Color = Color(1, 1, 0.8)

func _ready() -> void:
	EventBus.show_floating_text.connect(_on_show)

func _on_show(text: String, world_pos: Vector2, color: Color) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", UIConfig.font_small)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 1)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.position = world_pos - Vector2(30, 16)
	add_child(label)

	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(label, "position:y", label.position.y - FLOAT_SPEED, FLOAT_DURATION)
	tween.tween_property(label, "modulate:a", 0.0, FLOAT_DURATION).set_delay(0.4)
	tween.set_parallel(false)
	tween.tween_callback(label.queue_free)
