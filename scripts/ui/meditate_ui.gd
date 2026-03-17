extends CanvasLayer

@onready var panel: PanelContainer = $Panel
@onready var realm_label: Label = $Panel/MarginContainer/VBoxContainer/RealmLabel
@onready var exp_label: Label = $Panel/MarginContainer/VBoxContainer/ExpLabel
@onready var progress_bar: ProgressBar = $Panel/MarginContainer/VBoxContainer/ProgressBar
@onready var rate_label: Label = $Panel/MarginContainer/VBoxContainer/RateLabel
@onready var result_label: Label = $Panel/MarginContainer/VBoxContainer/ResultLabel
@onready var btn_1h: Button = $Panel/MarginContainer/VBoxContainer/BtnRow/Btn1H
@onready var btn_2h: Button = $Panel/MarginContainer/VBoxContainer/BtnRow/Btn2H
@onready var btn_4h: Button = $Panel/MarginContainer/VBoxContainer/BtnRow/Btn4H
@onready var close_btn: Button = $Panel/MarginContainer/VBoxContainer/CloseBtn

func _ready() -> void:
	panel.visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	EventBus.meditate_requested.connect(_open)
	btn_1h.pressed.connect(func(): _meditate(1))
	btn_2h.pressed.connect(func(): _meditate(2))
	btn_4h.pressed.connect(func(): _meditate(4))
	close_btn.pressed.connect(_close)

func _open() -> void:
	TimeManager.paused = true
	get_tree().paused = true
	result_label.text = ""
	_refresh()
	panel.visible = true

func _close() -> void:
	panel.visible = false
	get_tree().paused = false
	TimeManager.paused = false

func _refresh() -> void:
	realm_label.text = "境界: %s" % CultivationManager.get_level_name()
	var threshold := CultivationManager.get_next_threshold()
	exp_label.text = "修为: %d / %d" % [CultivationManager.exp, threshold]
	progress_bar.value = CultivationManager.get_progress() * 100.0
	rate_label.text = "打坐效率: %d修为/时辰" % CultivationManager.get_meditate_rate()

func _meditate(hours: int) -> void:
	var remaining := TimeManager.DAY_END_HOUR - TimeManager.hour
	if remaining <= 0:
		result_label.text = "天色已晚"
		return
	var actual_hours := mini(hours, remaining)
	var rate := CultivationManager.get_meditate_rate()
	var gained := rate * actual_hours
	CultivationManager.add_exp(gained)
	TimeManager.hour += actual_hours
	TimeManager.minute = 0
	TimeManager.time_changed.emit(TimeManager.hour, TimeManager.minute)
	if TimeManager.hour >= TimeManager.DAY_END_HOUR:
		result_label.text = "获得 %d 修为（天黑了）" % gained
		_refresh()
		return
	result_label.text = "获得 %d 修为" % gained
	_refresh()
	var player := get_tree().get_first_node_in_group("player")
	if player:
		EventBus.show_floating_text.emit("+%d修为" % gained, player.position - Vector2(0, 16), Color(0.6, 0.8, 1.0))

func _unhandled_input(event: InputEvent) -> void:
	if not panel.visible:
		return
	if event.is_action_pressed("pause"):
		_close()
		get_viewport().set_input_as_handled()
