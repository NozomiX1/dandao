extends Area2D

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	_draw_visual()

func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		EventBus.market_requested.emit()

func _draw_visual() -> void:
	for child in get_children():
		if child is CollisionShape2D and child.shape is RectangleShape2D:
			var shape := child.shape as RectangleShape2D
			var bg := ColorRect.new()
			bg.size = shape.size
			bg.position = child.position - shape.size / 2
			bg.color = Color(0.8, 0.6, 0.2, 0.5)
			add_child(bg)
			var label := Label.new()
			label.text = "下山集市 ↓"
			label.add_theme_font_size_override("font_size", UIConfig.font_normal)
			label.add_theme_color_override("font_color", Color.WHITE)
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			label.position = child.position - shape.size / 2 + Vector2(shape.size.x / 2 - 24, 1)
			add_child(label)
