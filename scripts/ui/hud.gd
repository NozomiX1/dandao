extends CanvasLayer

@onready var time_label: Label = $MarginContainer/HBoxContainer/TimeLabel
@onready var gold_label: Label = $MarginContainer/HBoxContainer/GoldLabel

func _ready() -> void:
	TimeManager.time_changed.connect(_on_time_changed)
	Inventory.gold_changed.connect(_on_gold_changed)
	_update()

func _on_time_changed(_h: int, _m: int) -> void:
	_update_time()

func _on_gold_changed(_amount: int) -> void:
	_update_gold()

func _update() -> void:
	_update_time()
	_update_gold()

func _update_time() -> void:
	time_label.text = TimeManager.get_time_string()

func _update_gold() -> void:
	gold_label.text = "灵石:%d" % Inventory.gold
