extends CanvasLayer

signal dialog_finished

@onready var panel: PanelContainer = $Panel
@onready var label: RichTextLabel = $Panel/MarginContainer/RichTextLabel

var _full_text: String = ""
var _char_index: int = 0
var _active: bool = false
const CHAR_DELAY: float = 0.03

func show_dialog(text: String) -> void:
	_full_text = text
	_char_index = 0
	label.text = ""
	panel.visible = true
	_active = true
	_type_next()

func _type_next() -> void:
	if _char_index < _full_text.length():
		label.text += _full_text[_char_index]
		_char_index += 1
		get_tree().create_timer(CHAR_DELAY).timeout.connect(_type_next)

func _unhandled_input(event: InputEvent) -> void:
	if not _active:
		return
	if event.is_action_pressed("interact"):
		if _char_index < _full_text.length():
			label.text = _full_text
			_char_index = _full_text.length()
		else:
			panel.visible = false
			_active = false
			dialog_finished.emit()

func _ready() -> void:
	panel.visible = false
