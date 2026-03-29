extends Area2D

@export var zone_name: String = ""
@export var zone_color: Color = Color(0.3, 0.5, 0.3, 0.4)

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_draw_zone_visual()

func _draw_zone_visual() -> void:
	for child in get_children():
		if child is CollisionShape2D and child.shape is RectangleShape2D:
			var shape := child.shape as RectangleShape2D
			# Background color rect
			var bg := ColorRect.new()
			bg.size = shape.size
			bg.position = child.position - shape.size / 2
			bg.color = zone_color
			add_child(bg)
			# Zone name label
			var label := Label.new()
			label.text = zone_name
			label.add_theme_font_size_override("font_size", UIConfig.font_normal)
			label.add_theme_color_override("font_color", Color.WHITE)
			label.position = child.position - shape.size / 2 + Vector2(2, 1)
			add_child(label)

func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		EventBus.zone_entered.emit(zone_name)

func _on_body_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		EventBus.zone_exited.emit(zone_name)
