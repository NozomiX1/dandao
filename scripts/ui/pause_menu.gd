extends CanvasLayer

@onready var panel: VBoxContainer = $Panel/VBoxContainer

func _ready() -> void:
	$Panel.visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		_toggle_pause()

func _toggle_pause() -> void:
	var is_paused := not get_tree().paused
	get_tree().paused = is_paused
	$Panel.visible = is_paused
	TimeManager.paused = is_paused

func _on_continue_pressed() -> void:
	_toggle_pause()

func _on_save_pressed() -> void:
	SaveManager.save_game()

func _on_inventory_pressed() -> void:
	_toggle_pause()
	EventBus.inventory_requested.emit()

func _on_quit_pressed() -> void:
	SaveManager.save_game()
	get_tree().quit()
