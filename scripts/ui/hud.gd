extends CanvasLayer

@onready var time_label: Label = $MarginContainer/TimeLabel

func _ready() -> void:
	TimeManager.time_changed.connect(_on_time_changed)
	_update()

func _on_time_changed(_h: int, _m: int) -> void:
	_update()

func _update() -> void:
	time_label.text = TimeManager.get_time_string()
