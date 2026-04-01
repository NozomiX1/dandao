extends CanvasLayer

signal minigame_finished(fire_modifier: int)

const BAR_HEIGHT: float = 100.0
const BAR_WIDTH: float = 12.0
const YELLOW_SIZE: float = 0.10
const SPEED_GENTLE: float = 0.4
const SPEED_FIERCE: float = 0.8
var green_size: float = 0.15

@onready var panel: PanelContainer = $Panel
@onready var bar_bg: ColorRect = $Panel/MarginContainer/VBoxContainer/BarArea/BarBG
@onready var flame_indicator: ColorRect = $Panel/MarginContainer/VBoxContainer/BarArea/Flame
@onready var green_zone: ColorRect = $Panel/MarginContainer/VBoxContainer/BarArea/GreenZone
@onready var yellow_zone_top: ColorRect = $Panel/MarginContainer/VBoxContainer/BarArea/YellowTop
@onready var yellow_zone_bot: ColorRect = $Panel/MarginContainer/VBoxContainer/BarArea/YellowBot
@onready var stage_label: Label = $Panel/MarginContainer/VBoxContainer/StageLabel
@onready var hint_label: Label = $Panel/MarginContainer/VBoxContainer/HintLabel

var _fire_targets: Array = [0.5, 0.5]
var _current_stage: int = 0
var _flame_pos: float = 0.0
var _active: bool = false
var _stage_results: Array[int] = []

func start(fire_targets: Array) -> void:
	green_size = AlchemyManager.get_green_size()
	_fire_targets = fire_targets
	_current_stage = 0
	_flame_pos = 0.0
	_stage_results = []
	_active = true
	panel.visible = true
	_setup_stage()

func _setup_stage() -> void:
	var target: float = _fire_targets[_current_stage]
	_flame_pos = 0.0

	var green_top := target + green_size / 2.0
	var green_bot := target - green_size / 2.0
	green_zone.position.y = (1.0 - green_top) * BAR_HEIGHT
	green_zone.size.y = green_size * BAR_HEIGHT

	yellow_zone_top.position.y = (1.0 - green_top - YELLOW_SIZE) * BAR_HEIGHT
	yellow_zone_top.size.y = YELLOW_SIZE * BAR_HEIGHT
	yellow_zone_bot.position.y = (1.0 - green_bot) * BAR_HEIGHT
	yellow_zone_bot.size.y = YELLOW_SIZE * BAR_HEIGHT

	if _current_stage == 0:
		stage_label.text = "文火"
	else:
		stage_label.text = "武火"
	hint_label.text = "按空格定火"

	flame_indicator.position.y = BAR_HEIGHT - 2

func _process(delta: float) -> void:
	if not _active:
		return
	var speed := SPEED_GENTLE if _current_stage == 0 else SPEED_FIERCE
	_flame_pos += speed * delta
	_flame_pos = minf(_flame_pos, 1.0)
	flame_indicator.position.y = (1.0 - _flame_pos) * BAR_HEIGHT - 1

	if _flame_pos >= 1.0:
		_lock_fire()

func _unhandled_input(event: InputEvent) -> void:
	if not _active:
		return
	if event.is_action_pressed("interact"):
		_lock_fire()
		get_viewport().set_input_as_handled()

func _lock_fire() -> void:
	var target: float = _fire_targets[_current_stage]
	var dist := absf(_flame_pos - target)
	var result: int
	if dist <= green_size / 2.0:
		result = 1
		hint_label.text = "妙！"
	elif dist <= green_size / 2.0 + YELLOW_SIZE:
		result = 0
		hint_label.text = "尚可"
	else:
		result = -1
		hint_label.text = "失误..."

	_stage_results.append(result)
	_active = false

	if _current_stage == 0:
		_current_stage = 1
		get_tree().create_timer(0.8).timeout.connect(func():
			_active = true
			_setup_stage()
		)
	else:
		var total_modifier: int = _stage_results[0] + _stage_results[1]
		get_tree().create_timer(0.8).timeout.connect(func():
			panel.visible = false
			minigame_finished.emit(total_modifier)
		)
